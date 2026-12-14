;;; lisp/+lag.el -*- lexical-binding: t; -*-

(require 'profiler)

(defvar +lag-threshold 0.25
  "Seconds the heartbeat may arrive late before it counts as a lag.")

(defvar +lag-heartbeat 0.05
  "Seconds between heartbeats.")

(defvar +lag-window 2.0
  "Seconds of samples kept before an uneventful window is discarded.")

(defvar +lag-sampling-interval 5000000
  "CPU profiler sampling interval in nanoseconds while watching.")

(defvar +lag-stack-depth 48
  "Frames the profiler keeps per sample while watching.")

(defvar +lag-report-dir (file-name-concat doom-cache-dir "lag/")
  "Directory receiving one report per lag.")

(defvar +lag-report-pane nil
  "Herdr pane told about new reports, or nil to only write them.")

(defvar +lag-notify-cooldown 60
  "Minimum seconds between two notifications of the pane.")

(defvar +lag--timer nil)
(defvar +lag--last-tick nil)
(defvar +lag--window-start nil)
(defvar +lag--gc-mark nil)
(defvar +lag--saved-interval nil)
(defvar +lag--saved-depth nil)
(defvar +lag--pending nil
  "Reports written since the pane was last told, newest first.")
(defvar +lag--last-notified 0)
(defvar +lag--flush-timer nil)

(defvar +lag-stacks 8
  "Number of hottest backtraces a report lists.")

(defun +lag--frame-name (frame)
  (cond ((symbolp frame) (symbol-name frame))
        ((subrp frame) (subr-name frame))
        (t "λ")))

(defun +lag--profile-text (log)
  "Summarize the CPU sample LOG: functions by inclusive samples, then hot stacks."
  (let ((inclusive (make-hash-table :test #'equal))
        (stacks nil)
        (total 0))
    (maphash
     (lambda (backtrace count)
       (let ((names (mapcar #'+lag--frame-name (seq-remove #'null backtrace))))
         (cl-incf total count)
         (push (cons count names) stacks)
         (dolist (name (seq-uniq names))
           (cl-incf (gethash name inclusive 0) count))))
     (or log (make-hash-table)))
    (let (rows)
      (maphash (lambda (name count) (push (cons count name) rows)) inclusive)
      (concat
       (format "samples: %d\n\nfunctions (inclusive):\n" total)
       (mapconcat (lambda (row)
                    (format "%6d %3d%% %s" (car row)
                            (/ (* 100 (car row)) (max total 1)) (cdr row)))
                  (seq-take (seq-filter (lambda (row) (>= (* 100 (car row)) total))
                                        (sort rows :key #'car :reverse t))
                            40)
                  "\n")
       "\n\nstacks (leaf first):\n"
       (mapconcat (lambda (stack)
                    (format "%6d %s" (car stack)
                            (let ((names (cdr stack)))
                              (string-join
                               (if (> (length names) 30)
                                   (append (seq-take names 15) '("…")
                                           (last names 15))
                                 names)
                               " < "))))
                  (seq-take (sort stacks :key #'car :reverse t) +lag-stacks)
                  "\n")))))

(defun +lag--write-report (lag log)
  "Write a report of a LAG seconds long stall sampled in LOG; return its path."
  (make-directory +lag-report-dir t)
  (let ((file (expand-file-name
               (format-time-string "%Y%m%d-%H%M%S-%3N.txt") +lag-report-dir)))
    (with-temp-file file
      (insert (format "lag: %.3fs at %s\n" lag (format-time-string "%F %T"))
              (format "gc: %d collections, %.3fs\n"
                      (- gcs-done (car +lag--gc-mark))
                      (- gc-elapsed (cdr +lag--gc-mark)))
              (format "last-command: %S\n" last-command)
              (format "buffer: %s (%s)\n" (buffer-name (window-buffer))
                      (buffer-local-value 'major-mode (window-buffer)))
              (format "window: %.1fs of samples\n\n"
                      (float-time (time-since +lag--window-start)))
              (+lag--profile-text log)
              "\n"))
    file))

(defun +lag--notify ()
  "Tell `+lag-report-pane' about the pending reports."
  (setq +lag--flush-timer nil)
  (when (and +lag--pending +lag-report-pane)
    (let ((files (reverse +lag--pending)))
      (start-process "lag-notify" nil "herdr" "agent" "prompt" +lag-report-pane
                     (format "Emacs lagged %d time%s. Profiles: %s"
                             (length files) (if (cdr files) "s" "")
                             (string-join files " "))))
    (setq +lag--last-notified (float-time)))
  (setq +lag--pending nil))

(defun +lag--queue (file)
  "Queue FILE for the pane, notifying now or once the cooldown has passed."
  (push file +lag--pending)
  (let ((wait (- (+ +lag--last-notified +lag-notify-cooldown) (float-time))))
    (cond ((<= wait 0) (+lag--notify))
          ((not +lag--flush-timer)
           (setq +lag--flush-timer (run-with-timer wait nil #'+lag--notify))))))

(defun +lag--reset-window ()
  (setq +lag--window-start (current-time)
        +lag--gc-mark (cons gcs-done gc-elapsed)))

(defun +lag--tick ()
  "Report the samples of a window the heartbeat arrived late in."
  (let* ((now (float-time))
         (lag (- now +lag--last-tick +lag-heartbeat)))
    (cond ((and (> lag +lag-threshold) (< lag 30))
           (+lag--queue (+lag--write-report lag (profiler-cpu-log)))
           (+lag--reset-window))
          ((> (float-time (time-since +lag--window-start)) +lag-window)
           (profiler-cpu-log)
           (+lag--reset-window)))
    (setq +lag--last-tick (float-time))))

(define-minor-mode +lag-watch-mode
  "Profile continuously and report every stall to `+lag-report-dir'.
Each report is announced to `+lag-report-pane' when it is set."
  :global t
  :group 'profiler
  (when (timerp +lag--timer) (cancel-timer +lag--timer))
  (setq +lag--timer nil)
  (if +lag-watch-mode
      (if (profiler-running-p)
          (progn (setq +lag-watch-mode nil)
                 (user-error "A profiler is already running"))
        (setq +lag--saved-interval profiler-sampling-interval
              profiler-sampling-interval +lag-sampling-interval
              +lag--saved-depth profiler-max-stack-depth
              profiler-max-stack-depth +lag-stack-depth
              +lag--last-tick (float-time))
        (profiler-cpu-log)
        (profiler-cpu-start profiler-sampling-interval)
        (+lag--reset-window)
        (setq +lag--timer (run-with-timer +lag-heartbeat +lag-heartbeat #'+lag--tick)))
    (when (profiler-cpu-running-p) (profiler-cpu-stop))
    (when +lag--saved-interval
      (setq profiler-sampling-interval +lag--saved-interval
            profiler-max-stack-depth +lag--saved-depth))))

(defun +lag/watch (pane)
  "Watch for stalls and tell the herdr PANE about each report."
  (interactive (list (read-string "Report to herdr pane (empty: files only): "
                                  +lag-report-pane)))
  (setq +lag-report-pane (unless (string-empty-p pane) pane))
  (+lag-watch-mode 1)
  (message "Watching for lags; reports go to %s" +lag-report-dir))
