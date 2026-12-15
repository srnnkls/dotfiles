;;; +session.el -*- lexical-binding: t; -*-

;;; Session libraries

(defun +session-load-libraries-h ()
  "Load the server, workspace and recent-buffer libraries, then claim the socket."
  (load! "lisp/+server")
  (load! "lisp/+workspaces")
  (load! "lisp/+recent")
  (+server-claim-socket-h))

(add-hook 'doom-after-init-hook #'+session-load-libraries-h 90)

;;; Dashboard and scratch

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

;;; Workspaces

(setq +workspaces-on-switch-project-behavior t
      doom-scratch-initial-major-mode 'org-mode
      doom-scratch-default-file "default")

(map! :g "s-s" #'+workspace/toggle-scratch-buffer
      :leader :desc "Toggle scratch buffer" "x" #'+workspace/toggle-scratch-buffer)
(map! :leader :desc "Switch buffer in its workspace" "<" #'+switch-buffer-global)
(map! :g "s-," #'+workspace/lift-buffer)

(map! :leader
      :desc "Find in project" "SPC" #'+project/find
      :desc "Find in worktree" "f w" #'+project/find-worktree
      :desc "Recent in workspace" "f r" #'+recent/find-in-workspace
      :desc "Recent in workspace" "b h" #'+recent/find-in-workspace
      :desc "Recent anywhere" "b H" #'+recent/find
      (:prefix-map ("TAB" . "workspace")
       :desc "Switch workspace" "TAB" #'+workspace/switch
       :desc "New pinned project workspace" "n" #'+workspace/new-pinned-project
       :desc "New unpinned workspace" "N" #'+workspace/new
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
       :desc "Attach terminal"            "p" #'herdr-attach-plain-terminal
       (:prefix ("m" . "memex")
        :desc "Search"         "s" #'memex-search
        :desc "Search messages" "m" #'memex-search-messages
        :desc "Search sessions" "S" #'memex-search-sessions
        :desc "View session"   "v" #'memex-view-session
        :desc "Switch transcript" "b" #'memex-view-switch-buffer
        :desc "Transcript of agent here" "a" #'memex-herdr-switch-session
        :desc "Transcript of any agent"  "A" (cmd! (memex-herdr-switch-session t))
        :desc "Usage"          "u" #'memex-usage
        :desc "Toggle query style" "t" #'+memex/toggle-query-style
        :desc "Resume record"  "r" #'memex-herdr-resume
        :desc "Capture to org" "c" #'memex-org-capture)))
