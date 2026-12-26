#lang racket/base

;; MoveBit's operation table: the agent-facing contract over the domain
;; core (no scheduler, no tick thread). Every operation is a thin adapter
;; over config/history/paths/autostart; business rules stay in those
;; modules. The table feeds the CLI through keel/cli, so names, parameter
;; types, result types and permissions are declared once.
;;
;; Deliberately absent: acknowledging, snoozing, dismissing or abandoning a
;; cue (and pause/resume). Completion is self-reported by the person, so an
;; agent must never fill it in; pause/resume act on the running desktop
;; session, which a one-shot CLI does not have. Settings written here take
;; effect the next time the desktop app starts, the same rule the app's own
;; settings window applies to the data directory (#233).

(require keel/error
         keel/operation
         keel/schema
         keel/value
         racket/file
         racket/path
         racket/string
         "autostart.rkt"
         "config.rkt"
         "history.rkt"
         "paths.rkt"
         "timeutil.rkt")

(provide movebit-schema
         movebit-operations
         config->app-value
         day-record->app-value)

;; --- Schema ----------------------------------------------------------------

(define DayStats
  (schema-record
   'DayStats
   (list (schema-field 'date String)
         (schema-field 'active-minutes Int64)
         (schema-field 'sit-breaks Int64)
         (schema-field 'water-reminders Int64)
         (schema-field 'micro-breaks Int64)
         (schema-field 'longest-session-minutes Int64))))

(define Config
  (schema-record
   'Config
   (list (schema-field 'sound-enabled Bool)
         (schema-field 'auto-check-updates Bool)
         (schema-field 'language String)
         (schema-field 'quiet-hours-enabled Bool)
         (schema-field 'quiet-hours-start-minutes Int64)
         (schema-field 'quiet-hours-end-minutes Int64))))

(define Paths
  (schema-record
   'Paths
   (list (schema-field 'data-dir String)
         ;; Empty when no record-exchange folder is configured.
         (schema-field 'sync-dir String))))

(define movebit-schema
  (make-app-schema "movebit" 1 #:records (list DayStats Config Paths)))

;; --- Conversions -----------------------------------------------------------

(define (config->app-value c)
  (hash "sound-enabled" (reminder-config-sound-enabled c)
        "auto-check-updates" (reminder-config-auto-check-updates c)
        "language" (reminder-config-language c)
        "quiet-hours-enabled" (reminder-config-quiet-hours-enabled c)
        "quiet-hours-start-minutes" (reminder-config-quiet-hours-start-minutes c)
        "quiet-hours-end-minutes" (reminder-config-quiet-hours-end-minutes c)))

;; Merge the stored config with changed fields so a field-level operation
;; never resets the others (including internal state such as welcome-shown
;; and the companion position). The caller receives the stored config and
;; returns the replacement.
(define (update-config! replace)
  (define dir (movebit-data-dir))
  (save-config dir (clamp-config (replace (load-config dir)))))

(define (day-record->app-value date-key r)
  (hash "date" date-key
        "active-minutes" (day-record-active-minutes r)
        "sit-breaks" (day-record-sit-breaks r)
        "water-reminders" (day-record-water-reminders r)
        "micro-breaks" (day-record-micro-breaks r)
        "longest-session-minutes" (day-record-longest-session-minutes r)))

(define (with-history-store proc)
  (define dir (movebit-data-dir))
  (define store (make-history-store dir (ensure-device-id) #:sync-dir (movebit-sync-dir)))
  (history-load! store)
  (proc store))

;; A custom directory must be absolute and writable; the pointer takes
;; effect on restart and never moves existing data (same as the RPC).
;; Returns the trimmed path or an invalid-directory app-error.
(define (check-directory who path)
  (define trimmed (string-trim path))
  (with-handlers ([exn:fail?
                   (lambda (e)
                     (make-app-error "invalid-directory" (exn-message e)
                                      (hash "path" trimmed)))])
    (unless (absolute-path? trimmed)
      (error who "choose an absolute directory"))
    (define target (simple-form-path trimmed))
    (make-directory* target)
    (define probe (make-temporary-file ".movebit-write-probe-~a" #f target))
    (delete-file probe)
    trimmed))

;; Shared by set-data-dir and set-sync-dir: an empty path clears the
;; pointer, otherwise the directory is checked before the bootstrap entry
;; changes. `put` receives the bootstrap hash and the new value (#f for
;; cleared).
(define (set-directory-pointer! who path put)
  (define trimmed (string-trim path))
  (if (string=? trimmed "")
      (begin
        (save-bootstrap (put (load-bootstrap) #f))
        app-null)
      (let ([checked (check-directory who trimmed)])
        (if (app-error? checked)
            checked
            (begin
              (save-bootstrap (put (load-bootstrap) checked))
              app-null)))))

;; --- Operations ------------------------------------------------------------

(define (recent-history days)
  (with-history-store
   (lambda (store)
     (define recent (history-get-recent store (min 370 days) (ms->date-key (now-ms))))
     (for/list ([entry (in-list recent)])
       (day-record->app-value (car entry) (cdr entry))))))

(define movebit-operations
  (make-operation-table
   (list
    (make-operation
     'history
     (list (schema-parameter 'days (optional-type Int64)))
     (list-type (reference-type 'DayStats))
     #:description
     "Read the daily activity and reminder records kept on this machine, most
recent first, aggregated across the devices that exchange records in the sync
folder. Days defaults to 7; at most 370 days are kept. Minutes are active
time; break counts are reminders fired, never verified breaks."
     #:permission 'read
     #:handler
     (lambda (input)
       (recent-history (hash-ref input "days" 7))))
    (make-operation
     'config
     '()
     (reference-type 'Config)
     #:description "Read the current MoveBit settings."
     #:permission 'read
     #:handler
     (lambda (_)
       (config->app-value (load-config (movebit-data-dir)))))
    (make-operation
     'paths
     '()
     (reference-type 'Paths)
     #:description
     "Read the local database directory and, when configured, the record
exchange folder. A data directory change written through set-data-dir takes
effect the next time MoveBit starts."
     #:permission 'read
     #:handler
     (lambda (_)
       (define sync (movebit-sync-dir))
       (hash "data-dir" (path->string (movebit-data-dir))
             "sync-dir" (if sync (path->string sync) ""))))
    (make-operation
     'autostart
     '()
     Bool
     #:description "Read whether MoveBit launches at login."
     #:permission 'read
     #:handler
     (lambda (_) (autostart-enabled?)))
    (make-operation
     'set-sound
     (list (schema-parameter 'enabled Bool))
     Unit
     #:description "Turn the reminder chime on or off. Applies on next start."
     #:permission 'write
     #:handler
     (lambda (input)
       (define enabled (hash-ref input "enabled"))
       (update-config! (lambda (c) (reminder-config enabled
                                                (reminder-config-auto-check-updates c)
                                                (reminder-config-welcome-shown c)
                                                (reminder-config-language c)
                                                (reminder-config-quiet-hours-enabled c)
                                                (reminder-config-quiet-hours-start-minutes c)
                                                (reminder-config-quiet-hours-end-minutes c)
                                                (reminder-config-companion-free-x c)
                                                (reminder-config-companion-free-y c))))
       app-null))
    (make-operation
     'set-auto-update
     (list (schema-parameter 'enabled Bool))
     Unit
     #:description "Turn automatic update checks on or off. Applies on next start."
     #:permission 'write
     #:handler
     (lambda (input)
       (define enabled (hash-ref input "enabled"))
       (update-config! (lambda (c) (reminder-config (reminder-config-sound-enabled c)
                                                enabled
                                                (reminder-config-welcome-shown c)
                                                (reminder-config-language c)
                                                (reminder-config-quiet-hours-enabled c)
                                                (reminder-config-quiet-hours-start-minutes c)
                                                (reminder-config-quiet-hours-end-minutes c)
                                                (reminder-config-companion-free-x c)
                                                (reminder-config-companion-free-y c))))
       app-null))
    (make-operation
     'set-language
     (list (schema-parameter 'language String))
     Unit
     '("invalid-language")
     #:description
     "Set the interface language: zh, en, or auto to follow the system.
Applies on next start; any other value is rejected as invalid-language."
     #:permission 'write
     #:handler
     (lambda (input)
       (define language (hash-ref input "language"))
       (if (member language '("auto" "zh" "en"))
           (begin
             (update-config!
              (lambda (c)
                (reminder-config (reminder-config-sound-enabled c)
                                 (reminder-config-auto-check-updates c)
                                 (reminder-config-welcome-shown c)
                                 language
                                 (reminder-config-quiet-hours-enabled c)
                                 (reminder-config-quiet-hours-start-minutes c)
                                 (reminder-config-quiet-hours-end-minutes c)
                                 (reminder-config-companion-free-x c)
                                 (reminder-config-companion-free-y c))))
             app-null)
           (make-app-error "invalid-language" "language must be auto, zh or en"
                           (hash "language" language)))))
    (make-operation
     'set-quiet-hours
     (list (schema-parameter 'enabled Bool)
           (schema-parameter 'start-minutes Int64)
           (schema-parameter 'end-minutes Int64))
     Unit
     '("invalid-window")
     #:description
     "Turn quiet hours on or off and set the window in minutes after local
midnight (for example 1320 and 420 for 22:00 to 07:00). Applies on next
start; minutes outside 0..1439 are rejected as invalid-window."
     #:permission 'write
     #:handler
     (lambda (input)
       (define enabled (hash-ref input "enabled"))
       (define start (hash-ref input "start-minutes"))
       (define end (hash-ref input "end-minutes"))
       (if (and (<= 0 start 1439) (<= 0 end 1439))
           (begin
             (update-config!
              (lambda (c)
                (reminder-config (reminder-config-sound-enabled c)
                                 (reminder-config-auto-check-updates c)
                                 (reminder-config-welcome-shown c)
                                 (reminder-config-language c)
                                 enabled
                                 start
                                 end
                                 (reminder-config-companion-free-x c)
                                 (reminder-config-companion-free-y c))))
             app-null)
           (make-app-error "invalid-window" "minutes must be between 0 and 1439"
                           (hash "start-minutes" start "end-minutes" end)))))
    (make-operation
     'set-data-dir
     (list (schema-parameter 'path String))
     Unit
     '("invalid-directory")
     #:description
     "Point MoveBit at a new local database directory (absolute, writable;
empty restores the default). Existing data is not moved. Applies on next
start; a relative or unwritable path is rejected as invalid-directory."
     #:permission 'write
     #:handler
     (lambda (input)
       (set-directory-pointer! 'set-data-dir (hash-ref input "path")
                               (lambda (bootstrap value)
                                 (hash-set bootstrap 'local-data-dir value)))))
    (make-operation
     'set-sync-dir
     (list (schema-parameter 'path String))
     Unit
     '("invalid-directory")
     #:description
     "Set the record-exchange folder shared with other devices (absolute,
writable; empty turns exchange off). Applies on next start; a relative or
unwritable path is rejected as invalid-directory."
     #:permission 'write
     #:handler
     (lambda (input)
       (set-directory-pointer! 'set-sync-dir (hash-ref input "path")
                               (lambda (bootstrap value)
                                 (hash-set bootstrap 'sync-dir value)))))
    (make-operation
     'set-autostart
     (list (schema-parameter 'enabled Bool))
     Unit
     #:description "Turn launching MoveBit at login on or off. Applies immediately."
     #:permission 'write
     #:handler
     (lambda (input)
       (set-autostart! (hash-ref input "enabled"))
       app-null)))
   movebit-schema))
