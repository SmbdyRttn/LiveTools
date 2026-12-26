(load "/scheme/base.scm")
(load "/scheme/browser/globals.scm")
(load "/scheme/browser/dom.scm")
(load "/scheme/loop.scm")

(define chat-config 
        (js-invoke JSON parse 
                   (http-request "/chat/config.json")))

(define message-lifetime            (get-element-by-id "message-lifetime"))
(define message-animation-name      (get-element-by-id "message-animation-name"))
(define message-animation-duration  (get-element-by-id "message-animation-duration"))
(define message-exit-timeout        (get-element-by-id "message-exit-timeout"))
(define message-limit               (get-element-by-id "message-limit"))
(define message-direction           (get-element-by-id "message-direction"))
(define message-auto-scroll         (get-element-by-id "message-auto-scroll"))
(define message-background-sequence (get-element-by-id "message-background-sequence"))
(define save-status                 (get-element-by-id "save-status"))


; Set Values from Config
(js-set! message-lifetime value
          (if (number? (js-ref chat-config message-lifetime))
              (number->string (js-ref chat-config message-lifetime))
              "0"))

(js-set! message-animation-name value 
         (js-ref chat-config message-animation-name))

(js-set! message-animation-duration value 
         (number->string (js-ref chat-config message-animation-duration)))

(js-set! message-exit-timeout value 
         (number->string (js-ref chat-config message-exit-timeout)))

(js-set! message-limit value
         (number->string (js-ref chat-config message-limit)))

(js-set! message-direction value 
         (js-ref chat-config message-direction))

(js-set! message-auto-scroll checked 
         (js-ref chat-config message-direction))

(js-set! message-background-sequence value 
         (js-ref chat-config message-background-sequence))

(define backgrounds 
        (vector->list (js-ref chat-config message-backgrounds)))

(define background-list (get-element-by-id "background-list"))
(define background-path (get-element-by-id "background-path"))

(define (render-backgrounds!)
  (js-set! background-list text-content "")
  (let loop ([remaining backgrounds]
             [index 0])
    (unless (null? remaining)
      (let ([row     (create-element "div")]
            [preview (create-element "img")]
            [path    (create-element "span")]
            [button  (create-element "button")])
          (js-set! row class-name "background-row")
          (js-set! preview src (car remaining))
          (js-set! path text-content (car remaining))
          (js-set! button text-content "Remove")
          (js-set! button type "button")
          
          (js-invoke button add-event-listener "click"
            (js-closure
              (lambda (event)
                (set! backgrounds (remove-at backgrounds index))
                (render-backgrounds!))))
          
          (js-invoke* row 
            (append-child preview)
            (append-child path)
            (append-child button))
          
          (js-invoke background-list append-child row))
      (loop (cdr remaining) (add1 index)))))


(define (save-settings!)
  (let ([limit              (js-ref message-limit value-as-number)]
        [lifetime           (js-ref message-lifetime value-as-number)]
        [exit-timeout       (js-ref message-exit-timeout value-as-number)]
        [animation-duration (js-ref message-animation-duration value-as-number)])
       (if (and (integer? limit) (> limit 0)
                (integer? lifetime)
                (integer? animation-duration)
                (integer? exit-timeout) (> exit-timeout 0))
           (let* ([payload (js-obj 
                              "messageLifetime"           lifetime
                              "messageLimit"              limit
                              "messageExitTimeout"        exit-timeout
                              "messageAnimationDuration"  animation-duration
                              "messageAnimationName"      (js-ref message-animation-name value)
                              "messageDirection"          (js-ref message-direction value)
                              "messageAutoScroll"         (js-ref message-auto-scroll checked)
                              "messageBackgroundSequence" (js-ref message-background-sequence value)
                              "messageBackgrounds"        (list->js-array backgrounds))]
                  [options (js-obj 
                              "method"  "POST"
                              "headers" (js-obj 
                                          "Content-Type" "application/json")
                              "body"    (js-invoke JSON stringify payload))]
                  [request (js-invoke window fetch "/settings" options)])
                (js-invoke 
                  (js-invoke request then 
                    (js-closure 
                      (lambda (response) 
                        (js-set! save-status text-content 
                                 (if (js-ref response ok)
                                     "Settings Saved!"
                                     "Unable to save Settings!")))))
                  catch (lambda (error) (js-set! save-status text-content 
                                                 "Connection Failed!"))))
           (js-set! save-status text-content 
                    "Enter a Positive Integer"))))


($ (save-settings) add-event-listener "click"
  (js-closure
    (lambda (event) (save-settings!))))

($ (add-background) add-event-listener "click"
  (js-closure
   (lambda (event) 
      (let ([path (js-ref background-path value)])
        (unless (string=? path "")
          (set! backgrounds (append backgrounds (list path)))
          (js-set! background-path value "")
          (render-backgrounds!))))))


(render-backgrounds!)