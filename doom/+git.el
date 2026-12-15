;;; +git.el -*- lexical-binding: t; -*-

;;; Magit

(load! "lisp/+magit")

(after! magit-section
  (map! :map magit-section-mode-map
        "C-<tab>" #'+magit-section-cycle-subsection
        :n "C-<tab>" #'+magit-section-cycle-subsection))

(after! magit
  (setq magit-read-worktree-directory-function
        #'+magit-read-worktree-directory-local)
  (advice-add 'magit-branch-read-args :override #'+magit-branch-read-args))

;; Read by evil-collection-magit at load time; `after!' would be too late.
(setq evil-collection-magit-want-horizontal-movement t)

(map! :leader
      :prefix "g"
      :desc "Find in worktree" :n "w" #'+project/find-worktree
      :desc "Status of worktree" :n "W" #'+magit-status-worktree)

;;; Forge

(after! forge
  (set-popup-rule! "^\\*forge" :slot 1 :side 'right :quit t :size 0.5 :modeline t)
  (map!
   :map forge-pullreq-mode-map
   :n "o" (cmd! (forge-browse-pullreq (forge-current-pullreq)))
   :n "<return>" #'+forge/visit-thing)
  (advice-add 'ghub--ident :override #'+ghub/ident)
  (advice-add 'ghub--token :around #'+ghub/token-from-gh))

;;; Ediff

(defun +ediff-bind-keys-h ()
  "Bind the merge keys in `ediff-mode-map'."
  (map!
   :map ediff-mode-map
   :n "u" #'ediff-restore-diff-in-merge-buffer
   :n "c" #'+ediff-combine-buffers-to-C))

(add-hook 'ediff-keymap-setup-hook #'+ediff-bind-keys-h)
