;;; autoload/org.el -*- lexical-binding: t; -*-

(defun +consult--ripgrep-org (dir)
  "Run `consult-ripgrep' under DIR, restricted to Org files."
  (require 'consult)
  (let ((consult-ripgrep-args
         (append (ensure-list consult-ripgrep-args) '("--glob=*.org"))))
    (consult-ripgrep dir)))

;;;###autoload
(defun +consult/ripgrep-org-getml ()
  "Search the getML Org notes."
  (interactive)
  (+consult--ripgrep-org "~/getML/"))

;;;###autoload
(defun +org/copy-region-as-markdown ()
  "Copy the Org region to the clipboard as Markdown."
  (interactive)
  (when (use-region-p)
    (let ((region (buffer-substring-no-properties (region-beginning) (region-end))))
      (gui-set-selection 'CLIPBOARD
                         (org-export-string-as region 'md t '(:with-toc nil))))))

;;;###autoload
(defun +org/execute-named-src-block ()
  "Execute a source block read by name, leaving point where it is."
  (interactive)
  (save-excursion
    (goto-char
     (org-babel-find-named-block
      (completing-read "Code Block: " (org-babel-src-block-names))))
    (org-babel-execute-src-block-maybe)))

;;;###autoload
(defun +org/hide-block-subtree ()
  "Hide the blocks below the current heading only."
  (interactive)
  (save-restriction
    (widen)
    (org-narrow-to-subtree)
    (org-fold-hide-block-all)))
