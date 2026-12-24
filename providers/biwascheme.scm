#lang scheme/base
(require scheme/port)
(provide biwascheme-import
         biwascheme-load
         biwascheme-script
         text/biwascheme)


(define biwascheme-import "https://cdn.jsdelivr.net/gh/SmbdyRttn/biwascheme-interop@v0.8.3-interop.3/dist/biwascheme.js")

(define text/biwascheme "text/biwascheme")

(define (biwascheme-load script-path)
  (format "(load \"~a\")" script-path))