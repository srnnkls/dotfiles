(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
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
     (git-commit-major-mode . git-commit-elisp-text-mode))))
