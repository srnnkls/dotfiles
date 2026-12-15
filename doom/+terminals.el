;;; +terminals.el -*- lexical-binding: t; -*-

;;; Shells and REPLs

(map! :map comint-mode-map
      :g "s-'" #'+select-previous-window
      :g "C-r" #'isearch-backward
      :n "C-p" #'comint-previous-input
      :n "C-n" #'comint-next-input
      :i "C-k" #'kill-line)

(map! :after comint
      :map comint-mode-map
      :i "C-r" #'+comint/consult-history)

(after! esh-mode
  (map! :map eshell-mode-map
        :niv "C-r" #'+eshell/search-history
        :i "C-k" #'kill-line))

(map! :leader (:prefix "o" :desc "Vterm popup" "v" #'+vterm/toggle))

(after! vterm
  (map! :map vterm-mode-map
        :i "C-SPC" #'vterm--self-insert
        :i "C-h" #'vterm-send-backspace))

;;; Fonts

(defun +terminal-setup-fonts-h ()
  "Draw the symbols agent UIs use from MesloLGS NF and emoji from Apple Color Emoji."
  (dolist (range '((#x2300 . #x23FF)   ; Misc Technical (⏺)
                   (#x25A0 . #x25FF))) ; Geometric Shapes (●)
    (set-fontset-font t range (font-spec :family "MesloLGS NF") nil))
  ;; Box drawing with rounded corners and Monaco's ascent and descent, so
  ;; ghostel never scales a border row below the 16px row height.
  (set-fontset-font t '(#x2500 . #x257F) (font-spec :family "Fira Code") nil)
  (dolist (range '((#x1F300 . #x1F5FF)   ; Misc Symbols and Pictographs
                   (#x1F600 . #x1F64F)   ; Emoticons
                   (#x1F680 . #x1F6FF)   ; Transport and Map
                   (#x1F900 . #x1F9FF)   ; Supplemental Symbols
                   (#x1FA00 . #x1FAFF))) ; Extended
    (set-fontset-font t range (font-spec :family "Apple Color Emoji") nil 'prepend)))

(add-hook 'after-setting-font-hook #'+terminal-setup-fonts-h)
(+terminal-setup-fonts-h)

;;; Ghostel

(load! "lisp/+ghostel")
(load! "lisp/+lag")

(map! :leader
      (:prefix-map ("e" . "terminal")
       :desc "Switch term"        "e" #'+ghostel/switch-term
       :desc "Toggle term popup"  "t" #'+ghostel/toggle-term
       :desc "New term"           "n" #'+ghostel/new
       :desc "Term here"          "h" #'+ghostel/term-here
       :desc "Term in project"    "p" #'+ghostel/start-in-project
       :desc "Ghostel buffers"    "b" #'+ghostel/switch-workspace-buffer
       :desc "All ghostel buffers" "B" #'+ghostel/switch-buffer-global)
      (:prefix "o"
       :desc "Toggle ghostel popup" "t" #'+ghostel/toggle-term
       :desc "Open ghostel here"    "T" #'+ghostel/term-here))

(defconst +agent-window-slot 1
  "Side-window slot every agent terminal shares.
One workspace shows one of them at a time, next to the window you work in.")

(use-package! ghostel
  :commands (ghostel ghostel-project)
  :init
  ;; Outside the straight tree, which `doom sync' rebuilds under a loaded module.
  (setq ghostel-module-directory (file-name-concat doom-data-dir "ghostel/")
        ghostel-max-scrollback (* 50 1024 1024))
  (map! :g "s-t" #'+ghostel/toggle-term
        :g "s-g" #'+ghostel/toggle-term
        :g "s-e" #'+ghostel/toggle-term
        :g "s-G" #'+ghostel/new)
  :config
  (add-hook 'ghostel-mode-hook #'+terminal-setup-fonts-h)
  ;; After the render and before the anchor, which measures the drawn rows.
  (advice-add 'ghostel--redraw :after #'+ghostel-glyph-natural-size-a
              '((depth . -10)))
  (advice-add 'ghostel--redraw :after #'+ghostel-cap-glyph-height-a)
  (advice-add 'ghostel--redraw :after #'+ghostel-substitute-glyphs-a)
  (advice-add 'ghostel--open-link :around #'+ghostel-open-link-in-work-window-a)
  ;; Unforwarded, C-g stays `keyboard-quit'; Claude Code binds ^G to its external editor.
  (setopt ghostel-keymap-exceptions (cons "C-g" ghostel-keymap-exceptions))
  ;; Evil state drives read-only mode; a stray C-g or RET in normal state must not leave it.
  (setopt ghostel-readonly-fast-exit nil
          ghostel-readonly-default-mode 'emacs))

(after! evil-ghostel
  (setq evil-ghostel-escape 'evil)
  (load! "lisp/+evil-ghostel")
  (map! :map evil-ghostel-mode-map
        "C-c <escape>" #'+ghostel/escape-other
        :n [escape] #'+ghostel/escape-to-terminal
        :ni "C-t" #'memex-herdr-open-agent-session
        "C-c C-y" #'ghostel-copy-mode
        :i "C-h" (cmd! (ghostel-send-key "backspace"))
        :i "C-b" #'+herdr/send-ctrl-b
        :i "S-<return>" (cmd! (ghostel-paste-string "\n"))
        :i "C-<return>" (cmd! (ghostel-send-key "return" "ctrl"))))

;;; Cooked

(use-package! cooked
  :commands (cooked cooked-other-window cooked-project cooked-here)
  :init
  (set-popup-rule! "^\\*cooked-popup" :quit nil :ttl nil :side 'right :width 120
    :slot +agent-window-slot)
  (map! :leader
        (:prefix "o"
         :desc "Cooked popup"      "c" #'+cooked/toggle
         :desc "Cooked here"       "C" #'+cooked/here))
  :config
  ;; straight loads a real .elc from its build tree, so cooked's truename walk
  ;; stops short of the clone holding Cargo.toml, terminfo/ and shell-integration/.
  (setq cooked--source-directory
        (file-name-concat doom-local-dir "straight/repos/cooked/lisp/"))
  (require 'cooked-project)
  (require 'cooked-shell-completion)
  (require 'cooked-file-link)
  (require 'cooked-command-decorations)
  (after! evil (require 'cooked-evil))
  (add-hook 'cooked-mode-hook #'+terminal-setup-fonts-h))
