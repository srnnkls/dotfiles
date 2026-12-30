;;; lisp/+workspaces.el -*- lexical-binding: t; -*-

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

(defun +ws-pin--claimed-p (buffer pin)
  "Return non-nil when the current workspace takes BUFFER over from PIN.
A herdr terminal pinned to a workspace that holds the session rather
than a project belongs to the workspace owning the project it works in."
  (let ((current (+workspace-current-name)))
    (and (boundp 'herdr-terminal-id)
         (buffer-local-value 'herdr-terminal-id buffer)
         (not (+workspace-pinned-p pin))
         (+workspace-pinnable-p current)
         (when-let* ((root (+workspace-project-of
                            (+workspace-buffer-directory buffer))))
           (+workspace--owns-project-p current root)))))

(defun +ws-pin-follow (buffer)
  "Switch to BUFFER's workspace when it is pinned to another one.
A buffer the current workspace claims moves here instead."
  (when-let* ((pin (+ws-pin-of buffer))
              (current (+workspace-current-name))
              ((not (equal pin current))))
    (if (+ws-pin--claimed-p buffer pin)
        (progn (+workspace-transfer-buffer buffer pin current) nil)
      (+workspace-switch pin)
      pin)))

(defun +workspace-split-p ()
  "Return non-nil when the selected frame shows more than one work window.
Popups and side windows do not count.  A split is where buffers are put
side by side, so one from another workspace is shown there as it is."
  (cdr (seq-remove (lambda (window)
                     (or (+popup-window-p window)
                         (window-parameter window 'window-side)))
                   (window-list nil 'nomini))))

(defvar +ws-pin-comparing nil
  "Non-nil while a buffer is put next to another one for comparison.
That is the one way a terminal leaves its workspace.")

(defun +ws-pin--stays-p (buffer)
  "Return non-nil when showing BUFFER here should not follow its pin.
A split is for comparing, but a terminal comes into one only when asked
to, by `+ws-pin-comparing'."
  (or +ws-pin-comparing
      (and (+workspace-split-p)
           (not (provided-mode-derived-p (buffer-local-value 'major-mode buffer)
                                         'ghostel-mode)))))

(defun +ws-pin--follow-a (fn buffer-or-name &rest args)
  "Follow BUFFER-OR-NAME's pin, then call FN with it and ARGS.
A buffer that stays for comparison is marked on the windows showing it,
unless a preview put it there while the minibuffer is up."
  (let* ((buffer (and (bound-and-true-p persp-mode) (get-buffer buffer-or-name)))
         (stays (and buffer (+ws-pin--stays-p buffer))))
    (when (and buffer (not stays))
      (+ws-pin-follow buffer))
    (prog1 (apply fn buffer-or-name args)
      (when (and stays (not (active-minibuffer-window)))
        (+ws-pin--mark-compared buffer)))))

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

;;; Pinned buffers stay out of other workspaces' windows

(defvar +evil-ghostel--term)

(defun +ws-pin--source (buffer)
  "Return the terminal BUFFER is a view of, or BUFFER itself."
  (or (and (local-variable-p '+evil-ghostel--term buffer)
           (buffer-live-p (buffer-local-value '+evil-ghostel--term buffer))
           (buffer-local-value '+evil-ghostel--term buffer))
      buffer))

(defun +ws-pin--stranger-p (buffer workspace)
  "Return non-nil when BUFFER, or what it views, is pinned to a workspace other than WORKSPACE."
  (when-let* ((pin (+ws-pin-of (+ws-pin--source buffer))))
    (not (equal pin workspace))))

(defun +ws-pin--frame-workspace (frame)
  "Return the name of the workspace FRAME shows."
  (safe-persp-name (get-frame-persp frame)))

(add-to-list 'window-persistent-parameters '(+ws-pin-compared . writable))

(defun +ws-pin--mark-compared (buffer)
  "Mark the selected frame's windows showing BUFFER from elsewhere as compared."
  (let ((workspace (+ws-pin--frame-workspace (selected-frame))))
    (dolist (window (get-buffer-window-list buffer 'nomini))
      (when (+ws-pin--stranger-p buffer workspace)
        (set-window-parameter window '+ws-pin-compared
                              (buffer-name (+ws-pin--source buffer)))))))

(defun +ws-pin--compared-p (window)
  "Return non-nil when WINDOW shows the buffer it was given to compare."
  (equal (window-parameter window '+ws-pin-compared)
         (buffer-name (+ws-pin--source (window-buffer window)))))

(defun +ws-pin--skip-p (window buffer _bury-or-kill)
  "Return non-nil when WINDOW may not fall back on BUFFER, pinned elsewhere."
  (and (bound-and-true-p persp-mode)
       (+ws-pin--stranger-p buffer (+ws-pin--frame-workspace (window-frame window)))))

(setq switch-to-prev-buffer-skip #'+ws-pin--skip-p)

(defun +ws-pin--vacate (window)
  "Take WINDOW's buffer off it: a side window closes, any other falls back."
  (let ((buffer (window-buffer window)))
    (set-window-dedicated-p window nil)
    (unless (and (window-parameter window 'window-side)
                 (ignore-errors (delete-window window) t))
      (switch-to-prev-buffer window)
      (when (eq (window-buffer window) buffer)
        (set-window-buffer window (doom-fallback-buffer))))))

(defun +ws-pin-evict (&optional frame)
  "Take the buffers pinned to other workspaces off FRAME's windows.
A window comparing one keeps it."
  (let* ((frame (or frame (selected-frame)))
         (workspace (+ws-pin--frame-workspace frame)))
    (dolist (window (window-list frame 'nomini))
      (when (and (window-live-p window)
                 (+ws-pin--stranger-p (window-buffer window) workspace)
                 (not (+ws-pin--compared-p window)))
        (+ws-pin--vacate window)))))

(defun +ws-pin--evict-before-save-a (&optional frame &rest _)
  "Keep the buffers pinned elsewhere out of the layout FRAME saves."
  (when (and (bound-and-true-p persp-mode)
             (frame-live-p (or frame (selected-frame))))
    (+ws-pin-evict frame)))

(defun +ws-pin--evict-on-activate-h (type)
  "Clear the restored layout of buffers pinned elsewhere, when TYPE is `frame'."
  (when (eq type 'frame)
    (+ws-pin-evict)))

(advice-add 'persp-frame-save-state :before #'+ws-pin--evict-before-save-a)
(add-hook 'persp-activated-functions #'+ws-pin--evict-on-activate-h)

;;; Half-killed workspaces

(defun +workspace--revive-a (name &optional phash)
  "List workspace NAME again when a failed kill left it hashed but unlisted.
`persp-remove-by-name' unlists a perspective before it switches frames
away from it, so an error there leaves a perspective `persp-add-new'
reuses and `+workspace-list-names' never shows."
  (let ((persp (persp-get-by-name name (or phash *persp-hash*) 'none)))
    (when (and (persp-p persp)
               (memq phash (list nil *persp-hash*))
               (not (member name persp-names-cache)))
      (persp-add-to-menu persp))))

(advice-add 'persp-add-new :before #'+workspace--revive-a)

;;; Layouts across buffer renames

(defun +workspace--rename-in-state (state old new)
  "Replace buffer name OLD with NEW throughout window STATE, in place."
  (while (consp state)
    (if (equal (car state) old)
        (setcar state new)
      (+workspace--rename-in-state (car state) old new))
    (setq state (cdr state))))

(defun +workspace--rename-in-layouts-a (fn &rest args)
  "Call FN, `rename-buffer', with ARGS and carry the rename into layouts.
A saved layout names its buffers, so a buffer renamed while its
workspace is in the background drops out of it, and herdr renames an
agent's buffer whenever its session title changes."
  (let ((old (buffer-name)))
    (prog1 (apply fn args)
      (when-let* (((bound-and-true-p persp-mode))
                  (new (buffer-name))
                  ((not (equal old new))))
        (dolist (persp (delq nil (persp-persps)))
          (+workspace--rename-in-state (persp-window-conf persp) old new))))))

(advice-add 'rename-buffer :around #'+workspace--rename-in-layouts-a)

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
        (insert-file-contents-literally dotgit)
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

(defvar +workspace--disk-cache (make-hash-table :test #'equal)
  "Answers of filesystem lookups by key, each with the time it was made.")

(defvar +workspace-disk-cache-ttl 60
  "Seconds a filesystem lookup is reused before the disk is asked again.")

(defun +workspace--cached (key compute)
  "Return the answer cached under KEY, calling COMPUTE once it is stale."
  (let ((cached (gethash key +workspace--disk-cache)))
    (if (and cached (< (- (float-time) (car cached)) +workspace-disk-cache-ttl))
        (cdr cached)
      (let ((value (funcall compute)))
        (puthash key (cons (float-time) value) +workspace--disk-cache)
        value))))

(defun +workspace-project-of (path)
  "Return the project root PATH belongs to.
A linked git worktree resolves to the project it was checked out from."
  (+workspace--cached
   (cons 'project path)
   (lambda ()
     (when-let* ((root (doom-project-root path)))
       (file-truename (+workspace--main-worktree root))))))

(defun +workspace--project-name (root)
  "Return the workspace name project ROOT gets."
  (doom-project-name root))

(defun +workspace--owns-project-p (name root)
  "Return non-nil when workspace NAME is the workspace of project ROOT.
Every workspace is pinned to wherever it was opened, so being pinned to
ROOT is not enough.  A workspace opened for the project carries a flag
that survives renaming it; one Doom opens on a project switch is
recognised by its name."
  (and (when-let* ((pinned (+workspace-project-root name)))
         (+workspace--cached (list 'same pinned root)
                             (lambda () (ignore-errors (file-equal-p pinned root)))))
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
  (list +workspaces-main)
  "Workspaces that never pin: they hold the session rather than a project.")

(defun +workspace-pinnable-p (name)
  "Return non-nil when workspace NAME may be pinned to a project."
  (not (member name +workspace-unpinnable-names)))

(defun +workspace-pinned-p (&optional workspace)
  "Return non-nil when WORKSPACE is the workspace of the project it holds.
See `+workspace--owns-project-p'."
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

(defun +workspaces--pin-new-workspace-a (name &rest _)
  "Pin the workspace NAME to a project when nothing pinned it yet."
  (when-let* ((persp (+workspace-get name t))
              ((not (persp-parameter '+workspace-project persp))))
    (set-persp-parameter '+workspace-project
                         (file-truename (or (doom-project-root) default-directory))
                         persp)))

(advice-add '+workspace-new :after #'+workspaces--pin-new-workspace-a)

;;; Showing which workspaces are pinned

(defun +workspaces--tabline-a (&optional names)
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

(advice-add '+workspace--tabline :override #'+workspaces--tabline-a)

(defun +workspace--switch-affixation (names)
  "Prefix each of NAMES with its tab number, suffix pinned ones with their root.
The current workspace is in the face herdr-status gives its foreground agent."
  (let ((all (+workspace-list-names))
        (current (+workspace-current-name))
        (face (if (facep 'herdr-status-label-foreground)
                  'herdr-status-label-foreground
                'warning)))
    (mapcar (lambda (name)
              (let ((pinned (+workspace-pinned-p name))
                    (i (1+ (or (cl-position name all :test #'equal) -1))))
                (list (if (equal name current) (propertize name 'face face) name)
                      (propertize (format (if pinned "[%d] " "(%d) ") i)
                                  'face 'completions-annotations)
                      (if pinned
                          (propertize (concat "   " (abbreviate-file-name
                                                     (+workspace-project-root name)))
                                      'face 'completions-annotations)
                        ""))))
            names)))

(defun +workspace--reselect-minibuffer-h (&rest _)
  "Return focus to a minibuffer left active across a workspace switch."
  (when-let* ((window (active-minibuffer-window)))
    (select-window window)))

(add-hook 'persp-activated-functions #'+workspace--reselect-minibuffer-h 90)

(defun +workspace/switch (name)
  "Switch to workspace NAME, read with its tab number and pinned root."
  (interactive
   (let ((names (+workspace-list-names)))
     (list (completing-read
            "Switch to workspace: "
            (lambda (string predicate action)
              (if (eq action 'metadata)
                  '(metadata (affixation-function . +workspace--switch-affixation)
                             (display-sort-function . identity)
                             (category . workspace))
                (complete-with-action action names string predicate)))
            nil t))))
  (+workspace/switch-to name))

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

(defun +workspace-transfer-buffer (buffer source target)
  "Move BUFFER from workspace SOURCE into TARGET.
Moving is leaving as well as arriving: a buffer left behind in the
workspace it came from keeps showing up in its buffer list.  A buffer
pinned to where it was is repinned, since the pin is what a pinned buffer
is followed by.  A nil SOURCE only arrives."
  (if (+ws-pin-of buffer)
      (+ws-pin-buffer buffer target)
    (persp-add-buffer buffer (+workspace-get target)))
  (when-let* ((source)
              (persp (+workspace-get source t)))
    (persp-remove-buffer buffer persp)))

(defun +workspace-move-buffer (buffer target)
  "Move BUFFER out of the current workspace into TARGET, and show it there."
  (let ((source (+workspace-current-name)))
    (unless (equal target source)
      (+workspace-transfer-buffer buffer source target)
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
               (get-buffer-window buffer t)
               (not (+workspace-split-p)))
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
Routed afterwards, a file is already on screen in whichever workspace
was current.  Settling first leaves the deferred routing nothing to do."
  (if (not (bound-and-true-p persp-mode))
      (apply fn files args)
    (when-let* ((target (+workspace-route-destination-for-files files)))
      (+workspace-switch target t))
    (let ((+workspace-route-files nil))
      (apply fn files args))))

(advice-add 'server-visit-files :around #'+workspace-route--server-visit-a)

;;; Finding things in a project

(declare-function tropos-directory "tropos-status")
(declare-function tropos-status "tropos-status")
(declare-function tropos-status-buffer-name "tropos-status")
(defvar herdr-status-buffer-name-function)
(defvar herdr-status--filters)

(defvar +project-find-dashboards
  (list
   (list :name "*herdr-status*"
         :command 'herdr-project-status
         :buffer (lambda (_root)
                   (and (featurep 'herdr-status)
                        (get-buffer (funcall herdr-status-buffer-name-function))))
         :open (lambda (root worktree)
                 (let ((default-directory root))
                   (herdr-project-status))
                 (with-current-buffer (funcall herdr-status-buffer-name-function)
                   (cond
                    (worktree (let ((default-directory root))
                                (herdr-status-add-filter 'worktree)))
                    ((assq 'worktree herdr-status--filters)
                     (herdr-status-remove-filter 'worktree))))))
   (list :name "*magit-status*"
         :command 'magit-status-setup-buffer
         :when (lambda (root) (locate-dominating-file root ".git"))
         :buffer (lambda (root)
                   (and (featurep 'magit-status)
                        (let ((default-directory root))
                          (ignore-errors (magit-get-mode-buffer 'magit-status-mode)))))
         :open (lambda (root _worktree) (magit-status-setup-buffer root)))
   (list :name "*memex-status*"
         :command 'memex-project-status
         :buffer (lambda (root)
                   (and (featurep 'memex-status)
                        (get-buffer (memex-status-project-buffer-name root))))
         :open (lambda (root _worktree) (memex-project-status root)))
   (list :name "*tropos-status*"
         :command 'tropos-status
         :buffer (lambda (root)
                   (and (featurep 'tropos-status)
                        (get-buffer (tropos-status-buffer-name (tropos-directory root)))))
         :open (lambda (root _worktree) (tropos-status root))))
  "Status dashboards `+project/find' offers for a project.
Each entry is a plist.  :name labels the dashboard in the picker.
:buffer takes a project root and returns the dashboard buffer already
open for it, or nil.  :open takes a root and whether to scope to that
worktree alone, and shows the dashboard, opening it when it is not; its
package may not be loaded yet, and then nothing of it is open.  An entry
is offered when its :command is defined and its optional :when accepts
the root.  herdr keeps one dashboard for every project, which opening
scopes to this one, and to the worktree when asked.")

(defun +project-find--dashboards (root)
  "Return (NAME . (ENTRY . STATE)) for each dashboard ROOT can open.
STATE is the dashboard already open for ROOT, or nil; starting the
dashboard updates it in place."
  (cl-loop for entry in +project-find-dashboards
           for applies = (plist-get entry :when)
           when (and (fboundp (plist-get entry :command))
                     (or (null applies) (funcall applies root)))
           collect (cons (plist-get entry :name)
                         (cons entry (funcall (plist-get entry :buffer) root)))))

(defvar herdr-status-display-action)
(defvar memex-status-display-action)
(defvar tropos-status-display-action)
(defvar magit-display-buffer-function)
(defvar magit-display-buffer-noselect)

(defun +project-find--start (entry root worktree)
  "Open ENTRY's dashboard for ROOT without showing it, and return its buffer.
WORKTREE scopes it to ROOT's worktree alone.
The package loads before the display bindings are made, so what its
configuration sets while loading is not undone when they end."
  (let ((command (plist-get entry :command)))
    (when (autoloadp (symbol-function command))
      (autoload-do-load (symbol-function command) command)))
  (let* ((hidden '(display-buffer-no-window (allow-no-window . t)))
         (herdr-status-display-action hidden)
         (memex-status-display-action hidden)
         (tropos-status-display-action hidden)
         (magit-display-buffer-function #'ignore)
         (magit-display-buffer-noselect t))
    (save-current-buffer
      (funcall (plist-get entry :open) root worktree)))
  (funcall (plist-get entry :buffer) root))

(defun +project-find--redraw (minibuffer)
  "Redraw the picker in MINIBUFFER while it is still up.
Marginalia keeps every annotation it computed for the session, so they
are dropped first for a dashboard's new state to show."
  (when-let* ((window (active-minibuffer-window))
              ((eq (window-buffer window) minibuffer)))
    (with-selected-window window
      (when (fboundp 'marginalia--cache-reset)
        (marginalia--cache-reset))
      (run-hooks 'consult--completion-refresh-hook))))

(defvar +project-find-history nil
  "Inputs `+project/find' was given.")

(defun +project-find--dashboard-state (root dashboards worktree)
  "Return the state constructor for the DASHBOARDS of ROOT.
WORKTREE scopes them to ROOT's worktree alone.
Previewing a dashboard opens it when it is not open yet.  Once the
picker is up, the dashboards not open yet start off screen in turn,
waiting while there is typing to handle, and the picker redraws as each
one is ready.  Leaving the picker drops the ones still waiting."
  (lambda ()
    (let ((preview (consult--buffer-preview))
          (waiting (cl-remove-if #'cddr dashboards))
          minibuffer timer)
      (cl-labels ((open (cell)
                    (setcdr cell (condition-case err
                                     (or (+project-find--start (car cell) root worktree)
                                         "did not open")
                                   (error (error-message-string err))))
                    (+project-find--redraw minibuffer))
                  (step ()
                    (setq timer nil)
                    (cond
                     ((null waiting))
                     ((input-pending-p)
                      (setq timer (run-with-timer 0.1 nil #'step)))
                     (t
                      (let ((cell (cdr (pop waiting))))
                        (when (eq (cdr cell) 'starting)
                          (open cell)))
                      (setq timer (run-with-timer 0.05 nil #'step))))))
        (lambda (action cand)
          (pcase action
            ('setup
             (setq minibuffer (window-buffer (active-minibuffer-window)))
             (dolist (item waiting)
               (setcdr (cdr item) 'starting))
             (setq timer (run-with-timer 0.05 nil #'step)))
            ('preview
             (when (and cand (memq (cdr cand) '(nil starting)))
               (open cand)))
            ((or 'exit 'return)
             (when timer (cancel-timer timer))
             (setq waiting nil)))
          (funcall preview action
                   (and (bufferp (cdr cand)) (buffer-live-p (cdr cand)) (cdr cand))))))))

(defun +project-find--dashboard-annotation (cell)
  "Return how the picker describes the dashboard CELL holds."
  (pcase (cdr cell)
    ((and (pred bufferp) buffer)
     (if (buffer-live-p buffer) (buffer-name buffer) "closed"))
    ('starting "starting…")
    ((and (pred stringp) message) message)
    (_ "not open")))

(defun +project-find--sources (root &optional worktree)
  "Return the consult sources for project ROOT, dashboards first.
WORKTREE scopes the dashboards to ROOT's worktree alone."
  (let* ((dashboards (+project-find--dashboards root))
         (dashboard-buffers (cl-remove-if-not #'bufferp (mapcar #'cddr dashboards))))
    (list
     `( :name     "Status"
        :narrow   ?s
        :face     consult-buffer
        :items    ,dashboards
        :annotate ,#'+project-find--dashboard-annotation
        :state    ,(+project-find--dashboard-state root dashboards worktree)
        :action   ,(lambda (cand)
                     (funcall (plist-get (car cand) :open) root worktree)))
     `( :name     "Project Buffer"
        :narrow   ?b
        :category buffer
        :face     consult-buffer
        :history  buffer-name-history
        :state    ,#'consult--buffer-state
        :items
        ,(lambda ()
           (consult--buffer-query :sort 'visibility
                                  :directory root
                                  :predicate (lambda (buffer)
                                               (not (memq buffer dashboard-buffers)))
                                  :as #'consult--buffer-pair)))
     `( :name        "Project File"
        :narrow      ?f
        :category    file
        :face        consult-file
        :history     file-name-history
        :preview-key "C-SPC"
        :state       ,#'consult--file-state
        :items
        ,(lambda ()
           (let ((open (consult--buffer-file-hash)))
             (cl-loop for file in (+project-find--files root)
                      for path = (expand-file-name file root)
                      unless (gethash path open)
                      collect (cons file path))))))))

(defun +project-find--files (root)
  "Return ROOT's files the way `projectile-find-file' ranks them.
Files projectile has seen visited come first; the rest are shortest
first, as Vertico would sort them."
  (let ((files (projectile-project-files root)))
    (when (fboundp 'vertico-sort-length-alpha)
      (setq files (vertico-sort-length-alpha files)))
    (if-let* ((rank (projectile--frecency-sort-function root)))
        (funcall rank files)
      files)))

(defun +project/find (&optional root invalidate worktree)
  "Visit a status dashboard, buffer or file of project ROOT.
The project's dashboards come first, whether or not they are open yet,
then its buffers, then its files.  A name matching none of them opens as
a new file.  ROOT defaults to the current project.  INVALIDATE, which a
prefix argument asks for, rereads the project's files first.  WORKTREE
scopes the dashboards to ROOT's worktree alone, where a repository's
dashboard would otherwise take in all of its worktrees."
  (interactive (list nil current-prefix-arg))
  (require 'consult)
  (require 'projectile)
  (let ((root (file-name-as-directory
               (expand-file-name (or root (projectile-acquire-root))))))
    (when invalidate
      (let ((default-directory root))
        (projectile-invalidate-cache nil)))
    (let ((selected (consult--multi (+project-find--sources root worktree)
                                    :prompt (format "Find in %s: "
                                                    (projectile-project-name root))
                                    :require-match (confirm-nonexistent-file-or-buffer)
                                    :history '+project-find-history
                                    :sort nil)))
      (unless (plist-get (cdr selected) :match)
        (find-file (expand-file-name (car selected) root))))))

(defun +project-find--add-worktree (branch &optional start-point)
  "Check BRANCH out under the repository's .worktrees and return the directory.
START-POINT makes BRANCH a new branch from there, tracking it when it is
a remote branch."
  (let* ((root (car (car (magit-list-worktrees))))
         (dir (file-name-as-directory
               (expand-file-name (string-replace "/" "-" branch)
                                 (expand-file-name ".worktrees" root))))
         (args (if start-point
                   (list "-b" branch (magit--expand-worktree dir) start-point)
                 (list (magit--expand-worktree dir) branch))))
    (unless (zerop (apply #'magit-run-git "worktree" "add" args))
      (user-error "Could not add a worktree for %s" branch))
    dir))

(defun +project-find--worktree-sources ()
  "Return the consult sources for the current repository's worktrees.
Worktrees come first, the current one leading, then the local branches
no worktree has checked out, then the remote branches with no local
branch of their name."
  (let* ((toplevel (or (magit-toplevel) (user-error "Not in a git repository")))
         (worktrees (let* ((all (magit-list-worktrees))
                           (current (cl-find toplevel all :key #'car :test #'file-equal-p)))
                      (if current (cons current (remq current all)) all)))
         (checked-out (delq nil (mapcar #'caddr worktrees)))
         (locals (magit-list-local-branch-names)))
    (list
     `( :name     "Worktree"
        :narrow   ?w
        :category git-worktree
        :face     consult-file
        :items    ,(mapcar (lambda (worktree)
                             (cons (abbreviate-file-name (car worktree)) (car worktree)))
                           worktrees)
        :annotate ,(lambda (candidate)
                     (when-let* ((worktree (assoc (expand-file-name candidate) worktrees)))
                       (concat "   "
                               (or (nth 2 worktree)
                                   (and (nth 1 worktree) (substring (nth 1 worktree) 0 7)))))))
     `( :name     "Local Branch"
        :narrow   ?l
        :category magit-branch
        :face     magit-branch-local
        :items    ,(cl-set-difference locals checked-out :test #'equal))
     `( :name     "Remote Branch"
        :narrow   ?r
        :category magit-branch
        :face     magit-branch-remote
        :items    ,(cl-remove-if
                    (lambda (ref)
                      (let ((branch (cdr (magit-split-branch-name ref))))
                        (or (equal branch "HEAD") (member branch locals))))
                    (magit-list-remote-branch-names))))))

(defun +project-find--read-worktree ()
  "Read a worktree of the current repository, or a branch to give one.
A branch without a worktree is checked out under the repository's
.worktrees, a remote one as a local branch tracking it.  A name matching
none of them becomes a new branch, from a starting point read next."
  (require 'consult)
  (require 'magit)
  (let* ((selected (consult--multi (+project-find--worktree-sources)
                                   :prompt "Worktree: "
                                   :sort nil))
         (choice (car selected)))
    (pcase (and (plist-get (cdr selected) :match)
                (plist-get (cdr selected) :name))
      ('nil (+project-find--add-worktree
             choice (magit-read-starting-point (format "Create `%s' starting at" choice))))
      ("Worktree" choice)
      ("Local Branch" (+project-find--add-worktree choice))
      ("Remote Branch"
       (+project-find--add-worktree (cdr (magit-split-branch-name choice)) choice)))))

(defun +project/find-worktree (worktree &optional invalidate)
  "Visit a status dashboard, buffer or file of WORKTREE alone.
INVALIDATE, which a prefix argument asks for, rereads its files first."
  (interactive (list (+project-find--read-worktree) current-prefix-arg))
  (+project/find worktree invalidate t))

;;; Opening workspaces by project

(defun +workspace--known-projects ()
  "Return the project roots worth offering, most recent first.
Both project systems keep their list in a file they only read once
loaded, so this loads them rather than offering an empty picker.  A
linked worktree is offered as the repository it was checked out from,
and a directory that no longer exists is not offered."
  (require 'projectile nil t)
  (when (and (fboundp 'projectile-load-known-projects)
             (null (bound-and-true-p projectile-known-projects)))
    (projectile-load-known-projects))
  (delete-dups
   (cl-loop for root in (append (bound-and-true-p projectile-known-projects)
                                (and (fboundp 'project-known-project-roots)
                                     (project-known-project-roots))
                                (mapcar #'+workspace-project-root (+workspace-list-names)))
            when (and root (file-directory-p root))
            collect (file-name-as-directory
                     (file-truename (+workspace--main-worktree (expand-file-name root)))))))

(defvar +workspace-project-scan-depth 4
  "How many directory levels below the home directory projects are looked for.")

(defvar +workspace-project-scan-skip '("Library" "Applications")
  "Home directories that hold no projects, so are not walked.")

(defun +workspace--project-markers (directory depth)
  "Return the paths of project markers in DIRECTORY down to DEPTH levels.
The markers are the ones projectile makes a project root."
  (let ((markers (delete-dups
                  (append (bound-and-true-p projectile-project-root-files)
                          (bound-and-true-p projectile-project-root-files-bottom-up)))))
    (when markers
      (let* ((names (append (list "-name" (car markers))
                            (mapcan (lambda (marker) (list "-o" "-name" marker))
                                    (cdr markers))))
             (skip (append (list "-type" "d" "(" "-name" ".*")
                           (mapcan (lambda (name) (list "-o" "-name" name))
                                   +workspace-project-scan-skip)
                           (list ")" "-prune")))
             (args (append (list directory "-maxdepth" (number-to-string depth)
                                 "(" "(")
                           names
                           (list ")" "-print" "-prune" "-o" "(")
                           skip
                           (list ")" ")"))))
        (with-temp-buffer
          (ignore-errors (apply #'call-process "find" nil t nil args))
          (split-string (buffer-string) "\n" t))))))

(defun +workspace--disk-projects ()
  "Return the project roots under the home directory."
  (+workspace--cached
   'projects-under-home
   (lambda ()
     (delete-dups
      (mapcar (lambda (marker)
                (file-name-as-directory
                 (file-truename
                  (+workspace--main-worktree (file-name-directory marker)))))
              (+workspace--project-markers (expand-file-name "~/")
                                           +workspace-project-scan-depth))))))

(defun +workspace--project-annotation (root)
  "Return the annotation for project ROOT in the project picker."
  (string-join
   (delq nil (list (when-let* ((workspace (+workspace-for-project root)))
                     (format "@%s" workspace))))
   "  "))

(defun +workspace--read-project (&optional prompt)
  "Read a project root with PROMPT.
The picker groups projects that have a workspace, those that do not,
and the projects under the home directory that neither project system
has seen yet."
  (let* ((projects (+workspace--known-projects))
         (found (sort (cl-set-difference (+workspace--disk-projects) projects
                                         :test #'equal)
                      #'string<))
         (candidates (mapcar (lambda (root)
                               (cons (abbreviate-file-name root) root))
                             (append projects found)))
         (annotation (lambda (candidate)
                       (when-let* ((root (cdr (assoc candidate candidates))))
                         (concat "   " (+workspace--project-annotation root)))))
         (group (lambda (candidate transform)
                  (if transform
                      candidate
                    (when-let* ((root (cdr (assoc candidate candidates))))
                      (cond ((+workspace-for-project root) "open")
                            ((member root found) "on disk")
                            (t "not open")))))))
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

(defun +workspace/new-pinned-project (root &optional another find-file)
  "Switch to the workspace of project ROOT, creating it when there is none.
The workspace is named after the project.  A project that already has
one is reused; ANOTHER, which a prefix argument asks for, offers to add
a second workspace for the same directory instead.  FIND-FILE goes on to
ask for a file in the project, and leaves the workspace on its scratch
buffer when that prompt is dismissed."
  (interactive (list (+workspace--read-project) current-prefix-arg t))
  (let* ((root (file-truename (+workspace--main-worktree (expand-file-name root))))
         (existing (+workspace-for-project root))
         (name (cond
                ((not existing) (+workspace-create-for-project root))
                ((and another
                      (y-or-n-p (format "Workspace '%s' already covers %s.  Open another? "
                                        existing (abbreviate-file-name root))))
                 (+workspace-create-for-project root))
                (t existing))))
    (+workspace-switch name)
    (+workspace-message (format "Workspace '%s' on %s" name (abbreviate-file-name root))
                        'success)
    (when find-file
      (+workspaces--find-file root))
    name))

(defun +workspaces--find-file (root)
  "Ask for a file in project ROOT, or stay on the workspace's root buffer.
Dismissing the prompt leaves the scratch buffer the workspace opened on."
  (condition-case nil
      (+project/find root)
    (quit (when-let* ((buffer (+workspaces-root-buffer)))
            (switch-to-buffer buffer)))))

(defun +workspace-buffer-directory (buffer)
  "Return the directory BUFFER sits in.
A file buffer sits where its file is; everything else — dired, a
terminal, a scratch — where it was opened."
  (with-current-buffer buffer
    (if buffer-file-name
        (file-name-directory (expand-file-name buffer-file-name))
      (expand-file-name default-directory))))

(defun +workspace/lift-buffer (&optional another)
  "Move the current buffer into the workspace of the project it belongs to.
A file from a project with no workspace opens in main; this gives the
project a workspace.  ANOTHER, which a prefix argument asks for, opens a
second workspace for a project that already has one."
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

(defun +workspace--holders (buffer)
  "Return the names of the workspaces BUFFER is in."
  (cl-remove-if-not (lambda (name) (persp-contain-buffer-p buffer (+workspace-get name)))
                    (+workspace-list-names)))

(defun +workspace--holds-own-buffers-p (name)
  "Return non-nil when workspace NAME holds a buffer besides its scratch.
A buffer pinned to NAME counts even when Doom calls it unreal: a
terminal belongs to its workspace as much as a file does."
  (cl-some (lambda (buffer)
             (and (buffer-live-p buffer)
                  (not (local-variable-p 'doom-scratch-current-project buffer))
                  (or (doom-real-buffer-p buffer)
                      (equal (buffer-local-value '+ws-pin buffer) name))))
           (persp-buffers (+workspace-get name))))

(defun +workspace--close-if-emptied (name)
  "Kill workspace NAME when nothing of its own is left in it, and return NAME.
The session's workspaces stay however empty, and so does one another
frame is showing."
  (when (and (+workspace-pinnable-p name)
             (+workspace-exists-p name)
             (not (persp-frames-with-persp (+workspace-get name)))
             (not (+workspace--holds-own-buffers-p name)))
    (+workspace-kill name)
    name))

(defun +workspace-send-buffers (buffers target)
  "Move BUFFERS into workspace TARGET and show the first of them there.
Each buffer leaves every workspace it was in, and a workspace left with
nothing of its own is closed.  Return the names of the closed ones."
  (let (sources)
    (dolist (buffer buffers)
      (dolist (source (or (remove target (+workspace--holders buffer)) '(nil)))
        (+workspace-transfer-buffer buffer source target)
        (when source (cl-pushnew source sources :test #'equal))))
    (+workspace-switch target)
    (switch-to-buffer (car buffers))
    (delq nil (mapcar #'+workspace--close-if-emptied (nreverse sources)))))

(defun +workspace--describe-buffers (buffers)
  "Return how a message names BUFFERS."
  (if (cdr buffers)
      (format "%d buffers" (length buffers))
    (buffer-name (car buffers))))

(defun +workspace--read-destination (buffers)
  "Read the workspace to send BUFFERS to.
One that already holds every one of them alone is not offered."
  (let* ((candidates (cl-remove-if
                      (lambda (name)
                        (cl-every (lambda (buffer)
                                    (equal (+workspace--holders buffer) (list name)))
                                  buffers))
                      (+workspace-list-names)))
         (choice (completing-read
                  (format "Send %s to workspace: " (+workspace--describe-buffers buffers))
                  (or candidates
                      (user-error "No other workspace to send %s to"
                                  (+workspace--describe-buffers buffers)))
                  nil t)))
    (if (string-empty-p choice)
        (user-error "No workspace chosen")
      choice)))

(defun +workspace/send-buffer (buffers &optional workspace)
  "Move BUFFERS into WORKSPACE, which is read when not given.
Interactively BUFFERS is the current buffer.  As an Embark action it is
the buffer acted on, or every buffer `embark-act-all' acts on, all sent
to the one workspace.  A workspace left with nothing of its own is
closed."
  (interactive (list (list (current-buffer))))
  (unless (bound-and-true-p persp-mode)
    (user-error "Workspaces are off"))
  (let* ((buffers (or (delq nil (mapcar #'get-buffer (ensure-list buffers)))
                      (user-error "No buffer to send")))
         (target (or workspace (+workspace--read-destination buffers)))
         (closed (+workspace-send-buffers buffers target)))
    (+workspace-message
     (concat (format "Sent %s to '%s'" (+workspace--describe-buffers buffers) target)
             (when closed
               (format ", closed %s" (mapconcat (lambda (name) (format "'%s'" name))
                                                closed ", "))))
     'success)
    target))

(defun +workspace/drop-buffer ()
  "Send the current buffer back to main, undoing `+workspace/lift-buffer'.
The workspace it leaves closes when nothing of its own is left in it."
  (interactive)
  (let ((main (+workspace-main-or-create)))
    (when (equal (+workspace-current-name) main)
      (user-error "'%s' already holds %s" main (buffer-name)))
    (+workspace/send-buffer (list (current-buffer)) main)))

(with-eval-after-load 'embark
  (add-to-list 'embark-multitarget-actions #'+workspace/send-buffer)
  (keymap-set embark-buffer-map "W" #'+workspace/send-buffer))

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

(defun +workspaces-root-buffer (&optional workspace dont-restore)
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

(defun +workspace/toggle-scratch-buffer (&optional arg)
  "Toggle the scratch buffer the current workspace owns.
A workspace holding a project has one of its own, kept on disk under the
workspace's name, so notes about one project stay out of the next.  The
session workspaces hold no project and toggle the one Doom shares.  ARG
opens the buffer empty rather than restoring what was left in it."
  (interactive "P")
  (if-let* (((bound-and-true-p persp-mode))
            (buffer (+workspaces-root-buffer nil arg)))
      (if-let* ((window (get-buffer-window buffer)))
          (delete-window window)
        (pop-to-buffer buffer))
    (doom/toggle-scratch-buffer arg)))

;;; Agents

(defvar +ws-pin--attach-workspace nil
  "The workspace the next herdr attach goes to, when a command chose one.")

(defun +ws-pin--session-workspace (entry)
  "Return the workspace herdr ENTRY belongs to, or nil to attach where you are.
An agent's `ws' label names the workspace it was started for."
  (or (+ws-pin-of (herdr--entry-buffer entry))
      +ws-pin--attach-workspace
      (when-let* ((label (alist-get 'workspace_id entry))
                  ((member label (+workspace-list-names))))
        label)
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
  "Return the Emacs workspace DIRECTORY belongs to, as herdr's `ws' label.
A worktree answers with its repository, whose checkouts share a workspace."
  (or (when-let* ((root (+workspace-project-of directory)))
        (or (and (bound-and-true-p persp-mode) (+workspace-for-project root))
            (+workspace--project-name root)))
      (herdr-default-workspace-label directory)))

(defun +ws-pin/herdr-attach-in-project-workspace ()
  "Attach the herdr entry the dashboard shows at point in its own workspace.
`herdr-status-visit' leaves an entry wherever you are unless its project
already owns a workspace; this asks to open one instead."
  (interactive)
  (let* ((entry (or (herdr-status-entry-at-point)
                    (user-error "No agent or terminal at point")))
         (root (+workspace-project-of (herdr-entry-directory entry)))
         (workspace
          (or (and root (+workspace-for-project root))
              (and root
                   (y-or-n-p (format "Open a workspace for %s? "
                                     (+workspace--project-name root)))
                   (+workspace-create-for-project root))
              (+workspace-current-name))))
    (+workspace-switch workspace t)
    (let ((+ws-pin--attach-workspace workspace))
      (herdr-visit entry))))

(with-eval-after-load 'herdr
  (add-hook 'herdr-buffer-functions #'+ws-pin-buffer)
  (add-hook 'herdr-entry-annotation-functions #'+ws-pin--session-annotation)
  (advice-add 'herdr-attach-entry :around #'+ws-pin--attach-a)
  (setq herdr-current-workspace-label-function #'+workspace-current-name
        herdr-workspace-label-function #'+ws-pin-herdr-workspace-label))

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

;;; Switching to a buffer in its home workspace

(defvar consult--buffer-display)

(defvar +switch-buffer--held nil
  "Buffers the current workspace held before a buffer switch began.
Consult's preview shows each candidate here, which adds it to the
workspace, so membership is judged from before the switch.")

(defun +buffer-home-workspace (buffer)
  "Return the workspace BUFFER belongs in.
That is its pin, the workspace of its file's project, a workspace holding
it, or main, in that order.  A file shown next to another project's for
comparison is held there too, and still goes home to its own project.  A
buffer the current workspace already held stays where it is."
  (let ((current (+workspace-current-name))
        (file (buffer-local-value 'buffer-file-name buffer)))
    (or (+ws-pin-of buffer)
        (and file (+workspace-for-project
                   (+workspace-project-of (file-name-directory file))))
        (and (memq buffer (or +switch-buffer--held (+workspace-buffer-list)))
             current)
        (car (remove current (+workspace--holders buffer)))
        (+workspace-main-or-create))))

(defun +show-buffer-home (buffer show)
  "Show BUFFER in its home workspace, calling SHOW with it there.
A split is for comparing, so there a buffer not shown yet is shown here,
whatever workspace it belongs to; one already shown here for comparison
goes home."
  (let ((buffer (get-buffer buffer)))
    (if (and (+workspace-split-p) (not (get-buffer-window buffer)))
        (dlet ((+ws-pin-comparing t))
          (funcall show buffer))
      (+show-buffer-in buffer (+buffer-home-workspace buffer) show))))

(defun +show-buffer-in (buffer workspace show)
  "Show BUFFER in WORKSPACE, calling SHOW with it there.
A buffer already shown there is selected where it is, and SHOW is not
called.  A buffer that moves on leaves the workspace its preview added it
to, and the windows showing it there keep it."
  (let ((current (+workspace-current-name)))
    (unless (equal workspace current)
      (unless (memq buffer +switch-buffer--held)
        (let ((persp-autokill-buffer-on-remove nil)
              (persp-when-remove-buffer-switch-to-other-buffer nil))
          (persp-remove-buffer buffer (+workspace-get current))))
      (+workspace-switch workspace t))
    (+show-buffer-here buffer show)))

(defun +show-buffer-here (buffer show)
  "Select the window showing BUFFER, or call SHOW with it."
  (if-let* ((window (get-buffer-window buffer)))
      (select-window window)
    (funcall show buffer)))

(defun +switch-to-buffer-home (buffer &rest args)
  "Switch to BUFFER in its home workspace, passing ARGS to `switch-to-buffer'."
  (+show-buffer-home buffer (lambda (buffer) (apply #'switch-to-buffer buffer args))))

(defun +switch-to-buffer-shown (buffer &rest args)
  "Select the window showing BUFFER, or show it in the selected one with ARGS."
  (+show-buffer-here buffer (lambda (buffer) (apply #'switch-to-buffer buffer args))))

(defun +switch-workspace-buffer-in-split-a (fn &optional force-same-workspace)
  "Call FN, keeping the buffer picked in the current workspace in a split.
A split is for comparing, so the buffer comes to the selected window
rather than taking you to its workspace, unless a window here shows it."
  (if (and (not force-same-workspace) (+workspace-split-p))
      (let ((consult--buffer-display #'+switch-to-buffer-shown))
        (funcall fn t))
    (funcall fn force-same-workspace)))

(advice-add '+vertico/switch-workspace-buffer :around
            #'+switch-workspace-buffer-in-split-a)

(defun +workspace-sources-without-ghostel-a (sources)
  "Leave ghostel buffers out of the workspace buffer SOURCES.
`+ghostel/switch-workspace-buffer' is where they are picked."
  (mapcar (lambda (source)
            (let ((items (plist-get source :items)))
              (plist-put (copy-sequence source) :items
                         (lambda ()
                           (seq-remove (lambda (name)
                                         (provided-mode-derived-p
                                          (buffer-local-value 'major-mode (get-buffer name))
                                          'ghostel-mode))
                                       (funcall items))))))
          sources))

(advice-add '+vertico--workspace-generate-sources :filter-return
            #'+workspace-sources-without-ghostel-a)

(defun +switch-buffer-global ()
  "Pick any buffer and show it in its home workspace, or next to this one in a split."
  (interactive)
  (let ((consult--buffer-display #'+switch-to-buffer-home)
        (+switch-buffer--held (+workspace-buffer-list)))
    ;; Don't follow pins while previewing.  Otherwise previewing a buffer
    ;; pinned to another workspace switches there, and the workspace you
    ;; leave keeps the previous preview (e.g. *Messages*) in its window.
    (dlet ((+ws-pin-comparing t))
      (consult-buffer))))

;;; Closing windows without closing the workspace

(with-eval-after-load 'persp-mode
  (define-key persp-mode-map [remap delete-window] nil)
  (define-key persp-mode-map [remap evil-window-delete] nil))

(provide '+workspaces)
;;; +workspaces.el ends here
