;;; +languages.el -*- lexical-binding: t; -*-

;;; Jupyter

(use-package! jupyter-repl
  :defer t
  :config
  (setq jupyter-repl-echo-eval-p t)
  (set-popup-rule! "^\\*jupyter-repl" :quit nil :ttl nil :side 'right :width 100 :slot 1 :modeline t)
  (set-popup-rule! "^\\*jupyter-kernels" :select t :side 'right :width 121 :slot 1)
  (after! savehist
    (add-to-list 'savehist-additional-variables 'jupyter-server-kernel-names))

  (map! :map jupyter-repl-mode-map
        :g "s-'" #'+select-previous-window
        :niv "C-r" #'+jupyter/search-repl-history
        :n "C-p" #'jupyter-repl-history-previous
        :n "C-n" #'jupyter-repl-history-next
        :i "M-p" #'jupyter-repl-history-previous-matching
        :i "M-n" #'jupyter-repl-history-next-matching
        :i "C-p" #'+jupyter/dabbrev-or-history-previous
        :i "C-n" #'+jupyter/dabbrev-or-history-next
        :i "C-k" #'jupyter-repl-clear-input
        :map jupyter-server-kernel-list-mode-map
        :n "r" #'jupyter-server-kernel-list-name-kernel
        :n "R" #'jupyter-server-kernel-list-do-restart
        :n "x" #'jupyter-server-kernel-list-do-shutdown
        :map python-mode-map
        :g "s-'" #'jupyter-repl-pop-to-buffer))

(use-package! ob-jupyter
  :defer t
  :config
  (setq org-babel-default-header-args:jupyter-python '((:session . "py")))
  (org-babel-jupyter-override-src-block "python"))

(map! :leader
      (:prefix-map ("j" . "jupyter")
       :desc "Run repl" "r" #'jupyter-run-repl
       :desc "Associate buffer" "a" #'jupyter-repl-associate-buffer
       :desc "Connect to server kernel" "c" #'jupyter-connect-server-repl
       :desc "Open kernel list" "k" #'jupyter-server-list-kernels))

(map! :leader
      (:prefix "j"
       :desc "Switch to repl" "j" #'+complete/jupyter-repl))

(defun +jupyter-server-kernel-list-new-repl ()
  "Connect a REPL to the kernel corresponding to the current entry."
  (interactive)
  (when-let* ((id (tabulated-list-get-id)))
    (let* ((repl-name (jupyter-server-kernel-name jupyter-current-server id))
           (jupyter-current-client
            (jupyter-connect-server-repl jupyter-current-server id repl-name)))
      (revert-buffer)
      (jupyter-repl-pop-to-buffer))))

(advice-add 'jupyter-server-kernel-list-new-repl
            :override #'+jupyter-server-kernel-list-new-repl)

;;; Go

(add-hook! '(go-mode-hook go-ts-mode-hook) #'subword-mode)

;;; Rego (OPA)

(after! rego-mode
  (set-docsets! 'rego-mode "Open Policy Agent"))

(after! lsp-mode
  (add-to-list 'lsp-language-id-configuration '(rego-mode . "rego"))
  (lsp-register-client
   (make-lsp-client
    :new-connection (lsp-stdio-connection '("regal" "language-server"))
    :activation-fn (lsp-activate-on "rego")
    :server-id 'regal)))

(add-hook 'rego-mode-hook #'lsp-deferred)

(after! apheleia
  (setf (alist-get 'opa apheleia-formatters) '("opa" "fmt"))
  (setf (alist-get 'rego-mode apheleia-mode-alist) '(opa)))

;;; CUE

(use-package! cue-mode
  :defer t
  :init
  (after! projectile
    (add-to-list 'projectile-project-root-files "cue.mod"))
  :config
  (map! :localleader
        :map cue-mode-map
        "e" #'cue-eval-buffer
        "f" #'cue-reformat-buffer))

(after! lsp-mode
  (add-to-list 'lsp-language-id-configuration '(cue-mode . "cue"))
  (lsp-register-client
   (make-lsp-client
    :new-connection (lsp-stdio-connection '("cue" "lsp"))
    :activation-fn (lsp-activate-on "cue")
    :server-id 'cue-lsp)))

(add-hook 'cue-mode-hook #'lsp-deferred)

(after! apheleia
  (setf (alist-get 'cue apheleia-formatters) '("cue" "fmt" "-"))
  (setf (alist-get 'cue-mode apheleia-mode-alist) '(cue)))

;;; Pkl

(use-package! pkl-mode
  :mode ("\\.pkl\\'" "/PklProject\\'")
  :init
  (after! projectile
    (add-to-list 'projectile-project-root-files "PklProject")))

(after! lsp-mode
  (add-to-list 'lsp-language-id-configuration '(pkl-mode . "pkl"))
  (lsp-register-client
   (make-lsp-client
    :new-connection (lsp-stdio-connection '("pkl-lsp"))
    :activation-fn (lsp-activate-on "pkl")
    :server-id 'pkl-lsp)))

(add-hook 'pkl-mode-hook #'lsp-deferred)

(after! apheleia
  ;; `pkl format' exits 11 when it rewrites anything; stdout is still the result.
  (setf (alist-get 'pkl apheleia-formatters)
        '("sh" "-c" "pkl format \"$0\" || [ $? -eq 11 ]" input))
  (setf (alist-get 'pkl-mode apheleia-mode-alist) '(pkl)))

;;; Nickel

(after! nickel-ts-mode
  ;; The fork parses package imports (`import gens'), which `nls' and `nickel format' accept.
  (setf (alist-get 'nickel treesit-language-source-alist)
        '("https://github.com/srnnkls/tree-sitter-nickel" "import-forms" nil nil nil
          "c481266a9c0adaf08860501fbe74c275faf4b01c"))
  (define-advice nickel-ts-mode (:before (&rest _) ensure-grammar)
    (treesit-ensure-installed 'nickel)))

(after! lsp-mode
  (add-to-list 'lsp-language-id-configuration '(nickel-ts-mode . "nickel"))
  (lsp-register-client
   (make-lsp-client
    :new-connection (lsp-stdio-connection '("nls"))
    :activation-fn (lsp-activate-on "nickel")
    :server-id 'nls)))

(add-hook 'nickel-ts-mode-hook #'lsp-deferred)

;;; gens

(defun +gens-file-p (file)
  "Whether `gens lsp' serves FILE: a Nickel file of a gens project or of gens's
store of registries, or a file a project's last sync wrote."
  (when-let* ((file (and file (expand-file-name file))))
    (or (and (string-suffix-p ".ncl" file)
             (string-match-p "/gens/sources/[0-9a-f]\\{40\\}/" file))
        (when-let* ((root (locate-dominating-file file ".gens/state.ncl")))
          (or (string-suffix-p ".ncl" file)
              (with-temp-buffer
                (insert-file-contents (expand-file-name ".gens/state.ncl" root))
                (re-search-forward
                 (format "^  \\(%s\\|%s\\) = {"
                         (regexp-quote (prin1-to-string (file-relative-name file root)))
                         (regexp-quote (file-relative-name file root)))
                 nil t)))))))

(after! lsp-mode
  (lsp-register-client
   (make-lsp-client
    :new-connection (lsp-stdio-connection '("gens" "lsp"))
    :activation-fn (lambda (file _mode) (+gens-file-p file))
    :add-on? t
    :server-id 'gens)))

(defun +gens-lsp-h ()
  "Start lsp in a file gens writes, where `gens lsp' serves it."
  (when (+gens-file-p buffer-file-name)
    (lsp-deferred)))

(add-hook 'find-file-hook #'+gens-lsp-h)

(after! apheleia
  (setf (alist-get 'nickel apheleia-formatters) '("nickel" "format"))
  (setf (alist-get 'nickel-ts-mode apheleia-mode-alist) '(nickel)))

;;; Python

;; A formatter chain, which `set-formatter!' cannot assign.
(after! apheleia
  (dolist (mode '(python-mode python-ts-mode))
    (setf (alist-get mode apheleia-mode-alist) '(ruff ruff-isort))))

;;; JavaScript, TypeScript, JSON

(set-formatter! 'biome '("biome" "format" "--stdin-file-path" filepath)
  :modes '(js-mode js-ts-mode typescript-mode typescript-ts-mode tsx-ts-mode
           json-mode json-ts-mode jsonc-mode))

(add-to-list 'auto-mode-alist '("\\.html?\\'" . html-mode))

;;; Flycheck

(set-popup-rule! "^\\*Flycheck" :select t :side 'right :width 120 :slot 1)

(after! flycheck
  (setq-default flycheck-disabled-checkers '(python-pylint)))

;; Chain flycheck checkers after lsp, after yyoncho:
;; https://github.com/flycheck/flycheck/issues/1762#issuecomment-750458442
(defvar-local +flycheck-local-cache nil
  "Checker properties of this buffer, by checker, that override the checker's own.")

(defun +flycheck-checker-get-a (fn checker property)
  "Return CHECKER's PROPERTY from `+flycheck-local-cache', else from FN."
  (or (alist-get property (alist-get checker +flycheck-local-cache))
      (funcall fn checker property)))

(advice-add 'flycheck-checker-get :around #'+flycheck-checker-get-a)

(defun +flycheck-chain-golangci-lint-h ()
  "Run golangci-lint after the lsp checker in a Go buffer."
  (when (derived-mode-p 'go-mode)
    (setq +flycheck-local-cache '((lsp . ((next-checkers . (golangci-lint))))))))

(add-hook 'lsp-managed-mode-hook #'+flycheck-chain-golangci-lint-h)

;;; ReScript

(defcustom lsp-rescript-incremental-typechecking t
  "Whether to enable incremental typechecking in rescript-mode buffers."
  :group 'lsp-rescript
  :risky t
  :type 'boolean)

(after! lsp-mode
  (lsp-register-custom-settings
   '(("rescript.settings.incrementalTypechecking.enabled"
      lsp-rescript-incremental-typechecking))))

(after! rescript-mode
  (setq lsp-rescript-server-command
        '("/Users/srnnkls/.bun/bin/rescript-language-server" "--stdio"))
  (require 'lsp-rescript)
  (add-hook 'rescript-mode-hook #'lsp-deferred)
  (require 'lsp-ui)
  (add-hook 'rescript-mode-hook #'lsp-ui-doc-mode)
  (lsp-register-client
   (make-lsp-client
    :new-connection (lsp-stdio-connection (lambda () lsp-rescript-server-command))
    :major-modes '(rescript-mode)
    :notification-handlers (ht ("client/registerCapability" #'ignore)
                               ("rescript/compilationFinished" #'ignore))
    :request-handlers (ht("window/showMessageRequest"
                          #'lsp-rescript--handle-show-message-request))
    :initialized-fn (lambda (workspace)
                      (with-lsp-workspace workspace
                                          (lsp--set-configuration (lsp-configuration-section "rescript"))))
    :priority 1
    :language-id "rescript"
    :server-id 'rescript-vscode)))

;;; Web

(defvar +html-engines '("none" "django")
  "Web-mode engines whose HTML files prettier formats with its HTML parser.")

(set-formatter! 'prettier-html "prettier --parser html")

(defun +web-set-formatter-h ()
  "Format this web-mode buffer with prettier, as HTML for `+html-engines'."
  (if (and (equal web-mode-content-type "html")
           (member web-mode-engine +html-engines))
      (setq-local +format-with 'prettier-html)
    (setq-local +format-with 'prettier)))

(after! web-mode
  (setq web-mode-script-padding 0
        web-mode-code-indent-offset 2)
  (add-hook! 'web-mode-hook #'subword-mode
             #'+web-set-formatter-h))

;;; Format

(set-popup-rule! "^\\*format-all-errors*" :select nil :side 'bottom :height 15 :slot 1)

;;; LSP

;; Enable plist deserialization for lsp-booster (must be set before lsp-mode loads)
(setq lsp-use-plists t)

(defun +lsp-booster-json-parse-a (old-fn &rest args)
  "Read the bytecode emacs-lsp-booster sends, or parse JSON with OLD-FN and ARGS."
  (or
   (when (equal (following-char) ?#)
     (let ((bytecode (read (current-buffer))))
       (when (byte-code-function-p bytecode)
         (funcall bytecode))))
   (apply old-fn args)))

(defun +lsp-booster-final-command-a (old-fn cmd &optional test?)
  "Prepend emacs-lsp-booster to the server command OLD-FN resolves from CMD."
  (let ((orig-result (funcall old-fn cmd test?)))
    (if (and (not test?)
             (not (file-remote-p default-directory))
             lsp-use-plists
             (not (functionp 'json-rpc-connection))
             (executable-find "emacs-lsp-booster"))
        (progn
          (when-let* ((command-from-exec-path (executable-find (car orig-result))))
            (setcar orig-result command-from-exec-path))
          (message "Using emacs-lsp-booster for %s!" orig-result)
          (cons "emacs-lsp-booster" orig-result))
      orig-result)))

(after! lsp-mode
  (dolist (dir '("[/\\\\]\\.venv\\'" "[/\\\\]\\.worktrees\\'"))
    (push dir lsp-file-watch-ignored-directories))
  (setq lsp-signature-auto-activate t
        lsp-signature-render-documentation nil
        lsp-vetur-experimental-template-interpolation-service t)
  (lsp-register-custom-settings '(("vetur.validation.interpolation" nil nil)))

  (advice-add (if (progn (require 'json)
                         (fboundp 'json-parse-buffer))
                  'json-parse-buffer
                'json-read)
              :around
              #'+lsp-booster-json-parse-a)
  (advice-add 'lsp-resolve-final-command :around #'+lsp-booster-final-command-a))

;;; SQL

(set-popup-rule! "^\\*SQL:" :quit nil :ttl nil :side 'right :width 90 :slot 1)
