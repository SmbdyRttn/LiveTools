#lang scheme
(require scheme/contract
         predicates
         json)

(provide hash
         hasheq
         hasheqv)

(define (list->pairs lst)
  (if (and (not (null? lst))
           (even? (length lst)))
      (cons (cons (car lst) (cadr lst))
            (list->pairs (cddr lst)))
      null))

(define (hash key value . all)
  (make-hash
   (list->pairs
    (apply list key value all))))

(define (hasheq key value . all)
  (make-hasheq
   (list->pairs
    (apply list key value all))))


(define (hasheqv key value . all)
  (make-hasheqv
   (list->pairs
    (apply list key value all))))