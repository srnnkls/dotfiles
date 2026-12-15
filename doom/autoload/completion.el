;;; autoload/completion.el -*- lexical-binding: t; -*-

(defun +vertico--fd-project-root ()
  "Return the project root of the buffer the minibuffer was opened from."
  (or (when-let* ((win (minibuffer-selected-window)))
        (with-current-buffer (window-buffer win)
          (doom-project-root)))
      default-directory))

(defun +vertico--fd-root-and-input ()
  "Return (ROOT . INITIAL) for `consult-fd', or nil when not completing files."
  (let ((input (minibuffer-contents-no-properties))
        (category (vertico--metadata-get 'category)))
    (cond ((or (eq category 'file) minibuffer-completing-file-name)
           (let* ((path (expand-file-name input))
                  (dirp (file-directory-p path)))
             (cons (if dirp (file-name-as-directory path) (file-name-directory path))
                   (if dirp "" (file-name-nondirectory path)))))
          ((or (eq category 'project-file)
               (memq +vertico--minibuffer-command +vertico-fd-project-commands))
           (cons (+vertico--fd-project-root) input)))))

(defun +consult--fd-builder (paths)
  "Like `consult--fd-make-builder' over PATHS, but list the top level on empty input.
A recursive listing of a large tree, such as the home directory, exhausts
Emacs' memory before the first keystroke narrows it."
  (let ((builder (consult--fd-make-builder paths)))
    (lambda (input)
      (pcase-let ((`(,arg . ,opts) (consult--command-split input)))
        (if (string-blank-p arg)
            (cons (append (consult--build-args consult-fd-args) opts
                          (list "--max-depth" "1")
                          (mapcan (lambda (path) (list "--search-path" path)) paths))
                  nil)
          (funcall builder input))))))

;;;###autoload
(defun +consult/fd (&optional dir initial)
  "Search for files with `fd' in DIR, listing the subtree before INITIAL input."
  (interactive "P")
  (require 'consult)
  (pcase-let* ((`(,prompt ,paths ,dir) (consult--directory-prompt "Fd" dir))
               (default-directory dir)
               (builder (+consult--fd-builder paths))
               (consult-async-min-input 0))
    (find-file (consult--find prompt builder initial))))

;;;###autoload
(defun +vertico/switch-to-consult-fd ()
  "Search the whole subtree with `+consult/fd', fzf's \\`C-t' style.
From `find-file' the root is the directory typed so far; from a project
file completion it is the project root. Elsewhere, transpose characters."
  (interactive)
  (if-let* ((target (+vertico--fd-root-and-input)))
      (progn
        (run-at-time 0 nil (lambda () (+consult/fd (car target) (cdr target))))
        (abort-recursive-edit))
    (call-interactively #'transpose-chars)))

;;;###autoload
(defun +vertico/switch-to-corfu ()
  "Return a Corfu-originated completion session to Corfu.
In other Vertico sessions, invoke `embark-act'."
  (interactive)
  (if (eq +vertico--minibuffer-command #'+corfu/move-to-minibuffer)
      (vertico-exit-input)
    (call-interactively #'embark-act)))

;;;###autoload
(defun +vertico-mouse-press (event)
  "Choose the candidate pressed at EVENT, consuming its release first.
A terminal reports the release without the candidate under it."
  (interactive "e")
  (read-key-sequence-vector nil)
  (funcall (vertico-mouse--click "RET") event))

(defun +vertico--candidate-buffer (cand)
  "Return the buffer named by CAND, a completion candidate string.
Consult names the buffer or file in CAND's `multi-category' property; Embark
wraps a candidate one level deeper when it stores a selection."
  (pcase (get-text-property 0 'multi-category cand)
    (`(buffer . ,name) (get-buffer name))
    (`(file . ,path) (get-file-buffer path))
    (`(,_ . ,inner) (and (stringp inner) (+vertico--candidate-buffer inner)))
    (_ (and (eq 'buffer (vertico--metadata-get 'category))
            (get-buffer cand)))))

(defun +vertico--selected-buffers ()
  "Return the buffers of the candidates selected with `embark-select'."
  (delq nil (mapcar (lambda (item) (+vertico--candidate-buffer (car item)))
                    embark--selection)))

;;;###autoload
(defun +vertico/kill-buffer (&optional arg)
  "Kill the buffer at the current Vertico candidate, then refresh the list.
Kill every candidate selected with `embark-select' when there is a selection.
Fall back to `vertico-previous' when the candidate names no buffer."
  (interactive "P")
  (let ((buffers (or (+vertico--selected-buffers)
                     (when-let* ((cand (vertico--candidate))
                                 (buf (+vertico--candidate-buffer cand)))
                       (list buf)))))
    (if (null buffers)
        (vertico-previous arg)
      (dolist (buf buffers)
        (kill-buffer buf))
      (setq embark--selection nil)
      (embark--restart))))
