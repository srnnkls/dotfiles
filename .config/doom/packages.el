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
(package! cue-mode)
(package! imenu-anywhere)
(package! org-ref :recipe (:host github :repo "jkitchin/org-ref"))
(package! ox-ipynb :recipe (:host github :repo "srnnkls/ox-ipynb"))
(package! ob-mermaid :recipe (:host github :repo "arnm/ob-mermaid"))
(package! persistent-overlays :recipe (:host github :repo "srnnkls/Emacs-Persistent-Overlays"))
;; (package! poly-markdown :recipe (:host github :repo "polymode/poly-markdown"))
;; (package! poly-org :recipe (:host github :repo "polymode/poly-org"))
;; (package! polymode :recipe (:host github :repo "polymode/polymode"))
(package! powerthesaurus :recipe (:host github :repo "SavchenkoValeriy/emacs-powerthesaurus"))
(package! python-docstring-mode :recipe (:host github :repo "glyph/python-docstring-mode"))
(package! eshell-up :recipe (:host github :repo "peterwvj/eshell-up"))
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

(package! mise :recipe (:host github :repo "srnnkls/mise.el" :branch "env-sync")
  :pin "56c8b81b05a656f12e3587031fc4bdf0c7b32bdb")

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

(package! ghostel
  :recipe (:host github :repo "srnnkls/ghostel" :branch "srnnkls"
           :files (:defaults "etc" "src" "vendor"
                   "build.zig" "build.zig.zon" "symbols.map"))
  :pin "8138d12de553e7540944bfda23e7fa0d4d9679f6")

(package! evil-ghostel
  :recipe (:host github :repo "srnnkls/ghostel" :branch "srnnkls"
           :files ("extensions/evil-ghostel/*.el"))
  :pin "8138d12de553e7540944bfda23e7fa0d4d9679f6")

(package! cooked
  :recipe (:host github :repo "vodik/cooked"
           :files ("lisp/*.el"))
  :pin "dd8e9fcc3c09d85d9dd598682dbe6390bd138262")

(package! gptel-magit
  :recipe (:host github :repo "srnnkls/gptel-magit"))

(package! tidal)

(package! rego-mode :recipe (:host github :repo "psibi/rego-mode"))

(package! pkl-mode :recipe (:host github :repo "sin-ack/pkl-mode"))

(package! nickel-ts-mode :recipe (:host github :repo "mboes/nickel-ts-mode")
  :pin "d356e73cf082a909f17f875048d03cff6217aeac")

(package! shell-maker)
(package! acp)
(package! agent-shell)

(package! code-review :disable t)



;;; Examples:
;; (package! another-package :recipe (:fetcher github :repo "username/repo"))
;; (package! builtin-package :disable t)
;; (package! org :recipe (:commit "1b3cc4e4631a07c41632040439b73c1938714308"))
;; (package! pdf-tools)
;; (package! some-package)

(package! limen :recipe (:host github :repo "srnnkls/limen")
  :pin "1dbe1081919abc45a3482ca1b177544dc3aa8b67")
(package! scholia :recipe (:host github :repo "srnnkls/scholia")
  :pin "bb5d4fd637917a39ba4b923dd3f422225e6ce4f2")
(package! herdr :recipe (:host github :repo "srnnkls/herdr.el" :files (:defaults "bin"))
  :pin "1940bfb56c8608716fc22d7871261d7927054050")
(package! cera :recipe (:host github :repo "srnnkls/cera")
  :pin "da1cdd04547c4cda5e57dee6036a258efceb8eb5")
(package! lectio :recipe (:host github :repo "srnnkls/lectio")
  :pin "f51e16983121f32414b5893f6b43dd59d35db07b")
(package! memex :recipe (:host github :repo "srnnkls/memex.el")
  :pin "a03e8fbe94de157883f4ef3439e7e894afad19af")

(package! ultra-scroll :recipe (:host github :repo "jdtsmith/ultra-scroll")
  :pin "8aa8e7496b06fd7c3585fcae8275300a77e57730")

(load (expand-file-name "packages.local.el" doom-user-dir) t t)
