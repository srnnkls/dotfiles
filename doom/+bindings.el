;;; +bindings.el -*- lexical-binding: t; -*-

;;; macOS input

;; emacs-mac passes Option to macOS only when nil; Doom's `none' is the NS spelling.
(setq mac-right-option-modifier nil)
(setq mac-pass-command-to-system nil)

;;; Global keys

(map! (:leader
       (:prefix "w"
        :n "C" #'ace-delete-window
        :n "U" #'winner-redo))
      :i "C-h" #'evil-delete-backward-char-and-join
      :i "M-u" (cmd! (+mac-dead-key ?¨ #x0308))
      :i "M-s" (cmd! (insert ?ß))
      :i "M--" (cmd! (insert ?–))
      :i "M-_" (cmd! (insert ?—))
      :i "C-k" #'kill-line
      :g "C-:" #'evil-insert-digraph
      :i "C-d" #'evil-delete-char
      :i "C-f" #'forward-char
      :i "C-b" #'backward-char
      :i "C-?" #'help-command
      :niv "C-S-SPC" (cmd! (push-mark))
      :niv "M-J" #'drag-stuff-down
      :niv "M-K" #'drag-stuff-up
      :niv "M-h" #'backward-sexp
      :niv "M-l" #'forward-sexp
      :niv "M-j" #'down-list
      :niv "M-k" #'backward-up-list
      :nv "DEL" (cmd! (evil-previous-line) (evil-end-of-line))
      :n "U" #'undo-fu-only-redo
      :nv [C-i] #'better-jumper-jump-forward
      :nv "C-o" #'better-jumper-jump-backward
      :nv "C-/" #'avy-goto-char-timer
      :nv "C-s" #'avy-goto-char-2
      :nv "C-'" #'vertico-repeat
      :nv "C-;" #'avy-resume)

(map!
 :g "C-s-q" #'+macos/lock-screen
 :nivg "s-<return>" #'+embark-act-mru
 :nivg "s-S-<return>" #'embark-act
 :nivg [C-return] #'+embark-act-mru
 :nivg [C-S-return] #'embark-act
 :nivg [C-M-return] #'embark-act
 :nivg "s-M-<return>" #'+embark-act-mru-reset
 :nivg "s-<mouse-1>" #'+embark-act-at-mouse
 :nivg "s-S-<mouse-1>" #'browse-url-at-mouse
 :g "s-=" #'doom/increase-font-size
 :g "s--" #'doom/decrease-font-size
 :gv "s-x"  #'execute-extended-command
 :g "s-z"   #'eval-expression
 :g "s-`"   #'+popup/toggle
 :g "M-;"   #'+emacs-lisp/open-repl
 :g "s-/"   #'consult-line
 :g "s-f"   #'+window/toggle-full-frame
 :g "s-o"   #'+vertico/jump-list
 :g "s-p"   #'consult-yank-pop
 :g "s-h"   #'+window/move-divider-left
 :g "s-l"   #'+window/move-divider-right
 :g "s-L"   #'+popup/reset-widths
 :g "s-;"   #'ace-window
 :g "C-S-f" #'+scroll-other-window-page-down
 :g "C-S-b" #'+scroll-other-window-page-up
 :g "C-S-d" #'+scroll-other-window-half-down
 :g "C-S-u" #'+scroll-other-window-half-up
 :g "s-j"   #'+select-next-window
 :g "s-k"   #'+select-previous-window
 :g "s-<backspace>" #'+fit-window-to-content
 :g "s-w"   #'ace-window
 (:when (modulep! :ui workspaces)
   :g "s-1"   (cmd! (+workspace/switch-to 0))
   :g "s-2"   (cmd! (+workspace/switch-to 1))
   :g "s-3"   (cmd! (+workspace/switch-to 2))
   :g "s-4"   (cmd! (+workspace/switch-to 3))
   :g "s-5"   (cmd! (+workspace/switch-to 4))
   :g "s-6"   (cmd! (+workspace/switch-to 5))
   :g "s-7"   (cmd! (+workspace/switch-to 6))
   :g "s-8"   (cmd! (+workspace/switch-to 7))
   :ng "s-9"  (cmd! (+workspace/switch-to 8))
   :g "s-0"   #'+workspace/switch-to-final
   :g "s-t"   #'+workspace/new
   :g "s-T"   #'+workspace/display
   :g "s-n"   #'+workspace/new-pinned-project
   :g "s-N"   #'+workspace/new
   :g "s-["   #'+workspace/switch-left
   :g "s-]"   #'+workspace/switch-right
   :g "s-{"   #'+workspace/swap-left
   :g "s-}"   #'+workspace/swap-right
   :n "C-t"   nil))

;;; Minibuffer and ex

(map! :map (evil-ex-search-keymap evil-ex-completion-map)
      "C-h" #'evil-delete-backward-char-and-join
      "C-d" #'evil-delete-char
      "C-k" #'kill-line)

(define-key! :keymaps +default-minibuffer-maps
  "C-h" #'delete-backward-char
  "C-?" #'help-command
  "C-k" #'kill-line
  "C-j" #'exit-minibuffer
  "C-p" #'previous-history-element
  "C-n" #'next-history-element)

(define-key!
  :keymaps (append +default-minibuffer-maps
                   (when (modulep! :editor evil +everywhere)
                     '(evil-ex-completion-map)))
  "C-r" #'consult-history)

;;; Leader

(map! :leader
      (:prefix "o"
       "p" #'dirvish-side))

(when (modulep! :os macos)
  (map! :leader
        (:prefix "o"
         "s" nil)))

;;; Evil

(after! evil-snipe
  (setq evil-snipe-scope 'visible))

(after! evil
  (evil-ex-define-cmd "t" "copy"))

(defmacro +evil-define-and-bind-text-object (key start-regex end-regex)
  "Bind KEY to inner and outer text objects delimited by START-REGEX and END-REGEX."
  (let ((inner-name (make-symbol "inner-name"))
        (outer-name (make-symbol "outer-name")))
    `(progn
       (evil-define-text-object ,inner-name (count &optional beg end type)
         (evil-select-paren ,start-regex ,end-regex beg end type count nil))
       (evil-define-text-object ,outer-name (count &optional beg end type)
         (evil-select-paren ,start-regex ,end-regex beg end type count t))
       (define-key evil-inner-text-objects-map ,key (quote ,inner-name))
       (define-key evil-outer-text-objects-map ,key (quote ,outer-name)))))

(+evil-define-and-bind-text-object "$" "\\$" "\\$")

(after! evil-mc
  (map! :map evil-mc-key-map
        :nv "C-n" nil
        :nv "C-p" nil))
