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
         scheme/async-channel)

; Web Server Requires
(require web-server/servlet-env
         web-server/http/xexpr
         web-server/http/request-structs
         web-server/http/response-structs
         web-server/dispatch
         web-server/dispatchers/dispatch
         net/url
         json)


(define-runtime-path public-directory "public")
(define-runtime-path chat-output "public/chat/index.htm")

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
      (title "Chat Widget"))
     (body
      (h1 "Chat Widget")
      (div ([class "column"])
                 (a ([href "/chat"]) "Open Overlay")
                 (a ([href "/events"]) "Observe Event Relay"))))))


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
          (displayln "SSE: Message received from queue")
          (display "data: " out)
          
          (write-json
           (chat-message->jsexpr message)
           out)

          (display "\n\n" out)
          (flush-output out)
          (displayln "SSE: Message flushed successfully")
          (loop)))
      (lambda ()
        (chat-unsubscribe queue))))
   #:mime-type #"text/event-stream"))


;
; Server 
;


; Main Dispatch
(define-values (dispatch url-for)
  (dispatch-rules
   [("")                        #:method "get" home]
   [((string-arg) (string-arg)) #:method "get" get:dispatch-2]
   [((string-arg) (string-arg)) #:method "post" post:dispatch-2]
   [("chat")                    #:method "get" chat]
   [("events")                  #:method "get" events]))

; POST Twin Dispatch
(define (post:dispatch-2 request catigory name)
  (match (string->symbol catigory)
    ['webhooks (match  (string->symbol name)
                 ['kick   (kick:webhook request)]
                 [_       (next-dispatcher)])]
    (_ (next-dispatcher))))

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
                #:launch-browser? #f)