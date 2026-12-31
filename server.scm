#lang scheme/base
(define chat-widget-namespace (make-base-namespace))

; Local Requires
(require "private/hashmap.scm"
         "server/chat-message.scm"
         "server/chat-bus.scm"
         "providers/kick.scm")

; Scheme Requires
(require scheme/runtime-path
         scheme/file
         scheme/string
         scheme/match
         scheme/async-channel
         scheme/file)

; Web Server Requires
(require web-server/servlet-env
         web-server/http/xexpr
         web-server/http/redirect
         web-server/http/request-structs
         web-server/http/response-structs
         web-server/dispatch
         web-server/dispatchers/dispatch
         net/url
         json)


(define-runtime-path public-directory "public")
(define-runtime-path chat-output "public/chat/index.htm")
(define-runtime-path chat-config "public/chat/config.json")
(define-runtime-path settings-index "public/settings/index.htm")

(define std:log (open-output-file "server.log" #:mode 'text #:exists 'replace))

(define std:out (current-output-port))
(define std:err (current-error-port))
(define std:in  (current-input-port))

(current-output-port std:log)
(current-error-port std:log)

; Default Homepage
(define (home request)
  (response/xexpr
   '(html
     (head
      (link ([rel "stylesheet"]
             [href "/home.css"]) "")
      (title "Live Tools - Homepage"))
     (body
      (h1 "Live Tools - Home")
      (div ([class "column"])
           (h3 "Navigate:")
           (a ([href "/chat"])     "Chat Overlay")
           (a ([href "/settings"]) "Chat Settings")
           (a ([href "/events"])   "Event Relay"))
      (div ([class "column"])
           (h3 "Session:")
           (form ([action "/quit"] [method "get"])
                 (button ([type "submit"]) "End Session"))
           (form ([action "/restart"] [method "post"])
                 (button ([type "submit"]) "Restart Session")))))))


; Projected Chat Overlay
(define (chat request)
  (response/full
   200
   #"OK"
   (current-seconds)
   #"text/html; charset=utf-8"
   null
   (list
    (file->bytes chat-output))))


; SSE Requests
(define (events request)
  (response/output
   (lambda (out)
     (define queue (chat-subscribe))

     (dynamic-wind
      void
      (lambda ()
        (display ": connected\n\n" out)
        (flush-output out)
        (displayln "SSE: Initial write successful")

        (let loop ()
          (define message (async-channel-get queue))
          
          (cond [(eq? message 'config-updated)
                 (display "event: config-updated\n" out)
                 (display "data: {}\n\n" out)]
                [(eq? message 'overlay-reset)
                 (display "event: overlay-reset\n" out)
                 (display "data: {}\n\n" out)]
                [else
                 (displayln "SSE: Message received from queue")
                 (display "data: " out)
          
                 (write-json
                  (chat-message->jsexpr message)
                  out)
                 
                 (display "\n\n" out)])
                 
          (flush-output out)
          (displayln "SSE: Message flushed successfully")
          (loop)))
      (lambda ()
        (chat-unsubscribe queue))))
   #:mime-type #"text/event-stream"))


; Load Settings Page
(define (load-settings request)
  (response/full
   200
   #"OK"
   (current-seconds)
   #"text/html; charset=utf-8"
   null
   (list
    (file->bytes settings-index))))


(define (update-chat-settings! payload)
  (let* ([config  (call-with-input-file chat-config read-json)]
         [updated (for/fold ([result config])
                            ([(key value) (in-hash payload)])
                    (hash-set result key value))])
    (call-with-atomic-output-file
     chat-config
     (lambda (out temporary-path)
       (write-json updated out)))))


(define (valid-chat-setting? key value)
  (case key
    [(messageLimit messageAnimationDuration)
     (and (exact-integer? value)
          (positive? value))]

    [(messageExitTimeout)
     (and (exact-integer? value)
          (>= value 0))]
    
    [(messageLifetime)
     (or (eq? value #f)
         (and (exact-integer? value)
              (>= value 0)))]

    [(messageBackgrounds)
     (valid-backgrounds? value)]
    
    [(messageAnimationName)
     (and (member value '("none" "fade" "slide" "scale")) #t)]

    [(messageDirection)
     (and (member value '("top" "bottom")) #t)]

    [(messageAutoScroll)
     (boolean? value)]

    [(messageBackgroundSequence)
     (and (member value '("linear" "random")) #t)]

    [else #f]))


(define (valid-chat-settings? payload)
  (and (hash? payload)
       (positive? (hash-count payload))
       (for/and ([(key value) (in-hash payload)])
         (valid-chat-setting? key value))))

; Save Settings
(define (save-settings request)
  (define body         (request-post-data/raw request))
  (define content-type (headers-assq* #"Content-Type"
                                      (request-headers/raw request)))
  (define payload
    (and content-type
         (bytes=? (header-value content-type)
                  #"application/json")
         body
         (with-handlers ([exn:fail:read?
                          (lambda (ex) #f)])
           (bytes->jsexpr body))))


  (cond [(valid-chat-settings? payload)
         (update-chat-settings! payload)
         (chat-publish 'config-updated)
         (response/full
          200
          #"OK"
          (current-seconds)
          #"text/plain"
          null
          '(#"OK"))]
        [else
         (response/full
          400
          #"Bad Request"
          (current-seconds)
          #"text/plain"
          null
          '(#"Invalid chat configuration!"))]))

; Validate Backgrounds List
(define (valid-backgrounds? backgrounds)
  (and (list? backgrounds)
       (andmap
        (lambda (path)
          (and (string? path)
               (positive? (string-length path))))
        backgrounds)))


; Reset the Chat Overlay
(define (reset-chat-overlay request)
  (chat-publish 'overlay-reset)
  (redirect-to "/" see-other))

;
; Server 
;

; Restart the Server

(define restart-requested? #f)

(define (restart-session request)
  (set! restart-requested? #t)
  (redirect-to "/quit" see-other))


; Main Dispatch
(define-values (dispatch url-for)
  (dispatch-rules
   [("")                        #:method "get"  home]
   [((string-arg) (string-arg)) #:method "get"  get:dispatch-2]
   [((string-arg) (string-arg)) #:method "post" post:dispatch-2]
   [("chat")                    #:method "get"  chat]
   [("events")                  #:method "get"  events]
   [("settings")                #:method "get"  load-settings]
   [("settings")                #:method "post" save-settings]
   [("restart")                 #:method "post" restart-session]))

; POST Twin Dispatch
(define (post:dispatch-2 request catigory name)
  (match (string->symbol catigory)
    ['webhooks (match  (string->symbol name)
                 ['kick   (kick:webhook request)]
                 [_       (next-dispatcher)])]
    ['chat     (match (string->symbol name)
                 ['reset  (reset-chat-overlay request)]
                 [_       (next-dispatcher)])]
    [_ (next-dispatcher)]))

; GET Twin Dispatch
(define (get:dispatch-2 request catigory name)
  (match (string->symbol catigory)
    (_ (next-dispatcher))))


; Server Dispatch Handler
(define (handler request)
  (printf "Method: ~s | Path: ~s\n"
          (request-method request)
          (map path/param-path
               (url-path (request-uri request))))
  (dispatch request))           


(serve/servlet handler
                #:port 8766
                #:listen-ip "127.0.0.1"
                #:servlet-path "/"
                #:servlet-regexp #rx""
                #:extra-files-paths (list public-directory)
                #:launch-browser? #f
                #:quit? #t)

(exit (if restart-requested? 75 0))