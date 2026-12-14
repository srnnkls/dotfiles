;;; lisp/+magit.el -*- lexical-binding: t; -*-

;;; GitHub credentials

(defun +ghub/ident (username package)
  (format "pats/%s.%s" username package))

(defun +ghub/token-from-gh (fn host username package &optional nocreate forge)
  (or (and (memq forge '(nil github))
           (with-temp-buffer
             (and (zerop (call-process "gh" nil t nil "auth" "token"
                                       "--hostname" (ghub--host-domain host)))
                  (string-trim (buffer-string)))))
      (funcall fn host username package nocreate forge)))

;;; Pull requests

(defun +forge/display-in-main-window (buffer)
  (display-buffer
   buffer `(display-buffer-use-some-window
            (some-window . ,(seq-find (lambda (w) (not (+popup-window-p w)))
                                      (window-list)))
            (inhibit-same-window . t))))

(defun +forge/diff-pullreq ()
  (interactive)
  (scholia-forge-diff-pullreq))

(defun +forge/visit-thing ()
  (interactive)
  (let* ((section (magit-current-section))
         (section-type (oref section type)))
    (cond
     ((string-prefix-p "topic-" (symbol-name section-type))
      (+forge/diff-pullreq))
     ((eq section-type 'commit)
      (magit-show-commit (oref section value)))
     (t (+embark-act-mru)))))

;;; Sections

(defun +magit-section-cycle-subsection (section)
  "Cycle the visibility of the subtree under SECTION.
`magit-section-cycle-global' scoped to one section: a collapsed SECTION
opens to its child headings, then the subtree cycles through headings
only, every body shown, and collapsed again.  Unlike
`magit-section-cycle', the last step folds SECTION's children rather
than SECTION itself, so the subtree stays in view.  A section with no
child sections toggles its own body."
  (interactive (list (magit-current-section)))
  (cond
   ((eq section magit-root-section)
    (magit-section-cycle-global))
   ((oref section hidden)
    (magit-section-show section)
    (magit-section-hide-children section))
   (t
    (let ((children (oref section children)))
      (cond
       ((null children)
        (magit-section-hide section))
       ((and (seq-some (lambda (child) (oref child hidden)) children)
             (seq-some (lambda (child) (oref child children)) children))
        (magit-section-show-headings section))
       ((seq-some #'magit-section-hidden-body children)
        (magit-section-show-children section))
       (t
        (mapc #'magit-section-hide children)))))))

;;; Branches and worktrees

(defun +magit-read-worktree-directory-local (prompt branch)
  "Read worktree path under <repo>/.worktrees/<branch>."
  (read-directory-name prompt
                       (file-name-as-directory
                        (expand-file-name ".worktrees" (magit-toplevel)))
                       nil nil
                       (and branch (string-replace "/" "-" branch))))

(defun +magit--strip-remote-prefix (ref)
  "Return REF without a leading remote name (e.g. `origin/foo' → `foo').
If REF is a local branch or doesn't match any known remote, return it as-is."
  (or (seq-some (lambda (remote)
                  (let ((prefix (concat remote "/")))
                    (and (string-prefix-p prefix ref)
                         (substring ref (length prefix)))))
                (magit-list-remotes))
      ref))

(defun +magit-branch-read-args (prompt &optional default-start)
  "Like `magit-branch-read-args' but always pre-fills the local
branch name with the start-point's name (sans remote prefix)."
  (if magit-branch-read-upstream-first
      (let ((choice (magit-read-starting-point prompt nil default-start)))
        (cond
         ((magit-rev-verify choice)
          (list (magit-read-string-ns
                 (format "%s (starting at `%s')" prompt choice)
                 (+magit--strip-remote-prefix choice))
                choice))
         ((eq magit-branch-read-upstream-first 'fallback)
          (list choice
                (magit-read-starting-point prompt choice default-start)))
         ((user-error "Not a valid starting-point: %s" choice))))
    (let ((branch (magit-read-string-ns (concat prompt " named"))))
      (if (magit-branch-p branch)
          (+magit-branch-read-args
           (format "Branch `%s' already exists; pick another name" branch)
           default-start)
        (list branch (magit-read-starting-point prompt branch default-start))))))

(defun +magit-status-worktree (worktree)
  "Show the status of WORKTREE, read like `+project/find-worktree' reads one."
  (interactive (list (+project-find--read-worktree)))
  (magit-status-setup-buffer worktree))

(provide '+magit)
;;; +magit.el ends here
