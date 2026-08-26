;;; lisp/+server.el -*- lexical-binding: t; -*-

(require 'server)

(defvar +server-claim-timer nil
  "Repeating timer that retries `+server-claim-socket-h'.")

(defun +server-claim-socket-h ()
  "Serve on the socket unless this or another Emacs already holds it.
Doom defers `server-start' behind `doom-first-input-hook', so a freshly launched
GUI that nobody has typed in yet leaves the socket free for `et' to claim.
`server-running-p' is non-nil for a socket owned by another Emacs too, so the
claim is retried on a timer: a single check leaves this instance serverless for
good once that other Emacs exits."
  (unless (or (process-live-p server-process) (server-running-p))
    (server-start))
  (unless (timerp +server-claim-timer)
    (setq +server-claim-timer
          (run-with-timer 60 60 #'+server-claim-socket-h))))

(add-hook 'doom-after-init-hook #'+server-claim-socket-h)

(provide '+server)
;;; +server.el ends here
