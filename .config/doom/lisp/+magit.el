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

(defun +forge/diff-pullreq ()
  (interactive)
  (if-let* ((pullreq (forge-current-pullreq t))
            (range (forge--pullreq-range pullreq t)))
      (let* ((name (format "*magit-diff: %s %s %s*"
                           (oref (forge-get-repository pullreq) slug)
                           (oref pullreq slug)
                           (oref pullreq title)))
             (magit-generate-buffer-name-function (lambda (_mode _value) name))
             (main (seq-find (lambda (w) (not (+popup-window-p w)))
                             (window-list)))
             (magit-display-buffer-function
              (lambda (buffer)
                (display-buffer
                 buffer `(display-buffer-use-some-window
                          (some-window . ,main)
                          (inhibit-same-window . t))))))
        (magit-diff-setup-buffer range nil nil nil 'committed t))
    (user-error "PR head ref not fetched; run forge-pull")))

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

(defun +magit-worktree-checkout-or-branch ()
  "Hybrid worktree command: pick a local branch, remote branch, or new name.
- Local branch  → check it out into a new worktree.
- Remote branch → create a tracking local branch + worktree.
- New name      → prompt for start-point, create new branch + worktree."
  (interactive)
  (let* ((locals  (magit-list-local-branch-names))
         (remotes (magit-list-remote-branch-names))
         (choices (delete-dups (append locals remotes)))
         (input   (magit-completing-read
                   "Worktree (branch / remote / new name)"
                   choices nil nil nil 'magit-revision-history)))
    (cond
     ((member input locals)
      (let ((dir (magit--read-worktree-directory input)))
        (when (zerop (magit-run-git "worktree" "add"
                                    (magit--expand-worktree dir) input))
          (magit-diff-visit-directory dir))))
     ((member input remotes)
      (let* ((local-name (+magit--strip-remote-prefix input))
             (dir (magit--read-worktree-directory local-name)))
        (when (zerop (magit-run-git "worktree" "add" "-b" local-name
                                    (magit--expand-worktree dir) input))
          (magit-diff-visit-directory dir))))
     (t
      (let* ((start-point (magit-read-starting-point
                           (format "Create `%s' starting at" input)))
             (dir (magit--read-worktree-directory input)))
        (when (zerop (magit-run-git "worktree" "add" "-b" input
                                    (magit--expand-worktree dir) start-point))
          (magit-diff-visit-directory dir)))))))

(provide '+magit)
;;; +magit.el ends here
