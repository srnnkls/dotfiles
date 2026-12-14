;;; lisp/+recent.el --- Everything recently looked at, open or not -*- lexical-binding: t; -*-

(require 'cl-lib)

(defvar consult-source-buffer)
(defvar consult-source-recent-file)
(defvar consult-source-bookmark)
(defvar savehist-additional-variables)

(defvar +recent-killed-max 1000
  "Most killed buffers remembered.")

(defvar +recent-killed nil
  "Buffers killed after being looked at, newest first.
Each is a plist: :name, :mode, :directory it sat in, and :revive, a
readable (FUNCTION . ARGS) that makes it current again.")

(defun +recent--bookmark-recipe ()
  "Return a recipe reviving the current buffer through its bookmark."
  (when-let* (((not (eq bookmark-make-record-function #'bookmark-make-record-default)))
              (record (ignore-errors (funcall bookmark-make-record-function))))
    (list #'bookmark-handle-bookmark
          (cond ((stringp (car record)) record)
                ((null (car record)) (cons (buffer-name) (cdr record)))
                (t (cons (buffer-name) record))))))

(defun +recent--help-recipe ()
  "Return a recipe rerunning the help command the current buffer shows.
A buffer it was asked about stands for whichever is current then."
  (when-let* (((derived-mode-p 'help-mode))
              (item (bound-and-true-p help-xref-stack-item))
              ((functionp (car item))))
    (cons (car item)
          (mapcar (lambda (arg) (unless (bufferp arg) arg)) (cdr item)))))

(defun +recent--messages-recipe ()
  "Return a recipe reopening the messages buffer."
  (when (derived-mode-p 'messages-buffer-mode)
    (list #'messages-buffer)))

(defvar +recent-recipe-functions
  (list #'+recent--help-recipe #'+recent--bookmark-recipe #'+recent--messages-recipe)
  "Functions returning how to revive the current buffer, or nil.
The first readable answer is kept.")

(defun +recent--remember-h ()
  "Remember the buffer being killed when it was looked at and can come back.
A file buffer is left to `recentf'."
  (unless (or buffer-file-name
              (null buffer-display-time)
              (minibufferp)
              (string-prefix-p " " (buffer-name)))
    (when-let* ((recipe (cl-some (lambda (fn)
                                   (let ((recipe (ignore-errors (funcall fn))))
                                     (and recipe (readablep recipe) recipe)))
                                 +recent-recipe-functions)))
      (let ((name (buffer-name)))
        (setq +recent-killed
              (seq-take (cons (list :name name
                                    :mode major-mode
                                    :directory (abbreviate-file-name
                                                (expand-file-name default-directory))
                                    :revive recipe)
                              (cl-remove name +recent-killed
                                         :key (lambda (entry) (plist-get entry :name))
                                         :test #'equal))
                        +recent-killed-max))))))

(add-hook 'kill-buffer-hook #'+recent--remember-h)
(with-eval-after-load 'savehist
  (add-to-list 'savehist-additional-variables '+recent-killed))
(with-eval-after-load 'recentf
  (setq recentf-max-saved-items +recent-killed-max))

(defun +recent-revive (entry)
  "Bring back the killed buffer ENTRY describes, and show it.
A command that only displays the buffer it makes is found by name."
  (let ((default-directory (expand-file-name (plist-get entry :directory)))
        buffer)
    (save-window-excursion
      (apply #'funcall (plist-get entry :revive))
      (setq buffer (or (get-buffer (plist-get entry :name)) (current-buffer))))
    (switch-to-buffer buffer)))

(defun +recent--scope (workspace)
  "Return a predicate of a path keeping those that belong in WORKSPACE.
A pinned workspace keeps its project's paths; any other keeps the paths
no pinned workspace claims, which is where they would open."
  (let ((expand (lambda (path) (expand-file-name path))))
    (if-let* (((+workspace-pinned-p workspace))
              (root (file-name-as-directory (+workspace-project-root workspace))))
        (lambda (path) (string-prefix-p root (funcall expand path)))
      (let ((claimed (cl-loop for name in (+workspace-list-names)
                              when (+workspace-pinned-p name)
                              collect (file-name-as-directory
                                       (+workspace-project-root name)))))
        (lambda (path)
          (let ((path (funcall expand path)))
            (cl-notany (lambda (root) (string-prefix-p root path)) claimed)))))))

(defun +recent--narrow (source keep)
  "Return SOURCE offering only the items KEEP accepts."
  (let ((items (plist-get source :items)))
    (append (list :items (lambda ()
                           (cl-remove-if-not keep (if (functionp items)
                                                      (funcall items)
                                                    items))))
            source)))

(defun +recent--killed-source (keep)
  "Return the source of killed buffers whose directory KEEP accepts."
  (let ((entries (make-hash-table :test #'equal)))
    `( :name     "Killed Buffer"
       :narrow   ?k
       :category +recent-killed
       :face     shadow
       :history  buffer-name-history
       :annotate ,(lambda (name)
                    (when-let* ((entry (gethash name entries)))
                      (format "   %s  %s" (plist-get entry :mode)
                              (plist-get entry :directory))))
       :action   ,(lambda (name) (+recent-revive (gethash name entries)))
       :items
       ,(lambda ()
          (clrhash entries)
          (cl-loop for entry in +recent-killed
                   for name = (plist-get entry :name)
                   when (and (not (get-buffer name))
                             (funcall keep (plist-get entry :directory)))
                   do (puthash name entry entries)
                   and collect name)))))

(defun +recent--sources (workspace)
  "Return the sources of what was looked at, scoped to WORKSPACE when non-nil."
  (require 'consult)
  (require 'bookmark)
  (let ((keep (if workspace (+recent--scope workspace) #'always)))
    (list (if workspace
              (+recent--narrow consult-source-buffer
                               (lambda (item)
                                 (+workspace-contains-buffer-p
                                  (if (consp item) (cdr item) (get-buffer item))
                                  (+workspace-get workspace))))
            consult-source-buffer)
          (+recent--killed-source keep)
          (+recent--narrow consult-source-recent-file keep)
          (+recent--narrow consult-source-bookmark
                           (lambda (name)
                             (when-let* ((file (bookmark-get-filename name)))
                               (funcall keep file)))))))

(defun +recent--find (workspace)
  "Visit something recently looked at, scoped to WORKSPACE when non-nil."
  (consult--multi (+recent--sources workspace)
                  :prompt (if workspace (format "Recent in %s: " workspace) "Recent: ")
                  :require-match t
                  :history 'consult--buffer-history
                  :sort nil))

;;;###autoload
(defun +recent/find-in-workspace ()
  "Visit a buffer, killed buffer, recent file or bookmark of this workspace."
  (interactive)
  (+recent--find (+workspace-current-name)))

;;;###autoload
(defun +recent/find ()
  "Visit a buffer, killed buffer, recent file or bookmark from anywhere."
  (interactive)
  (+recent--find nil))
