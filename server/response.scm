#lang scheme
(require scheme/contract
         web-server/http/request-structs
         web-server/http/response-structs)

(provide (prefix-out response:
                     (combine-out okay
                                  missing-request-body
                                  malformed-json
                                  invalid-chat-event
                                  invalid-webhook-signature
                                  expired-or-invalid-webhook-timestamp)))
         


(define (okay)
  (response/full
   200
   #"OK"
   (current-seconds)
   #"text/plain"
   null
   (list #"OK")))


(define (invalid-webhook-signature)
  (response/full
   403
   #"Forbidden"
   (current-seconds)
   #"text/plain"
   null
   (list #"Invalid webhook signature!")))


(define (missing-request-body)
  (response/full
       400
       #"Bad Request"
       (current-seconds)
       #"text/plain"
       null
       (list #"Missing request body!")))


(define (malformed-json)
  (response/full
   400
   #"Bad Request"
   (current-seconds)
   #"text/plain"
   null
   (list #"Malformed JSON!")))


(define (invalid-chat-event platform)
  (response/full
   400
   #"Bad Request"
   (current-seconds)
   #"text/plain"
   null
   (list #"Invalid chat event!")))


(define (expired-or-invalid-webhook-timestamp timestamp)
  (response/full
   403
   #"Forbidden"
   (current-seconds)
   #"text/plain"
   null
   (list #"Expired or invalid webhook timestamp!")))