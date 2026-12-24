(define JSON                (js-eval "JSON"))
(define document            (js-eval "document"))
(define window              (js-eval "window"))
(define event-source        (js-new event-source% "/events"))
(define kick-platform-badge (js-obj "text" "Platform"
                                    "type" "platform"))

(define config (let ([data (http-request "/chat/config.json")])
                    (js-invoke JSON parse data)))

(define message-lifetime            (js-ref config message-lifetime))
(define message-animation           (string->symbol (js-ref config message-animation-name)))
(define animation-duration          (js-ref config message-animation-duration))
(define message-exit-timeout        (js-ref config message-exit-timeout))
(define message-limit               (js-ref config message-limit))
(define message-direction           (string->symbol (js-ref config message-direction)))
(define auto-scroll?                (js-ref config message-auto-scroll))
(define message-background-sequence (string->symbol (js-ref config message-background-sequence)))
(define message-backgrounds         (vector->list (js-ref config message-backgrounds)))

(define background-index 0)

; KICK Emote Builder
(define (make-kick-emote id name)
  (let ([img (js-invoke document create-element "img")])
    (js-set! img class-name "emote")
    (js-set! img src
             (format "https://files.kick.com/emotes/~a/fullsize" id))
    (js-set! img alt name)
    (js-set! img title name)
    img))

; KICK Emote RegEx
; Format:
;  [emote:5756666:DonoWall]
(define kick-emote-regex
  (js-eval "/^([^]*?)[[]emote:([0-9]+):((?:(?![[]|]).)+)]/"))

; KICK Badge Builder
(define (make-kick-badge badge)
  (let ([img  (js-invoke document create-element "img")]
        [type {js-ref badge type}]
        [name (js-ref badge text)])
      (js-set! img class-name "badge")
      (js-set! img src
               (format "/chat/badges/kick/~a.svg" type))
      (js-set! img alt name)
      (js-set! img title name)
    img))

; Append KICK Content
(define (append-kick-content parent content)
  (let loop ([remaining content])
    (unless (string=? remaining "")
      (let ([result (js-invoke kick-emote-regex exec remaining)])
        (if (js-null? result)
            (js-invoke parent append-child
                       (js-invoke document create-text-node remaining))

            (let ([parts (js-array->list result)])
              (js-invoke* parent
                (append-child
                 (js-invoke document create-text-node
                            (list-ref parts 1)))
                (append-child
                 (make-kick-emote
                  (list-ref parts 2)
                  (list-ref parts 3))))

              (loop (substring remaining
                               (string-length (car parts))
                               (string-length remaining)))))))))

; Animate the Message (or not)
(define (animate-message message)
  (case message-animation 
        [(none) #f]
        [(fade slide scale)
         (js-set! (js-ref message style) animation 
                  (format "chat-~a-in ~ams ease-out"
                          message-animation 
                          animation-duration))]
        [else     (console-error 
                        (format "animate-message: Invalid animation: ~a"
                                message-animation))]))

; Remove message asynchonously
(define (remove-message! message)
  (js-invoke (js-ref message class-list) add "exiting")
  (case message-animation
    [(none)             (js-invoke message remove)]
    [(fade slide scale) (js-set! (js-ref message style) animation
                                 (format "chat-~a-out ~ams ease-in forwards" 
                                         message-animation 
                                         animation-duration))
                        (js-invoke window set-timeout 
                                   (js-closure (lambda () (js-invoke message remove)))
                                   message-exit-timeout)]

    [else               (console-error (format "remove-message!: Invalid animation: ~a" 
                                               message-animation))]))

; Set message expiration schedule (if applicable)
(define (set-message-expiration! message)
  (when (and (number? message-lifetime)
             (> message-lifetime 0))
    (js-invoke window set-timeout 
               (js-closure 
                   (lambda ()
                    (when (and (js-ref message is-connected)
                               (not (js-invoke (js-ref message class-list)
                                               contains "exiting")))
                          (remove-message! message))))
               message-lifetime)))

; Cycle through message background images (if applicable)
(define (apply-message-background! message)
  (unless (null? message-backgrounds)
    (js-set! (js-ref message style) background-image
             (format "url('~a')"
                     (list-ref message-backgrounds
                               background-index)))

    (case message-background-sequence
      [(linear) (set! background-index 
                      (if  (< background-index (- (length message-backgrounds) 1)) 
                          (+ background-index 1)
                           0))]
      [(random) 
       (set! background-index (random-integer (length message-backgrounds)))]
      
      [else (console-error (format "apply-message-background!: Invalid sequence: ~a" 
                                                  message-background-sequence))])))

; Append Messages to the chat
(define (add-message username content username-color badges)
  (let ([chat    (js-invoke document get-element-by-id "chat")]
        [message (js-invoke document create-element "div")]
        [user    (js-invoke document create-element "span")])
    
    (js-set! message class-name "message")
    (apply-message-background! message)
    (js-set! user class-name "username")
    (js-set! user text-content (string-append username ": "))
    (when (string? username-color)
          (js-set! (js-ref user style) color username-color))
    
    (js-invoke message append-child (make-kick-badge kick-platform-badge))
    
    (for-each
      (lambda (badge)
        (js-invoke message append-child (make-kick-badge badge)))
      (js-array->list badges))

    (js-invoke message append-child user)
    (append-kick-content message content)
    (animate-message message)
  
    (case message-direction 
          [(bottom) (js-invoke chat append-child message)]
          [(top)    (js-invoke chat prepend message)]
          [else     (console-error 
                         (format "add-message: Invalid message direction: ~a" 
                                message-direction))])
    
    (let* ([messages (js-invoke chat query-selector-all ".message:not(.exiting)")]
           [count    (js-ref messages length)]
           [excess (- count message-limit)])
      (let loop ([i 0])
        (when (< i excess)
          (case message-direction 
                [(bottom) (remove-message! (js-invoke messages item i))]
                [(top)    (remove-message! (js-invoke messages item (- count i 1)))])
          (loop (+ i 1)))))

    (set-message-expiration! message)

    (when auto-scroll?
      (case message-direction 
          [(top)    (js-invoke message scroll-into-view #t)]
          [(bottom) (js-invoke message scroll-into-view #f)]
          [else     (console-error 
                         (format "add-message: Invalid message direction: ~a" 
                                 message-direction))]))))


; Event Listener
(js-invoke event-source add-event-listener "message"
    (js-closure
     (lambda (event)
       (let ([message (js-invoke (js-eval "JSON") 
                                 parse 
                                 (js-ref event data))])
                                
         (add-message (js-ref message username)
                      (js-ref message content)
                      (js-ref message color)
                      (js-ref message badges))))))