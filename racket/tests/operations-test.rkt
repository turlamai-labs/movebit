#lang racket/base

;; Agent entry point contract (#233): the operation table is the whole agent
;; surface. It reads history and settings, writes settings, and must never
;; offer the self-reported completion gestures.

(require json
         keel/error
         keel/json
         keel/operation
         rackunit
         racket/file
         racket/path
         racket/port
         racket/string
         "../movebit/autostart.rkt"
         "../movebit/operations.rkt")

(define root (make-temporary-file "movebit-operations-~a" 'directory))
(define data-dir (build-path root "data"))
(define bootstrap-dir (build-path root "boot"))
(define exchange-dir (build-path root "exchange"))
(for ([dir (in-list (list data-dir bootstrap-dir exchange-dir))])
  (make-directory* dir))
(putenv "MOVEBIT_BOOTSTRAP_DIR" (path->string bootstrap-dir))
(putenv "MOVEBIT_DATA_DIR" (path->string data-dir))
(putenv "MOVEBIT_SYNC_DIR" "")

;; --- The table: names, permissions, and what must stay absent ------------

(check-equal? (operation-table-names movebit-operations)
              '("autostart"
                "config"
                "history"
                "paths"
                "set-auto-update"
                "set-autostart"
                "set-data-dir"
                "set-language"
                "set-quiet-hours"
                "set-sound"
                "set-sync-dir"))

;; Completion is self-reported: no operation may acknowledge, snooze,
;; dismiss or abandon a cue, or drive the running session.
(for ([name (in-list (operation-table-names movebit-operations))])
  (check-false (regexp-match? #px"^(acknowledge|snooze|dismiss|abandon|pause|resume)" name)
               name))

(for ([name (in-list '("history" "config" "paths" "autostart"))])
  (check-eq? (operation-permission (lookup-operation movebit-operations name)) 'read))
(for ([name (in-list '("set-sound" "set-auto-update" "set-language" "set-quiet-hours"
                       "set-data-dir" "set-sync-dir" "set-autostart"))])
  (check-eq? (operation-permission (lookup-operation movebit-operations name)) 'write))

;; --- Reads -----------------------------------------------------------------

(define (ok name [input (hash)])
  (define result (call-operation movebit-operations name input))
  (check-true (call-result-ok? result) name)
  (call-result-value result))

(check-equal? (map (lambda (row) (hash-ref row "active-minutes")) (ok "history")) '(0 0 0 0 0 0 0))
(check-equal? (ok "autostart") (autostart-enabled?))
(define initial-config (ok "config"))
(check-equal? (hash-ref initial-config "sound-enabled") #t)
(check-equal? (hash-ref initial-config "language") "auto")
(define initial-paths (ok "paths"))
(check-equal? (hash-ref initial-paths "data-dir") (path->string (simplify-path data-dir)))
(check-equal? (hash-ref initial-paths "sync-dir") "")

;; --- Settings writes: one field changes, the rest survive ------------------

(ok "set-sound" (hash "enabled" #f))
(check-equal? (hash-ref (ok "config") "sound-enabled") #f)
(check-equal? (hash-ref (ok "config") "auto-check-updates") #t)
(ok "set-language" (hash "language" "en"))
(check-equal? (hash-ref (ok "config") "language") "en")
(ok "set-quiet-hours" (hash "enabled" #t "start-minutes" 1320 "end-minutes" 420))
(define quiet (ok "config"))
(check-equal? (hash-ref quiet "quiet-hours-enabled") #t)
(check-equal? (hash-ref quiet "quiet-hours-start-minutes") 1320)
(check-equal? (hash-ref quiet "language") "en")
;; --- JSON contract ------------------------------------------------------------

;; Settings and records serialize to deterministic JSON an agent can diff.
(check-equal?
 (app-value->json-string (ok "config"))
 (string-append "{\"auto-check-updates\":true,\"language\":\"en\","
                "\"quiet-hours-enabled\":true,\"quiet-hours-end-minutes\":420,"
                "\"quiet-hours-start-minutes\":1320,\"sound-enabled\":false}"))



;; Values outside the product's rules fail as operation errors, not crashes.
(define bad-language (call-operation movebit-operations "set-language" (hash "language" "fr")))
(check-false (call-result-ok? bad-language))
(check-equal? (app-error-code (call-result-value bad-language)) "invalid-language")
(check-equal? (hash-ref (ok "config") "language") "en")

;; Keel rejects wrong types before the handler runs.
(define bad-type (call-operation movebit-operations "set-sound" (hash "enabled" "no")))
(check-false (call-result-ok? bad-type))
(check-equal? (app-error-code (call-result-value bad-type)) "invalid-args")

;; --- Directory pointers -------------------------------------------------------

(ok "set-sync-dir" (hash "path" (path->string exchange-dir)))
(check-equal? (hash-ref (ok "paths") "sync-dir")
              (path->string (simplify-path exchange-dir)))
(ok "set-sync-dir" (hash "path" ""))
(check-equal? (hash-ref (ok "paths") "sync-dir") "")
(define relative (call-operation movebit-operations "set-sync-dir" (hash "path" "relative/dir")))
(check-false (call-result-ok? relative))

;; The data directory pointer is read from the bootstrap only when the
;; environment override is absent, exactly like the desktop app.
(ok "set-data-dir" (hash "path" (path->string (build-path root "other-data"))))
(putenv "MOVEBIT_DATA_DIR" "")
(check-equal? (hash-ref (ok "paths") "data-dir")
              (path->string (simplify-path (build-path root "other-data"))))
;; The new directory is empty, so its settings are the defaults.
(check-equal? (hash-ref (ok "config") "language") "auto")
(ok "set-data-dir" (hash "path" ""))

;; --- The command line is the same table --------------------------------------

(define operations-cli (dynamic-require 'keel/cli 'operations-cli))

(define (run-cli . argv)
  (define out (open-output-string))
  (define exit-code (operations-cli movebit-operations (list->vector argv)
                                    #:program "movebit" #:version "test"
                                    #:out out))
  (cons exit-code (get-output-string out)))

(define config-run (run-cli "config"))
(check-equal? (car config-run) 0)
(check-equal? (hash-ref (with-input-from-string (cdr config-run) (lambda () (read-json))) 'language)
              "auto")

(define history-run (run-cli "history" "days=3"))
(check-equal? (car history-run) 0)

(define usage-run (run-cli "acknowledge-cue" "id=1"))
(check-equal? (car usage-run) 2)
(check-regexp-match #px"unknown operation" (cdr usage-run))

(define bad-flag-run (run-cli "config" "--no-such-flag"))
(check-equal? (car bad-flag-run) 2)

(delete-directory/files root)
