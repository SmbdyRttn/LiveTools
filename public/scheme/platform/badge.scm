(define platform-badge (js-obj text       "Platform"
                               type       "platform"
                               background "#00000000"))


; Badge Builder
(define (make-badge platform badge)
  (let ([img  (create-element "img")]
        [type (js-ref badge type)]
        [name (js-ref badge text)])
      (js-set! img class-name "badge")
      (js-set! img src
               (format "/chat/badges/~a/~a.svg" platform type))
      (js-set! img alt name)
      (js-set! img title name)
    img))


(define (append-platform-badges! platform parent badges)
  (cond [(equal? platform "KICK") 
         (append-child! parent 
            (make-badge "kick" platform-badge))
          (for-each 
            (lambda (badge) 
              (append-child! parent
                (make-badge "kick" badge)))
              (js-array->list badges))]))


(define (append-platform-content! platform parent content)
  (cond [(equal? platform "KICK")
         (append-kick-content! parent content)]
        [else (append-child! parent (create-text-node content))]))