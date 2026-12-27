;;; packages.el -*- no-byte-compile: t; -*-

;; transient 0.13 also needs llama, which Doom leaves to transient's own recipe,
;; too late for packages that `require' transient from their autoloads.
(package! llama)

(package! academic-phrases)
(package! cue-mode)
(package! org-ref)
(package! powerthesaurus)
(package! drag-stuff)

(package! lsp-rescript)
(package! rescript-mode)

(package! mise :recipe (:host github :repo "srnnkls/mise.el" :branch "env-sync")
  :pin "4cd45df751b4f9edeefa6a283ce5b9ab3edbbeba")

(package! copilot)

(unpin! lsp-mode)

(package! auth-source-1password)

(package! org-modern-indent
  :recipe (:host github :repo "jdtsmith/org-modern-indent"))

(package! ob-swift)

(package! inline-diff :recipe (:host nil :repo "https://code.tecosaur.net/tec/inline-diff.git"))

(package! gptel)

(package! ghostel
  :recipe (:host github :repo "srnnkls/ghostel" :branch "srnnkls"
           :files (:defaults "etc" "src" "vendor"
                   "build.zig" "build.zig.zon" "symbols.map"))
  :pin "cd573fdb2bfc06fe16b897c4bace2daccee3cb63")

(package! evil-ghostel
  :recipe (:host github :repo "srnnkls/ghostel" :branch "srnnkls"
           :files ("extensions/evil-ghostel/*.el"))
  :pin "cd573fdb2bfc06fe16b897c4bace2daccee3cb63")

(package! cooked
  :recipe (:host github :repo "vodik/cooked"
           :files ("lisp/*.el"))
  :pin "dd8e9fcc3c09d85d9dd598682dbe6390bd138262")

(package! gptel-magit
  :recipe (:host github :repo "srnnkls/gptel-magit"))

(package! rego-mode)

(package! pkl-mode)

(package! nickel-ts-mode :recipe (:host github :repo "mboes/nickel-ts-mode")
  :pin "d356e73cf082a909f17f875048d03cff6217aeac")

(package! agent-shell)

(package! code-review :disable t)

(package! limen :recipe (:host github :repo "srnnkls/limen")
  :pin "8f0db7c3ebdcda4d05d3e44603ebe399a1a59340")
(package! scholia :recipe (:host github :repo "srnnkls/scholia")
  :pin "ed1580d3524530b642ff956b9f8867454d523d07")
(package! herdr :recipe (:host github :repo "srnnkls/herdr.el" :files (:defaults "bin"))
  :pin "4fda3cfba9eacc48c4906100e953ef41993c02cb")
(package! cera :recipe (:host github :repo "srnnkls/cera")
  :pin "1d3efb601c10440e16b673b9a1e934e394c6dd13")
(package! lectio :recipe (:host github :repo "srnnkls/lectio")
  :pin "f51e16983121f32414b5893f6b43dd59d35db07b")
(package! memex :recipe (:host github :repo "srnnkls/memex.el")
  :pin "2ddab2855f3a4c843d46b5931ac9e344112b9a02")

(package! ultra-scroll
  :pin "8aa8e7496b06fd7c3585fcae8275300a77e57730")

(load (expand-file-name "packages.local.el" doom-user-dir) t t)
