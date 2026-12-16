;;; config.el -*- lexical-binding: t; -*-

;;; Startup

(setq doom-incremental-first-idle-timer 2.0
      treesit-auto-install-grammar 'always
      use-package-compute-statistics (getenv "DOOM_PROFILE_STARTUP"))

(after! gcmh
  (setq gcmh-idle-delay 15
        gcmh-low-cons-threshold (* 64 1024 1024)))

;; Avoid burning battery compiling Lisp.
(setopt native-comp-async-on-battery-power nil)

;;; Files and environment

(after! recentf
  (add-to-list 'recentf-exclude "/private/"))

(after! tramp
  (add-to-list 'tramp-remote-path 'tramp-own-remote-path))

(use-package! mise
  :hook (after-init . global-mise-mode)
  :config
  ;; Each activation shells out to mise; transcripts run no tools.
  (add-to-list 'mise-exclude-modes 'memex-session-mode)
  (add-to-list 'mise-exclude-modes 'ghostel-mode)
  (advice-add 'jupyter-session-with-random-ports :around #'mise-propagate-env))

(setq ispell-dictionary "en")

;;; Secrets

(use-package! auth-source-1password
  :after-call auth-source-search
  :config (auth-source-1password-enable)
  (setopt auth-source-1password-vault "Employee"))

;; Project shells often export OP_SERVICE_ACCOUNT_TOKEN, which forces `op` into
;; service-account mode and hides the personal Employee vault.
(defmacro +1password-with-account-auth (&rest body)
  "Evaluate BODY with OP_SERVICE_ACCOUNT_TOKEN removed from the environment."
  (declare (indent 0))
  `(let ((process-environment
          (seq-remove (lambda (entry)
                        (string-prefix-p "OP_SERVICE_ACCOUNT_TOKEN=" entry))
                      process-environment)))
     ,@body))

;;; Topics

(load! "+ui")
(load! "+bindings")
(load! "+tty")
(load! "+completion")
(load! "+windows")
(load! "+git")
(load! "+terminals")
(load! "+llm")
(load! "+agents")
(load! "+annotations")
(load! "+session")
(load! "+phone")
(load! "+org")
(load! "+languages")

(load! "config.local" doom-user-dir t)
