;;; lisp/+workon.el --- GitHub issues and scopes to work on -*- lexical-binding: t; -*-

(require 'subr-x)

(declare-function limen-workon-process "limen-workon" (directory command callback &optional failure))
(declare-function limen-workon-skill "limen-workon" (harness skill))

(defvar +workon-issue-limit 200
  "Most open issues offered.")

(defvar +workon-scope-states '("active" "draft")
  "Directories under scopes/ whose scopes are offered, in this order.")

;;; GitHub issues

(defun +workon--link-branch (root number options callback)
  "Link a new branch to issue NUMBER in ROOT, named and based as OPTIONS say.
CALLBACK receives the branch and no base, since it then exists on origin."
  (limen-workon-process
   root (append (list "gh" "issue" "develop" number)
                (when-let* ((name (plist-get options :name))) (list "--name" name))
                (when-let* ((base (plist-get options :base))) (list "--base" base)))
   (lambda (url)
     (if (string-match "/tree/\\(.+\\)\\'" url)
         (funcall callback (match-string 1 url) nil)
       (message "+workon: no branch in %s" url)))))

(defun +workon--issue-branch (root number options callback)
  "Call CALLBACK with the branch linked to issue NUMBER in ROOT.
A linked branch is reused unless OPTIONS name or base a new one; with
none, one is linked."
  (if (or (plist-get options :name) (plist-get options :base))
      (+workon--link-branch root number options callback)
    (limen-workon-process
     root (list "gh" "issue" "develop" "--list" number)
     (lambda (output)
       (let ((branches (delq nil (mapcar (lambda (line) (car (split-string line "\t" t)))
                                         (split-string output "\n" t)))))
         (if branches
             (funcall callback
                      (if (cdr branches)
                          (completing-read "Linked branch: " branches nil t)
                        (car branches))
                      nil)
           (+workon--link-branch root number options callback)))))))

(defun +workon--issue-text (issue)
  "Return the prompt body for ISSUE, as `gh issue view' gives it."
  (let ((number (alist-get 'number issue))
        (labels (mapcar (lambda (label) (alist-get 'name label)) (alist-get 'labels issue))))
    (concat (format "## #%d: %s\n%s\nState: %s" number (alist-get 'title issue)
                    (alist-get 'url issue) (alist-get 'state issue))
            (if labels (concat "\nLabels: " (string-join labels ", ")) "")
            "\n\n" (or (alist-get 'body issue) ""))))

(defun +workon--issue-prompt (directory number harness callback)
  "Call CALLBACK with the prompt implementing issue NUMBER from DIRECTORY."
  (let ((head (format "%s #%s" (limen-workon-skill harness "implement") number)))
    (limen-workon-process
     directory (list "gh" "issue" "view" number
                     "--json" "number,title,url,state,labels,body")
     (lambda (json)
       (funcall callback
                (concat head "\n\n"
                        (+workon--issue-text
                         (json-parse-string json :object-type 'alist :array-type 'list
                                            :null-object nil :false-object nil)))))
     (lambda (_) (funcall callback head)))))

(defun +workon--issue-items (json)
  "Return the items for the issues `gh issue list' wrote as JSON."
  (mapcar (lambda (issue)
            (let ((number (number-to-string (alist-get 'number issue)))
                  (labels (mapcar (lambda (label) (alist-get 'name label))
                                  (alist-get 'labels issue))))
              (list :label (format "#%s %s" number (alist-get 'title issue))
                    :annotation (and labels (string-join labels ", "))
                    :branch (lambda (root options callback)
                              (+workon--issue-branch root number options callback))
                    :prompt (lambda (directory harness callback)
                              (+workon--issue-prompt directory number harness callback)))))
          (json-parse-string json :object-type 'alist :array-type 'list
                             :null-object nil :false-object nil)))

(defun +workon--issues (root callback)
  "Call CALLBACK with ROOT's open GitHub issues as items."
  (if (not (executable-find "gh"))
      (funcall callback nil t)
    (limen-workon-process
     root (list "gh" "issue" "list" "--state" "open"
                "--limit" (number-to-string +workon-issue-limit)
                "--json" "number,title,labels")
     (lambda (json)
       (condition-case nil
           (funcall callback (+workon--issue-items json))
         (error (funcall callback nil t))))
     (lambda (_) (funcall callback nil t)))))

(defvar +workon-issues (list :name "Issues" :candidates #'+workon--issues)
  "The open GitHub issues of a repository.")

;;; Scopes

(defun +workon--scope (base state name)
  "Return scope NAME in STATE under BASE."
  (expand-file-name (format "scopes/%s/%s" state name) base))

(defun +workon--activate-scope (name worktree root)
  "Move draft scope NAME to active, in WORKTREE when it is there, else in ROOT."
  (when-let* ((base (seq-find (lambda (base)
                                (file-directory-p (+workon--scope base "draft" name)))
                              (list worktree root)))
              ((not (file-exists-p (+workon--scope base "active" name)))))
    (make-directory (file-name-directory (+workon--scope base "active" name)) t)
    (rename-file (+workon--scope base "draft" name) (+workon--scope base "active" name))))

(defun +workon--scope-prompt (name root directory harness callback)
  "Call CALLBACK with the prompt implementing scope NAME of ROOT from DIRECTORY."
  (let ((scope (seq-find #'file-directory-p
                         (mapcan (lambda (base)
                                   (mapcar (lambda (state) (+workon--scope base state name))
                                           '("active" "draft")))
                                 (list directory root)))))
    (funcall callback
             (format "%s @%s " (limen-workon-skill harness "implement")
                     (file-relative-name (or scope (+workon--scope root "active" name))
                                         directory)))))

(defun +workon--scopes (root callback)
  "Call CALLBACK with ROOT's scopes as items."
  (funcall
   callback
   (mapcan (lambda (state)
             (let ((directory (expand-file-name (concat "scopes/" state) root)))
               (when (file-directory-p directory)
                 (mapcar (lambda (name)
                           (list :label (format "%s/%s" state name)
                                 :annotation state
                                 :branch (lambda (_root options callback)
                                           (funcall callback
                                                    (or (plist-get options :name)
                                                        (concat "feat/" name))
                                                    (or (plist-get options :base) 'trunk)))
                                 :prepare (lambda (worktree root)
                                            (+workon--activate-scope name worktree root))
                                 :prompt (lambda (directory harness callback)
                                           (+workon--scope-prompt name root directory
                                                                  harness callback))))
                         (seq-filter (lambda (name)
                                       (file-directory-p (expand-file-name name directory)))
                                     (directory-files directory nil "\\`[^.]"))))))
           +workon-scope-states)))

(defvar +workon-scopes (list :name "Scopes" :candidates #'+workon--scopes)
  "The active and draft scopes of a repository.")
