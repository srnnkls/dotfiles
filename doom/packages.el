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
  :pin "56c8b81b05a656f12e3587031fc4bdf0c7b32bdb")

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
  :pin "fe5f4d9974ca73f6286ab20c357af6436f94cc6e")
(package! scholia :recipe (:host github :repo "srnnkls/scholia")
  :pin "de532f11c64f9f7e1ad0e27d09761190328986f0")
(package! herdr :recipe (:host github :repo "srnnkls/herdr.el" :files (:defaults "bin"))
  :pin "75386fa9210394e311e7d56b70bc3f2c0cc87475")
(package! cera :recipe (:host github :repo "srnnkls/cera")
  :pin "daa7bc72d8848cfdde5949fcfdb646cad2698d2e")
(package! lectio :recipe (:host github :repo "srnnkls/lectio")
  :pin "f51e16983121f32414b5893f6b43dd59d35db07b")
(package! memex :recipe (:host github :repo "srnnkls/memex.el")
  :pin "15380d3f172be0c515eba45f3773e61a074048b1")

(package! ultra-scroll
  :pin "8aa8e7496b06fd7c3585fcae8275300a77e57730")

(load (expand-file-name "packages.local.el" doom-user-dir) t t)
