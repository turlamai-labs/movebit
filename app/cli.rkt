#lang racket/base

;; MoveBit command line: one entry per operation of the agent operation
;; table (#233). Usage:
;;
;;   racket app/cli.rkt --help
;;   racket app/cli.rkt history --days 30
;;   racket app/cli.rkt set-quiet-hours enabled=false start-minutes=1320 end-minutes=420
;;
;; Results print as JSON; the exit code is 0 for success, 1 when the
;; operation reports an error (printed as JSON on stdout), 2 for usage
;; errors.

(require keel/cli
         racket/file
         racket/runtime-path
         racket/string
         "../racket/movebit/operations.rkt")

(define-runtime-path version-file "../VERSION")

(module+ main
  (define version
    (with-handlers ([exn:fail? (lambda (_) "dev")])
      (string-trim (file->string version-file))))
  (exit (operations-cli movebit-operations
                        (current-command-line-arguments)
                        #:program "movebit"
                        #:version version)))
