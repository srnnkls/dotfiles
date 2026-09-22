;;; test_tty_super.el --- Tests for +tty-super.el -*- lexical-binding: t; -*-

;;; Commentary:

;; Run with:
;;   emacs -Q --batch -l tests/test_tty_super.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'cl-lib)
(require 'ert)

(load (expand-file-name "../.config/doom/lisp/+tty-super.el"
                        (file-name-directory (or load-file-name buffer-file-name)))
      nil t)

(defun tty-test--reaches (event key)
  "Return non-nil when EVENT looks up a binding written as KEY.
Emacs interns `s-S-return' and `S-s-return' apart but looks them up the
same, so the question is whether the binding is reached."
  (let ((map (make-sparse-keymap)))
    (define-key map (kbd key) 'hit)
    (eq (lookup-key map (vector event)) 'hit)))

(ert-deftest tty-super-modifier-field-follows-the-kitty-bitmask ()
  (should (= (+tty-super-modifier-field '(super)) 9))
  (should (= (+tty-super-modifier-field '(super shift)) 10))
  (should (= (+tty-super-modifier-field '(super meta)) 11))
  (should (= (+tty-super-modifier-field '(super control)) 13))
  (should (= (+tty-super-modifier-field nil) 1)))

(ert-deftest tty-super-sequences-are-csi-u ()
  (should (equal (+tty-super-sequence 13 '(super)) "\e[13;9u"))
  (should (equal (+tty-super-sequence ?a '(super)) "\e[97;9u"))
  (should (equal (+tty-super-sequence 13 '(super meta)) "\e[13;11u")))

(ert-deftest tty-super-events-match-how-the-chords-are-bound ()
  (should (tty-test--reaches (+tty-super-event 'return '(super)) "s-<return>"))
  (should (tty-test--reaches (+tty-super-event 'return '(super shift)) "s-S-<return>"))
  (should (tty-test--reaches (+tty-super-event 'return '(super meta)) "s-M-<return>"))
  (should (tty-test--reaches (+tty-super-event ?a '(super)) "s-a"))
  (should (tty-test--reaches (+tty-super-event ?, '(super)) "s-,"))
  (should (tty-test--reaches (+tty-super-event ?\s '(super)) "s-SPC")))

(ert-deftest tty-super-shifts-a-letter-into-upper-case ()
  (should (tty-test--reaches (+tty-super-event ?t '(super shift)) "s-T"))
  (should (tty-test--reaches (+tty-super-event ?m '(super shift)) "s-M")))

(ert-deftest tty-super-bindings-cover-the-bound-chords-once ()
  (let ((bindings (+tty-super-bindings)))
    (dolist (pair '(("\e[13;9u" . "s-<return>")
                    ("\e[13;10u" . "s-S-<return>")
                    ("\e[13;11u" . "s-M-<return>")
                    ("\e[127;9u" . "s-<backspace>")
                    ("\e[9;9u" . "s-<tab>")
                    ("\e[44;9u" . "s-,")
                    ("\e[116;10u" . "s-T")))
      (should (tty-test--reaches (alist-get (car pair) bindings nil nil #'equal)
                                 (cdr pair))))
    (should (= (length bindings) (length (delete-dups (mapcar #'car bindings)))))
    (should (null (alist-get "\e[65;9u" bindings nil nil #'equal)))
    (should (null (alist-get "\e[44;10u" bindings nil nil #'equal)))
    (should (null (alist-get "\e[13;13u" bindings nil nil #'equal)))))

(ert-deftest tty-super-setup-decodes-into-input-decode-map ()
  (let ((input-decode-map (make-sparse-keymap)))
    (cl-letf (((symbol-function 'display-graphic-p) #'ignore))
      (+tty-super-setup))
    (should (equal (lookup-key input-decode-map "\e[13;9u") (kbd "s-<return>")))
    (should (equal (lookup-key input-decode-map "\e[97;9u") (kbd "s-a")))))

(ert-deftest tty-super-setup-leaves-a-graphical-terminal-alone ()
  (let ((input-decode-map (make-sparse-keymap)))
    (cl-letf (((symbol-function 'display-graphic-p) (lambda (&rest _) t)))
      (+tty-super-setup))
    (should (null (cdr input-decode-map)))))

(ert-deftest tty-super-rows-list-the-bound-chords-with-both-spellings ()
  (let ((previous (current-global-map)))
    (unwind-protect
        (progn
          (use-global-map (make-sparse-keymap))
          (global-set-key (kbd "s-,") '+workspace/lift-buffer)
          (should (equal (+tty-super--rows)
                         '(("s-," "[44;9u" "\\e[44;9u" "+workspace/lift-buffer")))))
      (use-global-map previous))))

(ert-deftest tty-super-mode-off-stops-decoding ()
  (let ((input-decode-map (make-sparse-keymap))
        (tty-setup-hook nil)
        (+tty-super-mode nil))
    (cl-letf (((symbol-function 'display-graphic-p) #'ignore))
      (+tty-super-mode 1)
      (should (equal (lookup-key input-decode-map "\e[13;9u") (kbd "s-<return>")))
      (should (memq '+tty-super-setup tty-setup-hook))
      (+tty-super-mode -1)
      (should (null (lookup-key input-decode-map "\e[13;9u")))
      (should (null (memq '+tty-super-setup tty-setup-hook))))))

(ert-deftest tty-super-stands-down-where-kkp-negotiated ()
  (let ((input-decode-map (make-sparse-keymap)))
    (cl-letf (((symbol-function 'display-graphic-p) #'ignore)
              ((symbol-function 'kkp--this-terminal-has-active-kkp-p)
               (lambda (&rest _) t)))
      (should (null (+tty-super-needed-p)))
      (+tty-super-setup)
      (should (null (cdr input-decode-map))))
    (cl-letf (((symbol-function 'display-graphic-p) #'ignore)
              ((symbol-function 'kkp--this-terminal-has-active-kkp-p) #'ignore))
      (should (+tty-super-needed-p))
      (+tty-super-setup)
      (should (equal (lookup-key input-decode-map "\e[13;9u") (kbd "s-<return>"))))))

;;; test_tty_super.el ends here
