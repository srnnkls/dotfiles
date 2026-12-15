;;; +agents.el -*- lexical-binding: t; -*-

;;; Agent navigation

(map! :nivg "C-." #'herdr-next-agent
      :nivg "C->" #'herdr-previous-agent)

;;; Scholia


(use-package! scholia
  :commands (scholia-mode
             scholia-annotate
             scholia-edit-annotation
             scholia-delete-annotation
             scholia-reply-to
             scholia-toggle-annotation-authors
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
        scholia-annotation-authors t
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
        :desc "Toggle authors" "A" #'scholia-toggle-annotation-authors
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
  :commands (scholia-status scholia-status-filter)
  :config
  (after! evil-snipe (add-to-list 'evil-snipe-disabled-modes 'scholia-status-mode)))

(use-package! scholia-forge
  :commands (scholia-forge-diff-pullreq scholia-forge-open)
  :init
  (setq scholia-forge-display-buffer-function #'+forge/display-in-main-window)
  (map! :leader
        :prefix ("a g" . "pull request")
        :desc "Comment" "c" #'scholia-forge-comment
        :desc "Refetch" "g" #'scholia-forge-refetch
        :desc "Show thread" "o" #'scholia-forge-show-thread
        :desc "Push drafts" "p" #'scholia-forge-push
        :desc "Forge topic" "t" #'scholia-forge-visit-topic))

(use-package! scholia-herdr
  :commands (scholia-herdr-send
             scholia-herdr-send-region
             scholia-herdr-send-file
             scholia-herdr-send-session))

(use-package! limen-scholia
  :after scholia)

;;; herdr

(after! herdr-agent
  (map! :map herdr-agent-terminal-mode-map
        :n "t" #'memex-herdr-open-agent-session
        :n "M-m" #'+herdr/agent-model-picker
        :n "M-e" #'+herdr/agent-effort-picker))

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

(defun +herdr-line-move-result-a (fn function arg &rest args)
  "Return what FUNCTION returned, as `line-move' would.
`move-end-of-line' steps back to the line's end only when `line-move'
says it moved; FN answers with its own last form instead."
  (let ((moved :none))
    (let ((answer (apply fn (lambda (&rest call)
                              (setq moved (apply function call)))
                         arg args)))
      (if (eq moved :none) answer moved))))

(defun +herdr-await-scroll-a (scrolled)
  "Wait until the terminal draws the history herdr SCROLLED to.
Point would otherwise move on the screen it is about to replace."
  (when (and scrolled ghostel--process)
    (let ((tick (buffer-chars-modified-tick))
          (deadline (+ (float-time) 0.3)))
      (while (and (= tick (buffer-chars-modified-tick))
                  (< (float-time) deadline))
        (accept-process-output ghostel--process 0.02 nil t)
        (when ghostel--pending-redraw
          (ghostel--redraw-now (current-buffer))))))
  scrolled)

(use-package! herdr
  :commands (herdr-attach-agent herdr-attach-plain-terminal herdr-jump)
  :init
  (set-popup-rule! "^\\*herdr \\(?:agent\\|terminal\\): " :quit nil :ttl nil :side 'right :width 120
    :slot +agent-window-slot)
  (setq herdr-use-side-window nil
        herdr-terminal-backend 'ghostel)
  :config
  (advice-add 'herdr--terminal-exec-1 :around #'+herdr-terminal-exec-cooked)
  (advice-add 'herdr--scroll-history-to :filter-return #'+herdr-await-scroll-a
              '((depth . 100)))
  (advice-add 'herdr--line-move :around #'+herdr-line-move-result-a)
  (after! cooked
    (advice-add 'cooked--report-focus :around #'+herdr-cooked-report-focus)))

(use-package! herdr-agent
  :commands (herdr-toggle-agent herdr-switch-agent
             herdr-message-send herdr-message-send-session)
  :init
  (setq herdr-message-read-function #'herdr-message-read-field)
  (map! :g "s-a" #'herdr-toggle-agent
        :g "s-m" #'herdr-message-send
        :g "s-M" #'herdr-message-send-session
        :g "s-r" #'+herdr/status)
  :config
  ;; Landing in an agent's prompt means landing in the state that types at it.
  (add-hook 'herdr-terminal-focus-functions #'evil-insert-state))

(use-package! herdr-transient
  :commands herdr-transient)

(defun +herdr-status--worktree-of (directory)
  "Return the worktree DIRECTORY is in, or nil when it cannot be read."
  (ignore-error file-error
    (when-let* ((worktree (locate-dominating-file directory ".git")))
      (file-name-as-directory (expand-file-name worktree)))))

(defun +herdr-status--worktree-predicate ()
  "Return a predicate keeping entries in this worktree alone.
A project's dashboard takes in all of its repository's worktrees."
  (let ((worktree (or (+herdr-status--worktree-of default-directory)
                      (user-error "No worktree for %s"
                                  (abbreviate-file-name default-directory)))))
    (lambda (entry)
      (when-let* ((cwd (herdr-entry-directory entry)))
        (equal worktree (+herdr-status--worktree-of cwd))))))

(defun +herdr-status-recent-foreground-a (fn)
  "Fall back to the agent shown most recently when no window shows one.
A phone frame shows one buffer at a time, so herdr-status never sits
beside the agent it was switched from."
  (or (funcall fn)
      (herdr-with-terminal-buffer-index
        (let ((entries (make-hash-table :test #'eq)))
          (dolist (entry (herdr-status--agents herdr-status--entries))
            (when-let* ((buffer (herdr--entry-buffer entry))
                        ((not (gethash buffer entries))))
              (puthash buffer entry entries)))
          (when-let* ((buffer (cl-find-if (lambda (buffer) (gethash buffer entries))
                                          (buffer-list))))
            (herdr--entry-target (gethash buffer entries)))))))

(use-package! herdr-status
  :commands (herdr-status herdr-project-status herdr-status-filter
                          herdr-status-switch herdr-status-toggle-project)
  :init
  (setq herdr-status-attached-glyph nil
        herdr-status-nerd-font 'auto
        herdr-status-expanded-states nil
        herdr-status-buffer-name-function #'herdr-status-workspace-buffer-name
        herdr-status-sections '(recent herds agents terminals)
        herdr-status-workspace-sections '(herds agents terminals))
  :config
  (add-to-list 'herdr-status-predicates
               (cons 'worktree #'+herdr-status--worktree-predicate))
  (load! "lisp/+herdr-peers")
  (after! evil-snipe (add-to-list 'evil-snipe-disabled-modes 'herdr-status-mode))
  ;; Each dashboard is named after the workspace current when it opens.
  (add-hook 'herdr-status-mode-hook #'+ws-pin-buffer-h)
  (advice-add 'herdr-status--foreground-target :around #'+herdr-status-recent-foreground-a)
  ;; memex adds the dashboard's searches; pull it in before remapping them.
  (when (require 'memex-herdr nil t)
    (memex-herdr-install-dashboard))
  (transient-append-suffix 'herdr-status-dispatch #'herdr-status-visit-other-window
    '("s" "switch" herdr-status-switch))
  (transient-append-suffix 'herdr-status-dispatch #'herdr-status-visit-other-window
    '("V" "terminal" +herdr/status-visit-with-terminal))
  (map! :map herdr-status-mode-map
        "C"   #'+herdr-peers/close-round
        [S-return] #'+ws-pin/herdr-attach-in-project-workspace
        "s"   #'herdr-status-switch
        "D"   #'herdr-status-detach
        "V"   #'+herdr/status-visit-with-terminal
        ","   #'herdr-transient))

;;; Tropos

(use-package! tropos-status
  :commands (tropos-status)
  :config
  (after! evil-snipe (add-to-list 'evil-snipe-disabled-modes 'tropos-status-mode)))

(use-package! tropos-transient
  :commands (tropos-dispatch tropos-new-scope tropos-work-on))

(use-package! tropos-herdr
  :after herdr-status)

;;; limen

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
  (limen-hooks-review-edits nil)
  (limen-hooks-context-attached-only t)
  :config
  (limen-hooks-mode 1)
  (limen-herdr-auto-name-mode 1))

(use-package! limen-workon
  :after limen-herdr
  :config
  (load! "lisp/+workon")
  (setq limen-workon-providers (list +workon-issues +workon-scopes))
  (limen-workon-mode 1))

(use-package! limen-message
  :after limen-herdr
  :demand t
  :init
  (custom-set-faces! '(limen-message-status-icon :height 1.0))
  :custom
  (limen-message-context t)
  (limen-message-summary t)
  (limen-message-status t)
  (limen-message-user-messages t)
  (limen-message-message-counts '(3 1 2))
  (limen-message-models
   '((claude :command "/model %s"
             :models ("claude-opus-5-5" "claude-opus-5-5[1m]"
                      "claude-sonnet-5-5" "claude-sonnet-5-5[1m]"
                      "claude-fable-5-2" "claude-fable-5-2[1m]"
                      "claude-haiku-5-5"
                      "gpt-6-astra" "gpt-6-astra[1m]"
                      "gpt-6-sol" "gpt-6-sol[1m]"
                      "gpt-6-luna" "gpt-6-luna[1m]")
             :effort "/effort %s"
             :efforts ("low" "medium" "high" "xhigh" "max" "ultracode" "auto"))
     (codex :command limen-message-codex-model
            :models ("gpt-6-astra" "gpt-6-sol" "gpt-6-luna"))))
  :config
  (limen-message-enable))

(use-package! limen-herd
  :after limen-hooks
  :custom
  (limen-herd-workspace-awareness t)
  :config
  (limen-herd-mode 1)
  (after! herdr-herd
    (transient-append-suffix 'herdr-herd-dispatch '(0 -1 -1)
      '("n" "notices" limen-herd-dispatch))))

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

(use-package! limen-activity
  :after limen-hooks
  :config
  (limen-activity-mode 1))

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
  (limen-inbox-confirm-single-question nil)
  (limen-inbox-attached-only nil)
  :config
  (limen-inbox-mode 1))

(use-package! limen-herdr-transient
  :commands limen-herdr-transient)

(use-package! limen-memex
  :after limen-hooks
  :config
  (limen-memex-live-mode 1))

;;; cera

(use-package! cera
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

;;; memex

(use-package! lectio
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

(defun +memex-highlight-query (window query)
  "Carry a memex search's QUERY into WINDOW the way `+memex-query-style' says."
  (if (and (eq +memex-query-style 'consult) (not (active-minibuffer-window)))
      (run-at-time 0 nil (lambda ()
                           (when (window-live-p window)
                             (select-window window)
                             (consult-line query))))
    (+memex--evil-search window query)))

(use-package! memex
  :commands (memex-search memex-search-messages memex-search-sessions
                          memex-view-session memex-view-switch-buffer memex-usage)
  :init
  (set-popup-rule! "^\\*memex session " :quit nil :ttl nil :side 'right :width 120
    :slot +agent-window-slot)
  (setq memex-view-display-action nil
        memex-search-auto-preview t
        memex-search-highlight-function #'+memex-highlight-query)
  :config
  (map! :map memex-search-map
        "M-s m" #'memex-search-cycle-mode
        "M-s g" #'memex-search-toggle-grouping
        "M-s s" #'memex-search-in-selected-session))

(use-package! memex-status
  :commands (memex-status memex-project-status)
  :config
  (after! evil-snipe (add-to-list 'evil-snipe-disabled-modes 'memex-status-mode)))

(use-package! memex-herdr
  :commands (memex-herdr-resume memex-herdr-open-agent-session
                                memex-herdr-switch-session
                                memex-herdr-dispatch memex-herdr-search))

(use-package! memex-anchor
  :commands (memex-anchor-show))

(use-package! memex-org
  :commands memex-org-capture)

(use-package! memex-embark
  :after (memex embark))

(use-package! memex-evil
  :after (memex-view evil)
  :config
  (map! :map memex-session-mode-map
        :n "C-t" #'memex-anchor-show))

;;; agent-shell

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
