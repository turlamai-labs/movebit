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

(require (for-syntax racket/base
                     racket/file
                     racket/string)
         keel/cli
         "../racket/movebit/operations.rkt")

;; The shipped program (Rivet's `cli` key builds it with raco exe) carries no
;; source tree, so a define-runtime-path to VERSION would point back at the
;; build checkout. Read VERSION while this module is compiled instead.

(define-syntax (compile-time-version stx)
  (define version-file
    (simplify-path (build-path (syntax-source stx) 'up 'up "VERSION")))
  (define version
    (with-handlers ([exn:fail? (lambda (_) "dev")])
      (string-trim (file->string version-file))))
  (datum->syntax stx version))

(define version (compile-time-version))

(module+ main
  (exit (operations-cli movebit-operations
                        (current-command-line-arguments)
                        #:program "movebit"
                        #:version version)))
