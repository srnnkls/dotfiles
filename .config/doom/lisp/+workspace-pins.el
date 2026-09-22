;;; lisp/+workspace-pins.el -*- lexical-binding: t; -*-

(require 'cl-lib)
(require 'server)

;;; Buffers pinned to a workspace

(defvar-local +ws-pin nil
  "Name of the workspace this buffer belongs to.")
(put '+ws-pin 'permanent-local t)

(defun +ws-pin-buffer (buffer &optional workspace)
  "Pin BUFFER to WORKSPACE, defaulting to the current one."
  (when (and (buffer-live-p buffer) (bound-and-true-p persp-mode))
    (let ((name (or workspace (+workspace-current-name))))
      (with-current-buffer buffer (setq +ws-pin name))
      (when-let* ((persp (+workspace-get name t)))
        (persp-add-buffer buffer persp nil nil))
      name)))

(defun +ws-pin-buffer-h ()
  "Pin the current buffer to the current workspace."
  (+ws-pin-buffer (current-buffer)))

(defun +ws-pin-of (buffer)
  "Return the workspace BUFFER is pinned to, when it still exists."
  (when-let* ((pin (and (buffer-live-p buffer)
                        (buffer-local-value '+ws-pin buffer)))
              ((+workspace-exists-p pin)))
    pin))

(defun +ws-pin-follow (buffer)
  "Switch to BUFFER's workspace when it is pinned to another one."
  (when-let* ((pin (+ws-pin-of buffer))
              ((not (equal pin (+workspace-current-name)))))
    (+workspace-switch pin)
    pin))

(defun +ws-pin--follow-a (fn buffer-or-name &rest args)
  "Follow BUFFER-OR-NAME's pin, then call FN with it and ARGS."
  (when (bound-and-true-p persp-mode)
    (when-let* ((buffer (get-buffer buffer-or-name)))
      (+ws-pin-follow buffer)))
  (apply fn buffer-or-name args))

(defun +ws-pin--allow-add-a (buffer-or-name &optional persp &rest _)
  "Return nil when BUFFER-OR-NAME may not join PERSP."
  (let* ((buffer (get-buffer buffer-or-name))
         (pin (and buffer (+ws-pin-of buffer)))
         (target (cond ((stringp persp) persp)
                       (persp (safe-persp-name persp))
                       (t (+workspace-current-name)))))
    (or (null pin) (equal pin target))))

(advice-add 'display-buffer :around #'+ws-pin--follow-a)
(advice-add 'switch-to-buffer :around #'+ws-pin--follow-a)
(advice-add 'persp-add-buffer :before-while #'+ws-pin--allow-add-a)

;;; Workspaces pinned to a project

(defun +workspace-project-root (&optional workspace)
  "Return the project root WORKSPACE is pinned to."
  (when-let* ((persp (if workspace (+workspace-get workspace t) (get-current-persp))))
    (persp-parameter '+workspace-project persp)))

(defun +workspace--git-repository-p (directory)
  "Return non-nil when DIRECTORY is the top of a git repository."
  (let ((dotgit (expand-file-name ".git" directory)))
    (or (file-directory-p dotgit) (file-regular-p dotgit))))

(defun +workspace--worktree-parent-by-gitdir (root)
  "Return the repository ROOT is a linked worktree of, per its .git file."
  (let ((dotgit (expand-file-name ".git" root)))
    (when (file-regular-p dotgit)
      (with-temp-buffer
        (insert-file-contents dotgit)
        (goto-char (point-min))
        (when (looking-at "gitdir:[ \t]*\\(.*\\)")
          (let ((worktree-gitdir (string-trim (match-string 1))))
            (when (string-match "\\`\\(.+\\)/worktrees/[^/]+/?\\'" worktree-gitdir)
              (let ((main (file-name-directory
                           (directory-file-name (match-string 1 worktree-gitdir)))))
                (and (+workspace--git-repository-p main) main)))))))))

(defun +workspace--worktree-parent-by-path (root)
  "Return the project ROOT sits inside, when it is under a .worktrees directory."
  (let ((root (directory-file-name (expand-file-name root))))
    (when (string-match "\\`\\(.+\\)/\\.worktrees/[^/]+\\'" root)
      (let ((main (match-string 1 root)))
        (and (file-directory-p main) (file-name-as-directory main))))))

(defun +workspace--main-worktree (root)
  "Return the project ROOT belongs to, or ROOT when it is not a worktree.
A stale gitdir, left by moving the repository, falls back to the
directory the worktree sits in."
  (or (+workspace--worktree-parent-by-gitdir root)
      (+workspace--worktree-parent-by-path root)
      root))

(defun +workspace-project-of (path)
  "Return the project root PATH belongs to.
A linked git worktree resolves to the project it was checked out from."
  (when-let* ((root (doom-project-root path)))
    (file-truename (+workspace--main-worktree root))))

(defun +workspace--project-name (root)
  "Return the workspace name project ROOT gets."
  (doom-project-name root))

(defun +workspace--owns-project-p (name root)
  "Return non-nil when workspace NAME is the workspace of project ROOT.
Being pinned to ROOT is not enough: every workspace is pinned to
wherever it was opened, and a workspace that merely happens to sit in a
project should not be taken over by it.  Workspaces opened for the
project carry a flag, which survives renaming them, and the ones Doom
opens on a project switch are recognised by their name."
  (and (when-let* ((pinned (+workspace-project-root name)))
         (ignore-errors (file-equal-p pinned root)))
       (or (persp-parameter '+workspace-project-owned (+workspace-get name t))
           (let ((expected (+workspace--project-name root)))
             (or (equal name expected)
                 (string-prefix-p (concat expected "<") name))))))

(defun +workspace-for-project (root)
  "Return the name of the workspace opened for project ROOT."
  (when root
    (cl-find-if (lambda (name) (+workspace--owns-project-p name root))
                (+workspace-list-names))))

(defvar +workspace-unpinnable-names
  (delq nil (list +workspaces-main (bound-and-true-p +term-workspace-name)))
  "Workspaces that never pin: they hold the session rather than a project.")

(defun +workspace-pinnable-p (name)
  "Return non-nil when workspace NAME may be pinned to a project."
  (not (member name +workspace-unpinnable-names)))

(defun +workspace-pinned-p (&optional workspace)
  "Return non-nil when WORKSPACE is the workspace of the project it holds.
Every workspace is pinned to wherever it was opened, so sitting in a
project is not being that project's workspace."
  (let ((name (or workspace (+workspace-current-name))))
    (and (+workspace-pinnable-p name)
         (when-let* ((root (+workspace-project-root name)))
           (+workspace--owns-project-p name root))
         t)))

(defun +workspace--free-name (base)
  "Return BASE, or BASE with a counter when workspaces already use it."
  (if (+workspace-exists-p base)
      (let ((n 2))
        (while (+workspace-exists-p (format "%s<%d>" base n))
          (cl-incf n))
        (format "%s<%d>" base n))
    base))

(defun +workspace-create-for-project (root)
  "Create a workspace pinned to project ROOT and return its name."
  (let* ((root (file-truename (expand-file-name root)))
         (name (+workspace--free-name (+workspace--project-name root))))
    (+workspace-new name)
    (set-persp-parameter '+workspace-project root (+workspace-get name))
    (set-persp-parameter '+workspace-project-owned t (+workspace-get name))
    name))

(defun +workspace-main-or-create ()
  "Return the main workspace, creating it when it is gone."
  (unless (+workspace-exists-p +workspaces-main)
    (+workspace-new +workspaces-main))
  +workspaces-main)

(defun +workspace--destination-for (root)
  "Return the workspace something from project ROOT belongs in, or nil to stay.
A project that already has a workspace is sent to it from anywhere.  A
project with none is a stray, and a workspace that owns a project is no
place for it: it lands in main, which holds the session and takes
anything, and `+workspace/lift-buffer' carries it on to a workspace of
its own.  An unpinned workspace holds the session rather than a project
and keeps what it opens."
  (or (+workspace-for-project root)
      (and (+workspace-pinned-p) (+workspace-main-or-create))))

(defun +workspace-for-directory (directory)
  "Return the workspace DIRECTORY's project belongs in, or nil to stay put.
Directories outside a project stay put too."
  (when-let* (((and (stringp directory) (file-directory-p directory)))
              (root (+workspace-project-of directory)))
    (+workspace--destination-for root)))

(defun +workspace-pins--pin-new-workspace-a (name &rest _)
  "Pin the workspace NAME to a project when nothing pinned it yet."
  (when-let* ((persp (+workspace-get name t))
              ((not (persp-parameter '+workspace-project persp))))
    (set-persp-parameter '+workspace-project
                         (file-truename (or (doom-project-root) default-directory))
                         persp)))

(advice-add '+workspace-new :after #'+workspace-pins--pin-new-workspace-a)

;;; Showing which workspaces are pinned

(defun +workspace-pins--tabline-a (&optional names)
  "Render the workspace tabs, bracketing pinned ones and parenthesising the rest."
  (let ((names (or names (+workspace-list-names)))
        (current (+workspace-current-name)))
    (mapconcat
     #'identity
     (cl-loop for name in names
              for i from 1
              collect (propertize
                       (format (if (+workspace-pinned-p name) " [%d] %s " " (%d) %s ")
                               i name)
                       'face (if (equal current name)
                                 '+workspace-tab-selected-face
                               '+workspace-tab-face)))
     " ")))

(advice-add '+workspace--tabline :override #'+workspace-pins--tabline-a)

;;; Routing opened files to the workspace that owns them

(defvar +workspace-route-files t
  "Whether visiting a file may move it to the workspace owning its project.")

(defun +workspace-for-file (file)
  "Return the workspace FILE belongs in, or nil to leave it where it is.
A directory answers for itself rather than for its parent, so `e .' on a
project root opens that project and not whatever it sits inside."
  (when (stringp file)
    (let ((path (expand-file-name file)))
      (+workspace-for-directory (if (file-directory-p path)
                                    (file-name-as-directory path)
                                  (file-name-directory path))))))

(defvar +workspace-route--pending nil
  "Buffer waiting to be routed once the current command has displayed it.")

(defun +workspace-move-buffer (buffer target)
  "Move BUFFER out of the current workspace into TARGET, and show it there.
Moving is leaving as well as arriving: a buffer left behind in the
workspace it came from keeps showing up in its buffer list.  A buffer
pinned to where it was is repinned, since the pin is what a pinned buffer
is followed by."
  (let ((source (+workspace-current-name)))
    (unless (equal target source)
      (if (+ws-pin-of buffer)
          (+ws-pin-buffer buffer target)
        (persp-add-buffer buffer (+workspace-get target)))
      (when-let* ((persp (+workspace-get source t)))
        (persp-remove-buffer buffer persp))
      (+workspace-switch target)
      (switch-to-buffer buffer)
      target)))

(defun +workspace-route-buffer (buffer)
  "Move BUFFER to the workspace that owns its file's project."
  (when-let* ((file (buffer-local-value 'buffer-file-name buffer))
              (target (+workspace-for-file file)))
    (+workspace-move-buffer buffer target)))

(defun +workspace-route--run-h ()
  "Route the pending buffer if the finished command put it on screen."
  (remove-hook 'post-command-hook #'+workspace-route--run-h)
  (let ((buffer +workspace-route--pending))
    (setq +workspace-route--pending nil)
    (when (and (buffer-live-p buffer)
               (get-buffer-window buffer t))
      (+workspace-route-buffer buffer))))

(defun +workspace-route-file-h ()
  "Queue the file just visited for routing.
A buffer nothing displays was opened for a program rather than for you,
and is left where it is."
  (when (and +workspace-route-files
             (not noninteractive)
             buffer-file-name
             (bound-and-true-p persp-mode))
    (setq +workspace-route--pending (current-buffer))
    (add-hook 'post-command-hook #'+workspace-route--run-h)))

(add-hook 'find-file-hook #'+workspace-route-file-h)

;;; Routing the files a client hands over

(defun +workspace-route--temp-file-p (file)
  "Return non-nil when FILE is a temp file a client handed over to edit.
Such a file belongs to whatever asked for the edit, wherever that was,
and the layout it is shown in is the one restored when it finishes."
  (and (stringp file)
       (string-match-p server-temp-file-regexp file)))

(defun +workspace-route-destination-for-files (files)
  "Return the workspace a client's FILES belong in, or nil to stay put.
FILES is the alist of (FILENAME . FILEPOS) `server-visit-files' takes.
The first file that answers decides for the client, so opening several at
once asks once."
  (cl-some (lambda (entry)
             (when-let* ((file (car-safe entry))
                         ((stringp file))
                         ((not (+workspace-route--temp-file-p file))))
               (+workspace-for-file file)))
           files))

(defun +workspace-route--server-visit-a (fn files &rest args)
  "Settle the workspace for a client's FILES before FN visits them.
Routing afterwards is a race the file wins: it is on screen in whichever
workspace happened to be current, and the answer about where it belongs
arrives too late to be the one that opened it — a post-command answer not
even until the next keystroke.  Asking first leaves the deferred routing
nothing to do, so it stays out of the way for the rest of the visit."
  (if (not (bound-and-true-p persp-mode))
      (apply fn files args)
    (when-let* ((target (+workspace-route-destination-for-files files)))
      (+workspace-switch target t))
    (let ((+workspace-route-files nil))
      (apply fn files args))))

(advice-add 'server-visit-files :around #'+workspace-route--server-visit-a)

;;; Opening workspaces by project

(defun +workspace--known-projects ()
  "Return the project roots worth offering, most recent first.
Both project systems keep their list in a file they only read once
loaded, so this loads them rather than offering an empty picker."
  (require 'projectile nil t)
  (when (and (fboundp 'projectile-load-known-projects)
             (null (bound-and-true-p projectile-known-projects)))
    (projectile-load-known-projects))
  (delete-dups
   (delq nil
         (append (and (bound-and-true-p projectile-known-projects)
                      (mapcar #'expand-file-name projectile-known-projects))
                 (and (fboundp 'project-known-project-roots)
                      (mapcar #'expand-file-name (project-known-project-roots)))
                 (mapcar #'+workspace-project-root (+workspace-list-names))))))

(defun +workspace--project-annotation (root)
  "Return the annotation for project ROOT in the project picker."
  (string-join
   (delq nil (list (when-let* ((workspace (+workspace-for-project root)))
                     (format "@%s" workspace))
                   (when (fboundp 'herdr-session-for)
                     (let ((session (herdr-session-for root)))
                       (or (herdr-session-name session) "shared")))))
   "  "))

(defun +workspace--read-project (&optional prompt)
  "Read a project root with PROMPT, grouped by whether it has a workspace."
  (let* ((projects (+workspace--known-projects))
         (candidates (mapcar (lambda (root)
                               (cons (abbreviate-file-name root) root))
                             projects))
         (annotation (lambda (candidate)
                       (when-let* ((root (cdr (assoc candidate candidates))))
                         (concat "   " (+workspace--project-annotation root)))))
         (group (lambda (candidate transform)
                  (if transform
                      candidate
                    (when-let* ((root (cdr (assoc candidate candidates))))
                      (if (+workspace-for-project root) "open" "not open"))))))
    (let ((choice (completing-read
                   (or prompt "Project workspace: ")
                   (lambda (string predicate action)
                     (if (eq action 'metadata)
                         `(metadata (annotation-function . ,annotation)
                                    (group-function . ,group)
                                    (category . project-root))
                       (complete-with-action action candidates string predicate)))
                   nil nil)))
      (or (cdr (assoc choice candidates))
          (expand-file-name choice)))))

;;;###autoload
(defun +workspace/new-pinned-project (root &optional another find-file)
  "Switch to the workspace of project ROOT, creating it when there is none.
The workspace is named after the project.  A project that already has
one is reused; ANOTHER, which a prefix argument asks for, offers to add
a second workspace for the same directory instead.  FIND-FILE goes on to
ask for a file in the project, and leaves the workspace on its scratch
buffer when that prompt is dismissed."
  (interactive (list (+workspace--read-project) current-prefix-arg t))
  (let* ((root (file-truename (expand-file-name root)))
         (existing (+workspace-for-project root))
         (name (cond
                ((not existing) (+workspace-create-for-project root))
                ((and another
                      (y-or-n-p (format "Workspace '%s' already covers %s.  Open another? "
                                        existing (abbreviate-file-name root))))
                 (+workspace-create-for-project root))
                (t existing))))
    (+workspace-switch name)
    (+workspace-pins-show-root-buffer)
    (+workspace-message (format "Workspace '%s' on %s" name (abbreviate-file-name root))
                        'success)
    (when find-file
      (+workspace-pins--find-file root))
    name))

(defun +workspace-pins--find-file (root)
  "Ask for a file in project ROOT, or stay on the workspace's root buffer.
Dismissing the prompt leaves the scratch buffer the workspace opened on."
  (require 'projectile)
  (let ((default-directory (file-name-as-directory (expand-file-name root))))
    (condition-case nil
        (call-interactively #'projectile-find-file)
      (quit (+workspace-pins-show-root-buffer)))))

(defun +workspace-buffer-directory (buffer)
  "Return the directory BUFFER sits in.
A file buffer sits where its file is; everything else — dired, a
terminal, a scratch — where it was opened."
  (with-current-buffer buffer
    (if buffer-file-name
        (file-name-directory (expand-file-name buffer-file-name))
      (expand-file-name default-directory))))

;;;###autoload
(defun +workspace/lift-buffer (&optional another)
  "Move the current buffer into the workspace of the project it belongs to.
A file from a project with no workspace opens in main rather than
interrupting to ask, so this is how one of them gets a workspace: open
first, sort out where it lives when you decide it has a life there.
ANOTHER, which a prefix argument asks for, opens a second workspace for a
project that already has one."
  (interactive "P")
  (unless (bound-and-true-p persp-mode)
    (user-error "Workspaces are off"))
  (let* ((buffer (current-buffer))
         (root (or (+workspace-project-of (+workspace-buffer-directory buffer))
                   (user-error "%s belongs to no project" (buffer-name buffer))))
         (existing (+workspace-for-project root)))
    (when (and existing (not another) (equal existing (+workspace-current-name)))
      (user-error "'%s' already holds %s" existing (buffer-name buffer)))
    (let ((target (if (or another (not existing))
                      (+workspace-create-for-project root)
                    existing)))
      (+workspace-move-buffer buffer target)
      (+workspace-message (format "Lifted %s into '%s'" (buffer-name buffer) target)
                          'success)
      target)))

;;;###autoload
(defun +workspace/pin-project (root)
  "Pin the current workspace to project ROOT.
This is the only way a workspace changes the project it belongs to."
  (interactive (list (read-directory-name
                      "Pin workspace to project: "
                      (or (+workspace-project-root) default-directory))))
  (let ((root (file-truename (expand-file-name root)))
        (name (+workspace-current-name)))
    (unless (+workspace-pinnable-p name)
      (user-error "Workspace '%s' holds the session and stays unpinned" name))
    (set-persp-parameter '+workspace-project root (get-current-persp))
    (set-persp-parameter '+workspace-project-owned t (get-current-persp))
    (message "Workspace '%s' pinned to %s"
             (+workspace-current-name) (abbreviate-file-name root))))

(defun +workspace-pins-root-buffer (&optional workspace dont-restore)
  "Return WORKSPACE's own scratch buffer, rooted at the project it holds.
A workspace that holds no project has none: the fallback buffer serves
it, and that one belongs to the session rather than to any workspace.
It starts in the mode `doom-scratch-initial-major-mode' names, the way
the session's own scratch does.  DONT-RESTORE opens it empty instead of
restoring what was left in it."
  (when-let* ((name (or workspace (+workspace-current-name)))
              ((+workspace-pinnable-p name))
              (root (+workspace-project-root name)))
    (let ((buffer (doom-scratch-buffer dont-restore
                                       (doom--scratch-buffer-initial-mode)
                                       (file-name-as-directory root) name)))
      (+ws-pin-buffer buffer name)
      buffer)))

;;;###autoload
(defun +workspace/toggle-scratch-buffer (&optional arg)
  "Toggle the scratch buffer the current workspace owns.
A workspace holding a project has one of its own, kept on disk under the
workspace's name, so notes about one project stay out of the next.  The
session workspaces hold no project and toggle the one Doom shares.  ARG
opens the buffer empty rather than restoring what was left in it."
  (interactive "P")
  (if-let* (((bound-and-true-p persp-mode))
            (buffer (+workspace-pins-root-buffer nil arg)))
      (if-let* ((window (get-buffer-window buffer)))
          (delete-window window)
        (pop-to-buffer buffer))
    (doom/toggle-scratch-buffer arg)))

(defun +workspace-pins-show-root-buffer ()
  "Show the current workspace's root buffer when nothing real is on screen.
What the workspace shows is its windows, not the buffer that happened to
be current when it was activated: an activation hook runs wherever the
command that switched came from, and a restored layout full of work is
still a layout to leave alone."
  (when-let* (((not (cl-some (lambda (window)
                               (doom-real-buffer-p (window-buffer window)))
                             (window-list))))
              (buffer (+workspace-pins-root-buffer)))
    (switch-to-buffer buffer)))

(defun +workspace-pins--follow-project-h (&rest _)
  "Open the activated workspace on its own root buffer."
  (+workspace-pins-show-root-buffer))

(add-hook 'persp-activated-functions #'+workspace-pins--follow-project-h)

;;; Sessions

(defun +ws-pin--session-workspace (entry)
  "Return the workspace herdr ENTRY belongs to, or nil to attach where you are."
  (or (+ws-pin-of (herdr--entry-buffer entry))
      (bound-and-true-p herdr-attach-session-workspace)
      (+workspace-for-directory (herdr-entry-directory entry))))

(defun +ws-pin--attach-a (fn entry)
  "Attach ENTRY in the workspace its project owns."
  (if-let* (((bound-and-true-p persp-mode))
            (workspace (+ws-pin--session-workspace entry)))
      (progn
        (+workspace-switch workspace t)
        (let ((buffer (funcall fn entry)))
          (+ws-pin-buffer buffer workspace)
          buffer))
    (funcall fn entry)))

(defun +ws-pin--session-annotation (entry)
  "Return the workspace ENTRY lives in, for the session picker."
  (when-let* ((pin (+ws-pin-of (herdr--entry-buffer entry))))
    (format "@%s" pin)))

(defun +ws-pin-herdr-workspace-label (directory)
  "Return the Emacs workspace DIRECTORY belongs to, for herdr's own UI.
Workspaces line up on both sides this way: the herdr workspace carries
the name of the Emacs one, and the agents inside it become its tabs.  A
worktree answers with its repository, whose checkouts share a workspace."
  (or (when-let* ((root (+workspace-project-of directory)))
        (or (and (bound-and-true-p persp-mode) (+workspace-for-project root))
            (+workspace--project-name root)))
      (herdr-default-workspace-label directory)))

(defun +ws-pin-open-herdr-workspace (_workspace directory)
  "Open the Emacs workspace mirroring a herdr workspace working in DIRECTORY.
The workspace belongs to DIRECTORY's repository, so every worktree of it
lands in the one workspace named after the repository, whichever herdr
workspace its agents sit in."
  (let ((name (if-let* (((and directory (file-directory-p directory)))
                        (root (+workspace-project-of directory)))
                  (or (+workspace-for-project root)
                      (+workspace-create-for-project root))
                (+workspace-main-or-create))))
    (+workspace-switch name)
    name))

(defvar herdr-attach-session-workspace)

;;;###autoload
(defun +ws-pin/herdr-attach-in-project-workspace ()
  "Attach the herdr entry the dashboard shows at point in its own workspace.
`herdr-status-visit' leaves an entry wherever you are unless its project
already owns a workspace; this asks to open one instead."
  (interactive)
  (let* ((entry (or (herdr-status-entry-at-point)
                    (user-error "No agent or pane at point")))
         (root (+workspace-project-of (herdr-entry-directory entry)))
         (workspace
          (or (and root (+workspace-for-project root))
              (and root
                   (y-or-n-p (format "Open a workspace for %s? "
                                     (+workspace--project-name root)))
                   (+workspace-create-for-project root))
              (+workspace-current-name))))
    (+workspace-switch workspace t)
    (let ((herdr-attach-session-workspace workspace))
      (herdr-visit entry))))

(with-eval-after-load 'herdr
  (add-hook 'herdr-buffer-functions #'+ws-pin-buffer)
  (add-hook 'herdr-entry-annotation-functions #'+ws-pin--session-annotation)
  (advice-add 'herdr-attach-entry :around #'+ws-pin--attach-a)
  (setq herdr-attach-session-workspace-policy 'merge
        herdr-current-workspace-label-function #'+workspace-current-name
        herdr-workspace-label-function #'+ws-pin-herdr-workspace-label
        herdr-workspace-open-function #'+ws-pin-open-herdr-workspace))

;;;###autoload
(defun +ghostel/start-in-project (root &optional another)
  "Open a ghostel terminal in the workspace of project ROOT.
The workspace is created when the project has none, and the terminal is
pinned to it.  ANOTHER, which a prefix argument asks for, offers a
second workspace for a project that already has one."
  (interactive (list (+workspace--read-project "Terminal in project: ")
                     current-prefix-arg))
  (require 'ghostel)
  (+workspace/new-pinned-project root another)
  (let* ((default-directory (file-name-as-directory (expand-file-name root)))
         (current-prefix-arg '(4)))
    (call-interactively #'ghostel)))

(with-eval-after-load 'ghostel
  (add-hook 'ghostel-mode-hook #'+ws-pin-buffer-h))

(provide '+workspace-pins)
;;; +workspace-pins.el ends here
