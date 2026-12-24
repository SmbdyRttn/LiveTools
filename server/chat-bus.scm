#lang scheme/base

(require scheme/async-channel)

(provide chat-subscribe
         chat-unsubscribe
         chat-publish)


; Each entry is a pair of the queue and its owning response thread.
(define subscribers null)
(define subscribers-lock (make-semaphore 1))


; These two helpers must only be called while subscribers-lock is held.
(define (remove-subscriber! subscriber)
  (set! subscribers (remq subscriber subscribers))
  (printf "SSE: Remaining subscribers: ~a\n"
          (length subscribers)))


(define (prune-dead-subscribers!)
  (for-each
   (lambda (subscriber)
     (when (thread-dead? (cdr subscriber))
       (remove-subscriber! subscriber)))
   subscribers))


(define (chat-subscribe)
  (let ([queue (make-async-channel)]
        [owner (current-thread)])
    (call-with-semaphore
     subscribers-lock
     (lambda ()
       (prune-dead-subscribers!)
       (set! subscribers (cons (cons queue owner) subscribers))
       (printf "SSE: Subscribers: ~a\n" (length subscribers))))
    queue))


(define (chat-unsubscribe queue)
  (call-with-semaphore
   subscribers-lock
   (lambda ()
     (let ([subscriber (assq queue subscribers)])
       (when subscriber
         (remove-subscriber! subscriber))))))


(define (chat-publish message)
  (call-with-semaphore
   subscribers-lock
   (lambda ()
     ; A forcibly terminated response thread may skip dynamic-wind cleanup.
     (prune-dead-subscribers!)
     (for-each
      (lambda (subscriber)
        (async-channel-put (car subscriber) message))
      subscribers))))
