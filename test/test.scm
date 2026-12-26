#lang scheme/base

(require scheme/file
         scheme/async-channel)


(require web-server/servlet-env
         crypto
         crypto/libcrypto
         net/base64
         (only-in gregor
                  posix->moment
                  moment->iso8601))


(require (submod "../providers/kick.scm" signed-test)
         "../server/chat-bus.scm")


(define test-private-key
  (generate-private-key
   (get-pk 'rsa libcrypto-factory)
   '((nbits 2048))))


(define test-public-key
  (pk-key->public-only-key test-private-key))


(define sha-256-impl
  (get-digest 'sha256 libcrypto-factory))


(define test-body
  (file->bytes "tests/kick-test.json"))


(define (print-test-request message-id offset)
  (define timestamp 
    (string->bytes/utf-8
     (moment->iso8601
      (posix->moment
       (+ (current-seconds) offset)
       0))))


  (define signature
    (base64-encode
     (digest/sign
      test-private-key
      sha-256-impl
      (bytes-append message-id
                    #"."
                    timestamp
                    #"."
                    test-body)
      #:pad 'pkcs1-v1.5)
     #""))

  (printf
   (string-append
    "curl.exe -i -X POST http://127.0.0.1:8767/webhooks/kick "
    "-H \"Content-Type: application/json\" "
    "-H \"Kick-Event-Message-Id: ~a\" "
    "-H \"Kick-Event-Message-Timestamp: ~a\" "
    "-H \"Kick-Event-Signature: ~a\" "
    "--data-binary \"@tests/kick-test.json\"\n\n")
   message-id
   timestamp
   signature))

(define queue (chat-subscribe))

(thread
 (lambda ()
   (let loop ()
     (async-channel-get queue)
     (displayln "TEST: Chat message published")
     (loop))))


(displayln "Fresh signed request:")
(print-test-request #"test-001" 0)

(displayln "Expired signed request:")
(print-test-request #"test-002" -600)


(serve/servlet
 (lambda (request)
   (webhook/key request test-public-key))
 #:port 8767
 #:listen-ip "127.0.0.1"
 #:servlet-path "/webhooks/kick"
 #:launch-browser? #f)