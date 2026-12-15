;;; bootstrap.el --- Load path shared by the ERT suites -*- lexical-binding: t; -*-

;;; Commentary:

;; Loaded ahead of each suite:
;;   emacs -Q --batch -l tests/bootstrap.el -l tests/test_x.el -f ert-run-tests-batch-and-exit
;; Puts doom/lisp and the packages Doom's straight built on the load path.

;;; Code:

(require 'seq)

(defconst +test-repository
  (file-name-directory
   (directory-file-name (file-name-directory (or load-file-name buffer-file-name))))
  "Root of the dotfiles repository.")

(defun +test--straight-build ()
  "Return the straight build directory for this Emacs.
The build named for `emacs-version' wins; otherwise the newest one."
  (let* ((emacs-dir (file-name-as-directory
                     (or (getenv "EMACSDIR") "~/.config/emacs")))
         (straight (expand-file-name ".local/straight/" emacs-dir))
         (builds (seq-filter #'file-directory-p
                             (file-expand-wildcards
                              (expand-file-name "build-*" straight)))))
    (or (car (member (expand-file-name (concat "build-" emacs-version) straight)
                     builds))
        (car (sort builds #'file-newer-than-file-p)))))

(when-let* ((build (+test--straight-build)))
  (dolist (dir (directory-files build t "\\`[^.]"))
    (when (file-directory-p dir)
      (add-to-list 'load-path dir t))))

(add-to-list 'load-path (expand-file-name "doom/lisp" +test-repository))

(provide 'bootstrap)
;;; bootstrap.el ends here
