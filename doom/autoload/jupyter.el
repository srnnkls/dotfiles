;;; autoload/jupyter.el -*- lexical-binding: t; -*-

;;;###autoload
(defun +complete/jupyter-repl ()
  "Switch to a Jupyter REPL buffer read from the live ones."
  (interactive)
  (let* ((buffers (jupyter-repl-available-repl-buffers))
         (buffer-names (mapcar #'buffer-name buffers))
         (selected-buffer (completing-read "switch to repl: " buffer-names)))
    (when selected-buffer
      (pop-to-buffer selected-buffer))))

;;;###autoload
(defun +jupyter/search-repl-history ()
  "Search jupyter REPL history and insert selected item."
  (interactive)
  (when (bound-and-true-p jupyter-repl-history)
    (let ((item (completing-read "Search repl: "
                                 (seq-filter #'stringp (ring-elements jupyter-repl-history)))))
      (when item (insert item)))))

;;;###autoload
(defun +jupyter/dabbrev-or-history-next ()
  "Go to the next REPL history item at the start of the input, else complete."
  (interactive)
  (if (eq (point) (jupyter-repl-cell-code-beginning-position))
      (progn (jupyter-repl-history-next)
             (goto-char (jupyter-repl-cell-code-beginning-position)))
    (+corfu/dabbrev-or-next)))

;;;###autoload
(defun +jupyter/dabbrev-or-history-previous ()
  "Go to the previous REPL history item at the start of the input, else complete."
  (interactive)
  (if (eq (point) (jupyter-repl-cell-code-beginning-position))
      (progn (jupyter-repl-history-previous)
             (goto-char (jupyter-repl-cell-code-beginning-position)))
    (+corfu/dabbrev-or-last)))
