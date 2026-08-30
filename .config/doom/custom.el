(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(custom-safe-themes
   '("7a994c16aa550678846e82edc8c9d6a7d39cc6564baaaacc305a3fdc0bd8725f"
     "9efb2d10bfb38fe7cd4586afb3e644d082cbcdb7435f3d1e8dd9413cbe5e61fc"
     "99ea831ca79a916f1bd789de366b639d09811501e8c092c85b2cb7d697777f93"
     "79278310dd6cacf2d2f491063c4ab8b129fee2a498e4c25912ddaa6c3c5b621e"
     "2f1518e906a8b60fac943d02ad415f1d8b3933a5a7f75e307e6e9a26ef5bf570" default))
 '(magit-todos-insert-after '(bottom) nil nil "Changed by setter of obsolete option `magit-todos-insert-at'")
 '(org-agenda-files '("/Users/srnnkls/org/roam/daily/2023-10.org"))
 '(safe-local-variable-values
   '((lsp-typescript-tsdk . "node_modules/typescript/lib")
     (eval setq-local lsp-clients-typescript-plugins
      (let ((root (project-root (project-current))))
        (when root
          (vector
           (list :name "@effect/language-service" :location
                 (expand-file-name "node_modules/@effect/language-service" root))))))
     (apheleia-formatter isort black) (format-all-formatters "Python" nil)
     (format-all-formatters "Python")
     (git-commit-major-mode . git-commit-elisp-text-mode)))
 '(undo-fu-mode t)
 '(warning-suppress-types '((transient) (transient) (defvaralias)))
 '(web-mode-css-indent-offset 2))
(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(ts-fold-replacement-face ((t (:foreground unspecified :box nil :inherit font-lock-comment-face :weight light)))))
