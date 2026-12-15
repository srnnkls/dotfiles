;;; test_embark_mru.el --- Tests for +embark.el -*- lexical-binding: t; -*-

;;; Commentary:

;; Run with:
;;   emacs -Q --batch -l tests/bootstrap.el -l tests/test_embark_mru.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'cl-lib)
(require 'ert)

(defvar embark-default-action-overrides nil)
(defvar embark-repeat-actions '(mark outline-next-visible-heading))
(defvar mru-test--dwim nil)

(defun embark--action-repeatable-p (action)
  (and (memq action embark-repeat-actions) t))
(defun embark-dwim (&optional arg)
  (setq mru-test--dwim (list arg (copy-sequence embark-default-action-overrides))))
(defun +embark-set-window () (interactive))

(provide 'embark)
(load (expand-file-name "../doom/lisp/+embark.el"
                        (file-name-directory (or load-file-name buffer-file-name)))
      nil t)

(defun mru-test--reset ()
  (setq +embark-act-mru-alist nil
        embark-default-action-overrides '((file . find-file)
                                         (buffer . pop-to-buffer-same-window))
        mru-test--dwim nil))

(defun mru-test--act (action type)
  "Run what `embark--act' would run for ACTION on a TYPE target."
  (+embark-act-mru--record-a action (list :type type :target "x")))

(ert-deftest mru-remembers-one-action-per-target-type ()
  (mru-test--reset)
  (mru-test--act 'find-file-other-window 'file)
  (mru-test--act 'helpful-symbol 'symbol)
  (should (equal (alist-get 'file +embark-act-mru-alist) 'find-file-other-window))
  (should (equal (alist-get 'symbol +embark-act-mru-alist) 'helpful-symbol))
  (mru-test--act 'find-file-other-frame 'file)
  (should (equal (alist-get 'file +embark-act-mru-alist) 'find-file-other-frame))
  (should (equal (alist-get 'symbol +embark-act-mru-alist) 'helpful-symbol)))

(ert-deftest mru-does-not-remember-what-steers-or-repeats ()
  (mru-test--reset)
  (dolist (action '(embark-act embark-dwim +embark-act-mru embark-select
                    +embark-set-window mark outline-next-visible-heading))
    (mru-test--act action 'file))
  (should (null +embark-act-mru-alist))
  (mru-test--act (lambda () (interactive)) 'file)
  (should (null +embark-act-mru-alist))
  (mru-test--act 'find-file-other-window nil)
  (should (null +embark-act-mru-alist)))

(ert-deftest mru-overrides-shadow-the-configured-ones-per-type ()
  (mru-test--reset)
  (mru-test--act 'find-file-other-window 'file)
  (let ((overrides (+embark-act-mru-overrides)))
    (should (equal (alist-get 'file overrides) 'find-file-other-window))
    (should (equal (alist-get 'buffer overrides) 'pop-to-buffer-same-window))
    (should (equal (alist-get 'file embark-default-action-overrides) 'find-file))))

(ert-deftest mru-acts-through-dwim-and-passes-its-argument ()
  (mru-test--reset)
  (mru-test--act 'find-file-other-window 'file)
  (+embark-act-mru '(4))
  (should (equal (car mru-test--dwim) '(4)))
  (should (equal (alist-get 'file (cadr mru-test--dwim)) 'find-file-other-window))
  (should (equal (alist-get 'file embark-default-action-overrides) 'find-file)))

(ert-deftest mru-reset-hands-the-key-back-to-dwim ()
  (mru-test--reset)
  (mru-test--act 'find-file-other-window 'file)
  (+embark-act-mru-reset)
  (should (null +embark-act-mru-alist))
  (+embark-act-mru nil)
  (should (equal (cadr mru-test--dwim) embark-default-action-overrides)))

;;; test_embark_mru.el ends here
