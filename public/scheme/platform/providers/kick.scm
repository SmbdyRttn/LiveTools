; KICK Emote RegEx
; Format:
;  [emote:5756666:DonoWall]
(define kick-emote-regex
  (js-eval "/^([^]*?)[[]emote:([0-9]+):((?:(?![[]|]).)+)]/"))


; KICK Emote Builder
(define (make-kick-emote id name)
  (let ([img (create-element "img")])
    (js-set! img class-name "emote")
    (js-set! img src
             (format "https://files.kick.com/emotes/~a/fullsize" id))
    (js-set! img alt name)
    (js-set! img title name)
    img))


; Append KICK Content
(define (append-kick-content! parent content)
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