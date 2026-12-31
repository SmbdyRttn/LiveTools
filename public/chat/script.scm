(load "/scheme/base.scm")
(load "/scheme/browser.scm")
(load "/scheme/loop.scm")

(define event-source        (js-new event-source% "/events"))


(define kick-platform-badge (js-obj text       "Platform"
                                    type       "platform"
                                    background "#00000000"))

                                  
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

(define (apply-message-direction!)
  (let ([chat (get-element-by-id "chat")])
    (js-invoke (js-ref chat class-list)
               toggle 
               "newest-first"
               (eq? message-direction 'top))))


(define (reverse-message-order!)
  (let* ([chat     (get-element-by-id "chat")]
         [messages (js-invoke chat query-selector-all ".message")]
         [count    (js-ref messages length)])
    (for ([i (sub1 count)] (>= i 0) (sub1 i))
      (append-child! chat 
        (js-invoke messages item i)))))

(define (reload-config!)
  (set! config 
    (js-invoke JSON parse 
      (http-request (format "/chat/config.json?t=~a" (js-eval "Date.now()")))))
  (set! message-lifetime            (js-ref config message-lifetime))
  (set! message-animation           (string->symbol (js-ref config message-animation-name)))
  (set! animation-duration          (js-ref config message-animation-duration))
  (set! message-exit-timeout        (js-ref config message-exit-timeout))
  (set! message-limit               (js-ref config message-limit))

  (let ([direction (string->symbol 
                    (js-ref config message-direction))])
    (unless (eq? direction message-direction)
      (set! message-direction direction)))
  
  (apply-message-direction!)

  (set! auto-scroll?                (js-ref config message-auto-scroll))
  (let ([sequence    (string->symbol (js-ref config message-background-sequence))]
        [backgrounds (vector->list (js-ref config message-backgrounds))])
    ; A changed background list or sequence starts at the first image.
    (unless (and (eq? sequence message-background-sequence)
                 (equal? backgrounds message-backgrounds))
      (set! background-index 0))
    (set! message-background-sequence sequence)
    (set! message-backgrounds backgrounds))
  (enforce-message-limit!))



; KICK Emote Builder
(define (make-kick-emote id name)
  (let ([img (create-element "img")])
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
  (let ([img  (create-element "img")]
        [type (js-ref badge type)]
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
                       (create-text-node remaining))

            (let ([parts (js-array->list result)])
              (js-invoke* parent
                (append-child
                 (create-text-node (list-ref parts 1)))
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
                        (after message-exit-timeout
                               (js-invoke message remove))]

    [else               (console-error (format "remove-message!: Invalid animation: ~a" 
                                               message-animation))]))


(define (enforce-message-limit!)
  (let* ([chat     (get-element-by-id "chat")]
         [messages (js-invoke chat query-selector-all ".message:not(.exiting)")]
         [count    (js-ref messages length)]
         [excess   (- count message-limit)])
      (for ([i 0]  (< i excess) (add1 i))
          (remove-message! (js-invoke messages item i)))))

; Set message expiration schedule (if applicable)
(define (set-message-expiration! message)
  (when (and (number? message-lifetime)
             (> message-lifetime 0))
    (after message-lifetime
           (when (and (js-ref message is-connected)
                      (not (js-invoke (js-ref message class-list)
                                      contains "exiting")))
                 (remove-message! message)))))

; Cycle through message background images (if applicable)
(define (apply-message-background! message)
  (unless (null? message-backgrounds)
    (js-invoke (js-ref message class-list) add 
               "has-background")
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
(define (add-message! username content username-color badges)
  (let ([chat         (get-element-by-id "chat")]
        [message      (create-element "div")]
        [message-head (create-element "div")]
        [user         (create-element "span")])
    
    (css:add-class! message "message")
    (apply-message-background! message)
    (css:add-class! user "username")
    (js-set! user text-content username)
    (when (string? username-color)
          (js-set! (js-ref user style) color username-color))
    
    (append-child! message (make-kick-badge kick-platform-badge))
    
    (for-each
      (lambda (badge)
        (append-child! message (make-kick-badge badge)))
      (js-array->list badges))

    (append-child! message user)

    (let ([message-body (make-element "div")])
         (css:add-class! message-body "message-content")
         (append-kick-content message-body content)
         (append-child! message message-body))    
    
    (animate-message message)
  
    (case message-direction 
          [(bottom top) (js-invoke chat append-child message)]
          [else         (console-error 
                          (format "add-message: Invalid message direction: ~a" 
                                message-direction))])
    
    (enforce-message-limit!)
    (set-message-expiration! message)

    (when auto-scroll?
      (case message-direction 
          [(top)    (js-invoke message scroll-into-view #t)]
          [(bottom) (js-invoke message scroll-into-view #f)]
          [else     (console-error 
                         (format "add-message: Invalid message direction: ~a" 
                                 message-direction))]))))

; Reset the Chat Overlay
(define (reset-overlay!)
  (remove-children! (get-element-by-id "chat"))
  (set! background-index 0))

(apply-message-direction!)

; Event Listeners
(define on-message 
  (add-event-listener! event-source "message"
    (lambda (event)
      (let ([message (js-invoke JSON parse (js-ref event data))])
       (add-message! (js-ref message username)
                     (js-ref message content)
                     (js-ref message color)
                     (js-ref message badges))))))

(define on-config-updated 
  (add-event-listener! event-source "config-updated" 
    (lambda (event) (reload-config!))))

(define on-overlay-reset 
  (add-event-listener! event-source "overlay-reset"
    (lambda (event) (reset-overlay!))))