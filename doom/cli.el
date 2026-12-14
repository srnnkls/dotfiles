;;; cli.el -*- lexical-binding: t; -*-

(with-eval-after-load 'doom-cli-env
  (add-to-list 'doom-env-deny "^CLAUDE")
  (add-to-list 'doom-env-deny "^ANTHROPIC"))

(defun +straight-rebuild-local-checkouts-a (fn recipe &rest args)
  "Rebuild a `:local-repo' checkout on every sync, which Doom's
disabled `straight-check-for-modifications' otherwise never does."
  (let ((repo (plist-get recipe :local-repo)))
    (or (and (stringp repo) (file-name-absolute-p repo))
        (apply fn recipe args))))

(with-eval-after-load 'straight
  (advice-add 'straight--package-might-be-modified-p
              :around #'+straight-rebuild-local-checkouts-a))
