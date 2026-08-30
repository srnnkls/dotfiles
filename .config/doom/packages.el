                                        ; -*- no-byte-compile: t; -*-
;;; ~/.doom.d/packages.el

;; cond-let is required by transient but only available in Emacs 31+
;; This provides a backport for Emacs 30
(package! cond-let)

;; transient 0.13 also needs llama, which Doom leaves to transient's own recipe,
;; too late for packages that `require' transient from their autoloads.
(package! llama)

(package! academic-phrases :recipe (:host github :repo "nashamri/academic-phrases"))
(package! company-quickhelp :recipe (:host github :repo "expez/company-quickhelp"))
(package! dap-mode :recipe (:host github :repo "emacs-lsp/dap-mode"))
(package! imenu-anywhere)
(package! ivy-avy)
(package! org-ref :recipe (:host github :repo "jkitchin/org-ref"))
(package! ivy-omni-org :recipe (:host github :repo "akirak/ivy-omni-org"))
(package! counsel-org-clock :recipe (:host github :repo "akirak/counsel-org-clock"))
(package! ox-ipynb :recipe (:host github :repo "srnnkls/ox-ipynb"))
(package! ob-mermaid :recipe (:host github :repo "arnm/ob-mermaid"))
(package! persistent-overlays :recipe (:host github :repo "srnnkls/Emacs-Persistent-Overlays"))
;; (package! poly-markdown :recipe (:host github :repo "polymode/poly-markdown"))
;; (package! poly-org :recipe (:host github :repo "polymode/poly-org"))
;; (package! polymode :recipe (:host github :repo "polymode/polymode"))
(package! powerthesaurus :recipe (:host github :repo "SavchenkoValeriy/emacs-powerthesaurus"))
(package! python-docstring-mode :recipe (:host github :repo "glyph/python-docstring-mode"))
(package! eshell-up :recipe (:host github :repo "peterwvj/eshell-up"))
(package! swiper :recipe (:host github :repo "abo-abo/swiper"))
;; (package! targets :recipe (:host github :repo "noctuid/targets.el"))
(package! chezmoi :recipe (:host github :repo "tuh8888/chezmoi.el"
                           :files (:defaults "extensions/*.el")))

(package! code-cells :recipe (:host github :repo "srnnkls/code-cells.el"))
(package! zmq)
(package! sqlformat :recipe (:host github :repo "purcell/sqlformat"))
;; (package! emacs-gitlab :recipe (:host github :repo "nlamirault/emacs-gitlab"))
(package! drag-stuff :recipe (:host github :repo "rejeep/drag-stuff.el"))

(package! lsp-rescript)
(package! rescript-mode)

(package! mise :recipe (:host github :repo "liuyinz/mise.el"))

(package! copilot
  :recipe (:host github :repo "zerolfx/copilot.el" :files ("*.el")))

(unpin! lsp-mode)

(package! auth-source-1password
  :recipe (:host github :repo "dlobraico/auth-source-1password" :files ("*.el")))

(package! org-modern
  :recipe (:host github :repo "minad/org-modern"))

(package! org-modern-indent
  :recipe (:host github :repo "jdtsmith/org-modern-indent"))

(package! org-bullets
  :recipe (:host github :repo "sabof/org-bullets"))

(package! org-pandoc-import
  :recipe (:host github
           :repo "tecosaur/org-pandoc-import"
           :files ("*.el" "filters" "preprocessors")))

(package! ob-swift
  :recipe (:host github :repo "zweifisch/ob-swift"))

(package! repeat-help
  :recipe (:host github :repo "karthink/repeat-help"))

(package! corfu-terminal
  :recipe (:host nil :repo "https://codeberg.org/akib/emacs-corfu-terminal.git"))

(package! eat
  :recipe (:host nil :repo "https://codeberg.org/akib/emacs-eat.git"))

(package! popon
  :recipe (:host nil :repo "https://codeberg.org/akib/emacs-popon.git"))

;; (package! forge :recipe (:host github :repo "magit/forge"))
;; (package! ghub :recipe (:host github :repo "magit/ghub"))

(package! inline-diff :recipe (:host nil :repo "https://code.tecosaur.net/tec/inline-diff.git"))

(package! gptel
  :recipe (:host github :repo "karthink/gptel"))

(package! gptel-quick
  :recipe (:host github :repo "karthink/gptel-quick"))

(package! minuet
  :recipe (:host github :repo "milanglacier/minuet-ai.el"))

(package! simple-httpd
  :recipe (:host github :repo "skeeto/emacs-web-server"
           :files ("simple-httpd.el")
           :local-repo "simple-httpd"))

(package! web-server
  :recipe (:host github :repo "eschulte/emacs-web-server"))

(package! web-server)
(package! claude-code-ide
  :recipe (:host github :repo "manzaltu/claude-code-ide.el"))

(package! ghostel
  :recipe (:host github :repo "dakra/ghostel"
           :files (:defaults "etc" "src" "vendor"
                   "build.zig" "build.zig.zon" "symbols.map"))
  :pin "dd72e1f4ae891345a1f76ed98c5cbd71c18e808e")

(package! evil-ghostel
  :recipe (:host github :repo "dakra/ghostel"
           :files ("extensions/evil-ghostel/*.el"))
  :pin "dd72e1f4ae891345a1f76ed98c5cbd71c18e808e")

(package! gptel-magit
  :recipe (:host github :repo "srnnkls/gptel-magit"))

(package! tidal)

(package! rego-mode :recipe (:host github :repo "psibi/rego-mode"))

(package! shell-maker)
(package! acp)
(package! agent-shell)


(package! annotate :recipe (:host github :repo "bastibe/annotate.el"))

;;; Examples:
;; (package! another-package :recipe (:fetcher github :repo "username/repo"))
;; (package! builtin-package :disable t)
;; (package! org :recipe (:commit "1b3cc4e4631a07c41632040439b73c1938714308"))
;; (package! pdf-tools)
;; (package! some-package)
