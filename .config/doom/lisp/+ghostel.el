;;; lisp/+ghostel.el -*- lexical-binding: t; -*-

;;; Workspace terminals

(defconst +ghostel-term-prefix "*doom:ghostel-popup:"
  "Name prefix of workspace terminals.
Doom's vterm and eshell popup rule matches it.")

(defun +ghostel--term-name ()
  "Return the base name of this workspace's terminals.
Ghostel appends <N> to every further one."
  (format "%s%s*" +ghostel-term-prefix
          (if (bound-and-true-p persp-mode)
              (safe-persp-name (get-current-persp))
            "main")))

(defun +ghostel--term-p (buffer)
  "Return non-nil when BUFFER is a workspace terminal."
  (and (buffer-live-p buffer)
       (string-prefix-p +ghostel-term-prefix (buffer-name buffer))
       (provided-mode-derived-p (buffer-local-value 'major-mode buffer)
                                'ghostel-mode)))

(defun +ghostel--in-workspace-p (buffer)
  "Return non-nil when BUFFER belongs to the current workspace."
  (or (not (bound-and-true-p persp-mode))
      (+workspace-contains-buffer-p buffer)))

(defun +ghostel-workspace-buffers ()
  "Return this workspace's ghostel buffers, most recently used first.
Herdr agents are among them."
  (seq-filter (lambda (buffer)
                (and (provided-mode-derived-p
                      (buffer-local-value 'major-mode buffer) 'ghostel-mode)
                     (+ghostel--in-workspace-p buffer)))
              (buffer-list)))

(defun +ghostel-workspace-terms ()
  "Return this workspace's terminals, most recently used first."
  (seq-filter #'+ghostel--term-p (+ghostel-workspace-buffers)))

(defun +ghostel--read (prompt buffers)
  "Read one of BUFFERS with PROMPT, in their order, the current one last.
Each is annotated with the directory it works in."
  (unless buffers
    (user-error "No terminal here"))
  (let* ((current (current-buffer))
         (buffers (append (remq current buffers)
                          (and (memq current buffers) (list current))))
         (names (mapcar #'buffer-name buffers))
         (annotate (lambda (name)
                     (concat " " (abbreviate-file-name
                                  (buffer-local-value 'default-directory
                                                      (get-buffer name)))))))
    (get-buffer
     (completing-read prompt
                      (completion-table-with-metadata
                       names `((category . buffer)
                               (annotation-function . ,annotate)
                               (display-sort-function . identity)
                               (cycle-sort-function . identity)))
                      nil t))))

(defun +ghostel--shown-term-window ()
  "Return a window of the selected frame showing a terminal.
The selected window is tried first."
  (seq-find (lambda (window) (+ghostel--term-p (window-buffer window)))
            (window-list nil 'nomini)))

;;;###autoload
(defun +ghostel/new ()
  "Start another terminal of this workspace at project root.
Returns its buffer."
  (interactive)
  (require 'ghostel)
  (dlet ((default-directory (or (doom-project-root) default-directory))
         (ghostel-buffer-name (+ghostel--term-name)))
    (ghostel '(4))))

;;;###autoload
(defun +ghostel/toggle (&optional choose)
  "Hide the terminal on screen, or show this workspace's latest one.
A workspace without a terminal starts one at project root.  CHOOSE, the
prefix argument, reads a terminal whatever is on screen."
  (interactive "P")
  (require 'ghostel)
  (let ((window (+ghostel--shown-term-window))
        (latest (car (+ghostel-workspace-terms))))
    (cond (choose (+ghostel/switch-term))
          ((not window) (if latest (pop-to-buffer latest) (+ghostel/new)))
          ((eq (window-deletable-p window) t) (delete-window window))
          (t (switch-to-prev-buffer window 'bury)))))

;;;###autoload
(defun +ghostel/switch-term (&optional all)
  "Read one of this workspace's terminals and show it.
ALL, the prefix argument, offers the terminals of every workspace."
  (interactive "P")
  (require 'ghostel)
  (pop-to-buffer
   (+ghostel--read (if all "Switch to terminal: " "Switch to terminal here: ")
                   (if all
                       (seq-filter #'+ghostel--term-p (buffer-list))
                     (+ghostel-workspace-terms)))))

;;;###autoload
(defun +ghostel/switch-workspace-buffer ()
  "Switch to a ghostel buffer of the current workspace.
Popup rules still place it: agents on the right, terminals at the
bottom, any other buffer in the selected window."
  (interactive)
  (require 'ghostel)
  (pop-to-buffer (+ghostel--read "Workspace ghostel buffer: "
                                 (+ghostel-workspace-buffers))
                 display-buffer--same-window-action))

;;;###autoload
(defun +ghostel/here (arg)
  "Open a ghostel terminal in the current window at project root.
If prefix ARG is non-nil, cd into `default-directory' instead.  Returns
the ghostel buffer."
  (interactive "P")
  (require 'ghostel)
  (let* ((default-directory (if arg
                                default-directory
                              (or (doom-project-root) default-directory)))
         display-buffer-alist
         (buffer (save-window-excursion (ghostel))))
    (switch-to-buffer buffer)
    buffer))

;;; Links

(defun +ghostel-open-link-in-work-window-a (fn url)
  "Open URL from a terminal in the window you work in.
FN is `ghostel--open-link', which hands a file reference to
`find-file-other-window' and takes whichever window that lands on -
another popup as readily as anything else."
  (if-let* (((derived-mode-p 'ghostel-mode))
            (window (+terminal-work-window)))
      (let ((display-buffer-overriding-action
             (list #'+terminal-display-in-selected-window)))
        (with-selected-window window (funcall fn url)))
    (funcall fn url)))

(provide '+ghostel)
;;; +ghostel.el ends here
