;;; +completion.el -*- lexical-binding: t; -*-

;;; Embark

(use-package! +embark
  :load-path (lambda () (expand-file-name "lisp" doom-user-dir))
  :commands (+embark-act-mru +embark-act-mru-reset +embark-act-at-mouse)
  :init (after! embark (require '+embark)))

(after! embark
  (setq embark-prompter #'embark-completing-read-prompter)
  (setq embark-indicators '(embark-highlight-indicator embark-isearch-highlight-indicator embark-minimal-indicator)))

;;; Vertico

(defun +vertico-repeat--candidate (session)
  "Return the candidate Vertico SESSION had selected."
  (seq-find #'stringp (cddr session)))

(defun +vertico-repeat--candidate-index (cand)
  "Return the index of CAND among the current Vertico candidates."
  (seq-position vertico--candidates cand))

(defun +vertico-repeat--add-candidate-index (session)
  "Return SESSION with the index of its selected candidate appended."
  (let* ((cand (+vertico-repeat--candidate session))
         (idx (or (+vertico-repeat--candidate-index cand) 0)))
    (append session (list idx))))

(defun +vertico-repeat--restore-a (session)
  "Restore Vertico SESSION for `vertico-repeat', reselecting its candidate."
  (delete-minibuffer-contents)
  (insert (cadr session))
  (setq vertico--lock-candidate
        (when-let* ((cand (+vertico-repeat--candidate session)))
          (vertico--update)
          (let ((idx (+vertico-repeat--candidate-index cand)))
            (unless idx
              (setq idx (nth 3 session)))
            (setq vertico--index idx))
          t))
  (when-let* (((not (and vertico-repeat--command
                         (eq vertico-repeat--command (car session)))))
              (mode (seq-find #'symbolp (cddr session)))
              ((bound-and-true-p vertico-multiform-mode))
              ((not (and (boundp mode) (symbol-value mode)))))
    (vertico-multiform-vertical mode))
  (vertico--exhibit))

(defun +vertico-hold-height-h (frame)
  "Grow FRAME's active Vertico minibuffer back to the height it had.
Selecting a window on another frame fits the minibuffer window of the
frame left to its text, a shrink Vertico asks for only when
`vertico-resize' is t."
  (let ((window (minibuffer-window frame)))
    (when-let* (((minibuffer-window-active-p window))
                ((not (eq vertico-resize t)))
                ((buffer-local-value 'vertico--input (window-buffer window)))
                (lost (- (window-old-pixel-height window) (window-pixel-height window)))
                ((> lost 0)))
      (window-resize window lost nil nil t))))

(after! vertico
  (add-hook 'window-size-change-functions #'+vertico-hold-height-h)
  (vertico-mouse-mode 1)
  (define-key vertico-mouse-map [down-mouse-1] #'+vertico-mouse-press)
  (advice-add 'vertico-repeat--restore :override #'+vertico-repeat--restore-a))

(after! vertico-repeat
  (setq vertico-repeat-transformers '(vertico-repeat--filter-commands +vertico-repeat--add-candidate-index)))

;;; Buffer lists

(defvar +buffer-switch-ignored-regexp
  (rx bos "*" (or (seq "herdr" (or ":" (seq "-" (not "s"))))
                  (seq "memex" (any "-: "))))
  "Buffers the buffer switchers leave out: herdr panes and logs, and memex's.
Their own commands reach them; herdr-status dashboards stay in.")

(after! projectile
  (add-to-list 'projectile-globally-ignored-directories ".venv")
  (add-to-list 'projectile-globally-ignored-buffers +buffer-switch-ignored-regexp))

(after! consult
  (add-to-list 'consult-buffer-filter +buffer-switch-ignored-regexp))

;;; Corfu

(map! :after corfu
      :map corfu-map
      "C-;" #'+corfu/move-to-minibuffer
      "C-:" #'+corfu/smart-sep-toggle-escape
      "C-M-;" #'+corfu/smart-sep-toggle-escape)

;;; Minibuffer commands

(defvar +vertico-fd-project-commands
  '(projectile-find-file
    projectile-find-file-other-window
    projectile-find-file-other-frame
    projectile-find-dir
    project-find-file
    +default/find-file-under-here)
  "Commands whose completion covers a project, not a directory.")

(defvar-local +vertico--minibuffer-command nil
  "Command that opened this minibuffer.")

(defun +vertico--record-minibuffer-command-h ()
  "Remember the command that opened this minibuffer."
  (setq +vertico--minibuffer-command this-command))

(add-hook 'minibuffer-setup-hook #'+vertico--record-minibuffer-command-h)

(map! :after vertico
      :map vertico-map
      "S-<return>" #'vertico-exit-input
      "C-t" #'+vertico/switch-to-consult-fd
      "C-;" #'+vertico/switch-to-corfu
      "C-n" #'vertico-next
      "C-p" #'vertico-previous
      "C-S-n" #'vertico-scroll-up
      "C-S-p" #'vertico-scroll-down
      "C-o" #'embark-act
      "C-h" #'backward-delete-char
      "C-f" #'forward-char
      "C-S-h" (cmds! (eq 'file (vertico--metadata-get 'category)) #'vertico-directory-up))
