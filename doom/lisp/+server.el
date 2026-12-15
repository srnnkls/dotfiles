;;; lisp/+server.el -*- lexical-binding: t; -*-

(require 'server)

;;; Claiming the socket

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

;;; Editing for a client

(defvar +server-edit-next nil
  "When non-nil, install server-edit keybindings on the next server-switch.")

(defvar +server-edit-caller nil
  "Bundle id of the app that invoked the next server-edit, to refocus on finish.")

(defvar +server-edit-window-config nil
  "Window configuration captured before the next server-edit buffer is shown.")

(defvar-local +server-edit-caller-local nil
  "Bundle id captured for this server-edit buffer (see `+server-edit-caller').")

(defvar-local +server-edit-window-config-local nil
  "Window configuration to restore when this server-edit buffer finishes.")

(defun +server-edit-refocus (bundle-id)
  "Activate the macOS app named by BUNDLE-ID, handing focus back to the caller."
  (when (and bundle-id (not (string-empty-p bundle-id)))
    (call-process "open" nil 0 nil "-b" bundle-id)))

(defun +server-edit-restore (wconf)
  "Restore window configuration WCONF, landing back on the pre-edit layout."
  (when (window-configuration-p wconf)
    (ignore-errors (set-window-configuration wconf))))

(defun +server-edit-finish ()
  "Save buffer (silently), finish server-edit, then restore the pre-edit window
layout and refocus the calling app — but only once no edit buffers remain."
  (interactive)
  (let ((caller +server-edit-caller-local)
        (wconf +server-edit-window-config-local))
    (when (buffer-modified-p) (save-buffer))
    (server-edit)
    (unless server-buffer-clients
      (+server-edit-restore wconf)
      (+server-edit-refocus caller))))

(defun +server-edit-cancel ()
  "Discard changes, abort server-edit, then restore the pre-edit window layout
and refocus the calling app — but only once no edit buffers remain."
  (interactive)
  (let ((caller +server-edit-caller-local)
        (wconf +server-edit-window-config-local))
    (set-buffer-modified-p nil)
    (server-edit-abort)
    (unless server-buffer-clients
      (+server-edit-restore wconf)
      (+server-edit-refocus caller))))

(defun +server-edit-bindings-h ()
  "Bind the finish and cancel keys in a buffer the server-edit client opened."
  (when (and server-buffer-clients +server-edit-next)
    (setq +server-edit-next nil)
    (setq +server-edit-caller-local +server-edit-caller
          +server-edit-window-config-local +server-edit-window-config
          +server-edit-caller nil
          +server-edit-window-config nil)
    (keymap-local-set "C-c C-c" #'+server-edit-finish)
    (keymap-local-set "C-c C-k" #'+server-edit-cancel)))

(add-hook 'server-switch-hook #'+server-edit-bindings-h)

;; Treat CC's editor tempfiles as server temp files so server-buffer-done
;; saves silently instead of prompting "Save file FOO?".
(setq server-temp-file-regexp
      (concat server-temp-file-regexp
              "\\|/claude-prompt-[^/]*\\'"))

(provide '+server)
;;; +server.el ends here
