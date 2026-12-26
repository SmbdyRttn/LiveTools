#lang scheme/base

(require rackunit
         scheme/async-channel
         scheme/runtime-path
         json
         "../server/chat-bus.scm"
         "../server/chat-message.scm")

; Inspect the registry only in tests; the production API remains unchanged.
(define-runtime-path bus-module "../server/chat-bus.scm")

(define (subscriber-count)
  (parameterize ([current-namespace (module->namespace bus-module)])
    (eval '(call-with-semaphore
            subscribers-lock
            (lambda () (length subscribers))))))

(define (start-subscriber custodian)
  (define ready (make-channel))
  (define worker
    (parameterize ([current-custodian custodian])
      (thread
       (lambda ()
         (define queue (chat-subscribe))
         (channel-put ready queue)
         (sync never-evt)))))
  (define queue (sync/timeout 5 ready))
  (unless queue
    (error 'start-subscriber "Subscriber did not start"))
  (values worker queue))


(test-case "Chat message JSON conversion preserves all eight fields"
  (define message
    (chat-message "test" "1" 1234 "TestUser" "#53fc18"
                  null "Hello, World!" null))
  (define decoded (string->jsexpr
                   (jsexpr->string (chat-message->jsexpr message))))
  (check-equal? (hash-count decoded) 8)
  (check-equal? (hash-ref decoded 'platform) "test")
  (check-equal? (hash-ref decoded 'id) "1")
  (check-equal? (hash-ref decoded 'timestamp) 1234)
  (check-equal? (hash-ref decoded 'username) "TestUser")
  (check-equal? (hash-ref decoded 'color) "#53fc18")
  (check-equal? (hash-ref decoded 'badges) null)
  (check-equal? (hash-ref decoded 'content) "Hello, World!")
  (check-equal? (hash-ref decoded 'emotes) null))


(test-case "Broadcast and explicit unsubscription"
  (define first (chat-subscribe))
  (define second (chat-subscribe))
  (check-equal? (subscriber-count) 2)

  (chat-publish "first message")
  (check-equal? (sync/timeout 5 first) "first message")
  (check-equal? (sync/timeout 5 second) "first message")

  (chat-unsubscribe first)
  (chat-unsubscribe first)
  (check-equal? (subscriber-count) 1)

  (chat-publish "second message")
  (check-false (sync/timeout 0 first))
  (check-equal? (sync/timeout 5 second) "second message")

  (chat-unsubscribe second)
  (check-equal? (subscriber-count) 0))


(test-case "Exception unwinding performs ordinary cleanup"
  (define queue (chat-subscribe))
  (check-exn
   exn:fail?
   (lambda ()
     (dynamic-wind
      void
      (lambda () (error 'test "intentional failure"))
      (lambda () (chat-unsubscribe queue)))))
  (check-equal? (subscriber-count) 0))


(test-case "A forcibly terminated worker is pruned on publication"
  (define-values (worker queue)
    (start-subscriber (current-custodian)))
  (define survivor (chat-subscribe))
  (check-equal? (subscriber-count) 2)

  (chat-publish "before termination")
  (check-equal? (sync/timeout 5 queue) "before termination")
  (check-equal? (sync/timeout 5 survivor) "before termination")

  (kill-thread worker)
  (check-true (thread-dead? worker))

  (chat-publish "after termination")
  (check-equal? (subscriber-count) 1)
  (check-false (sync/timeout 0 queue))
  (check-equal? (sync/timeout 5 survivor) "after termination")

  (chat-unsubscribe survivor)
  (check-equal? (subscriber-count) 0))


(test-case "A subsequent subscription prunes a shut-down custodian's worker"
  (define custodian (make-custodian))
  (define-values (worker queue) (start-subscriber custodian))
  (check-equal? (subscriber-count) 1)

  (custodian-shutdown-all custodian)
  (check-true (thread-dead? worker))

  (define replacement (chat-subscribe))
  (check-equal? (subscriber-count) 1)
  (chat-publish "after reconnect")
  (check-equal? (sync/timeout 5 replacement) "after reconnect")

  (chat-unsubscribe replacement)
  (check-equal? (subscriber-count) 0))
