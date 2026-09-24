;;; config.el -*- lexical-binding: t; -*-
;;
;; Doom Emacs private configuration
;;
;; TABLE OF CONTENTS:
;; 1. UI & Appearance (fonts, themes, modeline)
;; 2. Evil & Keybindings
;; 3. Completion & Navigation (vertico, consult, embark)
;; 4. Development - General (LSP, tree-sitter, projectile)
;; 5. Development - Languages (Go, Python, Web, SQL)
;; 6. AI & Coding Assistance (gptel, copilot, claude-code)
;; 7. Org Mode (roam, ref, modern, jupyter)
;; 8. Terminal & Shell (eat, vterm, eshell)
;; 9. Utilities & Misc

;;; ============================================================================
;;; 1. UI & APPEARANCE
;;; ============================================================================

(setq doom-incremental-first-idle-timer 2.0
      treesit-auto-install-grammar 'always
      use-package-compute-statistics (getenv "DOOM_PROFILE_STARTUP"))

;; The 1px right fringe cannot draw the truncation arrow, so this glyph is used.
(unless standard-display-table
  (setq standard-display-table (make-display-table)))
(set-display-table-slot standard-display-table 0 ?…)

(add-to-list 'load-path (expand-file-name "~/projects/limen"))
(add-to-list 'load-path (expand-file-name "~/projects/tropos.el"))

(setq use-default-font-for-symbols nil)
(setq doom-font (font-spec :family "Liga Monaco" :size 12))

;; Collapse the minor-mode soup.
(setopt mode-line-collapse-minor-modes t)

;; Don't highlight irrelevant parens in strings/comments.
(setopt show-paren-not-in-comments-or-strings 'on-mismatch)

;; Avoid burning battery compiling Lisp.
(setopt native-comp-async-on-battery-power nil)

(after! shr
  (set-face-attribute 'shr-text nil :inherit 'default))

(defun set-unicode-meslo (&rest _)
  "Add MesloLGS NF as fallback for unicode (Nerd Font symbols)."
  (set-fontset-font t 'unicode "MesloLGS NF" nil 'prepend))

(after! doom-themes
  (setq doom-themes-enable-bold t
        doom-themes-enable-italic t)
  (set-unicode-meslo))

(custom-set-faces! '(nobreak-space :underline nil :inherit nil))

(defun +hl-line-sweep-stale-overlays (&rest _)
  "Delete hl-line overlays that no live window still owns.
Doom sets `global-hl-line-sticky-flag' to `window', which parks the overlay
in a window parameter.  Deleting the window drops the parameter and with it
the only reference, stranding the overlay in the buffer, where later edits
stretch it into a grey band across several lines.  The overlays a live window
still points at are the legitimate ones; everything else is garbage."
  (when global-hl-line-mode
    (let ((live (delq nil (mapcar (lambda (window)
                                    (window-parameter window 'hl-line-overlay))
                                  (window-list-1 nil nil t)))))
      (dolist (buffer (buffer-list))
        (with-current-buffer buffer
          (dolist (overlay (overlays-in (point-min) (point-max)))
            (when (and (memq (overlay-get overlay 'face)
                             '(hl-line hl-line-nonselected))
                       (not (memq overlay live)))
              (delete-overlay overlay))))))))

(defun +hl-line-drop-window-overlay (window)
  "Delete the hl-line overlay WINDOW parks in its `hl-line-overlay' parameter."
  (when-let* ((overlay (window-parameter window 'hl-line-overlay)))
    (delete-overlay overlay)
    (set-window-parameter window 'hl-line-overlay nil)))

(defun +hl-line-drop-window-overlays (windows)
  "Delete the hl-line overlay each of WINDOWS holds."
  (dolist (window windows)
    (+hl-line-drop-window-overlay window)))

(defadvice! +hl-line-drop-overlay-before-delete-a (&optional window &rest _)
  "Collect a window's hl-line overlay while the window still points at it."
  :before #'delete-window
  (+hl-line-drop-window-overlay (or window (selected-window))))

(defadvice! +hl-line-drop-overlays-before-delete-others-a (&optional window &rest _)
  "Collect hl-line overlays before `delete-other-windows' drops the windows.
It reaches `delete-other-windows-internal' directly rather than going through
`delete-window', so the advice there never sees these."
  :before #'delete-other-windows
  (+hl-line-drop-window-overlays
   (window-list (window-frame (or window (selected-window))))))

(defun +hl-line-drop-frame-overlays-h (frame)
  "Collect the hl-line overlays held by FRAME's windows."
  (+hl-line-drop-window-overlays (window-list frame)))

(add-hook 'delete-frame-functions #'+hl-line-drop-frame-overlays-h)

;; Backstop for any path that reaches none of the above.
(run-with-idle-timer 5 t #'+hl-line-sweep-stale-overlays)

(defadvice! +popup--undedicate-window-before-kill-a (&rest _)
  "Let `kill-current-buffer' work in a popup window.
Doom dedicates popup windows with `popup', which `switch-to-prev-buffer'
treats as strong dedication and refuses."
  :before #'kill-current-buffer
  (when (eq (window-dedicated-p) 'popup)
    (set-window-dedicated-p nil nil)))

(defvar +light-theme 'doom-one-light)
(defvar +dark-theme 'doom-one)

(defun +macos-dark-appearance-p ()
  "Non-nil when macOS is in dark mode (emacs-mac port).
`mac-application-state' returns nil until this instance opens a GUI frame, so a
daemon serving only terminal clients has to ask the defaults database instead."
  (if-let* ((state (and (fboundp 'mac-application-state)
                        (mac-application-state))))
      (equal (plist-get state :appearance) "NSAppearanceNameDarkAqua")
    (string-prefix-p "Dark" (shell-command-to-string
                             "defaults read -g AppleInterfaceStyle 2>/dev/null"))))

(defun +sync-appearance (&rest _)
  "Load the theme matching the current macOS appearance."
  (let ((theme (if (+macos-dark-appearance-p) +dark-theme +light-theme)))
    (unless (eq theme (car custom-enabled-themes))
      (mapc #'disable-theme custom-enabled-themes)
      (load-theme theme t))))

(when (boundp 'mac-effective-appearance-change-hook)
  (add-hook 'mac-effective-appearance-change-hook #'+sync-appearance))
(add-hook 'doom-after-init-hook #'+sync-appearance)
(add-hook 'server-after-make-frame-hook #'+sync-appearance)
(add-hook 'server-after-make-frame-hook #'set-unicode-meslo)

(advice-add 'doom/increase-font-size :after #'set-unicode-meslo)
(advice-add 'doom/decrease-font-size :after #'set-unicode-meslo)

;; (set-frame-font "Menlo" nil t)
(setq frame-title-format "%b")
(setq initial-frame-alist '((width . 120) (height . 40)))
(setq default-frame-alist '((width . 120) (height . 40)))
;; (setq icon-title-format nil)

;; (doom-load-envvars-file "~/.doom.d/myenv")

(after! recentf
  (add-to-list 'recentf-exclude "/private/"))

(defun +fit-window-to-content ()
  "Adjust the current window's width to fit the longest line in the buffer."
  (interactive)
  (let ((max-line-width
         (save-excursion
           (goto-char (point-min))
           (let ((max-width 0))
             (while (not (eobp))
               (let ((line-width (progn
                                   (end-of-line)
                                   (current-column))))
                 (when (> line-width max-width)
                   (setq max-width line-width)))
               (forward-line 1))
             max-width))))
    ;; Adjust the window width if the longest line is wider than the current window
    (when (> max-line-width (window-body-width))
      (let ((size (- (1+ max-line-width) (window-body-width))))
        (condition-case nil
            (enlarge-window-horizontally size)
          (error (message "Unable to resize the window")))))))


;; emacs-mac passes Option to macOS only when nil; Doom's `none' is the NS spelling.
(setq mac-right-option-modifier nil)

(map! (:leader
       (:prefix "w"
        :n "C" #'ace-delete-window
        :n "U" #'winner-redo))
      :i "C-h" #'evil-delete-backward-char-and-join
      :i "C-k" #'kill-line
      :g "C-:" #'evil-insert-digraph
      :i "C-d" #'evil-delete-char
      ;; I like to be able to do micro-movements
      ;; within insert state
      :i "C-f" #'forward-char
      :i "C-b" #'backward-char
      ;; Redefine help in insert state
      :i "C-?" #'help-command
      :niv "C-S-SPC" (λ! (push-mark))
      :niv "M-J" #'drag-stuff-down
      :niv "M-K" #'drag-stuff-up
      :niv "M-h" #'backward-sexp
      :niv "M-l" #'forward-sexp
      :niv "M-j" #'down-list
      :niv "M-k" #'backward-up-list
      :nv "DEL" (λ! (evil-previous-line) (evil-end-of-line))
      :n "U" #'undo-fu-only-redo
      :nv "C-i" #'better-jumper-jump-forward
      :nv "C-o" #'better-jumper-jump-backward
      :nv "C-/" #'avy-goto-char-timer
      :nv "C-s" #'avy-goto-char-2
      :nv "C-'" #'vertico-repeat
      :nv "C-;" #'avy-resume)

(use-package! +embark
  :load-path (lambda () (expand-file-name "lisp" doom-user-dir))
  :commands (+embark-act-mru +embark-act-mru-reset)
  :init (after! embark (require '+embark)))

(map!
 :nivg "s-<return>" #'+embark-act-mru
 :nivg "s-S-<return>" #'embark-act
 :nivg [C-return] #'+embark-act-mru
 :nivg [C-S-return] #'embark-act
 :nivg [C-M-return] #'embark-act
 :nivg "s-M-<return>" #'+embark-act-mru-reset
 :nivg "s-<mouse-1>" #'+embark-act-mru
 :nivg "s-S-<mouse-1>" #'browse-url-at-mouse
 :g "s-=" #'doom/increase-font-size
 :g "s--" #'doom/decrease-font-size
 :gv "s-x"  #'execute-extended-command
 :g "s-z"   #'eval-expression
 :g "s-`"   #'other-frame
 :g "M-;"   #'+emacs-lisp/open-repl
 :g "s-/"   #'consult-line
 :g "s-f"   #'consult-ripgrep
 :g "s-o"   #'+vertico/jump-list
 :g "s-p"   #'consult-yank-pop
 :g "s-h"   #'evil-window-decrease-width
 :g "s-l"   #'evil-window-increase-width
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
   :g "s-1"   (λ! (+workspace/switch-to 0))
   :g "s-2"   (λ! (+workspace/switch-to 1))
   :g "s-3"   (λ! (+workspace/switch-to 2))
   :g "s-4"   (λ! (+workspace/switch-to 3))
   :g "s-5"   (λ! (+workspace/switch-to 4))
   :g "s-6"   (λ! (+workspace/switch-to 5))
   :g "s-7"   (λ! (+workspace/switch-to 6))
   :g "s-8"   (λ! (+workspace/switch-to 7))
   :g "s-9"   (λ! (+workspace/switch-to 8))
   :g "s-0"   #'+workspace/switch-to-last
   :g "s-t"   #'+workspace/new
   :g "s-T"   #'+workspace/display
   :g "s-["   #'+workspace/swap-left
   :g "s-]"   #'+workspace/swap-right))

(load! "lisp/+tty-super")
(map! :nivg "s-<escape>" #'+ghostty/toggle-mode)
(map! :nivg "C-." #'herdr-next-agent
      :nivg "C->" #'herdr-previous-agent)

;; emacs-mac's mouse-position block calls an AppKit selector macOS 26.5 does not
;; have: the GUI thread aborts in `doesNotRecognizeSelector:' and the Lisp thread
;; waits on its semaphore forever.  Terminal frames go without a mouse until the
;; port catches up.
(remove-hook 'tty-setup-hook #'xterm-mouse-mode)

(defun +kkp-enable-early-h ()
  "Enable `global-kkp-mode' before any terminal frame exists.
The module enables it from `tty-setup-hook', which is the hook the mode
itself registers on: the first terminal frame after a restart is set up
by a hook that only gains its entry partway through, and opens without
the protocol negotiated."
  (when (require 'kkp nil t)
    (remove-hook 'tty-setup-hook #'global-kkp-mode)
    (global-kkp-mode 1)))

(add-hook 'doom-after-init-hook #'+kkp-enable-early-h 95)

(use-package! mise
  :hook (after-init . global-mise-mode)
  :config
  ;; Each activation shells out to mise; transcripts run no tools.
  (add-to-list 'mise-exclude-modes 'memex-session-mode)
  (advice-add 'jupyter-session-with-random-ports :around #'mise-propagate-env))

;; scholia

(use-package! scholia
  :load-path "~/projects/scholia/.worktrees/feat-scholia"
  :commands (scholia-mode
             scholia-annotate
             scholia-edit-annotation
             scholia-delete-annotation
             scholia-reply-to
             scholia-goto-next-annotation
             scholia-goto-previous-annotation
             scholia-session-create
             scholia-session-switch
             scholia-session-import
             scholia-search
             scholia-search-sends
             scholia-export
             scholia-export-session)
  :init
  (setq scholia-annotation-editor 'inline
        scholia-session-directory
        (file-name-concat doom-data-dir "scholia/sessions/")
        scholia-session-state-file
        (file-name-concat doom-state-dir "scholia/project-sessions.eld"))
  (map! :leader
        :prefix ("a" . "scholia")
        :desc "Toggle mode" "m" #'scholia-mode
        :desc "Status" "a" #'scholia-status
        :desc "Annotate" "i" #'scholia-annotate
        :desc "Edit annotation" "e" #'scholia-edit-annotation
        :desc "Delete annotation" "d" #'scholia-delete-annotation
        :desc "Reply" "r" #'scholia-reply-to
        :desc "Next annotation" "n" #'scholia-goto-next-annotation
        :desc "Previous annotation" "p" #'scholia-goto-previous-annotation
        :desc "Create session" "s c" #'scholia-session-create
        :desc "Switch session" "s s" #'scholia-session-switch
        :desc "Import session" "s i" #'scholia-session-import
        :desc "Search annotations" "f" #'scholia-search
        :desc "Search sends" "F" #'scholia-search-sends
        :desc "Export buffer" "E b" #'scholia-export
        :desc "Export sessions" "E s" #'scholia-export-session
        :desc "Send annotation" "h a" #'scholia-herdr-send
        :desc "Send region" "h r" #'scholia-herdr-send-region
        :desc "Send file" "h f" #'scholia-herdr-send-file
        :desc "Send session" "h s" #'scholia-herdr-send-session))

(use-package! scholia-status
  :commands (scholia-status scholia-status-filter))

(use-package! scholia-herdr
  :commands (scholia-herdr-send
             scholia-herdr-send-region
             scholia-herdr-send-file
             scholia-herdr-send-session))

(use-package! limen-scholia
  :after scholia)



;; embark

(after! embark
  (setq embark-indicators-bak embark-indicators)
  (setq embark-prompter #'embark-completing-read-prompter)
  (setq embark-indicators '(embark-highlight-indicator embark-isearch-highlight-indicator embark-minimal-indicator)))

(after! vertico-repeat
  (defun +vertico-repeat/get-candidate-from-session (session)
    (when-let ((cand (seq-find #'stringp (cddr session))))
      cand))

  (defun +vertico-repeat/get-candidate-index (cand)
    (when-let ((idx (seq-position vertico--candidates cand)))
      idx))

  (defun +vertico-repeat/add-candidate-index (session)
    (let* ((cand (+vertico-repeat/get-candidate-from-session session))
           (idx (or (+vertico-repeat/get-candidate-index cand) 0)))
      (append session (list idx))))

  (setq vertico-repeat-transformers '(vertico-repeat--filter-commands +vertico-repeat/add-candidate-index)))

(after! vertico
  (map! :map vertico-map
        "S-<return>" #'vertico-exit-input
        "C-k" #'+vertico/kill-buffer
        "C-t" #'embark-select)

  (defun +vertico--candidate-buffer (cand)
    "Return the buffer named by CAND, a completion candidate string.
Consult names the buffer or file in CAND's `multi-category' property; Embark
wraps a candidate one level deeper when it stores a selection."
    (pcase (get-text-property 0 'multi-category cand)
      (`(buffer . ,name) (get-buffer name))
      (`(file . ,path) (get-file-buffer path))
      (`(,_ . ,inner) (and (stringp inner) (+vertico--candidate-buffer inner)))
      (_ (and (eq 'buffer (vertico--metadata-get 'category))
              (get-buffer cand)))))

  (defun +vertico--selected-buffers ()
    "Return the buffers of the candidates selected with `embark-select'."
    (delq nil (mapcar (lambda (item) (+vertico--candidate-buffer (car item)))
                      embark--selection)))

  (defun +vertico/kill-buffer (&optional arg)
    "Kill the buffer at the current Vertico candidate, then refresh the list.
Kill every candidate selected with `embark-select' when there is a selection.
Falls back to `vertico-previous' when the candidate names no buffer."
    (interactive "P")
    (let ((buffers (or (+vertico--selected-buffers)
                       (when-let* ((cand (vertico--candidate))
                                   (buf (+vertico--candidate-buffer cand)))
                         (list buf)))))
      (if (null buffers)
          (vertico-previous arg)
        (dolist (buf buffers)
          (kill-buffer buf))
        (setq embark--selection nil)
        (embark--restart))))

  (defun +vertico/repeat--restore (session)
    "Restore Vertico SESSION for `vertico-repeat'."
    (delete-minibuffer-contents)
    (insert (cadr session))
    (setq vertico--lock-candidate
          (when-let ((cand (+vertico-repeat/get-candidate-from-session session)))
            (vertico--update)
            (let ((idx (+vertico-repeat/get-candidate-index cand)))
              (unless idx
                (setq idx (nth 3 session)))
              (setq vertico--index idx))
            t))
    ;; Restore display modes if not modifying the current session
    (when-let (((not (and vertico-repeat--command
                          (eq vertico-repeat--command (car session)))))
               (mode (seq-find #'symbolp (cddr session)))
               ((bound-and-true-p vertico-multiform-mode))
               ((not (and (boundp mode) (symbol-value mode)))))
      (vertico-multiform-vertical mode))
    (vertico--exhibit))
  (advice-add 'vertico-repeat--restore :override #'+vertico/repeat--restore))

(map! :map (evil-ex-search-keymap evil-ex-completion-map)
      "C-h" #'evil-delete-backward-char-and-join
      "C-d" #'evil-delete-char
      "C-k" #'kill-line)

(map! :map +popup-mode-map
      "C-`" #'+popup/toggle)

(defun +ghub/ident (username package)
  (format "pats/%s.%s" username package))

(defun +ghub/token-from-gh (fn host username package &optional nocreate forge)
  (or (and (memq forge '(nil github))
           (with-temp-buffer
             (and (zerop (call-process "gh" nil t nil "auth" "token"
                                       "--hostname" (ghub--host-domain host)))
                  (string-trim (buffer-string)))))
      (funcall fn host username package nocreate forge)))

(defun +forge/diff-pullreq ()
  (interactive)
  (if-let* ((range (forge--pullreq-range (forge-current-pullreq t) t)))
      (let* ((main (seq-find (lambda (w) (not (+popup-window-p w)))
                             (window-list)))
             (magit-display-buffer-function
              (lambda (buffer)
                (display-buffer
                 buffer `(display-buffer-use-some-window
                          (some-window . ,main)
                          (inhibit-same-window . t))))))
        (magit-diff-range range))
    (user-error "PR head ref not fetched; run forge-pull")))

(defun +forge-pr-code-review-or-visit-thing (&optional arg)
  (interactive "P")
  (let ((section (magit-current-section)))
    (let* ((section-type (oref section type))
           (rev (oref section value)))
      (cond
       ((string-prefix-p "topic-" (symbol-name section-type))
        (if arg
            (+magit/start-code-review nil)
          (+forge/diff-pullreq)))
       ((eq section-type 'commit)
        (magit-show-commit rev))
       (t (+embark-act-mru))))))

(defcustom +code-review-gptel-feedback-system-instruction
  "As a code reviewer, analyze this PR and provide feedback in the following structured format:

### Overview
Brief summary of the changes and their primary purpose.

### Key changes
List the most significant modifications, focusing on:
- Architecture changes
- API modifications
- Dependencies affected
- Data structure updates

### Code quality assessment
#### Positives
Highlight successful implementations and good practices

#### Potential improvements
Note areas that might need attention or future improvements

### Overall Rating: X/10
Provide a concise justification for the rating

# Suggestions
Specific, actionable recommendations for improvement

Please keep the review:
- _Specific_ with code examples where relevant
- _Constructive_ in tone
- _Concise_ yet thorough
- _Actionable_ with clear suggestions

Stylistic guidelines:
- Prefer italics over bold for emphasis"
  "The system instruction for generating code review feedback."
  :type 'string
  :group 'code-review)

(defun +code-review--post-process-feedback-buffer ()
  "Post-process the GPT-3 response for code review feedback."
  (let ((content (buffer-string)))
    (erase-buffer)
    (dolist (line (split-string content "\n"))
      (insert "> " line "\n"))))

(defun +code-review-set-gptel-feedback ()
  "Generate and add an AI-driven review as feedback."
  (interactive)
  (let ((pr (code-review-db-get-pullreq))
        (buffer (get-buffer-create code-review-comment-buffer-name))
        (pr-context (buffer-substring-no-properties (point-min) (point-max)))
        (system-instruction +code-review-gptel-feedback-system-instruction))
    (setq code-review-comment-feedback? t)
    (setq code-review-comment-cursor-pos (point))
    (switch-to-buffer-other-window buffer)
    (erase-buffer)
    (setq-local gptel-default-mode 'markdown-mode)
    (markdown-mode)
    (gptel-mode)
    (copilot-mode)
    (code-review-comment-mode)
    (insert (format "[!NOTE]\n _Generated by `%s`_\n\n" (gptel--model-name gptel-model)))
    (gptel-request pr-context
                   :stream t
                   :callback (lambda (response _info)
                               (with-current-buffer buffer
                                 (goto-char (point-max))
                                 (cond ((eq response 't)
                                        (+code-review--post-process-feedback-buffer))
                                       ((insert response)))))
                   :system system-instruction)))

(defvar +code-review-batch-size 8000
  "Maximum characters per batch for AI review requests.")

(defvar +code-review--current-batch-state nil
  "Current batch processing state.")

(defun +code-review-set-gptel-feedback-batch ()
  "Generate AI review using sequential batch processing."
  (interactive)
  (let* ((pr-context (buffer-substring-no-properties (point-min) (point-max)))
         (buffer (get-buffer-create code-review-comment-buffer-name))
         (batches (+code-review--split-content-into-batches pr-context)))

    (setq code-review-comment-feedback? t)
    (setq code-review-comment-cursor-pos (point))
    (switch-to-buffer-other-window buffer)
    (erase-buffer)
    (setq-local gptel-default-mode 'markdown-mode)
    (markdown-mode)
    (gptel-mode)
    (copilot-mode)
    (code-review-comment-mode)

    ;; Initialize batch state
    (setq +code-review--current-batch-state
          `(:batches ,batches
            :current 0
            :total ,(length batches)
            :buffer ,buffer))

    (insert (format "[!NOTE]\n _Generated by `%s` (Processing %d batches)_\n\n"
                    (gptel--model-name gptel-model) (length batches)))

    ;; Start processing first batch
    (+code-review--process-next-batch)))

(defun +code-review--process-next-batch ()
  "Process the next batch in sequence."
  (when-let* ((state +code-review--current-batch-state)
              (batches (plist-get state :batches))
              (current (plist-get state :current))
              (total (plist-get state :total))
              (buffer (plist-get state :buffer))
              (batch (nth current batches)))

    (with-current-buffer buffer
      (goto-char (point-max))
      (insert (format "\n## Part %d/%d\n\n" (1+ current) total)))

    (let ((batch-prompt (format "This is part %d of %d of a code review. %s\n\n%s"
                                (1+ current) total
                                (if (= current 0)
                                    "Please provide an overview and focus on major issues."
                                  "Please continue the review with specific details.")
                                batch)))

      (gptel-request batch-prompt
                     :stream t
                     :callback #'+code-review--batch-callback
                     :system +code-review-gptel-feedback-system-instruction))))

(defun +code-review--batch-callback (response _info)
  "Handle response from current batch and continue to next."
  (when-let ((state +code-review--current-batch-state)
             (buffer (plist-get state :buffer)))

    (with-current-buffer buffer
      (goto-char (point-max))
      (cond
       ((eq response 't)
        ;; Batch complete, move to next
        (let* ((current (plist-get state :current))
               (total (plist-get state :total)))
          (if (< (1+ current) total)
              ;; More batches to process
              (progn
                (plist-put +code-review--current-batch-state :current (1+ current))
                (+code-review--process-next-batch))
            ;; All batches complete
            (progn
              (setq +code-review--current-batch-state nil)
              (+code-review--post-process-feedback-buffer)))))

       (response
        ;; Stream content
        (insert response))))))

(defun +code-review--split-content-into-batches (content)
  "Split CONTENT into batches at logical boundaries."
  (if (<= (length content) +code-review-batch-size)
      (list content)  ; Single batch
    (let ((batches '())
          (current-pos 0)
          (content-length (length content)))

      (while (< current-pos content-length)
        (let* ((end-pos (min (+ current-pos +code-review-batch-size) content-length))
               ;; Find good break point
               (break-pos (or
                           ;; File boundaries
                           (string-match-p "^diff --git\\|^\\+\\+\\+"
                                           content (max (- end-pos 500) current-pos))
                           ;; Line boundaries
                           (string-match-p "\n" content (max (- end-pos 100) current-pos))
                           end-pos)))

          (push (substring content current-pos break-pos) batches)
          (setq current-pos break-pos)))

      (nreverse batches))))

(use-package! gptel
  :commands (gptel gptel-send)
  :config
  (set-popup-rule! '+gptel-workspace-buffer-p :quit nil :slot 1 :ttl nil
    :side 'left :width 120 :autosave t)
  (map! :map gptel-mode-map
        :leader (:prefix "b" :nv "s" '+gptel-persist-workspace-buffer))
  (map! :map gptel-mode-map
        :niv "C-c C-<return>" #'gptel-send)
  (gptel-make-gemini "Gemini" :key (lambda () (+gemini/get-api-key)) :stream t)
  (setopt gptel-backend
          (gptel-make-openai "OpenAI"
            :key (lambda () (+openai/get-api-key))
            :stream t
            :models '(gpt-5.2))
          gptel-model 'gpt-5.2
          gptel-default-mode 'org-mode
          gptel-prompt-prefix-alist
          '((markdown-mode . "# ")
            (org-mode . "* ")
            (text-mode . "# ")))
  (load! "lisp/+gptel"))

(use-package! gptel-magit
  :hook (magit-mode . gptel-magit-install)
  :config
  (setopt gptel-magit-backend +gptel-claude-code-magit-backend
          gptel-magit-model 'sonnet))

(after! magit-section
  (defun +magit-section-cycle-subsection (section)
    "Cycle the visibility of the subtree under SECTION.
`magit-section-cycle-global' scoped to one section: a collapsed SECTION
opens to its child headings, then the subtree cycles through headings
only, every body shown, and collapsed again.  Unlike
`magit-section-cycle', the last step folds SECTION's children rather
than SECTION itself, so the subtree stays in view.  A section with no
child sections toggles its own body."
    (interactive (list (magit-current-section)))
    (cond
     ((eq section magit-root-section)
      (magit-section-cycle-global))
     ((oref section hidden)
      (magit-section-show section)
      (magit-section-hide-children section))
     (t
      (let ((children (oref section children)))
        (cond
         ((null children)
          (magit-section-hide section))
         ((and (seq-some (lambda (child) (oref child hidden)) children)
               (seq-some (lambda (child) (oref child children)) children))
          (magit-section-show-headings section))
         ((seq-some #'magit-section-hidden-body children)
          (magit-section-show-children section))
         (t
          (mapc #'magit-section-hide children)))))))

  (map! :map magit-section-mode-map
        "C-<tab>" #'+magit-section-cycle-subsection
        :n "C-<tab>" #'+magit-section-cycle-subsection))

(after! magit
  (defun +magit-read-worktree-directory-local (prompt branch)
    "Read worktree path under <repo>/.worktrees/<branch>."
    (read-directory-name prompt
                         (file-name-as-directory
                          (expand-file-name ".worktrees" (magit-toplevel)))
                         nil nil
                         (and branch (string-replace "/" "-" branch))))
  (setq magit-read-worktree-directory-function
        #'+magit-read-worktree-directory-local)

  (defun +magit--strip-remote-prefix (ref)
    "Return REF without a leading remote name (e.g. `origin/foo' → `foo').
If REF is a local branch or doesn't match any known remote, return it as-is."
    (or (seq-some (lambda (remote)
                    (let ((prefix (concat remote "/")))
                      (and (string-prefix-p prefix ref)
                           (substring ref (length prefix)))))
                  (magit-list-remotes))
        ref))

  (defun +magit-branch-read-args (prompt &optional default-start)
    "Like `magit-branch-read-args' but always pre-fills the local
branch name with the start-point's name (sans remote prefix)."
    (if magit-branch-read-upstream-first
        (let ((choice (magit-read-starting-point prompt nil default-start)))
          (cond
           ((magit-rev-verify choice)
            (list (magit-read-string-ns
                   (format "%s (starting at `%s')" prompt choice)
                   (+magit--strip-remote-prefix choice))
                  choice))
           ((eq magit-branch-read-upstream-first 'fallback)
            (list choice
                  (magit-read-starting-point prompt choice default-start)))
           ((user-error "Not a valid starting-point: %s" choice))))
      (let ((branch (magit-read-string-ns (concat prompt " named"))))
        (if (magit-branch-p branch)
            (+magit-branch-read-args
             (format "Branch `%s' already exists; pick another name" branch)
             default-start)
          (list branch (magit-read-starting-point prompt branch default-start))))))
  (advice-add 'magit-branch-read-args :override #'+magit-branch-read-args)

  (defun +magit-worktree-checkout-or-branch ()
    "Hybrid worktree command: pick a local branch, remote branch, or new name.
- Local branch  → check it out into a new worktree.
- Remote branch → create a tracking local branch + worktree.
- New name      → prompt for start-point, create new branch + worktree."
    (interactive)
    (let* ((locals  (magit-list-local-branch-names))
           (remotes (magit-list-remote-branch-names))
           (choices (delete-dups (append locals remotes)))
           (input   (magit-completing-read
                     "Worktree (branch / remote / new name)"
                     choices nil nil nil 'magit-revision-history)))
      (cond
       ((member input locals)
        (let ((dir (magit--read-worktree-directory input t)))
          (when (zerop (magit-run-git "worktree" "add"
                                      (magit--expand-worktree dir) input))
            (magit-diff-visit-directory dir))))
       ((member input remotes)
        (let* ((local-name (+magit--strip-remote-prefix input))
               (dir (magit--read-worktree-directory local-name t)))
          (when (zerop (magit-run-git "worktree" "add" "-b" local-name
                                      (magit--expand-worktree dir) input))
            (magit-diff-visit-directory dir))))
       (t
        (let* ((start-point (magit-read-starting-point
                             (format "Create `%s' starting at" input)))
               (dir (magit--read-worktree-directory input t)))
          (when (zerop (magit-run-git "worktree" "add" "-b" input
                                      (magit--expand-worktree dir) start-point))
            (magit-diff-visit-directory dir))))))))

;; Read by evil-collection-magit at load time; `after!' would be too late.
(setq evil-collection-magit-want-horizontal-movement t)

(after! (magit evil-collection-magit)
  (dolist (change evil-collection-magit-popup-changes)
    (ignore-errors
      (apply #'evil-collection-magit-change-popup-key change))))

(map! :leader
      :prefix "g"
      :n "w" #'magit-worktree-status
      :n "W" #'+magit-worktree-checkout-or-branch)

(setq +gptel-workspace-buffer-alist '())

(use-package! tidal
  :commands tidal-start-haskell
  :init
  (setq tidal-boot-script-path "~/.cabal/share/x86_64-osx-ghc-8.8.4/tidal-1.7.4/BootTidal.hs"))

(after! forge
  (set-popup-rule! "^\\*forge*" :slot 1 :side 'right :quit t :size 0.5 :modeline t)
  (map!
   :map forge-pullreq-mode-map
   :n "o" (lambda () (interactive) (forge-browse-pullreq (forge-current-pullreq)))
   :n "<return>" #'+forge-pr-code-review-or-visit-thing)
  (advice-add 'ghub--ident :override #'+ghub/ident)
  (advice-add 'ghub--token :around #'+ghub/token-from-gh))

(after! code-review
  (map! :map code-review-mode-map
        :n "C-<return>" #'+code-review-set-gptel-feedback
        :n "o" (lambda () (interactive) (forge-browse-pullreq (forge-get-pullreq (string-to-number (cdr (assoc 'num (code-review-db-get-pr-alist))))))))
  (set-popup-rule! "^\\*Code Review\\*$" :slot 1 :side 'right :quit t :size 0.5 :modeline t)
  (set-popup-rule! "^\\*Code Review Comment\\*$" :ignore t))

(defun ace-window-prefix ()
  "Use `ace-window' to display the buffer of the next command.
   The next buffer is the buffer displayed by the next command invoked
   immediately after this command (ignoring reading from the minibuffer).
   Creates a new window before displaying the buffer.
   When `switch-to-buffer-obey-display-actions' is non-nil,
   `switch-to-buffer' commands are also supported."
  (interactive)
  (display-buffer-override-next-command
   (lambda (buffer _)
     (let (window type)
       (setq
        window (aw-select (propertize " ACE" 'face 'mode-line-highlight))
        type 'reuse)
       (cons window type)))
   nil "[ace-window]")
  (message "Use `ace-window' to display next command buffer..."))

(defvar-keymap +window-prefix-map
  :doc "Keymap for various window-prefix maps"
  :suppress 'nodigits
  "S-<return>" #'ace-window-prefix
  "<return>" #'same-window-prefix
  "C-<return>" #'other-window-prefix
  "v" #'evil-window-vsplit
  "s" #'+evil/window-split-and-follow)

(after! embark
  ;; Look up the key in `+window-prefix-map' and call that function first.
  ;; Then run the default embark action.
  (cl-defun +embark--call-prefix-action (&rest rest &key run type &allow-other-keys)
    (when-let ((cmd (keymap-lookup
                     +window-prefix-map
                     (key-description (this-command-keys-vector)))))
      (funcall cmd))
    (funcall run :action (embark--default-action type) :type type rest))

  ;; Dummy function, will be overridden by running `embark-around-action-hooks'
  (defun +embark-set-window () (interactive))

  ;; When running the dummy function, call the prefix action from above
  (setf (alist-get '+embark-set-window embark-around-action-hooks)
        '(+embark--call-prefix-action))

  (setf (alist-get 'buffer embark-default-action-overrides) #'pop-to-buffer-same-window
        (alist-get 'file embark-default-action-overrides) #'find-file
        (alist-get 'bookmark embark-default-action-overrides) #'bookmark-jump
        (alist-get 'library embark-default-action-overrides) #'find-library)

  (map-keymap (lambda (key cmd)
                (keymap-set embark-general-map (key-description (make-vector 1 key))
                            #'+embark-set-window))
              +window-prefix-map))

(defun +select-next-window ()
  (interactive)
  (select-window (next-window)))

(defun +select-previous-window ()
  (interactive)
  (select-window (previous-window)))

(defun +scroll-other-window-with (command)
  (with-selected-window (other-window-for-scrolling)
    (call-interactively command)))

(defun +scroll-other-window-half-down ()
  (interactive)
  (+scroll-other-window-with #'evil-scroll-down))

(defun +scroll-other-window-half-up ()
  (interactive)
  (+scroll-other-window-with #'evil-scroll-up))

(defun +scroll-other-window-page-down ()
  (interactive)
  (+scroll-other-window-with #'evil-scroll-page-down))

(defun +scroll-other-window-page-up ()
  (interactive)
  (+scroll-other-window-with #'evil-scroll-page-up))

;; REPLs
(map! :map comint-mode-map
      :g "s-'" #'jump-to-previous-window
      :g "C-r" #'isearch-backward
      :n "C-p" #'comint-previous-input
      :n "C-n" #'comint-next-input
      :i "C-k" #'kill-line)

(define-key! :keymaps +default-minibuffer-maps
  "C-h" #'delete-backward-char
  "C-?" #'help-command
  "C-k" #'kill-line
  "C-j" #'exit-minibuffer
  "C-p" #'previous-history-element
  "C-n" #'next-history-element)

(defun +comint/consult-history ()
  "Search comint history with consult.
For shell/eat modes, also includes shell history file."
  (interactive)
  (unless (derived-mode-p 'comint-mode)
    (user-error "Not in a comint buffer"))

  (let* ((ring-history (ring-elements comint-input-ring))
         (file-history (and (memq major-mode '(eat-mode shell-mode))
                            (+comint--read-shell-history)))
         (all-history (seq-uniq (append ring-history file-history)))
         (selection (consult--read
                     all-history
                     :prompt "History: "
                     :sort nil
                     :require-match nil
                     :category 'comint-history
                     :history 'comint-input-ring)))
    (when selection
      (delete-region (comint-line-beginning-position) (point-max))
      (insert selection))))

(defun +comint--read-shell-history (&optional limit)
  "Read last LIMIT entries from shell history file (default 1000)."
  (setq limit (or limit 1000))
  (let* ((shell (or (getenv "SHELL") ""))
         (history-file
          (cond
           ((string-match-p "zsh" shell)
            (or (getenv "HISTFILE") "~/.zsh_history"))
           ((string-match-p "bash" shell)
            (or (getenv "HISTFILE") "~/.bash_history"))
           ((string-match-p "fish" shell)
            "~/.local/share/fish/fish_history")
           (t nil))))
    (when (and history-file (file-exists-p (expand-file-name history-file)))
      (with-temp-buffer
        (insert-file-contents (expand-file-name history-file))
        (let* ((contents (buffer-string))
               (lines (cond
                       ;; Zsh extended history format: : timestamp:duration;command
                       ((string-match-p "zsh" shell)
                        (mapcar (lambda (line)
                                  (if (string-match "^: [0-9]+:[0-9]+;\\(.*\\)" line)
                                      (match-string 1 line)
                                    line))
                                (split-string contents "\n" t)))
                       ;; Bash/fish: simple newline-separated
                       (t (split-string contents "\n" t)))))
          ;; Return last LIMIT entries (most recent)
          (last lines (min limit (length lines))))))))

(map! :after comint
      :map comint-mode-map
      :i "C-r" #'+comint/consult-history)

(define-key!
  :keymaps (append +default-minibuffer-maps
                   (when (modulep! :editor evil +everywhere)
                     '(evil-ex-completion-map)))
  "C-r" #'consult-history)

;; ;; fmt
;; (map! :when (modulep! :editor fmt)
;;       :nv "g =" #'+fmt:region
;;       :map doom-leader-code-map
;;       :desc "Format buffer/region" "f" #'+fmt/dwim)

;; windows
(defun +toggle-buffer (buffer-name &optional position max-pos)
  "Toggle the visibility of a buffer by name. If POSITION is non-nil, the point moves to POSITION. If MAX-POS is non-nil, the point moves to `point-max`."
  (interactive "P")
  (let ((goto-pos (cond ((eq max-pos t) (point-max))
                        ((numberp position) position)
                        (t (point)))))
    (if (get-buffer buffer-name)
        (if (get-buffer-window buffer-name 'visible)
            (delete-window (get-buffer-window buffer-name))
          (progn
            (pop-to-buffer buffer-name)
            (goto-char goto-pos)))
      (message "Buffer '%s' not found." buffer-name))))

(defun +ediff-combine-buffers-to-C ()
  (interactive)
  (ediff-copy-diff ediff-current-difference nil 'C nil
                   (concat
                    (ediff-get-region-contents ediff-current-difference 'A ediff-control-buffer)
                    (ediff-get-region-contents ediff-current-difference 'B ediff-control-buffer))))

(defun +ediff-add-custom-keybingdings ()
  (map!
   :map ediff-mode-map
   :n "u" #'ediff-restore-diff-in-merge-buffer
   :n "c" #'+ediff-combine-buffers-to-C))

(add-hook! 'ediff-keymap-setup-hook #'+ediff-add-custom-keybingdings)

;; auth-source / 1password
(use-package! auth-source-1password
  :after-call auth-source-search
  :config (auth-source-1password-enable)
  (setopt auth-source-1password-vault "Employee"))

;; Project shells often export OP_SERVICE_ACCOUNT_TOKEN, which forces `op` into
;; service-account mode and hides the personal Employee vault. Strip it for the
;; duration of an auth-source lookup so account-based access is restored.
(defmacro +1password/with-account-auth (&rest body)
  (declare (indent 0))
  `(let ((process-environment
          (seq-remove (lambda (entry)
                        (string-prefix-p "OP_SERVICE_ACCOUNT_TOKEN=" entry))
                      process-environment)))
     ,@body))

;; dirvish
(after! dirvish
  (map! :leader
        (:prefix "o"
                 "p" #'dirvish-side)))

(when (modulep! :os macos)
  (map! :leader
        (:prefix "o"
         :desc "Open in iTerm"            "i" #'+macos/open-in-iterm
         :desc "Open in new iTerm window" "I" #'+macos/open-in-iterm-new-window
         "s" nil)))
;; eshell
(after! esh-mode
  (map! :map eshell-mode-map
        :niv "C-r" #'+eshell/search-history
        :i "C-k" #'kill-line))

;; eat
(defvar-local +eat--id nil
  "Identifier for eat popup terminals.")

(defun +eat--configure-project-root-and-display (arg fn)
  "Sets the current project root for eat before calling FN.
If prefix ARG is non-nil, cd to the project root."
  (let* ((project-root (or (doom-project-root) default-directory))
         (default-directory project-root))
    (funcall fn)))

(defun +eat/toggle (arg)
  "Toggles a terminal popup window at project root.
If prefix ARG is non-nil, recreate eat buffer in the current project's root.
Returns the eat buffer."
  (interactive "P")
  (+eat--configure-project-root-and-display
   arg
   (lambda ()
     (let ((buffer-name
            (format "*doom:eat-popup:%s*"
                    (if (bound-and-true-p persp-mode)
                        (safe-persp-name (get-current-persp))
                      "main")))
           confirm-kill-processes
           current-prefix-arg)
       (when arg
         (let ((buffer (get-buffer buffer-name))
               (window (get-buffer-window buffer-name)))
           (when (buffer-live-p buffer)
             (kill-buffer buffer))
           (when (window-live-p window)
             (delete-window window))))
       (if-let* ((win (get-buffer-window buffer-name)))
           (delete-window win)
         (let ((buffer (get-buffer buffer-name)))
           (if (and buffer (buffer-live-p buffer))
               ;; Buffer exists, just display it
               (pop-to-buffer buffer)
             ;; Create new eat terminal
             (let ((eat-buffer-name buffer-name))
               (eat))
             (setq buffer (get-buffer buffer-name))
             (when buffer
               (with-current-buffer buffer
                 (setq-local +eat--id buffer-name))))))
       (get-buffer buffer-name)))))

(use-package! eat
  :commands (eat eat-project)
  :config
  (set-popup-rule! "^\\*eat" :size 0.33 :vslot -4 :select t :quit nil :ttl 0)
  (setq eat-term-name "xterm-256color"
        eat-kill-buffer-on-exit t
        eat-enable-yank-to-terminal t)

  ;; (map! :leader
  ;;       :desc "Terminal" "o t" #'eat)

  ;; (map! :g "s-t" #'+eat/toggle)

  (map! :map eat-mode-map
        :n "C-d" #'evil-scroll-down
        :n "C-u" #'evil-scroll-up
        :n "gg"  #'evil-goto-first-line
        :n "G"   #'evil-goto-line))


;; vterm
(map! :leader (:prefix "o" :desc "Vterm popup" "v" #'+vterm/toggle))

;; Fix Claude Code symbols (●, ⏺, etc.) while keeping emojis working
(defun +terminal/setup-fonts ()
  "Override symbol ranges for Claude Code, keep emojis."
  ;; Force MesloLGS NF for Claude Code UI symbols
  (dolist (range '((#x2300 . #x23FF)   ; Misc Technical (⏺)
                   (#x25A0 . #x25FF))) ; Geometric Shapes (●)
    (set-fontset-font t range (font-spec :family "MesloLGS NF") nil))
  ;; Ensure actual emojis use Apple Color Emoji
  (dolist (range '((#x1F300 . #x1F5FF)   ; Misc Symbols and Pictographs
                   (#x1F600 . #x1F64F)   ; Emoticons
                   (#x1F680 . #x1F6FF)   ; Transport and Map
                   (#x1F900 . #x1F9FF)   ; Supplemental Symbols
                   (#x1FA00 . #x1FAFF))) ; Extended
    (set-fontset-font t range (font-spec :family "Apple Color Emoji") nil 'prepend)))

(add-hook 'after-setting-font-hook #'+terminal/setup-fonts)
(+terminal/setup-fonts)

(after! vterm
  ;; Use MesloLGS NF for Claude Code symbols
  (setq vterm-font "MesloLGS NF-12")

  (map! :map vterm-mode-map
        :i "C-SPC" #'vterm--self-insert
        :i "C-h" #'vterm-send-backspace))

;; ghostel
(load! "lisp/+ghostel")

(map! :leader
      (:prefix-map ("e" . "terminal")
       :desc "Switch term"        "e" #'+ghostel/switch-term
       :desc "Toggle term popup"  "t" #'+ghostel/toggle
       :desc "New term"           "n" #'+ghostel/new
       :desc "Term here"          "h" #'+ghostel/here
       :desc "Term in project"    "p" #'+ghostel/start-in-project
       :desc "Ghostel buffers"    "b" #'+ghostel/switch-workspace-buffer))

(defconst +agent-window-slot 1
  "Side-window slot every agent terminal shares.
One workspace shows one of them at a time, next to the window you work in.")

(defun +terminal-work-window ()
  "Return the window on this frame a file from a terminal belongs in.
Terminals sit in popups, and a file opened from one lands on top of the
agent you were reading unless it is sent somewhere you work."
  (seq-find (lambda (window)
              (not (or (+popup-window-p window)
                       (window-dedicated-p window)
                       (window-parameter window 'window-side))))
            (window-list nil 'nomini)))

(defun +terminal-display-in-selected-window (buffer alist)
  "Show BUFFER in the selected window, whatever ALIST says about splitting.
`find-file-other-window' asks for another window by putting
`inhibit-same-window' in ALIST, which every same-window action honours by
declining; a file opened from a terminal has already been sent to the
window it belongs in, and splitting that one is the thing to avoid."
  (display-buffer-same-window
   buffer (remq (assq 'inhibit-same-window alist) alist)))

(use-package! ghostel
  :commands (ghostel ghostel-project)
  :init
  ;; Outside the straight tree, which `doom sync' rebuilds under a loaded module.
  (setq ghostel-module-directory (file-name-concat doom-data-dir "ghostel/")
        ghostel-max-scrollback (* 50 1024 1024))
  (map! :g "s-t" #'+ghostel/toggle
        :g "s-g" #'+ghostel/toggle
        :g "s-e" #'+ghostel/toggle
        :g "s-G" #'+ghostel/new)
  :config
  (add-hook 'ghostel-mode-hook #'+terminal/setup-fonts)
  (advice-add 'ghostel--open-link :around #'+ghostel-open-link-in-work-window-a)
  ;; Unforwarded, C-g stays `keyboard-quit'; Claude Code binds ^G to its external editor.
  (setopt ghostel-keymap-exceptions (cons "C-g" ghostel-keymap-exceptions)))

(defun +herdr/send-ctrl-b ()
  "Send one C-b to the program in a herdr pane, or pass it through elsewhere.
The client Emacs attaches a herdr terminal through keeps C-b as its own
detach escape, hardcoded and deaf to the configured prefix, and holds
the first of every pair back.  Sending the byte twice is how that client
is told to let exactly one through; `C-b q' is the detach it would read
instead, so the pair is the only safe spelling."
  (interactive)
  (if (and (bound-and-true-p herdr-terminal-id)
           (evil-ghostel--terminal-live-p))
      (ghostel-send-string "\x02\x02")
    (evil-ghostel--passthrough-ctrl "b")))

(defun +ghostel--escape-to-terminal-p ()
  "Return non-nil when a plain ESC here goes to the terminal, not to evil."
  (pcase evil-ghostel--escape-mode
    ('terminal t)
    ('auto (ghostel-alt-screen-p))))

(defun +ghostel/escape-other ()
  "Do with ESC what a plain ESC here does not.
Where ESC goes to the terminal this leaves insert state, and where it
leaves insert state this sends it to the terminal."
  (interactive)
  (if (+ghostel--escape-to-terminal-p)
      (evil-force-normal-state)
    (ghostel-send-key "escape")))

(defun +herdr/escape-to-agent (buffer)
  "Send a plain ESC in herdr terminal BUFFER to the agent it shows.
An agent takes ESC as interrupt and dismiss, far more often than the
pane needs normal state, which `C-c <escape>' still reaches."
  (with-current-buffer buffer
    (when (bound-and-true-p evil-ghostel-mode)
      (setq evil-ghostel--escape-mode 'terminal))))

(use-package! evil-ghostel
  :after (ghostel evil)
  :hook (ghostel-mode . evil-ghostel-mode)
  :config
  (setq evil-ghostel-escape 'evil)
  (add-hook 'herdr-buffer-functions #'+herdr/escape-to-agent)
  (map! :map evil-ghostel-mode-map
        "C-c <escape>" #'+ghostel/escape-other
        "C-c C-t" #'memex-herdr-open-agent-session
        "C-c C-y" #'ghostel-copy-mode
        :i "C-h" (cmd! (ghostel-send-key "backspace"))
        :i "C-b" #'+herdr/send-ctrl-b
        :i "S-<return>" (cmd! (ghostel-send-key "return" "shift"))
        :i "C-<return>" (cmd! (ghostel-send-key "return" "ctrl"))))

;; cooked
(defun +cooked--popup-name ()
  "Return the name of this workspace's cooked popup buffer."
  (format "*cooked-popup:%s*"
          (if (bound-and-true-p persp-mode)
              (safe-persp-name (get-current-persp))
            "main")))

;;;###autoload
(defun +cooked/toggle (arg)
  "Toggle a cooked terminal popup at project root.
If prefix ARG is non-nil, recreate the buffer in the current project's
root.  Returns the cooked buffer."
  (interactive "P")
  (require 'cooked-mode)
  (let* ((default-directory (or (doom-project-root) default-directory))
         (name (+cooked--popup-name))
         (buffer (get-buffer name)))
    (when (and arg buffer)
      (let ((kill-buffer-query-functions nil))
        (when-let* ((process (get-buffer-process buffer))) (delete-process process))
        (kill-buffer buffer))
      (setq buffer nil))
    (if-let* ((window (get-buffer-window name)))
        (delete-window window)
      (if (buffer-live-p buffer)
          (pop-to-buffer buffer)
        (let ((cooked-buffer-name (lambda (&rest _) name)))
          (cooked 'new))))
    (get-buffer name)))

;;;###autoload
(defun +cooked/here (arg)
  "Open a cooked terminal in the current window at project root.
If prefix ARG is non-nil, start a fresh session instead of reusing the
one already rooted there.  Returns the cooked buffer."
  (interactive "P")
  (require 'cooked-project)
  (let (display-buffer-alist)
    (cooked-here arg)))

(defun +cooked-exec (buffer program args)
  "Run PROGRAM with ARGS in BUFFER as a cooked terminal, and return BUFFER.
`cooked' itself only ever starts `cooked-shell', so an argument vector
goes through `cooked--start' the way `cooked--start-session' does."
  (require 'cooked-mode)
  (with-current-buffer buffer
    (unless (derived-mode-p 'cooked-mode)
      (cooked-mode))
    (cooked--start (cons program args) default-directory)
    (cooked--refresh-keymap))
  buffer)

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
  (with-eval-after-load 'evil (require 'cooked-evil))
  (add-hook 'cooked-mode-hook #'+terminal/setup-fonts))

;; tramp
(after! tramp
  (add-to-list 'tramp-remote-path 'tramp-own-remote-path))

;; ;; yadm
;; (use-package! yadm
;;   :config
;;   (map! :leader
;;         (:prefix "f"
;;          "." #'yadm-find-file
;;          ">" #'yadm-dired
;;          :prefix "y"
;;          "y" #'yadm-status)))

;; chezmoi
(use-package! chezmoi
  :after (magit cape)
  :config
  (require 'chezmoi-magit)
  (require 'chezmoi-cape)
  (map! :leader
        (:prefix "f"
                 "." #'chezmoi-find
                 ">" #'chezmoi-magit-status)))

;; Projectile
(after! projectile
  (add-to-list 'projectile-globally-ignored-directories ".venv"))

;; Snipe/Avy

(after! evil-snipe
  (setq evil-snipe-scope 'visible))
;;   (define-key evil-snipe-parent-transient-map (kbd "C-;")
;;     (evilem-create 'evil-snipe-repeat
;;                    :bind ((evil-snipe-scope 'whole-buffer)
;;                           (evil-snipe-enable-highlight)
;;                           (evil-snipe-enable-incremental-highlight)))))

;; Evil
(after! evil
  (evil-ex-define-cmd "t" "copy"))

(defmacro define-and-bind-text-object (key start-regex end-regex)
  (let ((inner-name (make-symbol "inner-name"))
        (outer-name (make-symbol "outer-name")))
    `(progn
       (evil-define-text-object ,inner-name (count &optional beg end type)
         (evil-select-paren ,start-regex ,end-regex beg end type count nil))
       (evil-define-text-object ,outer-name (count &optional beg end type)
         (evil-select-paren ,start-regex ,end-regex beg end type count t))
       (define-key evil-inner-text-objects-map ,key (quote ,inner-name))
       (define-key evil-outer-text-objects-map ,key (quote ,outer-name)))))

(define-and-bind-text-object "$" "\\$" "\\$")

;; Completion
;; Corfu
(map! :after corfu
      :map corfu-map
      "C-;" #'+corfu/move-to-minibuffer
      "C-:" #'+corfu/smart-sep-toggle-escape
      "C-M-;" #'+corfu/smart-sep-toggle-escape)

;; Vertico/Consult
(defvar +vertico-fd-project-commands
  '(projectile-find-file
    projectile-find-file-other-window
    projectile-find-file-other-frame
    projectile-find-dir
    project-find-file
    +default/find-file-under-here)
  "Commands whose completion covers a project, not a directory.")

(defvar-local +vertico--minibuffer-command nil
  "Command that opened this minibuffer.")

(add-hook! 'minibuffer-setup-hook
  (defun +vertico--record-minibuffer-command-h ()
    (setq +vertico--minibuffer-command this-command)))

(defun +vertico--fd-project-root ()
  (or (when-let ((win (minibuffer-selected-window)))
        (with-current-buffer (window-buffer win)
          (doom-project-root)))
      default-directory))

(defun +vertico--fd-root-and-input ()
  "Return (ROOT . INITIAL) for `consult-fd', or nil when not completing files."
  (let ((input (minibuffer-contents-no-properties))
        (category (vertico--metadata-get 'category)))
    (cond ((or (eq category 'file) minibuffer-completing-file-name)
           (let* ((path (expand-file-name input))
                  (dirp (file-directory-p path)))
             (cons (if dirp (file-name-as-directory path) (file-name-directory path))
                   (if dirp "" (file-name-nondirectory path)))))
          ((or (eq category 'project-file)
               (memq +vertico--minibuffer-command +vertico-fd-project-commands))
           (cons (+vertico--fd-project-root) input)))))

(defun +consult--fd-builder (paths)
  "Like `consult--fd-make-builder' over PATHS, but list the top level on empty input.
A recursive listing of a large tree, such as the home directory, exhausts
Emacs' memory before the first keystroke narrows it."
  (let ((builder (consult--fd-make-builder paths)))
    (lambda (input)
      (pcase-let ((`(,arg . ,opts) (consult--command-split input)))
        (if (string-blank-p arg)
            (cons (append (consult--build-args consult-fd-args) opts
                          (list "--max-depth" "1")
                          (mapcan (lambda (path) (list "--search-path" path)) paths))
                  nil)
          (funcall builder input))))))

(defun +consult/fd (&optional dir initial)
  "Search for files with `fd' in DIR, listing the subtree before INITIAL input."
  (interactive "P")
  (require 'consult)
  (pcase-let* ((`(,prompt ,paths ,dir) (consult--directory-prompt "Fd" dir))
               (default-directory dir)
               (builder (+consult--fd-builder paths))
               (consult-async-min-input 0))
    (find-file (consult--find prompt builder initial))))

(defun +vertico/switch-to-consult-fd ()
  "Search the whole subtree with `+consult/fd', fzf's \\`C-t' style.
From `find-file' the root is the directory typed so far; from a project
file completion it is the project root. Elsewhere, transpose characters."
  (interactive)
  (if-let ((target (+vertico--fd-root-and-input)))
      (progn
        (run-at-time 0 nil (lambda () (+consult/fd (car target) (cdr target))))
        (abort-recursive-edit))
    (call-interactively #'transpose-chars)))

(defun +vertico/switch-to-corfu ()
  "Return a Corfu-originated completion session to Corfu.
In other Vertico sessions, invoke `embark-act'."
  (interactive)
  (if (eq +vertico--minibuffer-command #'+corfu/move-to-minibuffer)
      (vertico-exit-input)
    (call-interactively #'embark-act)))

(map! :after vertico
      :map vertico-map
      "C-t" #'+vertico/switch-to-consult-fd
      "C-;" #'+vertico/switch-to-corfu
      "C-n" #'vertico-next
      "C-p" #'vertico-previous
      "C-S-n" #'vertico-scroll-up
      "C-S-p" #'vertico-scroll-down
      "C-o" #'embark-act)

;; Vertico
(after! vertico
  (setq vertico-cycle t)
  (map! :when (modulep! :editor evil +everywhere)
        :map vertico-map
        "M-RET" #'vertico-exit-input
        "C-SPC" #'+vertico/embark-preview
        "C-j"   #'vertico-next
        "C-M-j" #'vertico-next-group
        "C-k"   #'vertico-previous
        "C-M-k" #'vertico-previous-group
        "C-h" #'backward-delete-char
        "C-n" #'vertico-next
        "C-p" #'vertico-previous
        "C-f" #'forward-char
        "C-S-h" (cmds! (eq 'file (vertico--metadata-get 'category)) #'vertico-directory-up)
        "C-l" (cmds! (eq 'file (vertico--metadata-get 'category)) #'+vertico/enter-or-preview)))

;; generative ai
;; Copilot
(defun +copilot-enable-in-file-h ()
  (when buffer-file-name
    (copilot-mode +1)))

(use-package! copilot
  :commands copilot-mode
  :init
  (add-hook 'prog-mode-hook #'+copilot-enable-in-file-h)
  :config
  (setq copilot-indent-offset-warning-disable t)
  (let ((node-bin (string-trim
                   (shell-command-to-string "mise which node 2>/dev/null")))
        (server-bin (string-trim
                     (shell-command-to-string "mise which copilot-language-server 2>/dev/null"))))
    (when (and (file-exists-p node-bin) (file-exists-p server-bin))
      (setq copilot-server-executable node-bin
            copilot-server-args (list server-bin "--stdio"))))
  (map! :map copilot-completion-map
        "<tab>" #'copilot-accept-completion
        "TAB" #'copilot-accept-completion
        "C-TAB" #'copilot-accept-completion-by-word
        "C-<tab>" #'copilot-accept-completion-by-word
        "M-p" #'copilot-previous-completion
        "M-n" #'copilot-next-completion))

;; Ispell
(setq ispell-dictionary "en")

;; persistent overlays
(after! persistent-overlays
  (setq persistent-overlays-directory "~/.doomemacs.d/.local/etc/overlays/"))
;; (define-globalized-minor-mode global-persistent-overlays-mode persistent-overlays-minor-mode #'persistent-overlays-minor-mode)
;; #'global-persistent-overlays-minor-mode)

;; gptel
(defun +openai/get-api-key ()
  (+1password/with-account-auth
    (auth-source-pick-first-password :host "api.openai.com" :user "srnnkls/api-key")))

(defun +gemini/get-api-key ()
  (+1password/with-account-auth
    (auth-source-pick-first-password :host "generativelanguage.googleapis.com" :user "getml-playground/api-key")))

(defun wrap-with-src-block (str)
  "Wrap the input string STR in an org-mode src block."
  (let ((lang (replace-regexp-in-string "-mode" "" (format "%s" major-mode))))
    (concat "#+begin_src " lang "\n"
            str
            "\n#+end_src\n")))



(defun +gptel--create-workspace-buffer-name ()
  (concat "*gptel:" (+workspace-current-name) "*"))

(defun +gptel--get-workspace-buffer-name ()
  "Check for a buffer name in `+gptel-workspace-buffer-alist' and return its name."
  (let ((workspace-name (+workspace-current-name)))
    (if-let ((buffer-name (cdr (assoc workspace-name +gptel-workspace-buffer-alist))))
        buffer-name
      (+gptel--create-workspace-buffer-name))))

(defun +gptel-workspace-buffer-p (buffer-name &optional _)
  "Check if the given BUFFER-NAME is a gptel workspace buffer."
  (let ((workspace-name (+workspace-current-name)))
    (if-let ((workspace-buffer-name (cdr (assoc workspace-name +gptel-workspace-buffer-alist))))
        (string= workspace-buffer-name buffer-name)
      (string= buffer-name (concat "*gptel:" workspace-name "*")))))

(defun +gptel--create-and-setup-workspace-buffer (buffer-name)
  "Create and set up a gptel workspace buffer."
  (gptel buffer-name (lambda () (+openai/get-api-key)))
  (setf (alist-get (+workspace-current-name) +gptel-workspace-buffer-alist) buffer-name)
  (doom-mark-buffer-as-real-h))

(defun +gptel/toggle (prefix)
  (interactive "P")
  (let ((gptel-existing-workspace-buffer-name (+gptel--get-workspace-buffer-name)))
    (if prefix
        (progn
          (when-let ((existing-buffer (get-buffer gptel-existing-workspace-buffer-name)))
            (kill-buffer existing-buffer))
          (+gptel--create-and-setup-workspace-buffer (+gptel--create-workspace-buffer-name)))
      (unless (get-buffer gptel-existing-workspace-buffer-name)
        (+gptel--create-and-setup-workspace-buffer gptel-existing-workspace-buffer-name)))

    (let ((gptel-workspace-buffer-name (+gptel--get-workspace-buffer-name)))
      (+toggle-buffer gptel-workspace-buffer-name nil t)
      (with-current-buffer gptel-workspace-buffer-name
        (goto-char (point-max))
        (evil-insert-state)))))

(defun +gptel-persist-workspace-buffer ()
  (interactive)
  (let* ((gptel-workspace-buffer-name (alist-get (+workspace-current-name) +gptel-workspace-buffer-alist))
         (chat-dir-base "~/chats/")
         (chat-dir (expand-file-name chat-dir-base))
         (date-prefix (format-time-string "%Y%m%d"))
         (initial-filename-part (concat date-prefix "_"))
         (gptel-buf (get-buffer gptel-workspace-buffer-name)))

    (if gptel-buf
        (progn
          (unless (file-directory-p chat-dir)
            (make-directory chat-dir :parents t)
            (message "Created directory: %s" chat-dir))
          (let ((target-file
                 (minibuffer-with-setup-hook (lambda () (goto-char (point-max)))
                   (read-file-name
                    (format "Save %s as: " gptel-workspace-buffer-name)
                    chat-dir                ; Directory part of the path
                    initial-filename-part   ; Default filename if user clears input & hits RET
                    nil                     ; Mustmatch: nil (allow new file/overwrite)
                    initial-filename-part   ; Initial input for the filename part (pre-populates)
                    ))))
            (if (and target-file (not (string-empty-p target-file)))
                (if (and (file-exists-p target-file) (file-directory-p target-file))
                    (message "Save cancelled: '%s' is an existing directory." target-file)
                  (progn
                    (with-current-buffer (+gptel--get-workspace-buffer-name)
                      (write-file target-file)
                      (set-visited-file-name target-file)
                      (set-buffer-modified-p nil)
                      (save-excursion (goto-char (point-min)) (org-set-property "CREATED" (format-time-string "<%Y-%m-%d %H:%M>"))))
                    (setf (alist-get (+workspace-current-name) +gptel-workspace-buffer-alist) (buffer-name gptel-buf))))))))))

(after! gptel
  (defun +gptel--get-models ()
    "Return a list suitable for `completing-read` with model details.
Each element is (DISPLAY-STRING BACKEND-OBJECT MODEL-PLIST).
`DISPLAY-STRING` is 'backend-name:model-name'.
`BACKEND-OBJECT` is the gptel backend object.
`MODEL-PLIST` is the property list for the model."
    (cl-loop
     for (name . backend) in gptel--known-backends
     nconc (cl-loop for model in (gptel-backend-models backend)
                    collect (list (concat name ":" (gptel--model-name model))
                                  backend
                                  model))))


  (defun +gptel--format-model-annotation (model-plist)
    "Format model details from MODEL-PLIST into a string for completion annotation.
Returns nil or an empty string if no details found or input is invalid."
    (when (plistp model-plist)
      (let* ((description    (plist-get model-plist :description))
             (capabilities   (plist-get model-plist :capabilities))
             (context-window (plist-get model-plist :context-window))
             (input-cost     (plist-get model-plist :input-cost))
             (output-cost    (plist-get model-plist :output-cost))
             (cutoff-date    (plist-get model-plist :cutoff-date)))
        ;; Only format if there's *something* to show
        (when (or description capabilities context-window input-cost output-cost cutoff-date)
          (concat
           ;; Column 1: Description (aligned to column 40)
           (propertize " " 'display '(space :align-to 40))
           (if description (truncate-string-to-width description 70 nil t t t) "")

           ;; Column 2: Capabilities (aligned to column 112)
           (propertize " " 'display '(space :align-to 112))
           (if capabilities (truncate-string-to-width (prin1-to-string capabilities) 21 nil t t t) "")

           ;; Column 3: Context Window (aligned to column 134)
           (propertize " " 'display '(space :align-to 134))
           (if context-window (format "%5dk" context-window) "")

           ;; Column 4: Costs (Input/Output, aligned to column 142 for input, 153 for output)
           (propertize " " 'display '(space :align-to 142))
           (if input-cost (format "$%5.2f in" input-cost) "")
           (if (and input-cost output-cost) "," "") ; Separator
           (propertize " " 'display '(space :align-to 153))
           (if output-cost (format "$%6.2f out" output-cost) "")

           ;; Column 5: Cutoff Date (aligned to column 166)
           (propertize " " 'display '(space :align-to 166))
           (if cutoff-date cutoff-date ""))))))

  (after! marginalia
    (add-to-list 'marginalia-annotators
                 '(gptel-model +gptel--marginalia-annotate-model)))

  (defun +gptel--marginalia-annotate-model (cand)
    "Annotate GPTel model candidates in completing-read."
    (let* ((models (+gptel--get-models))
           (entry (assoc cand models)))
      (when entry
        (+gptel--format-model-annotation (nth 2 entry)))))

  (defun gptel-switch-model ()
    "Interactively select and globally set model and backend using Marginalia/Vertico."
    (interactive)
    (let* ((models-alist (+gptel--get-models))
           (current (when (and gptel-backend gptel-model (gptel--model-name gptel-model))
                      (concat (gptel-backend-name gptel-backend) ":" (gptel--model-name gptel-model))))
           (choice (completing-read "Select model: " models-alist nil t nil nil current 'gptel-model)))
      (when (and choice (not (string-empty-p choice)))
        (let ((entry (assoc choice models-alist)))
          (if (and entry (nth 1 entry) (nth 2 entry))
              (progn
                (gptel--set-with-scope 'gptel-backend (nth 1 entry))
                (gptel--set-with-scope 'gptel-model (nth 2 entry))
                (message "Switched to model: %s (Backend: %s)"
                         (gptel--model-name (nth 2 entry))
                         (gptel-backend-name (nth 1 entry))))
            (message "Could not set model: Invalid selection or model data corrupted."))))))

  (map! :map gptel-mode-map
        :niv "C-c m" #'gptel-switch-model))

;; (defun +aider/toggle ()
;;   (interactive)
;;   (if (get-buffer (aider-buffer-name))
;;       (progn
;;         (+toggle-buffer (aider-buffer-name) nil t)
;;         (with-current-buffer "*aider*"
;;           (goto-char (point-max))
;;           (evil-insert-state)))
;;     (aider-run-aider)
;;     (doom-mark-buffer-as-real-h)))

(use-package! inline-diff
  :after
  gptel-rewrite)

(use-package! gptel-rewrite
  :after
  gptel
  :config
  (map! :map gptel-rewrite-mode-map
        :niv "C-c i" #'gptel--rewrite-inline-diff)
  (defun gptel--rewrite-inline-diff (&optional ovs)
    "Start an inline-diff session on OVS."
    (interactive (list (gptel--rewrite-overlay-at)))
    (unless (require 'inline-diff nil t)
      (user-error "Inline diffs require the inline-diff package."))
    (when-let* ((ov-buf (overlay-buffer (or (car-safe ovs) ovs)))
                ((buffer-live-p ov-buf)))
      (with-current-buffer ov-buf
        (cl-loop for ov in (ensure-list ovs)
                 for ov-beg = (overlay-start ov)
                 for ov-end = (overlay-end ov)
                 for response = (overlay-get ov 'gptel-rewrite)
                 do (delete-overlay ov)
                 (inline-diff-words
                  ov-beg ov-end response)))))
  (when (boundp 'gptel--rewrite-dispatch-actions)
    (add-to-list
     'gptel--rewrite-dispatch-actions '(?i "inline-diff")
     'append)))

(setq +gptel-commit-model "gemini-flash-lite-latest")

(defun +gptel-create-commit-message ()
  "Generate a commit message for staged changes using gptel-request"
  (interactive)
  (let ((diff-text
         (with-temp-buffer
           (magit-insert-staged-changes)
           (buffer-substring-no-properties (point-min) (point-max)))))
    (if (string-empty-p (string-trim diff-text))
        (message "No staged changes to generate commit message from.")
      (let (gptel-model +gptel-commit-model)
        (gptel-request diff-text
                       :system (concat "Generate a concise and conventional commit message for the following diff. "
                                       "Follow the Conventional Commits specification (e.g., feat:, fix:, chore:). "
                                       "The subject line should be 50 characters or less. "
                                       "If a body is needed, separate it from the subject with a blank line. "
                                       "Output only the commit message itself.")
                       :callback
                       (lambda (response info)
                         (if (not response)
                             (message "gptel: Commit message generation failed. Status: %s" (plist-get info :status))
                           (let ((trimmed-response (string-trim response))
                                 (commit-buffer-name "COMMIT_EDITMSG"))
                             (if (and (get-buffer commit-buffer-name)
                                      (string= (buffer-name (current-buffer)) commit-buffer-name))
                                 (progn
                                   (insert trimmed-response))
                               (kill-new trimmed-response))))))))))

(after! git-commit
  (map! :map git-commit-mode-map
        "C-c C-<return>" #'+gptel-create-commit-message))

;; minuet
(use-package! minuet
  :commands (minuet-show-suggestion minuet-complete-with-minibuffer
                                    minuet-auto-suggestion-mode)
  :config
  (setq minuet-provider 'openai-fim-compatible)
  (add-hook! 'minuet-active-mode-hook #'evil-normalize-keymaps))

;; herdr
(defun +herdr-terminal-exec-cooked (fn buffer program args)
  "Attach PROGRAM with ARGS into BUFFER as a cooked terminal.
Backends other than cooked go to FN, herdr's own dispatch.  Detaching is
a `kill-buffer', so the attach client is not one to ask about first."
  (if (eq herdr-terminal-backend 'cooked)
      (with-current-buffer (+cooked-exec buffer program args)
        (setq-local cooked-confirm-kill nil)
        (set-process-query-on-exit-flag (get-buffer-process (current-buffer)) nil)
        (current-buffer))
    (funcall fn buffer program args)))

(defun +herdr-cooked-report-focus (fn)
  "Report focus to a herdr terminal's client, dropping the focus-out.
Emacs going away is not the pane going away, and herdr's own client keeps
reporting for it; `herdr-report-focus-loss' turns the report back on.  FN
is `cooked--report-focus', which every other buffer still reaches."
  (unless (and herdr-terminal-id
               (not herdr-report-focus-loss)
               (not (cooked--focused-p)))
    (funcall fn)))

(defun +herdr-terminal-providers ()
  "Return the terminal emulators available for attaching herdr terminals.
Herdr names the ones it dispatches on in `herdr-terminal-backend''s type;
cooked is the one `+herdr-terminal-exec-cooked' adds."
  (let ((declared (delq 'auto
                        (mapcar (lambda (choice) (car (last choice)))
                                (cdr (get 'herdr-terminal-backend 'custom-type))))))
    (seq-filter (lambda (provider)
                  (or (featurep provider) (locate-library (symbol-name provider))))
                (cons 'cooked declared))))

(defun +herdr-read-terminal-provider ()
  "Read the terminal emulator one herdr attach should use."
  (let* ((providers (mapcar #'symbol-name (+herdr-terminal-providers)))
         (default (or (car (member (symbol-name herdr-terminal-backend) providers))
                      (car providers))))
    (intern (completing-read (format-prompt "Terminal" default)
                             providers nil t nil nil default))))

(defun +herdr-call-with-terminal (provider command)
  "Call COMMAND with PROVIDER attaching whatever terminals it opens."
  (let ((herdr-terminal-backend provider))
    (call-interactively command)))

(defun +herdr/jump-with-terminal (provider)
  "Jump to a herdr session, reading the terminal PROVIDER that shows it."
  (interactive (list (+herdr-read-terminal-provider)))
  (+herdr-call-with-terminal provider #'herdr-jump))

(defun +herdr/status-visit-with-terminal (provider)
  "Show the herdr session at point in the terminal emulator PROVIDER."
  (interactive (list (+herdr-read-terminal-provider)))
  (+herdr-call-with-terminal provider #'herdr-status-visit))

(defun +herdr/status ()
  "Show the herdr dashboard on the project the current workspace holds.
A workspace pinned to a project opens scoped to it, wherever point
happens to be; the session workspaces hold no project and open the
dashboard across all of them.  `herdr-status-toggle-project' switches an
open dashboard either way, and reopening it starts from the workspace
again."
  (interactive)
  (if-let* (((bound-and-true-p persp-mode))
            ((+workspace-pinned-p))
            (root (+workspace-project-root)))
      (let ((default-directory (file-name-as-directory root)))
        (condition-case nil
            (herdr-project-status)
          (user-error (herdr-status))))
    (herdr-status)))

(use-package! herdr
  :load-path "~/projects/herdr.el"
  :commands (herdr-attach-agent herdr-attach-pane herdr-attach-session
                                herdr-assign-project-session herdr-jump)
  :init
  (set-popup-rule! "^\\*herdr: " :quit nil :ttl nil :side 'right :width 120
    :slot +agent-window-slot)
  (setq herdr-use-side-window nil
        herdr-terminal-backend 'ghostel
        herdr-state-file (file-name-concat doom-state-dir "herdr/project-sessions.eld"))
  :config
  (advice-add 'herdr--terminal-exec-1 :around #'+herdr-terminal-exec-cooked)
  (with-eval-after-load 'cooked
    (advice-add 'cooked--report-focus :around #'+herdr-cooked-report-focus)))

(use-package! herdr-agent
  :commands (herdr-toggle-agent herdr-switch-agent
             herdr-message-send herdr-message-send-session)
  :init
  (setq herdr-message-read-function #'herdr-message-read-field)
  (map! :g "s-a" #'herdr-toggle-agent
        :g "s-m" #'herdr-message-send
        :g "s-M" #'herdr-message-send-session)
  :config
  ;; Landing in an agent's prompt means landing in the state that types at it.
  (add-hook 'herdr-terminal-focus-functions #'evil-insert-state))

(use-package! herdr-transient
  :commands herdr-transient)

(use-package! herdr-status
  :commands (herdr-status herdr-project-status herdr-status-filter
                          herdr-status-switch herdr-status-toggle-project)
  :init
  (setq herdr-status-attached-glyph nil
        herdr-status-buffer-name-function #'herdr-status-workspace-buffer-name)
  :config
  (load! "lisp/+herdr-peers")
  (add-to-list 'evil-snipe-disabled-modes 'herdr-status-mode)
  ;; memex adds the dashboard's searches; pull it in before remapping them.
  (when (require 'memex-herdr nil t)
    (memex-herdr-install-dashboard))
  (transient-suffix-put 'herdr-status-dispatch "g" :key "gr")
  (when (ignore-errors (transient-get-suffix 'herdr-status-dispatch "S"))
    (transient-suffix-put 'herdr-status-dispatch "S" :key "m"))
  (when (ignore-errors (transient-get-suffix 'herdr-status-dispatch "s"))
    (transient-remove-suffix 'herdr-status-dispatch "s"))
  (transient-append-suffix 'herdr-status-dispatch 'herdr-status-visit-other-window
    '("s" "switch" herdr-status-switch))
  (transient-append-suffix 'herdr-status-dispatch 'herdr-status-visit-other-window
    '("V" "terminal" +herdr/status-visit-with-terminal))
  (transient-suffix-put 'herdr-status-dispatch "h" :key "H")
  (map! :map herdr-status-mode-map
        :n "c"   #'+herdr-peers/close-round
        :n "RET" #'herdr-status-visit
        :n [S-return] #'+ws-pin/herdr-attach-in-project-workspace
        :n "o"   #'herdr-status-visit-other-window
        :n "s"   #'herdr-status-switch
        :n "m"   #'memex-herdr-dispatch
        :n "P"   #'herdr-status-prompt
        :n "R"   #'herdr-status-rename
        :n "x"   #'herdr-status-stop
        :n "d"   #'herdr-status-detach
        :n "D"   #'herdr-status-detach
        :n "f"   #'herdr-status-filter
        :n "O"   #'herdr-status-sort
        :n "u"   #'herdr-status-toggle-grouping
        :n "U"   #'herdr-status-group-by
        :n "h"   #'evil-backward-char
        :n "l"   #'evil-forward-char
        :n "H"   #'herdr-herd-dispatch
        :n "e"   #'herdr-status-toggle-expanded
        :n "p"   #'herdr-status-toggle-project
        :n "t"   #'herdr-status-toggle-details
        :n "gr"  #'herdr-status-refresh
        :n "V"   #'+herdr/status-visit-with-terminal
        :n "n"   #'herdr-status-new-agent
        :n "N"   #'herdr-status-new-agent-of-harness
        :n ","   #'herdr-transient
        :n "q"   #'quit-window
        :n "?"   #'herdr-status-dispatch))

(use-package! tropos-status
  :commands (tropos-status)
  :config
  (map! :map tropos-status-mode-map
        :n "RET" #'tropos-status-visit
        :n "q"   #'quit-window
        :n "gr"  #'tropos-status-refresh
        :n "?"   #'tropos-status-dispatch))

(use-package! tropos-transient
  :commands (tropos-dispatch tropos-new-scope tropos-work-on))

(use-package! tropos-herdr
  :after herdr-status)

(use-package! limen-herdr
  :demand t
  :config
  (limen-herdr-mode 1))

(use-package! limen-herdr-claude
  :after limen-herdr
  :demand t
  :custom
  (limen-herdr-claude-auto-adopt-predicate #'limen-herdr-claude-known-project-p)
  :config
  (limen-herdr-claude-auto-adopt-mode 1))

(use-package! limen
  :custom
  (limen-readable-virtual-buffer-condition t)
  (limen-confine-to-project nil))

(use-package! limen-trail
  :config
  (limen-trail-mode 1))

(use-package! limen-hooks
  :after limen-herdr
  :custom
  (limen-hooks-review-edits t)
  (limen-hooks-context-attached-only t)
  :config
  (limen-hooks-mode 1))

(use-package! limen-message
  :after limen-herdr
  :demand t
  :custom
  (limen-message-context t)
  (limen-message-summary t)
  (limen-message-status t)
  (limen-message-models
   '((claude :command "/model %s"
             :models ("claude-opus-5-5" "claude-opus-5-5[1m]"
                      "claude-sonnet-5" "claude-sonnet-5[1m]"
                      "claude-fable-5-1" "claude-fable-5-1[1m]"
                      "claude-haiku-4-5-20251001"
                      "gpt-6-astra" "gpt-6-astra[1m]"
                      "gpt-6-sol" "gpt-6-sol[1m]"
                      "gpt-6-luna" "gpt-6-luna[1m]")
             :effort "/effort %s"
             :efforts ("low" "medium" "high" "xhigh" "max" "ultracode" "auto"))
     (codex :command limen-message-codex-model
            :models ("gpt-6-astra" "gpt-6-sol" "gpt-6-luna"))))
  :config
  (limen-message-enable))

(use-package! limen-model
  :after limen-hooks
  :config
  (limen-model-mode 1))

(use-package! limen-usage
  :after limen-hooks
  :custom
  (limen-usage-limits '(("\\[1m\\]" . 1000000)
                        ("\\`gpt-" . 272000)))
  :config
  (limen-usage-mode 1))

(use-package! cera
  :load-path "~/projects/cera"
  :defer t
  :init
  (setq cera-input-fontifier #'cera-fontify-input-as-markdown
        cera-frame-scroll-parent t
        cera-space-below 16))

(use-package! evil-cera
  :after (evil cera)
  :demand t)

(use-package! corfu-cera
  :after (corfu cera)
  :demand t)

(use-package! limen-complete
  :after limen-hooks
  :config
  (limen-complete-mode 1))

(use-package! limen-inbox
  :after limen-hooks
  :custom
  (limen-inbox-answer t)
  (limen-inbox-inline-notes t)
  (limen-inbox-answer-submit-eagerly t)
  (limen-inbox-attached-only nil)
  :config
  (limen-inbox-mode 1))

(use-package! limen-herd
  :after limen-hooks
  :config
  (limen-herd-mode 1)
  (with-eval-after-load 'herdr-herd
    (transient-append-suffix 'herdr-herd-dispatch '(0 -1 -1)
      '("n" "notices" limen-herd-dispatch))))

(use-package! limen-herdr-claude
  :after limen-herdr
  :commands (limen-herdr-claude-adopt limen-herdr-claude-auto-adopt-mode))

(use-package! limen-herdr-transient
  :commands limen-herdr-transient)

;; memex
(use-package! lectio
  :load-path "~/projects/lectio"
  :defer t)

(defvar +memex-query-style 'evil
  "How a memex search's query carries into what it shows: `evil' or `consult'.
`evil' makes it the active evil search, highlighted until ESC and walked
with n and N.  `consult' opens `consult-line' on a transcript with the
query as its input; a preview is still highlighted the evil way, since
the search's own minibuffer is up.")

(defun +memex--evil-search (window query)
  "Make QUERY the active evil search in WINDOW, highlighting every match."
  (with-selected-window window
    (let* ((evil-ex-search-vim-style-regexp nil)
           (pattern (evil-ex-make-search-pattern
                     (memex-search-query-regexp query))))
      (setq evil-ex-search-pattern pattern
            evil-ex-search-direction 'forward)
      (evil-ex-search-activate-highlight pattern))))

(defun +memex/highlight-query (window query)
  "Carry a memex search's QUERY into WINDOW the way `+memex-query-style' says."
  (if (and (eq +memex-query-style 'consult) (not (active-minibuffer-window)))
      (run-at-time 0 nil (lambda ()
                           (when (window-live-p window)
                             (select-window window)
                             (consult-line query))))
    (+memex--evil-search window query)))

(defun +memex/toggle-query-style ()
  "Switch memex between the evil search and `consult-line' for a query."
  (interactive)
  (setq +memex-query-style (if (eq +memex-query-style 'evil) 'consult 'evil))
  (message "memex query: %s" +memex-query-style))

(use-package! memex
  :load-path "~/projects/memex.el"
  :commands (memex-search memex-search-messages memex-search-sessions
                          memex-view-session memex-usage)
  :init
  (set-popup-rule! "^\\*memex session " :quit nil :ttl nil :side 'right :width 120
    :slot +agent-window-slot)
  (setq memex-view-display-action nil
        memex-search-auto-preview t
        memex-search-highlight-function #'+memex/highlight-query)
  :config
  (map! :map memex-search-map
        "M-s m" #'memex-search-cycle-mode
        "M-s g" #'memex-search-toggle-grouping
        "M-s s" #'memex-search-in-selected-session))

(use-package! memex-status
  :load-path "~/projects/memex.el"
  :commands (memex-status memex-project-status)
  :config
  (add-to-list 'evil-snipe-disabled-modes 'memex-status-mode)
  (transient-suffix-put 'memex-status-dispatch "g" :key "gr")
  (transient-suffix-put 'memex-status-dispatch "P" :key "p")
  (map! :map memex-status-mode-map
        :n "RET" #'memex-status-visit
        :n "o"   #'memex-status-visit-other-window
        :n "r"   #'memex-status-resume
        :n "w"   #'memex-status-copy-command
        :n "s"   #'memex-status-search
        :n "S"   #'memex-status-search-dispatch
        :n "f"   #'memex-status-filter
        :n "p"   #'memex-status-toggle-project
        :n "O"   #'memex-status-sort
        :n "L"   #'memex-status-set-limit
        :n "gr"  #'memex-status-refresh
        :n "q"   #'quit-window
        :n "?"   #'memex-status-dispatch))

(use-package! memex-herdr
  :load-path "~/projects/memex.el"
  :commands (memex-herdr-resume memex-herdr-open-agent-session
                                memex-herdr-switch-session
                                memex-herdr-dispatch memex-herdr-search))

(use-package! memex-anchor
  :load-path "~/projects/memex.el"
  :commands (memex-anchor-show))

(use-package! memex-org
  :load-path "~/projects/memex.el"
  :commands memex-org-capture)

(use-package! memex-embark
  :load-path "~/projects/memex.el"
  :after (memex embark))

(use-package! memex-evil
  :load-path "~/projects/memex.el"
  :after (memex-view evil))

(defun +load-session-routing-h ()
  (load! "lisp/+server")
  (load! "lisp/+workspace-pins")
  (+server-claim-socket-h))

(add-hook 'doom-after-init-hook #'+load-session-routing-h 90)

(defvar +term-workspace-name "term"
  "Workspace that terminal (tty) frames live in.")

(defun +term-frame-p (frame)
  "Non-nil when FRAME is an emacsclient tty frame.
The daemon's own initial frame is a tty frame too, but carries no client."
  (and (frame-live-p frame)
       (frame-parameter frame 'client)
       (not (display-graphic-p frame))))

(defun +term-workspace-enter-h (frame)
  "Put FRAME in the term workspace.
`server-after-make-frame-hook' runs without selecting the new frame, so the
frame has to come in as an argument."
  (when (and (+term-frame-p frame)
             (bound-and-true-p persp-mode))
    (with-selected-frame frame
      (+workspace-switch +term-workspace-name t))))

(defun +term-workspace-exit-h (_frame)
  "Drop the term workspace once its last tty frame is gone."
  (when (and (bound-and-true-p persp-mode)
             (+workspace-exists-p +term-workspace-name)
             (not (cl-find-if #'+term-frame-p (frame-list))))
    (+workspace-kill +term-workspace-name t)))

(defun +term-workspace-associate-a (fn frame &optional new-frame-p)
  "Send tty frames straight to the term workspace.
`+workspaces-associate-frame-fn' mints a fresh #N workspace per client frame,
which the enter hook then switches away from, leaving it orphaned."
  (if (+term-frame-p frame)
      (when (bound-and-true-p persp-mode)
        (with-selected-frame frame
          (+workspace-switch +term-workspace-name t)
          (persp-set-frame-buffer-predicate frame)))
    (funcall fn frame new-frame-p)))

(advice-add '+workspaces-associate-frame-fn :around #'+term-workspace-associate-a)

(defun +term-workspace-show-file-h (&rest _)
  "Show the term workspace's own buffer instead of the fallback.
A GUI frame switching into it restores the window configuration the workspace
was born with, which is the dashboard the tty frame never displayed."
  (when (and (equal (+workspace-current-name) +term-workspace-name)
             (not (doom-real-buffer-p (current-buffer))))
    (when-let* ((buf (cl-find-if #'doom-real-buffer-p (+workspace-buffer-list))))
      (switch-to-buffer buf))))

(add-hook 'persp-activated-functions #'+term-workspace-show-file-h)

(add-hook 'after-make-frame-functions #'+term-workspace-enter-h 90)
(add-hook 'after-delete-frame-functions #'+term-workspace-exit-h)

(defun +server-execute-in-frame-a (fn proc files nowait commands evalexprs dontkill frame tty-name)
  "Visit the client's files in the client's own FRAME.
`server-execute' hands `server-switch-buffer' whatever frame happens to be
selected, so with a GUI frame around, `et' opens a tty frame and then shows the
file in the GUI window instead."
  (if (frame-live-p frame)
      (with-selected-frame frame
        (funcall fn proc files nowait commands evalexprs dontkill frame tty-name))
    (funcall fn proc files nowait commands evalexprs dontkill frame tty-name)))

(advice-add 'server-execute :around #'+server-execute-in-frame-a)

(setq +dashboard-pwd-policy (expand-file-name command-line-default-directory))
(remove-hook 'persp-created-functions #'+dashboard--persp-record-project-h)
(remove-hook 'persp-before-switch-functions #'+dashboard--persp-record-project-h)
(remove-hook 'persp-activated-functions #'+dashboard--persp-detect-project-h)
(with-current-buffer (doom-fallback-buffer)
  (setq-local default-directory +dashboard-pwd-policy))

(defun +scratch-buffer-directory-a (fn &optional dont-restore-p mode directory project-name)
  "Root a scratch buffer where the session starts when its caller gives no DIRECTORY.
`doom-scratch-buffer' stores DIRECTORY as is, and a nil `default-directory'
breaks every hook that walks the buffer list, magit's auto-revert first."
  (funcall fn dont-restore-p mode (or directory +dashboard-pwd-policy) project-name))

(advice-add 'doom-scratch-buffer :around #'+scratch-buffer-directory-a)

;; workspace pins
(setq +workspaces-on-switch-project-behavior t
      doom-scratch-initial-major-mode 'org-mode
      doom-scratch-default-file "default")
(map! :g "s-s" #'+workspace/toggle-scratch-buffer
      :leader :desc "Toggle scratch buffer" "x" #'+workspace/toggle-scratch-buffer)
(map! :g "s-," #'+workspace/lift-buffer)
(map! :leader
      :desc "Find in project" "SPC" #'+project/find
      (:prefix-map ("TAB" . "workspace")
       :desc "Switch workspace" "TAB" #'+workspace/switch
       :desc "New unpinned workspace" "n" #'+workspace/new
       :desc "New pinned project workspace" "N" #'+workspace/new-pinned-project
       :desc "Lift buffer into its workspace" "L" #'+workspace/lift-buffer
       :desc "Pin workspace to project" "P" #'+workspace/pin-project
       :desc "Terminal in project" "t" #'+ghostel/start-in-project)
      (:prefix "b"
       :desc "Lift buffer into its workspace" "L" #'+workspace/lift-buffer
       :desc "Drop buffer into main" "D" #'+workspace/drop-buffer
       :desc "Send buffer to workspace" "W" #'+workspace/send-buffer)
      (:prefix ("r" . "herdr")
       :desc "Status dashboard"           "r" #'+herdr/status
       :desc "Project status dashboard"   "P" #'herdr-project-status
       :desc "Global status dashboard"    "G" #'herdr-status
       :desc "Herdr menu"                 "R" #'herdr-transient
       :desc "Limen integration"          "e" #'limen-herdr-transient
       :desc "Jump to agent session"      "j" #'herdr-jump
       :desc "Jump in chosen terminal"    "t" #'+herdr/jump-with-terminal
       :desc "Switch agent in workspace"  "a" #'herdr-switch-agent
       :desc "Switch agent anywhere"      "A" (cmd! (herdr-switch-agent t))
       :desc "Attach pane"                "p" #'herdr-attach-pane
       :desc "Route project to session"   "s" #'herdr-assign-project-session
       (:prefix ("m" . "memex")
        :desc "Search"         "s" #'memex-search
        :desc "Search messages" "m" #'memex-search-messages
        :desc "Search sessions" "S" #'memex-search-sessions
        :desc "View session"   "v" #'memex-view-session
        :desc "Transcript of agent here" "a" #'memex-herdr-switch-session
        :desc "Transcript of any agent"  "A" (cmd! (memex-herdr-switch-session t))
        :desc "Usage"          "u" #'memex-usage
        :desc "Toggle query style" "t" #'+memex/toggle-query-style
        :desc "Resume record"  "r" #'memex-herdr-resume
        :desc "Show in agent"  "a" #'memex-anchor-show
        :desc "Capture to org" "c" #'memex-org-capture)))

;; agent-shell
(defun +agent-shell--buffer ()
  "Return the first agent-shell buffer, if any."
  (cl-find-if (lambda (buf)
                (string-match-p " Agent @ " (buffer-name buf)))
              (buffer-list)))

(defun +agent-shell/toggle ()
  "Toggle agent-shell window, creating session if needed."
  (interactive)
  (if-let ((buffer (+agent-shell--buffer)))
      (if-let ((window (get-buffer-window buffer)))
          (delete-window window)
        (pop-to-buffer buffer))
    (agent-shell)))

(use-package! agent-shell
  :commands (agent-shell agent-shell-anthropic-start-claude-code)
  :init
  (set-popup-rule! " Agent @ " :quit nil :ttl nil :side 'right :width 120 :slot 1)
  (map! :leader
        (:prefix "o"
         :desc "Agent shell" "a" #'agent-shell))
  :config
  (setq agent-shell-anthropic-authentication
        (agent-shell-anthropic-make-authentication :login t)))

;;; Eat Rendering Optimization (anti-flicker)

(defvar +claude-eat-anti-flicker t
  "Enable flicker reduction for eat in Claude Code sessions.")

(defvar +claude-eat-render-delay 0.005
  "Render delay for eat optimization (seconds).")

(defvar-local +claude-eat-render-queue nil
  "Queue for eat rendering operations.")

(defvar-local +claude-eat-render-timer nil
  "Timer for batched eat rendering.")

(defun +claude-eat-session-p ()
  "Check if current buffer is a Claude Code eat session."
  (and (eq major-mode 'eat-mode)
       (bound-and-true-p eat-terminal)
       (string-match-p "^\\*claude-code\\[" (buffer-name))))

(defun +claude-eat-smart-renderer (orig-fun &rest args)
  "Optimize eat rendering for Claude Code sessions.
ORIG-FUN is the original function, ARGS are its arguments."
  (if (or (not +claude-eat-anti-flicker)
          (not (+claude-eat-session-p)))
      (apply orig-fun args)
    (let* ((process (get-buffer-process (current-buffer)))
           (output (when (and process (car args))
                     (if (stringp (car args)) (car args) "")))
           ;; Detect status line updates (cursor save/restore + positioning)
           (status-line-update (and output
                                    (or (string-match-p "\0337.*\0338" output)  ; Save/restore cursor
                                        (string-match-p "\033\\[\\([0-9]+\\);\\([0-9]+\\)H" output))))  ; Cursor positioning
           (complex-redraw (and output
                                (string-match-p "\033\\[[0-9]*A.*\033\\[K.*\033\\[[0-9]*A.*\033\\[K" output)))
           (escape-count (when output (cl-count ?\033 output)))
           (output-length (when output (length output)))
           (escape-density (if (and output (> output-length 0))
                               (/ (float escape-count) output-length)
                             0)))

      (if (or complex-redraw
              status-line-update  ;; NEW: catch status line updates
              (> escape-density 0.3)
              +claude-eat-render-queue)
          (progn
            (push args +claude-eat-render-queue)
            (when +claude-eat-render-timer
              (cancel-timer +claude-eat-render-timer))
            (setq +claude-eat-render-timer
                  (run-at-time +claude-eat-render-delay nil
                               (lambda (buf orig-fn)
                                 (when (buffer-live-p buf)
                                   (with-current-buffer buf
                                     (when +claude-eat-render-queue
                                       (let ((inhibit-redisplay t)
                                             (queued (nreverse +claude-eat-render-queue)))
                                         (setq +claude-eat-render-queue nil
                                               +claude-eat-render-timer nil)
                                         (dolist (arg-list queued)
                                           (apply orig-fn arg-list)))))))
                               (current-buffer)
                               orig-fun)))
        (apply orig-fun args)))))

(defun +claude-configure-eat-buffer ()
  "Configure eat buffer for Claude Code optimization."
  (when (+claude-eat-session-p)
    ;; Reduce flicker
    (setq-local cursor-in-non-selected-windows nil)
    (setq-local blink-cursor-mode nil)

    ;; Increase process buffering
    (when-let ((proc (get-buffer-process (current-buffer))))
      (set-process-query-on-exit-flag proc nil)
      (when (fboundp 'process-put)
        (process-put proc 'read-output-max 4096)))))

(defun +claude/toggle-eat-optimization ()
  "Toggle eat rendering optimization for Claude Code."
  (interactive)
  (setq +claude-eat-anti-flicker (not +claude-eat-anti-flicker))
  (if +claude-eat-anti-flicker
      (progn
        (when (fboundp 'eat--filter)
          (advice-add 'eat--filter :around #'+claude-eat-smart-renderer))
        (when (fboundp 'eat--process-output-queue)
          (advice-add 'eat--process-output-queue :around #'+claude-eat-smart-renderer))
        (message "Eat optimization enabled (smoother display)"))
    (when (fboundp 'eat--filter)
      (advice-remove 'eat--filter #'+claude-eat-smart-renderer))
    (when (fboundp 'eat--process-output-queue)
      (advice-remove 'eat--process-output-queue #'+claude-eat-smart-renderer))
    (message "Eat optimization disabled (maximum responsiveness)")))

;; (after! eat
;;   ;; Hook to configure new eat buffers
;;   (add-hook 'eat-mode-hook #'+claude-configure-eat-buffer)

;;   ;; Add rendering optimization
;;   (when +claude-eat-anti-flicker
;;     (when (fboundp 'eat--filter)
;;       (advice-add 'eat--filter :around #'+claude-eat-smart-renderer))
;;     (when (fboundp 'eat--process-output-queue)
;;       (advice-add 'eat--process-output-queue :around #'+claude-eat-smart-renderer))))

;; org-modern (configure Doom's +pretty org-modern)
(after! org-modern
  (setq org-modern-table nil)
  (setq org-modern-star 'replace
        org-modern-replace-stars "◉○✸•◦"))

(defun +org-blank-leading-stars ()
  "Blank a headline's leading stars, keeping the columns they occupy.
`org-modern-hide-stars' switches itself off under `org-indent-mode', leaving
the stars to `org-hide'.  A ligature font composes `**' into one glyph that
renders in the final star's level face, so the colour trick alone shows
through; a display string suppresses the composition outright."
  (let ((beg (match-beginning 1))
        (end (match-end 1)))
    (when (> end beg)
      (put-text-property beg end 'display (make-string (- end beg) ?\s))))
  nil)

(defun +org-blank-leading-stars-h ()
  (font-lock-add-keywords
   nil '(("^\\(\\*+\\)\\* " (0 (+org-blank-leading-stars)))) 'append))

(add-hook 'org-mode-hook #'+org-blank-leading-stars-h)

(use-package! org-modern-indent
  :after org
  :config
  (add-hook 'org-mode-hook #'org-modern-indent-mode 90))

;; (use-package! org-pandoc-import
;;   :after org
;;   :config
;;   (org-pandoc-import-transient-mode 1))

(use-package! jupyter-repl
  :defer t
  :config
  (setq jupyter-repl-echo-eval-p t)
  (set-popup-rule! "^\\*jupyter-repl" :quit nil :ttl nil :side 'right :width 100 :slot 1 :modeline t)
  (set-popup-rule! "^\\*jupyter-kernels" :select t :side 'right :width 121 :slot 1)
  (after! savehist
    (add-to-list 'savehist-additional-variables 'jupyter-server-kernel-names))

  (map! :map jupyter-repl-mode-map
        :g "s-'" #'jump-to-previous-window
        :niv "C-r" #'+jupyter/search-repl-history
        :n "C-p" #'jupyter-repl-history-previous
        :n "C-n" #'jupyter-repl-history-next
        :i "M-p" #'jupyter-repl-history-previous-matching
        :i "M-n" #'jupyter-repl-history-next-matching
        :i "C-p" #'complete-previous-or-repl-history-previous
        :i "C-n" #'complete-next-or-repl-history-next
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

(after! jupyter
  (map! :leader
        (:prefix "j"
         :desc "Switch to repl" "j" #'+complete/jupyter-repl)))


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

(defun +complete/jupyter-repl ()
  "switch to another jupyter repl buffer."
  (interactive)
  (let* ((buffers (jupyter-repl-available-repl-buffers))
         (buffer-names (mapcar #'buffer-name buffers))
         (selected-buffer (completing-read "switch to repl: " buffer-names)))
    (when selected-buffer
      (pop-to-buffer selected-buffer))))

(defun +jupyter/search-repl-history ()
  "Search jupyter REPL history and insert selected item."
  (interactive)
  (when (bound-and-true-p jupyter-repl-history)
    (let ((item (completing-read "Search repl: "
                                 (seq-filter #'stringp (ring-elements jupyter-repl-history)))))
      (when item (insert item)))))





(defun jump-to-previous-window ()
  (interactive)
  (select-window (previous-window)))

(defun complete-next-or-repl-history-next ()
  (interactive)
  (if (eq (point) (jupyter-repl-cell-code-beginning-position))
      (progn (jupyter-repl-history-next)
             (goto-char (jupyter-repl-cell-code-beginning-position)))
    (+corfu/dabbrev-or-next)))

(defun complete-previous-or-repl-history-previous ()
  (interactive)
  (if (eq (point) (jupyter-repl-cell-code-beginning-position))
      (progn (jupyter-repl-history-previous)
             (goto-char (jupyter-repl-cell-code-beginning-position)))
    (+corfu/dabbrev-or-last)))

 ;;; Go
(after! go-mode
  (add-hook! 'go-mode-hook #'subword-mode)
  (setq flycheck-golangci-lint-enable-all nil
        ;; flycheck-golangci-lint-disable-linters '("gomodguard")
        ))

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

 ;;; Python
;; (set-formatter! 'autopep8 "autopep8 -")
;; (setq-hook! 'python-mode-hook
;;   py-isort-options '("--profile=black" "--multi-line=3")
;;   fill-column 88
;;   )

(after! apheleia
  (setf (alist-get 'python-mode apheleia-mode-alist) '(ruff ruff-isort)))

(after! apheleia
  (setf (alist-get 'biome apheleia-formatters) '("biome" "format" "--stdin-file-path" filepath))
  (setf (alist-get 'typescript-mode apheleia-mode-alist) '(biome))
  (setf (alist-get 'typescript-tsx-mode apheleia-mode-alist) '(biome))
  (setf (alist-get 'js-mode apheleia-mode-alist) '(biome))
  (setf (alist-get 'js2-mode apheleia-mode-alist) '(biome))
  (setf (alist-get 'rjsx-mode apheleia-mode-alist) '(biome))
  (setf (alist-get 'json-mode apheleia-mode-alist) '(biome))
  (setf (alist-get 'jsonc-mode apheleia-mode-alist) '(biome)))

;; (defun python-before-save-hook ()
;;   (progn
;;     ;; (py-isort-before-save)
;;     (lsp-organize-imports)))

;; (add-hook! 'python-mode-hook
;;   (add-hook 'before-save-hook #'python-before-save-hook nil t))

;; CUDA and GLSL modes use Emacs 31 treesit helpers absent from this Emacs 30 branch.
(after! c-ts-mode
  (defvar c-ts-mode-enable-doxygen nil)
  (unless (fboundp 'c-ts-mode--simple-indent-rules)
    (defun +c-ts-mode-simple-indent-rules (mode style)
      (let ((c-ts-mode-indent-style style))
        (c-ts-mode--get-indent-style mode)))
    (defalias 'c-ts-mode--simple-indent-rules #'+c-ts-mode-simple-indent-rules)))

(after! treesit
  (unless (fboundp 'treesit-replace-font-lock-feature-settings)
    (defun +treesit-replace-font-lock-feature-settings (new-settings settings)
      (let (result)
        (dolist (new-setting new-settings)
          (let ((new-feature (treesit--font-lock-setting-feature new-setting))
                (new-language (treesit-query-language (car new-setting))))
            (dolist (setting settings)
              (if (and (eq new-language (treesit-query-language (car setting)))
                       (eq new-feature (treesit--font-lock-setting-feature setting)))
                  (push new-setting result)
                (push setting result)))))
        (nreverse result)))
    (defalias 'treesit-replace-font-lock-feature-settings
      #'+treesit-replace-font-lock-feature-settings)))

(when (< emacs-major-version 31)
  (defalias 'go-mod-ts-mode-maybe #'go-mod-ts-mode))

(add-to-list 'auto-mode-alist '("\\.html?\\'" . html-mode))

;;; evil-mc
(after! evil-mc-mode
  (map! :map evil-mc-key-map
        :nv "C-n" nil
        :nv "C-p" nil))

 ;;; Flycheck
(set-popup-rule! "^\\*Flycheck" :select t :side 'right :width 120 :slot 1)

(after! flycheck
  (setq-default flycheck-disabled-checkers '(python-pylint)))

;; appropriately chain flycheck chckers after lsp - credit to yyoncho:
;; https://github.com/flycheck/flycheck/issues/1762#issuecomment-750458442
(defvar-local +flycheck-local-cache nil)

(defun +flycheck-checker-get (fn checker property)
  (or (alist-get property (alist-get checker +flycheck-local-cache))
      (funcall fn checker property)))

(advice-add 'flycheck-checker-get :around '+flycheck-checker-get)

(add-hook 'lsp-managed-mode-hook
          (lambda ()
            (cond
             ;; ((derived-mode-p 'python-mode)
             ;;  (setq +flycheck-local-cache '((lsp . ((next-checkers . (python-flake8)))))))
             ((derived-mode-p 'go-mode)
              (setq +flycheck-local-cache '((lsp . ((next-checkers . (golangci-lint))))))))))

 ;;; Web Dev
;; ReScript mode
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
  ;; Tell `lsp-mode` about the `rescript-vscode` LSP server
  (require 'lsp-rescript)
  ;; Enable `lsp-mode` in rescript-mode buffers
  (add-hook 'rescript-mode-hook 'lsp-deferred)
  ;; Enable display of type information in rescript-mode buffers
  (require 'lsp-ui)
  (add-hook 'rescript-mode-hook 'lsp-ui-doc-mode)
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
    :server-id 'rescript-vscode))
  )

;; web-mode
(defvar +html-engines '("none" "django"))
(set-formatter! 'prettier-html "prettier --parser html")
(defun +set-web-mode-formatter ()
  (if (and (equal web-mode-content-type "html")
           (member web-mode-engine +html-engines))
      (setq-local +format-with 'prettier-html)
    (setq-local +format-with 'prettier)))


(after! web-mode
  (setq web-mode-script-padding 0
        web-mode-code-indent-offset 2)
  (add-hook 'web-mode-local-vars-hook #'lsp!)
  (add-hook! 'web-mode-hook #'subword-mode
             #'+set-web-mode-formatter))

;; dap-chrome
(after! web-mode
  (use-package! dap-chrome))

 ;;; Format
(set-popup-rule! "^\\*format-all-errors*" :select nil :side 'bottom :height 15 :slot 1)

 ;;;
 ;;; LSP

(defun file-notify-rm-all-watches ()
  "Remove all existing file notification watches from Emacs."
  (interactive)
  (maphash
   (lambda (key _value)
     (file-notify-rm-watch key))
   file-notify-descriptors))

;; Enable plist deserialization for lsp-booster (must be set before lsp-mode loads)
(setq lsp-use-plists t)

(after! lsp-mode
  (dolist (dir '("[/\\\\]\\.venv\\'" "[/\\\\]\\.worktrees\\'"))
    (push dir lsp-file-watch-ignored-directories))
  (setq lsp-signature-auto-activate t
        lsp-signature-render-documentation nil
        lsp-vetur-experimental-template-interpolation-service t
        lsp-pyright-langserver-command "pyright")
  (lsp-register-custom-settings '(("vetur.validation.interpolation" nil nil)))

  ;; emacs-lsp-booster integration
  (defun lsp-booster--advice-json-parse (old-fn &rest args)
    "Try to parse bytecode instead of json."
    (or
     (when (equal (following-char) ?#)
       (let ((bytecode (read (current-buffer))))
         (when (byte-code-function-p bytecode)
           (funcall bytecode))))
     (apply old-fn args)))

  (advice-add (if (progn (require 'json)
                         (fboundp 'json-parse-buffer))
                  'json-parse-buffer
                'json-read)
              :around
              #'lsp-booster--advice-json-parse)

  (defun lsp-booster--advice-final-command (old-fn cmd &optional test?)
    "Prepend emacs-lsp-booster command to lsp CMD."
    (let ((orig-result (funcall old-fn cmd test?)))
      (if (and (not test?)
               (not (file-remote-p default-directory))
               lsp-use-plists
               (not (functionp 'json-rpc-connection))
               (executable-find "emacs-lsp-booster"))
          (progn
            (when-let ((command-from-exec-path (executable-find (car orig-result))))
              (setcar orig-result command-from-exec-path))
            (message "Using emacs-lsp-booster for %s!" orig-result)
            (cons "emacs-lsp-booster" orig-result))
        orig-result)))

  (advice-add 'lsp-resolve-final-command :around #'lsp-booster--advice-final-command))

;; LSP and org
(defun org-babel-edit-prep:python (babel-info)
  "Prepare the local buffer environment for Org source block."
  (let ((lsp-file (or (->> babel-info caddr (alist-get :file))
                      buffer-file-name)))
    (setq-local buffer-file-name lsp-file)
    (setq-local lsp-buffer-uri (lsp--path-to-uri buffer-file-name))
    (lsp-python-enable)))

 ;;; SQL
;; sql-mode
(set-popup-rule! "^\\*SQL:" :quit nil :ttl nil :side 'right :width 90 :slot 1)
(after! sql
  (setq sql-postgres-programm (executable-find "psql")))
;; (after! sql
;;   (setq sql-postgres-login-params (append sql-postgres-login-params '(port)))
;;   (add-to-list 'sql-postgres-login-params '(port :default 5432 t)))


;; sqls
(setq lsp-sqls-workspace-config-path "workspace")
(setq lsp-sqls-connections nil)
;; '(((driver . "sqlite3") (dataSourceName . "file:data/churn.db"))))

;; LSP dap
;; (use-package! dap-python)

 ;;; Org-mode setup

(after! org-tree-slide
  (map! :map org-tree-slide-mode-map
        :g "C-SPC" #'org-tree-slide-move-next-tree
        :g "C-S-SPC" #'org-tree-slide-move-previous-tree
        :g "C-l" #'org-tree-slide-move-next-tree
        :g "C-h" #'org-tree-slide-move-previous-tree
        :g "C-<up>" #'org-tree-slide-content
        :g "C-<down>" #'org-tree-slide-display-header-toggle
        :g "C-<return>" #'org-tree-slide-content))

(defun +consult--ripgrep-org (dir)
  "Run `consult-ripgrep' under DIR, restricted to Org files."
  (require 'consult)
  (let ((consult-ripgrep-args
         (append (ensure-list consult-ripgrep-args) '("--glob=*.org"))))
    (consult-ripgrep dir)))

(defun +consult/ripgrep-org-getml ()
  "Search the getML Org notes."
  (interactive)
  (+consult--ripgrep-org "~/getML/"))

(map! (:leader
       (:prefix "n"
        :desc "Search in getML org files" :n "g" #'+consult/ripgrep-org-getml)))

(map! :after evil-org
      :map evil-org-mode-map
      :niv "C-i" #'better-jumper-jump-forward
      :i "C-l" (general-predicate-dispatch 'evil-delete-char
                 (org-at-table-p) 'org-table-next-field)
      :i "C-h" (general-predicate-dispatch 'delete-backward-char
                 (org-at-table-p) 'org-table-previous-field)
      :i "C-k" (general-predicate-dispatch 'kill-line
                 (org-at-table-p) '+org/table-previous-row)
      :i "C-j" (general-predicate-dispatch 'electric-newline-and-maybe-indent
                 (org-at-table-p) 'org-table-next-row)
      :niv "C-c TAB" #'org-ctrl-c-tab
      :niv "C-c <C-tab>" (general-predicate-dispatch 'org-toggle-inline-images
                           (org-at-table-p) 'org-table-shrink)
      :nv "C-k" #'kill-line
      :nv "C-j" #'electric-newline-and-maybe-indent)

;; General org-mode setup
;; Key bindings
(map! :after evil-org
      ;; :map (evil-org-mode-map poly-org-mode-map)
      ;; Folding and zzzparse trees
      :desc "Sparse tree: SRC blocks" :nv "z s" (λ! (org-occur "^#\\+BEGIN_SRC"))
      :desc "Close all blocks" :nv "z B" #'org-hide-block-all
      :desc "Show all blocks" :nv "z b" #'org-show-block-all
      :nv "[c" #'org-src-block-heading-or-org-previous-visible-heading
      :niv "C-§" #'ess-switch-to-inferior-or-script-buffer
      :niv "C-c C-q" #'org-set-tags-command
      :niv "C-c C-*" #'org-ctrl-c-star)

;; Let overlays persist revert buffer
(defun org-persistent-overlays ()
  "Congiguration of `persistent-overlays-minor-mode' in org buffers.
 Featuers:
 - Preserve overlays after `revert-buffer',
 - Preserve overlays when activating `org-mode'."
  (setq-local persistent-overlays-auto-merge nil)
  (setq-local persistent-overlays-auto-load t)
  (persistent-overlays-minor-mode 1))
;; (add-hook! 'before-revert-hook #'persistent-overlays-save-overlays nil t)
;; (add-hook! 'after-revert-hook #'persistent-overlays-load-overlays nil t))

;; (add-hook! 'org-mode-hook #'org-persistent-overlays)

;; org-gcal credentials - lazy + cached from 1Password
(defvar +org-gcal--credentials-loaded nil)

(defun +org-gcal/load-credentials ()
  "Load org-gcal credentials from 1Password (once)."
  (unless +org-gcal--credentials-loaded
    (setq org-gcal-client-id (auth-source-pick-first-password
                              :host "calendar.google.com" :user "client-id")
          org-gcal-client-secret (auth-source-pick-first-password
                                  :host "calendar.google.com" :user "client-secret")
          +org-gcal--credentials-loaded t)))

(after! org-gcal
  (setq org-gcal-fetch-file-alist '(("31724172+srnnkls@users.noreply.github.com" . "~/schedule.org")))
  ;; Load credentials lazily before first sync
  (advice-add 'org-gcal-sync :before #'+org-gcal/load-credentials)
  (advice-add 'org-gcal-fetch :before #'+org-gcal/load-credentials))

(after! org-roam
  (setq org-roam-dailies-capture-templates
        '(("d" "default" entry "* %?"
           :if-new (file+head+olp "%<%Y-%m>.org" "\n#+title: %<%Y-%m> Journal\n\n" ("%<%Y-%m-%d %a>"))))))

(map! (:prefix-map ("s-n" . "notes")
       :desc "Open random node"           "a" #'org-roam-node-random
       :desc "Find node"                  "f" #'org-roam-node-find
       :desc "Find ref"                   "F" #'org-roam-ref-find
       :desc "Show graph"                 "g" #'org-roam-graph
       :desc "Insert node"                "i" #'org-roam-node-insert
       :desc "Capture to node"            "n" #'org-roam-capture
       :desc "Toggle roam buffer"         "r" #'org-roam-buffer-toggle
       :desc "Launch roam buffer"         "R" #'org-roam-buffer-display-dedicated
       :desc "Sync database"              "s" #'org-roam-db-sync))
(map! (:prefix-map ("s-d" . "org-roam-dailies")
       :desc "Capture today"             "T" #'org-roam-dailies-capture-today
       :desc "Capture tomorrow"          "M" #'org-roam-dailies-capture-tomorrow
       :desc "Capture yesterday"         "Y" #'org-roam-dailies-capture-yesterday
       :desc "Goto today"                "t" #'org-roam-dailies-goto-today
       :desc "Goto tomorrow"             "m" #'org-roam-dailies-goto-tomorrow
       :desc "Goto yesterday"            "y" #'org-roam-dailies-goto-yesterday
       :desc "Goto date"                 "d" #'org-roam-dailies-goto-date
       :desc "Goto previous note"        "p" #'org-roam-dailies-goto-previous-note
       :desc "Goto next note"            "n" #'org-roam-dailies-goto-next-note
       :desc "Find directory"            "f" #'org-roam-dailies-find-directory))

(after! org
  (use-package! ox-extra
    :after-call (org-export-dispatch org-export-to-file org-export-as)
    :config
    (ox-extras-activate '(ignore-headlines)))

  (defun org-copy-region-as-markdown ()
    "Copy the region (in Org) to the system clipboard as Markdown."
    (interactive)
    (if (use-region-p)
        (let* ((region
	        (buffer-substring-no-properties
		 (region-beginning)
		 (region-end)))
	       (markdown
	        (org-export-string-as region 'md t '(:with-toc nil))))
	  (gui-set-selection 'CLIPBOARD markdown))))

  (setq org-refile-targets '((nil :maxlevel . 9)
                             (org-agenda-files :maxlevel . 9))
        org-outline-path-complete-in-steps nil ; Refile in a single go
        org-refile-use-outline-path t)
  (setq org-latex-create-formula-image-program 'dvisvgm
        org-ellipsis " ... " ; ▼
        org-latex-caption-above '(table))
  (setq-default org-format-latex-options (plist-put org-format-latex-options :scale 0.8))
  (setq org-babel-inline-result-wrap "%s")
  (setq org-latex-prefer-user-labels t)
  (set-popup-rule! "^\\*Org Src" :size 0.9 :quit nil :select t :autosave t :modeline t :ttl nil)
  (setq org-startup-indented t)
  (setq org-babel-results-keyword "results")
  (defun org-babel-execute:passthrough (body params)
    body)

  ;; json output is json
  (defalias 'org-babel-execute:json 'org-babel-execute:passthrough)

  (use-package! ob-swift
    :commands org-babel-execute:swift
    :init
    (add-to-list 'org-babel-load-languages '(swift . t)))

  (defun org-babel-execute-named-src-block ()
    (interactive)
    (save-excursion
      (goto-char
       (org-babel-find-named-block
        (completing-read "Code Block: " (org-babel-src-block-names))))
      (org-babel-execute-src-block-maybe)))

  (defun +org/hide-block-subtree ()
    "Hide blocks only below current heading."
    (interactive)
    (save-restriction
      (widen)
      (org-narrow-to-subtree)
      (org-hide-block-all))))

(defun add-pcomplete-to-capf ()
  (add-hook 'completion-at-point-functions 'pcomplete-completions-at-point nil t))

(add-hook 'org-mode-hook #'add-pcomplete-to-capf
          (set-company-backend! 'org-mode 'org-keyword-backend))

(defun org-keyword-backend (command &optional arg &rest ignored)
  (interactive (list 'interactive))
  (cl-case command
    (interactive (company-begin-backend 'org-keyword-backend))
    (prefix (and (eq major-mode 'org-mode)
                 (cons (company-grab-line "^#\\+\\(\\w*\\)" 1)
                       t)))
    (candidates (mapcar #'upcase
                        (cl-remove-if-not
                         (lambda (c) (string-prefix-p arg c))
                         (pcomplete-completions))))
    (ignore-case t)
    (duplicates t)))

(defun markdown-convert-buffer-to-org ()
  "Convert the current buffer's content from markdown to orgmode format and save it with the current buffer's file name but with .org extension."
  (interactive)
  (shell-command-on-region point-min (point-max)
                           (format "pandoc -f markdown -t org -o %s"
                                   (concat (file-name-sans-extension (buffer-file-name)) ".org"))))

(setq org-latex-pdf-process
      '("latexmk -shell-escape -bibtex -pdf %f"))
(setq org-ref-default-bibliography '("~/Documents/Thesis/references_bibtex.bib")
      org-ref-bibliography-notes "~/Documents/Thesis/ref.org"
      org-ref-pdf-directory "~/Documents/Thesis/literature/"
      bibtex-completion-library-path "~/Documents/Thesis/literature/" ;the directory to store pdfs
      bibtex-completion-notes-path "~/Dropbox/org/ref.org" ;the note file for reference notes
      ;; org-directory "~/Dropbox/org"
      org-ref-bibliography-notes "~/Dropbox/org/ref.org"
      org-ref-default-citation-link "cite")

(use-package! org-ref
  :commands (org-ref-insert-cite-link org-ref-insert-ref-link
                                      org-ref-insert-label-link)
  :init
  (map! :map org-mode-map
        (:desc "References" :prefix "C-\\"
         :i "C-c" #'org-ref-insert-cite-link
         :i "C-r" #'org-ref-insert-ref-link
         :i "C-l" #'org-ref-insert-label-link)))

(after! org
  (delete '("\\.pdf\\'" . default) org-file-apps)
  (add-to-list 'org-file-apps
               '("\\.pdf\\'" . (lambda (_file link)
                                 (org-pdftools-open link)))))

;; AuCTeX setup
(setq-default TeX-master "preamble.tex")

;; writing
(use-package! academic-phrases
  :commands academic-phrases-by-section
  :init
  (map! :after evil-org
        :map evil-org-mode-map
        :i "C-c [" #'academic-phrases-by-section))

(use-package! powerthesaurus
  :commands powerthesaurus-lookup-word-dwim
  :init
  (map! :after evil-org
        :map evil-org-mode-map
        :i "C-c '" #'powerthesaurus-lookup-word-dwim))

(defvar +server-edit-next nil
  "When non-nil, install server-edit keybindings on the next server-switch.")

(defvar +server-edit-caller nil
  "Bundle id of the app that invoked the next server-edit, to refocus on finish.")

(defvar +server-edit-window-config nil
  "Window configuration captured before the next server-edit buffer is shown.")

(defvar-local +server-edit-caller-local nil
  "Bundle id captured for this server-edit buffer (see `+server-edit-caller').")

(defvar-local +server-edit-window-config-local nil
  "Window configuration to restore when this server-edit buffer finishes.")

(defun +server-edit-refocus (bundle-id)
  "Activate the macOS app named by BUNDLE-ID, handing focus back to the caller."
  (when (and bundle-id (not (string-empty-p bundle-id)))
    (call-process "open" nil 0 nil "-b" bundle-id)))

(defun +server-edit-restore (wconf)
  "Restore window configuration WCONF, landing back on the pre-edit layout."
  (when (window-configuration-p wconf)
    (ignore-errors (set-window-configuration wconf))))

(defun +server-edit-finish ()
  "Save buffer (silently), finish server-edit, then restore the pre-edit window
layout and refocus the calling app — but only once no edit buffers remain."
  (interactive)
  (let ((caller +server-edit-caller-local)
        (wconf +server-edit-window-config-local))
    (when (buffer-modified-p) (save-buffer))
    (server-edit)
    (unless server-buffer-clients
      (+server-edit-restore wconf)
      (+server-edit-refocus caller))))

(defun +server-edit-cancel ()
  "Discard changes, abort server-edit, then restore the pre-edit window layout
and refocus the calling app — but only once no edit buffers remain."
  (interactive)
  (let ((caller +server-edit-caller-local)
        (wconf +server-edit-window-config-local))
    (set-buffer-modified-p nil)
    (server-edit-abort)
    (unless server-buffer-clients
      (+server-edit-restore wconf)
      (+server-edit-refocus caller))))

(after! server
  ;; Treat CC's editor tempfiles as server temp files so server-buffer-done
  ;; saves silently instead of prompting "Save file FOO?".
  (setq server-temp-file-regexp
        (concat server-temp-file-regexp
                "\\|/claude-prompt-[^/]*\\'"))
  (defun +server-edit-bindings ()
    (when (and server-buffer-clients +server-edit-next)
      (setq +server-edit-next nil)
      (setq +server-edit-caller-local +server-edit-caller
            +server-edit-window-config-local +server-edit-window-config
            +server-edit-caller nil
            +server-edit-window-config nil)
      (local-set-key (kbd "C-c C-c") #'+server-edit-finish)
      (local-set-key (kbd "C-c C-k") #'+server-edit-cancel)))
  (add-hook 'server-switch-hook #'+server-edit-bindings))
