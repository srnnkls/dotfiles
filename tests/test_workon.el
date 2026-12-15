;;; test_workon.el --- Tests for +workon.el -*- lexical-binding: t; -*-

;;; Commentary:

;; Run with:
;;   emacs -Q --batch -l tests/bootstrap.el -l tests/test_workon.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'seq)

(defun limen-workon-skill (harness skill)
  (concat (if (equal harness "codex") "$" "/") skill))

(load (expand-file-name "../doom/lisp/+workon.el"
                        (file-name-directory (or load-file-name buffer-file-name)))
      nil t)

(defmacro workon-test--with-processes (commands answers &rest body)
  "Run BODY with `limen-workon-process' answering from ANSWERS.
Each command is pushed onto COMMANDS; ANSWERS maps a command's leading
words to (ok . OUTPUT) or (fail . ERROR)."
  (declare (indent 2))
  `(cl-letf (((symbol-function 'limen-workon-process)
              (lambda (_directory command callback &optional failure)
                (push command ,commands)
                (let ((answer (cdr (seq-find (lambda (entry)
                                               (equal (car entry)
                                                      (seq-take command (length (car entry)))))
                                             ,answers))))
                  (if (eq (car answer) 'ok)
                      (funcall callback (cdr answer))
                    (when failure (funcall failure (cdr answer))))))))
     ,@body))

(ert-deftest workon-issues-become-items ()
  (let ((items (+workon--issue-items
                "[{\"number\":12,\"title\":\"Fix the leak\",\"labels\":[{\"name\":\"bug\"}]},
                  {\"number\":7,\"title\":\"Docs\",\"labels\":[]}]")))
    (should (equal (mapcar (lambda (item) (plist-get item :label)) items)
                   '("#12 Fix the leak" "#7 Docs")))
    (should (equal (plist-get (car items) :annotation) "bug"))
    (should-not (plist-get (cadr items) :annotation))))

(ert-deftest workon-issue-reuses-its-linked-branch ()
  (let (commands branch)
    (workon-test--with-processes commands
        '((("gh" "issue" "develop" "--list") . (ok . "12-fix-the-leak\thttps://github.com/o/r/tree/12-fix-the-leak")))
      (+workon--issue-branch "/repo/" "12" nil (lambda (name base) (setq branch (list name base)))))
    (should (equal branch '("12-fix-the-leak" nil)))
    (should (= (length commands) 1))))

(ert-deftest workon-issue-links-a-branch-when-it-has-none ()
  (let (commands branch)
    (workon-test--with-processes commands
        '((("gh" "issue" "develop" "--list") . (ok . ""))
          (("gh" "issue" "develop") . (ok . "https://github.com/o/r/tree/12-fix-the-leak")))
      (+workon--issue-branch "/repo/" "12" nil (lambda (name base) (setq branch (list name base)))))
    (should (equal branch '("12-fix-the-leak" nil)))
    (should (equal (car commands) '("gh" "issue" "develop" "12")))))

(ert-deftest workon-issue-takes-a-fresh-branch-when-named-or-based ()
  (let (commands branch)
    (workon-test--with-processes commands
        '((("gh" "issue" "develop" "12") . (ok . "https://github.com/o/r/tree/spike")))
      (+workon--issue-branch "/repo/" "12" '(:name "spike" :base "dev")
                             (lambda (name base) (setq branch (list name base)))))
    (should (equal branch '("spike" nil)))
    (should (equal commands '(("gh" "issue" "develop" "12" "--name" "spike" "--base" "dev"))))))

(ert-deftest workon-issue-prompt-carries-the-issue ()
  (let (commands prompt)
    (workon-test--with-processes commands
        '((("gh" "issue" "view") . (ok . "{\"number\":12,\"title\":\"Fix\",\"url\":\"https://x/12\",\"state\":\"OPEN\",\"labels\":[{\"name\":\"bug\"},{\"name\":\"ui\"}],\"body\":\"It leaks.\"}")))
      (+workon--issue-prompt "/repo/" "12" "codex" (lambda (text) (setq prompt text))))
    (should (string-prefix-p "$implement #12" prompt))
    (dolist (part '("Fix" "https://x/12" "OPEN" "bug" "ui" "It leaks."))
      (should (string-search part prompt)))
    (workon-test--with-processes commands '((("gh" "issue" "view") . (fail . "offline")))
      (+workon--issue-prompt "/repo/" "12" "claude" (lambda (text) (setq prompt text))))
    (should (equal prompt "/implement #12"))))

(ert-deftest workon-scopes-branch-off-trunk-activate-and-prompt ()
  (let* ((root (file-name-as-directory (make-temp-file "workon-root" t)))
         (worktree (file-name-as-directory (make-temp-file "workon-tree" t))))
    (unwind-protect
        (progn
          (dolist (directory '("scopes/active/queue" "scopes/draft/async" "scopes/done/old"))
            (make-directory (expand-file-name directory root) t))
          (make-directory (expand-file-name "scopes/draft/async" worktree) t)
          (let (items branch prompt)
            (+workon--scopes root (lambda (found) (setq items found)))
            (should (equal (mapcar (lambda (item) (plist-get item :label)) items)
                           '("active/queue" "draft/async")))
            (let ((async (cadr items)))
              (funcall (plist-get async :branch) root nil
                       (lambda (name base) (setq branch (list name base))))
              (should (equal branch '("feat/async" trunk)))
              (funcall (plist-get async :branch) root '(:name "spike" :base "dev")
                       (lambda (name base) (setq branch (list name base))))
              (should (equal branch '("spike" "dev")))
              (funcall (plist-get async :prepare) worktree root)
              (should (file-directory-p (expand-file-name "scopes/active/async" worktree)))
              (should-not (file-exists-p (expand-file-name "scopes/draft/async" worktree)))
              (should (file-directory-p (expand-file-name "scopes/draft/async" root)))
              (funcall (plist-get async :prompt) worktree "claude"
                       (lambda (text) (setq prompt text)))
              (should (equal prompt "/implement @scopes/active/async ")))))
      (delete-directory root t)
      (delete-directory worktree t))))

;;; test_workon.el ends here
