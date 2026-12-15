;;; test_ghostel.el --- Tests for +ghostel.el -*- lexical-binding: t; -*-

;;; Commentary:

;; Run with:
;;   emacs -Q --batch -l tests/bootstrap.el -l tests/test_ghostel.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'ert)
(require 'seq)

(load (expand-file-name "../doom/lisp/+ghostel.el"
                        (file-name-directory (or load-file-name buffer-file-name)))
      nil t)

(defun ghostel-test--layout ()
  "Return the origin and popup window, origin selected before the popup."
  (delete-other-windows)
  (let* ((origin (split-window (selected-window) nil 'right))
         (popup (display-buffer-in-side-window
                 (get-buffer-create "ghostel-test-term")
                 '((side . bottom) (slot . -1)))))
    (select-window origin)
    (with-current-buffer (window-buffer popup)
      (setq +ghostel-term-return-window origin))
    (cons origin popup)))

(ert-deftest ghostel-test-hide-returns-to-origin ()
  "Hiding a selected terminal selects the window it was shown from."
  (let* ((layout (ghostel-test--layout))
         (origin (car layout))
         (popup (cdr layout))
         (term (window-buffer popup)))
    (select-window popup)
    (+ghostel--hide popup)
    (should (eq (selected-window) origin))
    (should-not (window-live-p popup))
    (should-not (buffer-local-value '+ghostel-term-return-window term))))

(ert-deftest ghostel-test-hide-elsewhere-keeps-selection ()
  "Hiding a terminal the user is not in leaves the selected window alone."
  (let* ((layout (ghostel-test--layout))
         (origin (car layout))
         (popup (cdr layout)))
    (+ghostel--hide popup)
    (should (eq (selected-window) origin))
    (should-not (window-live-p popup))))

(provide 'test-ghostel)
;;; test_ghostel.el ends here
