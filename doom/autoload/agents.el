;;; autoload/agents.el -*- lexical-binding: t; -*-

;;;###autoload
(defun +herdr/agent-model-picker ()
  "Open the agent's model picker and hand the terminal the keyboard."
  (interactive)
  (evil-insert-state)
  (ghostel-send-key "m" "meta"))

;;;###autoload
(defun +herdr/agent-effort-picker ()
  "Open the agent's effort picker and hand the terminal the keyboard."
  (interactive)
  (evil-insert-state)
  (ghostel-send-key "e" "meta"))

(defun +herdr-terminal-providers ()
  "Return the terminal emulators available for attaching herdr terminals.
Herdr names the ones it dispatches on in `herdr-terminal-backend''s type;
cooked is the one `+herdr-terminal-exec-cooked' adds."
  (let ((declared (delq 'auto
                        (mapcar (lambda (choice) (car (last choice)))
                                (cdr (get 'herdr-terminal-backend 'custom-type))))))
    (seq-filter (lambda (provider)
                  (or (featurep provider) (locate-library (symbol-name provider))))
                (cons 'cooked declared))))

(defun +herdr-read-terminal-provider ()
  "Read the terminal emulator one herdr attach should use."
  (let* ((providers (mapcar #'symbol-name (+herdr-terminal-providers)))
         (default (or (car (member (symbol-name herdr-terminal-backend) providers))
                      (car providers))))
    (intern (completing-read (format-prompt "Terminal" default)
                             providers nil t nil nil default))))

(defun +herdr-call-with-terminal (provider command)
  "Call COMMAND with PROVIDER attaching whatever terminals it opens."
  (let ((herdr-terminal-backend provider))
    (call-interactively command)))

;;;###autoload
(defun +herdr/jump-with-terminal (provider)
  "Jump to a herdr session, reading the terminal PROVIDER that shows it."
  (interactive (list (+herdr-read-terminal-provider)))
  (+herdr-call-with-terminal provider #'herdr-jump))

;;;###autoload
(defun +herdr/status-visit-with-terminal (provider)
  "Show the herdr session at point in the terminal emulator PROVIDER."
  (interactive (list (+herdr-read-terminal-provider)))
  (+herdr-call-with-terminal provider #'herdr-status-visit))

;;;###autoload
(defun +herdr/status ()
  "Show the herdr dashboard on the project the current workspace holds.
A workspace pinned to a project opens scoped to it, wherever point
happens to be; the session workspaces hold no project and open the
dashboard across all of them.  `herdr-status-toggle-project' switches an
open dashboard either way, and reopening it starts from the workspace
again."
  (interactive)
  (if-let* (((bound-and-true-p persp-mode))
            ((+workspace-pinned-p))
            (root (+workspace-project-root)))
      (let ((default-directory (file-name-as-directory root)))
        (condition-case nil
            (herdr-project-status)
          (user-error (herdr-status))))
    (herdr-status)))

;;;###autoload
(defun +memex/toggle-query-style ()
  "Switch memex between the evil search and `consult-line' for a query."
  (interactive)
  (setq +memex-query-style (if (eq +memex-query-style 'evil) 'consult 'evil))
  (message "memex query: %s" +memex-query-style))
