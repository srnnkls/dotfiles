;;; test_workspaces.el --- Tests for +workspaces.el -*- lexical-binding: t; -*-

;;; Commentary:

;; Run with:
;;   emacs -Q --batch -l tests/bootstrap.el -l tests/test_workspaces.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'cl-lib)
(require 'ert)

(defvar persp-mode t)
(defvar +workspaces-main "main")
(defvar +workspace-new-functions nil)
(defvar pins-test--workspaces nil)
(defvar pins-test--current "main")

(cl-defstruct pins-persp name params)

(defun +workspace-get (name &optional _noerror)
  (cdr (assoc name pins-test--workspaces)))
(defun +workspace-exists-p (name)
  (and (stringp name) (assoc name pins-test--workspaces) t))
(defun +workspace-list-names () (mapcar #'car pins-test--workspaces))
(defun +workspace-current-name () pins-test--current)
(defun +workspace-new (name)
  (unless (+workspace-exists-p name)
    (setq pins-test--workspaces
          (append pins-test--workspaces
                  (list (cons name (make-pins-persp :name name :params nil))))))
  (run-hook-with-args '+workspace-new-functions name)
  name)
(defun +workspace-switch (name &optional _auto) (setq pins-test--current name))
(defun +workspace-message (&rest _))
(defun get-current-persp () (+workspace-get pins-test--current))
(defun safe-persp-name (persp) (pins-persp-name persp))
(defun persp-parameter (key persp)
  (and persp (plist-get (pins-persp-params persp) key)))
(defun set-persp-parameter (key value persp)
  (setf (pins-persp-params persp) (plist-put (pins-persp-params persp) key value)))
(defun persp-add-buffer (buffer persp &rest _) (list buffer persp))
(defvar pins-test--removed nil)
(defun persp-remove-buffer (buffer persp &rest _)
  (push (cons buffer (pins-persp-name persp)) pins-test--removed)
  buffer)
(defun doom-fallback-buffer () (get-buffer-create "*scratch*"))
(defun get-frame-persp (&optional _frame) (get-current-persp))
(defvar pins-test--saved nil)
(defun persp-frame-save-state (&optional frame &rest _)
  (setq pins-test--saved
        (mapcar (lambda (window) (buffer-name (window-buffer window)))
                (window-list frame 'nomini))))
(defun +popup-window-p (&optional _window) nil)
(defun doom-project-root (&optional dir)
  (let ((dir (file-name-as-directory (expand-file-name (or dir default-directory)))))
    (cl-loop for d = dir then (file-name-directory (directory-file-name d))
             while (and d (not (equal d "/")))
             when (file-exists-p (expand-file-name ".git" d)) return d)))
(defun doom-project-name (root)
  (file-name-nondirectory (directory-file-name root)))
(defun herdr-default-workspace-label (directory)
  (file-name-nondirectory (directory-file-name (expand-file-name directory))))
(defun herdr--entry-buffer (_entry) nil)
(defun herdr-entry-directory (entry)
  (or (alist-get 'foreground_cwd entry) (alist-get 'cwd entry)))
(defun +workspace--tabline (&optional names)
  (mapconcat #'identity
             (cl-loop for name in (or names (+workspace-list-names))
                      for i from 1
                      collect (format " [%d] %s " i name))
             " "))

(provide 'herdr)
(provide 'projectile)
(load (expand-file-name "../doom/lisp/+workspaces.el"
                        (file-name-directory (or load-file-name buffer-file-name)))
      nil t)

(add-hook '+workspace-new-functions #'+workspaces--pin-new-workspace-a)

(defvar pins-test--repo nil)
(defvar pins-test--worktree nil)
(defvar pins-test--other nil)
(defvar pins-test--sibling nil)

(defun pins-test--setup ()
  "Build a repository with linked worktrees, and a second one beside it.
One worktree sits in the repository's .worktrees, one beside the repository."
  (let* ((tmp (make-temp-file "pins-test" t))
         (repo (expand-file-name "phora" tmp))
         (other (expand-file-name "kestrel" tmp)))
    (dolist (dir (list repo other))
      (make-directory dir t)
      (let ((default-directory (file-name-as-directory dir)))
        (dolist (command '("git init -q -b main"
                           "git -c user.email=t@t -c user.name=t commit -q --allow-empty -m init"))
          (unless (zerop (call-process-shell-command command nil nil))
            (error "Setup failed in %s: %s" dir command)))))
    (let ((default-directory (file-name-as-directory repo)))
      (dolist (command '("git worktree add -q -b fix .worktrees/fix"
                         "git worktree add -q -b spike ../phora-spike"))
        (unless (zerop (call-process-shell-command command nil nil))
          (error "Setup failed: %s" command))))
    (setq pins-test--repo (file-name-as-directory repo)
          pins-test--other (file-name-as-directory other)
          pins-test--sibling (file-name-as-directory
                              (expand-file-name "phora-spike" tmp))
          pins-test--worktree (file-name-as-directory
                               (expand-file-name ".worktrees/fix" repo)))))

(defun pins-test--reset ()
  (setq pins-test--workspaces nil
        pins-test--current "main"
        pins-test--removed nil)
  (+workspace-new "main"))

(ert-deftest pins-herdr-workspace-label-is-the-repository ()
  (pins-test--reset)
  (should (equal (+ws-pin-herdr-workspace-label pins-test--worktree) "phora"))
  (should (equal (+ws-pin-herdr-workspace-label pins-test--repo) "phora")))

(ert-deftest pins-herdr-current-workspace-ignores-the-buffer-directory ()
  (pins-test--reset)
  (+workspace-new "notes")
  (+workspace-switch "notes")
  (let ((default-directory pins-test--other))
    (should (equal (funcall herdr-current-workspace-label-function) "notes")))
  (should (equal (+ws-pin-herdr-workspace-label pins-test--worktree) "phora"))
  (should (equal (+ws-pin-herdr-workspace-label pins-test--repo) "phora")))

(ert-deftest pins-a-worktree-outside-the-repository-belongs-to-it ()
  (pins-test--reset)
  (should (equal (+workspace-project-of pins-test--sibling)
                 (file-truename pins-test--repo)))
  (should (equal (+ws-pin-herdr-workspace-label pins-test--sibling) "phora")))

(defun pins-test--session-workspace (entry &optional pinned)
  "Return the workspace ENTRY attaches in, its buffer pinned to PINNED."
  (let ((buffer (get-buffer-create "*pins-session*")))
    (unwind-protect
        (progn
          (with-current-buffer buffer (setq +ws-pin pinned))
          (cl-letf (((symbol-function 'herdr--entry-buffer) (lambda (_) buffer)))
            (+ws-pin--session-workspace entry)))
      (kill-buffer buffer))))

(ert-deftest pins-a-session-attaches-where-its-buffer-is-pinned ()
  (pins-test--reset)
  (+workspace-create-for-project pins-test--repo)
  (+workspace-new "notes")
  (should (equal (pins-test--session-workspace
                  `((workspace_id . "phora") (cwd . ,pins-test--repo))
                  "notes")
                 "notes"))
  (should (equal (pins-test--session-workspace
                  `((workspace_id . "notes") (cwd . ,pins-test--repo))
                  "gone")
                 "notes")))

(ert-deftest pins-a-session-attaches-where-the-command-chose ()
  (pins-test--reset)
  (+workspace-new "notes")
  (let ((+ws-pin--attach-workspace "chosen"))
    (should (equal (pins-test--session-workspace
                    `((workspace_id . "notes") (cwd . ,pins-test--other)))
                   "chosen"))))

(ert-deftest pins-a-session-attaches-in-the-workspace-its-label-names ()
  (pins-test--reset)
  (+workspace-create-for-project pins-test--repo)
  (+workspace-new "notes")
  (should (equal (pins-test--session-workspace
                  `((workspace_id . "notes") (cwd . ,pins-test--worktree)))
                 "notes")))

(ert-deftest pins-a-session-without-a-workspace-follows-its-directory ()
  (pins-test--reset)
  (+workspace-create-for-project pins-test--repo)
  (should (equal (pins-test--session-workspace
                  `((workspace_id . "gone") (cwd . ,pins-test--sibling)))
                 "phora"))
  (should (equal (pins-test--session-workspace
                  `((cwd . ,pins-test--other) (foreground_cwd . ,pins-test--worktree)))
                 "phora"))
  (should-not (pins-test--session-workspace
               `((cwd . ,(make-temp-file "pins-outside" t))))))

(defun pins-test--destination (directory)
  "Return where a file in DIRECTORY routes, counting any prompt as a failure."
  (cl-letf (((symbol-function 'read-multiple-choice)
             (lambda (&rest _) (error "Asked from '%s'" (+workspace-current-name)))))
    (+workspace--destination-for (+workspace-project-of directory))))

(ert-deftest pins-a-stray-project-lands-in-main-without-asking ()
  (pins-test--reset)
  (+workspace-new "term")
  (+workspace-new "notes")
  (dolist (name '("main" "term" "notes"))
    (+workspace-switch name)
    (should (null (pins-test--destination pins-test--repo))))
  (+workspace-switch "notes")
  (+workspace/pin-project pins-test--repo)
  (should (equal (pins-test--destination pins-test--worktree) "notes"))
  (should (equal (pins-test--destination pins-test--other) "main"))
  (dolist (name '("main" "term"))
    (+workspace-switch name)
    (should (null (pins-test--destination pins-test--other)))
    (should (equal (pins-test--destination pins-test--repo) "notes"))))

(defvar pins-test--visited nil)

(defun pins-test--client-visit (files)
  "Visit FILES the way a server client does, counting any prompt as a failure.
Returns the workspace they were opened in."
  (setq pins-test--visited nil)
  (cl-letf (((symbol-function 'read-multiple-choice)
             (lambda (&rest _) (error "Asked from '%s'" (+workspace-current-name)))))
    (+workspace-route--server-visit-a
     (lambda (&rest _)
       (setq pins-test--visited (+workspace-current-name))
       nil)
     files))
  pins-test--visited)

(ert-deftest pins-a-client-file-opens-in-the-workspace-it-belongs-to ()
  (pins-test--reset)
  (+workspace-switch (+workspace-create-for-project pins-test--repo))
  ;; A project with no workspace is a stray, and strays open in main.
  (should (equal (pins-test--client-visit
                  (list (cons (expand-file-name "README" pins-test--other) nil)))
                 "main"))
  (should (equal (+workspace-list-names) '("main" "phora")))
  ;; The repository's own workspace takes its worktrees from anywhere.
  (should (equal (pins-test--client-visit
                  (list (cons (expand-file-name "fix.el" pins-test--worktree) '(12 . 3))))
                 "phora")))

(ert-deftest pins-a-client-directory-opens-its-own-project ()
  (pins-test--reset)
  (+workspace-switch (+workspace-create-for-project pins-test--other))
  (+workspace-create-for-project pins-test--repo)
  (should (equal (pins-test--client-visit
                  (list (cons (directory-file-name pins-test--repo) nil)))
                 "phora")))

(ert-deftest pins-a-client-temp-file-stays-where-the-edit-was-asked-for ()
  (pins-test--reset)
  (+workspace-switch (+workspace-create-for-project pins-test--repo))
  (let ((server-temp-file-regexp "/claude-prompt-[^/]*\\'"))
    (should (equal (pins-test--client-visit
                    (list (cons (expand-file-name "claude-prompt-7" pins-test--other) nil)))
                   "phora"))))

(defun pins-test--buffer (name directory &optional file)
  "Return a buffer NAME sitting in DIRECTORY, visiting FILE when given."
  (let ((buffer (get-buffer-create name)))
    (with-current-buffer buffer
      (setq default-directory directory
            buffer-file-name (and file (expand-file-name file directory))))
    buffer))

(ert-deftest pins-a-routed-buffer-leaves-the-workspace-it-came-from ()
  (pins-test--reset)
  (+workspace-switch (+workspace-create-for-project pins-test--repo))
  (+workspace-create-for-project pins-test--other)
  (let ((buffer (pins-test--buffer "*pins-routed*" pins-test--other "README")))
    (cl-letf (((symbol-function 'switch-to-buffer) #'ignore))
      (+workspace-route-buffer buffer))
    (should (equal (+workspace-current-name) "kestrel"))
    (should (equal pins-test--removed (list (cons buffer "phora"))))))

(ert-deftest pins-lifting-a-buffer-opens-the-workspace-its-project-lacked ()
  (pins-test--reset)
  (let ((buffer (pins-test--buffer "*pins-lift*" pins-test--other "README")))
    (cl-letf (((symbol-function 'switch-to-buffer) #'ignore))
      (with-current-buffer buffer
        (should (equal (+workspace/lift-buffer) "kestrel"))))
    (should (equal (+workspace-current-name) "kestrel"))
    (should (equal pins-test--removed (list (cons buffer "main"))))
    ;; Lifting it again from the workspace it now lives in has nothing to do.
    (with-current-buffer buffer
      (should-error (+workspace/lift-buffer) :type 'user-error))))

(ert-deftest pins-lifting-carries-a-buffer-to-the-workspace-its-project-owns ()
  (pins-test--reset)
  (+workspace-create-for-project pins-test--repo)
  ;; A worktree buffer belongs to the repository's workspace, not one of its own.
  (let ((buffer (pins-test--buffer "*pins-lift-worktree*" pins-test--worktree)))
    (cl-letf (((symbol-function 'switch-to-buffer) #'ignore))
      (with-current-buffer buffer
        (should (equal (+workspace/lift-buffer) "phora"))))
    (should (equal (+workspace-list-names) '("main" "phora")))
    (should (equal (buffer-local-value '+ws-pin buffer) nil))))

(ert-deftest pins-lifting-a-pinned-buffer-moves-its-pin ()
  (pins-test--reset)
  (let ((buffer (pins-test--buffer "*pins-lift-pinned*" pins-test--other)))
    (+ws-pin-buffer buffer "main")
    (cl-letf (((symbol-function 'switch-to-buffer) #'ignore))
      (with-current-buffer buffer
        (should (equal (+workspace/lift-buffer) "kestrel"))))
    (should (equal (buffer-local-value '+ws-pin buffer) "kestrel"))))

(ert-deftest pins-lifting-a-buffer-outside-a-project-is-refused ()
  (pins-test--reset)
  (let ((buffer (pins-test--buffer "*pins-lift-stray*"
                                   (file-name-as-directory
                                    (make-temp-file "pins-outside" t)))))
    (with-current-buffer buffer
      (should-error (+workspace/lift-buffer) :type 'user-error))))

(ert-deftest pins-tabline-brackets-only-the-project-workspaces ()
  (pins-test--reset)
  (+workspace-create-for-project pins-test--repo)
  (+workspace-new "notes")
  (+workspace-new "term")
  (should (equal (substring-no-properties (+workspace--tabline))
                 " (1) main   [2] phora   (3) notes   (4) term ")))

(defun pins-test--find-file (find)
  "Run the find-file step of attaching with FIND as `+project/find'.
Returns the buffer it switched to, or nil when it showed none."
  (let (switched)
    (cl-letf (((symbol-function '+project/find) find)
              ((symbol-function '+workspaces-root-buffer) (lambda (&rest _) "*scratch (phora)*"))
              ((symbol-function 'switch-to-buffer) (lambda (b &rest _) (setq switched b))))
      (+workspaces--find-file pins-test--repo))
    switched))

(ert-deftest pins-attach-opens-the-root-buffer-when-the-prompt-is-dismissed ()
  (should (equal (pins-test--find-file (lambda (&rest _) (signal 'quit nil)))
                 "*scratch (phora)*")))

(ert-deftest pins-attach-shows-only-the-chosen-file ()
  (should-not (pins-test--find-file #'ignore)))

(ert-deftest pins-activation-leaves-the-layout-alone ()
  (should-not (memq '+workspaces--follow-project-h persp-activated-functions)))

(ert-deftest pins-rename-reaches-a-saved-layout ()
  (let ((state (copy-tree '(hc (leaf (buffer "*herdr: a*" (selected . t))
                                     (prev-buffers ("*herdr: a*" 1 1) ("notes.org" 1 1))
                                     (next-buffers "*herdr: a*"))
                               (leaf (buffer "notes.org"))))))
    (+workspace--rename-in-state state "*herdr: a*" "*herdr: b*")
    (should (equal state
                   '(hc (leaf (buffer "*herdr: b*" (selected . t))
                              (prev-buffers ("*herdr: b*" 1 1) ("notes.org" 1 1))
                              (next-buffers "*herdr: b*"))
                        (leaf (buffer "notes.org")))))))

;; The picker offers the repository in place of its worktrees, and skips vanished ones.
(ert-deftest pins-picker-offers-only-project-roots ()
  (dlet ((projectile-known-projects (list pins-test--worktree pins-test--repo "/nonexistent/gone/"
                                          pins-test--other)))
    (cl-letf (((symbol-function 'project-known-project-roots) #'ignore)
              ((symbol-function '+workspace-list-names) #'ignore))
      (should (equal (+workspace--known-projects)
                     (mapcar #'file-truename (list pins-test--repo pins-test--other)))))))

;; The picker groups projects it finds on disk under their own heading.
(ert-deftest pins-picker-groups-projects-found-on-disk ()
  (pins-test--reset)
  (let (group candidates)
    (cl-letf (((symbol-function '+workspace--known-projects)
               (lambda () (list pins-test--repo)))
              ((symbol-function '+workspace--disk-projects)
               (lambda () (list pins-test--repo pins-test--other)))
              ((symbol-function 'completing-read)
               (lambda (_prompt collection &rest _)
                 (setq group (alist-get 'group-function
                                        (funcall collection "" nil 'metadata)))
                 (setq candidates (funcall collection "" nil t))
                 (car candidates))))
      (+workspace--read-project))
    (should (equal (funcall group (abbreviate-file-name pins-test--other) nil)
                   "on disk"))
    (should (equal (funcall group (abbreviate-file-name pins-test--repo) nil)
                   "not open"))
    (should (equal candidates
                   (mapcar #'abbreviate-file-name
                           (list pins-test--repo pins-test--other))))))

(defmacro pins-test--with-leak (bindings &rest body)
  "Run BODY in main, beside a workspace \"kestrel\", with BINDINGS of pinned buffers.
Each binding is (VAR NAME WORKSPACE)."
  (declare (indent 1))
  `(progn
     (pins-test--reset)
     (+workspace-new "kestrel")
     (delete-other-windows)
     (let ,(mapcar (lambda (b) `(,(car b) (get-buffer-create ,(nth 1 b)))) bindings)
       ,@(mapcar (lambda (b) `(with-current-buffer ,(car b)
                                (setq +ws-pin ,(nth 2 b))))
                 bindings)
       (unwind-protect (progn ,@body)
         (delete-other-windows)
         (set-window-buffer nil (doom-fallback-buffer))
         ,@(mapcar (lambda (b) `(kill-buffer ,(car b))) bindings)))))

(ert-deftest pins-a-window-falls-back-past-buffers-pinned-elsewhere ()
  (pins-test--with-leak ((own "*pins-own*" "main")
                         (stranger "*pins-stranger*" "kestrel")
                         (leaving "*pins-leaving*" nil))
    (set-window-buffer nil own)
    (set-window-buffer nil stranger)
    (set-window-buffer nil leaving)
    (switch-to-prev-buffer)
    (should (eq (window-buffer) own))))

(ert-deftest pins-a-saved-layout-holds-no-buffer-pinned-elsewhere ()
  (pins-test--with-leak ((own "*pins-own*" "main")
                         (stranger "*pins-stranger*" "kestrel"))
    (set-window-buffer nil own)
    (set-window-buffer (split-window) stranger)
    (persp-frame-save-state)
    (should-not (member "*pins-stranger*" pins-test--saved))))

(ert-deftest pins-a-side-window-showing-a-stranger-closes ()
  (pins-test--with-leak ((own "*pins-own*" "main")
                         (stranger "*pins-stranger*" "kestrel"))
    (set-window-buffer nil own)
    (display-buffer-in-side-window stranger '((side . right)))
    (+ws-pin-evict)
    (should (equal (mapcar #'window-buffer (window-list nil 'nomini)) (list own)))))

(ert-deftest pins-a-view-goes-with-the-terminal-it-views ()
  (pins-test--with-leak ((own "*pins-own*" "main")
                         (term "*pins-term*" "kestrel")
                         (view " *pins-view*" nil))
    (with-current-buffer view (setq-local +evil-ghostel--term term))
    (set-window-buffer nil own)
    (set-window-buffer (split-window) view)
    (+ws-pin-evict)
    (should-not (get-buffer-window view))))

(ert-deftest pins-a-restored-layout-is-cleared-of-strangers ()
  (pins-test--with-leak ((own "*pins-own*" "main")
                         (stranger "*pins-stranger*" "kestrel"))
    (set-window-buffer nil own)
    (set-window-buffer (split-window) stranger)
    (run-hook-with-args 'persp-activated-functions 'frame)
    (should-not (get-buffer-window stranger))))

(ert-deftest pins-a-buffer-brought-in-to-compare-stays ()
  (pins-test--with-leak ((own "*pins-own*" "main")
                         (stranger "*pins-stranger*" "kestrel"))
    (set-window-buffer nil own)
    (select-window (split-window))
    (let ((+ws-pin-comparing t))
      (switch-to-buffer stranger))
    (should (equal (+workspace-current-name) "main"))
    (persp-frame-save-state)
    (should (equal (sort pins-test--saved #'string<)
                   '("*pins-own*" "*pins-stranger*")))))

(ert-deftest pins-a-preview-is-not-a-comparison ()
  (pins-test--with-leak ((own "*pins-own*" "main")
                         (stranger "*pins-stranger*" "kestrel"))
    (set-window-buffer nil own)
    (select-window (split-window))
    (cl-letf (((symbol-function 'active-minibuffer-window) (lambda () t)))
      (let ((+ws-pin-comparing t))
        (switch-to-buffer stranger)))
    (persp-frame-save-state)
    (should (equal pins-test--saved '("*pins-own*" "*pins-own*")))))

(pins-test--setup)

;;; test_workspaces.el ends here
