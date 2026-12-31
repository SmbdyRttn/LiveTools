(load "/scheme/base.scm")
(load "/scheme/browser.scm")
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
         (js-ref chat-config message-auto-scroll))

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
          
          (add-event-listener! button "click"
              (lambda (event)
                (set! backgrounds (remove-at backgrounds index))
                (render-backgrounds!)))
          
          (append-children! row 
                            preview
                            path
                            button)
          
          (append-child! background-list row))
      (loop (cdr remaining) (add1 index)))))


(define (save-settings!)
  (let ([limit              (js-ref message-limit value-as-number)]
        [lifetime           (js-ref message-lifetime value-as-number)]
        [exit-timeout       (js-ref message-exit-timeout value-as-number)]
        [animation-duration (js-ref message-animation-duration value-as-number)])
       (if (and (integer? limit) (> limit 0)
                (integer? lifetime) (>= lifetime 0)
                (integer? animation-duration) (> animation-duration 0)
                (integer? exit-timeout) (>= exit-timeout 0))
           (let* ([payload (js-obj 
                              message-lifetime            lifetime
                              message-limit               limit
                              message-exit-timeout        exit-timeout
                              message-animation-duration  animation-duration
                              message-animation-name      (js-ref message-animation-name value)
                              message-direction           (js-ref message-direction value)
                              message-auto-scroll         (js-ref message-auto-scroll checked)
                              message-background-sequence (js-ref message-background-sequence value)
                              message-backgrounds         (list->js-array backgrounds))]
                  [options (js-obj 
                              method  "POST"
                              headers (js-obj 
                                          "Content-Type" "application/json")
                              body    (js-invoke JSON stringify payload))]
                  [request (js-invoke window fetch "/settings" options)])
                (js-invoke 
                  (js-invoke request then 
                    (js-closure 
                      (lambda (response) 
                        (js-set! save-status text-content 
                                 (if (js-ref response ok)
                                     "Settings Saved!"
                                     "Unable to save Settings!")))))
                  catch (js-closure
                          (lambda (error)
                            (js-set! save-status text-content "Connection Failed!")))))
           (js-set! save-status text-content 
                    "Enter valid whole numbers within the field limits."))))


(define-event-listener (on-save-settings event)
  (save-settings!))

($ (save-settings) add-event-listener "click"  on-save-settings)

(define-event-listener (on-add-background event)
  (let ([path (js-ref background-path value)])
    (unless (string=? path "")
      (set! backgrounds (append backgrounds (list path)))
      (js-set! background-path value "")
      (render-backgrounds!))))

($ (add-background) add-event-listener "click" on-add-background)


(render-backgrounds!)