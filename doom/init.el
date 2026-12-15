;;; init.el -*- lexical-binding: t; -*-

(defadvice! straight-use-recipes-ignore-nongnu-elpa-a (fn recipe)
  :around #'straight-use-recipes
  (unless (eq 'nongnu-elpa (car recipe))
    (funcall fn recipe)))

(doom! :input
       ;;chinese
       ;;japanese
       ;;layout

       :completion
       ;; (company +childframe)
       (corfu
        +icons)
       ;;helm
       ;;ido
       (vertico
        ;; +fuzzy
        +icons
        ;; +prescient
        )

       :ui
       ;;deft
       doom
       dashboard
       doom-quit
       ;;fill-column
       hl-todo
       ;; hydra
       ;;indent-guides
       ligatures
       ;;minimap
       modeline
       ;;nav-flash
       ;;neotree
       ophints
       (popup +defaults)
       ;;tabs
       ;; treemacs
       ;;unicode
       (vc-gutter +pretty)
       ;;vi-tilde-fringe
       window-select
       workspaces
       ;;zen

       :editor
       (evil +everywhere)
       file-templates
       fold
       (format +onsave)
       ;; fmt
       ;;god
       ;;lispy
       multiple-cursors
       ;;objed
       ;;parinfer
       rotate-text
       snippets
       ;;word-wrap

       :emacs
       (dired
        +dirvish
        +icons)
       electric
       tramp
       ibuffer
       undo
       vc

       :term
       eshell
       ghostel
       ;; shell
       ;;term
       vterm

       :checkers
       syntax
       (spell
        +flyspell)
       grammar

       :tools
       ;;ansible
       biblio
       debugger
       direnv
       (docker +tree-sitter)
       editorconfig
       ;;ein
       (eval +overlay)
       lookup
       lsp
       (magit
        +forge)
       ;;make
       ;;pass
       pdf
       ;;prodigy
       ;;taskrunner
       ;;terraform
       tree-sitter
       ;;tmux
       ;;upload

       :os
       (:if (featurep :system 'macos) macos)
       tty

       :lang
       ;;agda
       (cc
        +lsp
        +tree-sitter)
       ;;clojure
       ;;common-lisp
       ;;coq
       ;;crystal
       ;;csharp
       data
       ;;(dart +flutter)
       ;;elixir
       ;;elm
       emacs-lisp
       ;;erlang
       ;;ess
       ;;faust
       ;;fsharp
       ;;fstar
       ;;gdscript
       (go +lsp +tree-sitter)
       (graphql
        +lsp
        +tree-sitter)
       ;;(haskell +dante)
       ;;hy
       ;;idris
       (json
        +lsp
        +tree-sitter)
       ;;(java +meghanada)
       (javascript
        +lsp
        +tree-sitter)
       ;;julia
       ;;kotlin
       latex
       ;;lean
       ;;factor
       ;;ledger
       (lua +tree-sitter)
       (markdown +tree-sitter)
       ;;nim
       ;;nix
       ;;ocaml
       (ocaml +lsp)
       (org
        +pretty
        +dragndrop
        ;; +hugo
        +roam
        +jupyter
        +pandoc
        +present)
       ;;php
       ;;plantuml
       ;;purescript
       (python
        ;; +poetry
        +tree-sitter
        +lsp
        +pyright)
       ;;qt
       ;;racket
       ;;raku
       ;;rest
       rst
       ;;(ruby +rails)
       (rust
	+lsp
	+tree-sitter)
       ;;scala
       ;;scheme
       (sh
        +lsp)
       ;;sml
       ;;solidity
       (swift
        +lsp
        +tree-sitter)
       ;;terra
       (web +lsp +tree-sitter)
       (yaml +tree-sitter)
       (zig +lsp +tree-sitter)

       :email
       ;;(mu4e +gmail)
       ;;notmuch
       ;;(wanderlust +gmail)

       :app
       calendar
       ;;irc
       ;;(rss +org)
       ;;twitter

       :config
       ;;literate
       (default +bindings +smartparens))
