#lang racket/base
(require json)

(define launch-namespace (make-base-namespace))

(define launcher-config 
  (call-with-input-file "launch.json" read-json))

(define racket-exe
  (string->path
    (hash-ref launcher-config 'racket_path)))

(define ngrok-exe 
  (string->path 
    (hash-ref launcher-config 'ngrok_path)))


(define processes null)


(define (start-process! executable . args)
  (define-values (proc out in err)
    (apply subprocess
           (current-output-port)
           #f
           (current-error-port)
           executable args))
   (set! processes (cons proc processes))
   (close-output-port in)
   proc)


(define (stop-processes!)
  (for-each
   (lambda (process)
     (when (eq? (subprocess-status process) 'running)
       (subprocess-kill process #t))
     (subprocess-wait process))
   processes))

(dynamic-wind
 void
 (lambda ()
  (let ([server (start-process! racket-exe "server.scm")]
        [ngrok  (start-process! ngrok-exe "http" "8766"
                                "--traffic-policy-file"
                                "ngrok-policy.yml")])
    (let loop ([server server])
      (let ([finished (sync server ngrok)])
        (when (and (eq? finished server)
                   (= (subprocess-status server) 75)
                   (eq? (subprocess-status ngrok) 'running))
          (set! processes (remq server processes))
          (loop (start-process! racket-exe "server.scm")))))))
 stop-processes!)