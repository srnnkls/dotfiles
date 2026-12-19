;;; +annotations.el -*- lexical-binding: t; -*-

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
             scholia-export-session
             scholia-toggle-display
             scholia-session-toggle
             scholia-session-clear
             scholia-session-rename
             scholia-session-delete
             scholia-session-assign-project
             scholia-session-export
             scholia-transient-switch-keeping-shown
             scholia-transient-clear-all
             scholia-delete-annotations
             scholia-dispatch
             global-scholia-mode)
  :init
  (setq scholia-annotation-editor 'inline
        scholia-annotation-authors t
        scholia-session-directory
        (file-name-concat doom-data-dir "scholia/sessions/")
        scholia-session-state-file
        (file-name-concat doom-state-dir "scholia/project-sessions.eld"))
  (add-hook 'doom-first-file-hook #'global-scholia-mode)
  (map! :nivg "s-i" #'scholia-annotate)
  (map! :leader
        :prefix ("a" . "scholia")
        :desc "Menu" "." #'scholia-dispatch
        :desc "Toggle mode" "m" #'scholia-mode
        :desc "Toggle mode everywhere" "M" #'global-scholia-mode
        :desc "Toggle display" "t" #'scholia-toggle-display
        :desc "Status" "a" #'scholia-status
        :desc "Annotate" "i" #'scholia-annotate
        :desc "Edit annotation" "e" #'scholia-edit-annotation
        :desc "Delete annotation" "d" #'scholia-delete-annotation
        :desc "Delete in region or buffer" "D" #'scholia-delete-annotations
        :desc "Reply" "r" #'scholia-reply-to
        :desc "Toggle authors" "A" #'scholia-toggle-annotation-authors
        :desc "Next annotation" "n" #'scholia-goto-next-annotation
        :desc "Previous annotation" "p" #'scholia-goto-previous-annotation
        :desc "Search annotations" "f" #'scholia-search
        :desc "Search sends" "F" #'scholia-search-sends
        (:prefix ("s" . "session")
         :desc "New" "n" #'scholia-session-create
         :desc "Switch" "s" #'scholia-session-switch
         :desc "Switch, keep shown" "S" #'scholia-transient-switch-keeping-shown
         :desc "Show or hide" "h" #'scholia-session-toggle
         :desc "Clear sent" "x" #'scholia-session-clear
         :desc "Clear all" "X" #'scholia-transient-clear-all
         :desc "Rename" "r" #'scholia-session-rename
         :desc "Delete" "d" #'scholia-session-delete
         :desc "Assign to project" "p" #'scholia-session-assign-project
         :desc "Import" "i" #'scholia-session-import
         :desc "Export" "e" #'scholia-session-export)
        (:prefix ("E" . "export")
         :desc "Buffer" "b" #'scholia-export
         :desc "Sessions" "s" #'scholia-export-session)
        (:prefix ("h" . "herdr")
         :desc "Send annotation" "a" #'scholia-herdr-send
         :desc "Send region" "r" #'scholia-herdr-send-region
         :desc "Send file" "f" #'scholia-herdr-send-file
         :desc "Send session" "s" #'scholia-herdr-send-session)))

(use-package! scholia-status
  :commands (scholia-status scholia-status-filter scholia-status-dispatch)
  :config
  (after! evil-snipe (add-to-list 'evil-snipe-disabled-modes 'scholia-status-mode))
  (map! :map scholia-status-mode-map
        "," #'scholia-dispatch))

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
