;;; autoload/git.el -*- lexical-binding: t; -*-

;;;###autoload
(defun +ediff-combine-buffers-to-C ()
  "Put the current difference of buffers A and B, concatenated, into buffer C."
  (interactive)
  (ediff-copy-diff ediff-current-difference nil 'C nil
                   (concat
                    (ediff-get-region-contents ediff-current-difference 'A ediff-control-buffer)
                    (ediff-get-region-contents ediff-current-difference 'B ediff-control-buffer))))
