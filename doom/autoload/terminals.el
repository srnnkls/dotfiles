;;; autoload/terminals.el -*- lexical-binding: t; -*-

;;; Comint

;;;###autoload
(defun +comint/consult-history ()
  "Search comint history with consult.
In `shell-mode', the shell's history file too."
  (interactive)
  (unless (derived-mode-p 'comint-mode)
    (user-error "Not in a comint buffer"))
  (let* ((ring-history (ring-elements comint-input-ring))
         (file-history (and (derived-mode-p 'shell-mode)
                            (+comint--read-shell-history)))
         (all-history (seq-uniq (append ring-history file-history)))
         (selection (consult--read
                     all-history
                     :prompt "History: "
                     :sort nil
                     :require-match nil
                     :category 'comint-history
                     :history 'comint-input-ring)))
    (when selection
      (delete-region (comint-line-beginning-position) (point-max))
      (insert selection))))

(defun +comint--shell-history-file (shell)
  "Return the history file SHELL writes, or nil for a shell without one."
  (cond ((string-match-p "zsh" shell) (or (getenv "HISTFILE") "~/.zsh_history"))
        ((string-match-p "bash" shell) (or (getenv "HISTFILE") "~/.bash_history"))
        ((string-match-p "fish" shell) "~/.local/share/fish/fish_history")))

(defun +comint--read-shell-history (&optional limit)
  "Return the last LIMIT entries of the shell's history file, 1000 by default."
  (let* ((limit (or limit 1000))
         (shell (or (getenv "SHELL") ""))
         (file (when-let* ((file (+comint--shell-history-file shell)))
                 (expand-file-name file))))
    (when (and file (file-exists-p file))
      (let ((lines (with-temp-buffer
                     (insert-file-contents file)
                     (split-string (buffer-string) "\n" t))))
        (when (string-match-p "zsh" shell)
          ;; Zsh's extended history format: ": timestamp:duration;command".
          (setq lines (mapcar (lambda (line)
                                (if (string-match "^: [0-9]+:[0-9]+;\\(.*\\)" line)
                                    (match-string 1 line)
                                  line))
                              lines)))
        (last lines (min limit (length lines)))))))

;;; Cooked

(defun +cooked--popup-name ()
  "Return the name of this workspace's cooked popup buffer."
  (format "*cooked-popup:%s*"
          (if (bound-and-true-p persp-mode)
              (safe-persp-name (get-current-persp))
            "main")))

;;;###autoload
(defun +cooked/toggle (arg)
  "Toggle a cooked terminal popup at project root.
If prefix ARG is non-nil, recreate the buffer in the current project's
root.  Returns the cooked buffer."
  (interactive "P")
  (require 'cooked-mode)
  (let* ((default-directory (or (doom-project-root) default-directory))
         (name (+cooked--popup-name))
         (buffer (get-buffer name)))
    (when (and arg buffer)
      (let ((kill-buffer-query-functions nil))
        (when-let* ((process (get-buffer-process buffer))) (delete-process process))
        (kill-buffer buffer))
      (setq buffer nil))
    (if-let* ((window (get-buffer-window name)))
        (delete-window window)
      (if (buffer-live-p buffer)
          (pop-to-buffer buffer)
        (let ((cooked-buffer-name (lambda (&rest _) name)))
          (cooked 'new))))
    (get-buffer name)))

;;;###autoload
(defun +cooked/here (arg)
  "Open a cooked terminal in the current window at project root.
If prefix ARG is non-nil, start a fresh session instead of reusing the
one already rooted there.  Returns the cooked buffer."
  (interactive "P")
  (require 'cooked-project)
  (let (display-buffer-alist)
    (cooked-here arg)))

;;;###autoload
(defun +cooked-exec (buffer program args)
  "Run PROGRAM with ARGS in BUFFER as a cooked terminal, and return BUFFER.
`cooked' itself only ever starts `cooked-shell', so an argument vector
goes through `cooked--start' the way `cooked--start-session' does."
  (require 'cooked-mode)
  (with-current-buffer buffer
    (unless (derived-mode-p 'cooked-mode)
      (cooked-mode))
    (cooked--start (cons program args) default-directory)
    (cooked--refresh-keymap))
  buffer)
