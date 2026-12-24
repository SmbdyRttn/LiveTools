#lang scheme/base

(require scheme/contract
         web-server/http/request-structs
         web-server/http/response-structs
         net/http-client
         net/base64
         crypto
         crypto/pem
         crypto/libcrypto
         json
         (only-in gregor
                  iso8601->moment
                  ->posix))

(require (only-in "../server/chat-bus.scm" chat-publish)
         "../server/chat-message.scm"
         "../server/response.scm"
         "../private/hashmap.scm")

(provide (prefix-out kick:
          (combine-out (contract-out [event->chat-message (-> jsexpr? chat-message?)])
                       make-event
                       webhook
                       chat-event?)))

(define sha-256-impl
  (get-digest 'sha256 libcrypto-factory))





(define (make-event #:message-id [message-id 0]
                    #:timestamp [timestamp (current-seconds)]
                    #:username [username "TestUser"]
                    #:username-color [username-color "#008000"]
                    #:badges [badges null]
                    #:content [content ""]
                    #:emotes [emotes null])
  (hasheq 'message_id message-id
          'timestamp timestamp
          'sender (hasheq 'username username
                          'identity (hasheq 'username_color username-color
                                            'badges badges))
          'content content
          'emotes emotes))


(define (chat-event? payload)
  (and (hash? payload)
       (hash? (hash-ref payload 'sender #f))
       (hash? (hash-ref
               (hash-ref payload 'sender)
               'identity))))


(define (get-header request name)
  (let ([header (headers-assq*
                 name
                 (request-headers/raw request))])
    (and header (header-value header))))



(define (get-headers request)
  (values
     (get-header request #"Kick-Event-Message-Id")
     (get-header request #"Kick-Event-Message-Timestamp")
     (get-header request #"Kick-Event-Signature")))


(define (fetch-public-key)
  (define-values (status headers in)
    (http-sendrecv
     "api.kick.com"
     "/public/v1/public-key"
     #:ssl? 'secure))

  (dynamic-wind
   void
   (lambda ()
     (unless (regexp-match? #rx#"HTTP/[0-9.]+ 200( |$)"
                            status)
       (error 'fetch-public-key "Unexpected HTTP Status: ~a" status))
     (let ([payload (read-json in)])
       (hash-ref
        (hash-ref payload 'data)
        'public_key)))
   (lambda ()
     (close-input-port in))))


(define (pem->public-key pem)
  (define decoded
    (read-pem (open-input-string pem)
              #:only (list #"PUBLIC KEY")))

  (unless (pair? decoded)
    (error 'pem->public-key "Invalid public key!"))

  (datum->pk-key
   (cdr decoded)
   'SubjectPublicKeyInfo
   (list libcrypto-factory)))

(define public-key
  (pem->public-key (fetch-public-key)))

   

(define (verify-signature key message-id timestamp signature body)
  (and (bytes? message-id)
       (bytes? timestamp)
       (bytes? signature)
       (bytes? body)
       (digest/verify
        key
        sha-256-impl
        (bytes-append message-id
                      #"."
                      timestamp
                      #"."
                      body)
        (base64-decode signature)
        #:pad 'pkcs1-v1.5)))


(define webhook-tolerance 300)
(define seen-message-ids (make-hash))
(define message-id-lock (make-semaphore 1))
(define message-id-lifetime (* webhook-tolerance 2))


(define (prune-message-ids! now)
  (for-each
   (lambda (id)
     (when (< (hash-ref seen-message-ids id) now)
       (hash-remove! seen-message-ids id)))
   (hash-keys seen-message-ids)))


(define (register-message-id! message-id [now (current-seconds)])
  (call-with-semaphore
   message-id-lock
   (lambda ()
     (prune-message-ids! now)
     (cond [(hash-has-key? seen-message-ids message-id) #f]
           [else (hash-set! seen-message-ids
                            message-id
                            (+ now message-id-lifetime)) #t]))))


(define (timestamp->seconds timestamp)
  (and (bytes? timestamp)
       (with-handlers ([exn:fail? (lambda (ex) #f)])
         (->posix
          (iso8601->moment
           (bytes->string/utf-8 timestamp))))))


(define (fresh-timestamp? timestamp
                          [now (current-seconds)])
  (let ([sent (timestamp->seconds timestamp)])
    (and sent
         (<= (abs (- now sent))
             webhook-tolerance))))


(define (publish-payload body message-id)
  (with-handlers
      ([exn:fail:read?
        (lambda (ex)
          (response:malformed-json))])
    (let ([payload (bytes->jsexpr body)])
      (cond [(chat-event? payload)
             (let ([message (event->chat-message payload)])
               (when (register-message-id! message-id)
                 (chat-publish message)))
             (response:okay)]
            
            [else (response:invalid-chat-event "KICK")]))))


(define (webhook/key request key)
  (define body (request-post-data/raw request))
  (define-values (message-id
                  timestamp
                  signature)
    (get-headers request))

  (cond [(or (not body)
             (zero? (bytes-length body)))
         (response:missing-request-body)]

        [(not (verify-signature key
                                message-id
                                timestamp
                                signature
                                body))
         (response:invalid-webhook-signature)]
        
        [(not (fresh-timestamp? timestamp))
         (response:expired-or-invalid-webhook-timestamp timestamp)]
        [else (publish-payload body message-id)]))


(define (webhook request)
  (webhook/key request public-key))


(define (event->chat-message payload)
  (let ([sender (hash-ref payload 'sender)])
    (make-chat-message
     "KICK"
     (hash-ref payload 'message_id)
     (current-seconds)
     (hash-ref sender 'username)
     (hash-ref
      (hash-ref
       sender 'identity) 'username_color)
     (hash-ref
      (hash-ref
       sender 'identity) 'badges)
     (hash-ref payload 'content) 
     (hash-ref payload 'emotes))))



(module+ signed-test
              (provide webhook/key))

   