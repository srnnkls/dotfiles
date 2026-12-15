;;; lisp/+ghostel.el -*- lexical-binding: t; -*-

;;; Workspace terminals

(defconst +ghostel-term-prefix "*doom:ghostel-popup:"
  "Name prefix of workspace terminals.
Doom's terminal popup rule matches it.")

(defvar-local +ghostel-term-root nil
  "Directory the workspace terminal was started for.")

(defvar-local +ghostel-term-return-window nil
  "Window selected when this terminal was shown.
Hiding the terminal selects it again.")

(defun +ghostel--term-root ()
  "Return the directory the current buffer's terminal belongs to.
A pinned workspace keeps one terminal per worktree, any other workspace
one per project."
  (file-name-as-directory
   (file-truename
    (or (if (and (bound-and-true-p persp-mode) (+workspace-pinned-p))
            (doom-project-root)
          (+workspace-project-of default-directory))
        default-directory))))

(defun +ghostel--term-name (root)
  "Return the base name of this workspace's terminals for ROOT.
Ghostel appends <N> to every further one."
  (format "%s%s:%s*" +ghostel-term-prefix
          (if (bound-and-true-p persp-mode)
              (safe-persp-name (get-current-persp))
            "main")
          (file-name-nondirectory (directory-file-name root))))

(defun +ghostel--term-p (buffer)
  "Return non-nil when BUFFER is a workspace terminal."
  (and (buffer-live-p buffer)
       (string-prefix-p +ghostel-term-prefix (buffer-name buffer))
       (provided-mode-derived-p (buffer-local-value 'major-mode buffer)
                                'ghostel-mode)))

(defun +ghostel--in-workspace-p (buffer)
  "Return non-nil when BUFFER belongs to the current workspace."
  (or (not (bound-and-true-p persp-mode))
      (+workspace-contains-buffer-p buffer)))

(defun +ghostel-workspace-buffers ()
  "Return this workspace's ghostel buffers, most recently used first.
Herdr agents are among them."
  (seq-filter (lambda (buffer)
                (and (provided-mode-derived-p
                      (buffer-local-value 'major-mode buffer) 'ghostel-mode)
                     (+ghostel--in-workspace-p buffer)))
              (buffer-list)))

(defun +ghostel-workspace-terms ()
  "Return this workspace's terminals, most recently used first."
  (seq-filter #'+ghostel--term-p (+ghostel-workspace-buffers)))

(defun +ghostel--term-for (root)
  "Return this workspace's latest terminal for ROOT."
  (seq-find (lambda (buffer)
              (equal (buffer-local-value '+ghostel-term-root buffer) root))
            (+ghostel-workspace-terms)))

(defun +ghostel--read (prompt buffers)
  "Read one of BUFFERS with PROMPT, in their order, the current one last.
Each is annotated with the directory it works in."
  (unless buffers
    (user-error "No terminal here"))
  (let* ((current (current-buffer))
         (buffers (append (remq current buffers)
                          (and (memq current buffers) (list current))))
         (names (mapcar #'buffer-name buffers))
         (annotate (lambda (name)
                     (concat " " (abbreviate-file-name
                                  (buffer-local-value 'default-directory
                                                      (get-buffer name)))))))
    (get-buffer
     (completing-read prompt
                      (completion-table-with-metadata
                       names `((category . buffer)
                               (annotation-function . ,annotate)
                               (display-sort-function . identity)
                               (cycle-sort-function . identity)))
                      nil t))))

(defun +ghostel--shown-term-window ()
  "Return a window of the selected frame showing a terminal.
The selected window is tried first."
  (seq-find (lambda (window) (+ghostel--term-p (window-buffer window)))
            (window-list nil 'nomini)))

(defun +ghostel--show (buffer)
  "Show BUFFER and remember the window to return to when it is hidden."
  (with-current-buffer buffer
    (setq +ghostel-term-return-window (selected-window)))
  (pop-to-buffer buffer))

(defun +ghostel--hide (window)
  "Hide the terminal in WINDOW.
When WINDOW is selected, select the window the terminal was shown from."
  (let* ((return (and (eq window (selected-window))
                      (buffer-local-value '+ghostel-term-return-window
                                          (window-buffer window))))
         (deleted (eq (window-deletable-p window) t)))
    (with-current-buffer (window-buffer window)
      (setq +ghostel-term-return-window nil))
    (if deleted
        (delete-window window)
      (switch-to-prev-buffer window 'bury))
    (when (and deleted return (not (eq return window))
               (window-live-p return))
      (select-window return))))

(defun +ghostel/new (&optional root)
  "Start another terminal of this workspace at ROOT.
ROOT defaults to the worktree in a pinned workspace and to the project
anywhere else.  Returns its buffer."
  (interactive)
  (require 'ghostel)
  (let* ((root (or root (+ghostel--term-root)))
         (return (selected-window))
         (buffer (dlet ((default-directory root)
                        (ghostel-buffer-name (+ghostel--term-name root)))
                   (ghostel '(4)))))
    (with-current-buffer buffer
      (setq +ghostel-term-root root
            +ghostel-term-return-window return))
    buffer))

(defun +ghostel/toggle-term (&optional choose)
  "Hide the terminal on screen, or show the one this buffer belongs to.
A pinned workspace keeps a terminal per worktree, any other workspace
one per project; a missing one is started.  Hiding selects the window
the terminal was shown from.  CHOOSE, the prefix argument, reads a
terminal whatever is on screen."
  (interactive "P")
  (require 'ghostel)
  (let* ((window (+ghostel--shown-term-window))
         (root (+ghostel--term-root))
         (term (+ghostel--term-for root)))
    (cond (choose (+ghostel/switch-term))
          ((and window (or (+ghostel--term-p (current-buffer))
                           (eq (window-buffer window) term)))
           (+ghostel--hide window))
          (term (+ghostel--show term))
          (t (+ghostel/new root)))))

(defun +ghostel/switch-term (&optional all)
  "Read one of this workspace's terminals and show it.
ALL, the prefix argument, offers the terminals of every workspace."
  (interactive "P")
  (require 'ghostel)
  (+ghostel--show
   (+ghostel--read (if all "Switch to terminal: " "Switch to terminal here: ")
                   (if all
                       (seq-filter #'+ghostel--term-p (buffer-list))
                     (+ghostel-workspace-terms)))))

(defun +ghostel/switch-workspace-buffer ()
  "Switch to a ghostel buffer of the current workspace.
Popup rules still place it: agents on the right, terminals at the
bottom, any other buffer in the selected window."
  (interactive)
  (require 'ghostel)
  (pop-to-buffer (+ghostel--read "Workspace ghostel buffer: "
                                 (+ghostel-workspace-buffers))
                 display-buffer--same-window-action))

(defun +ghostel/switch-buffer-global ()
  "Switch to a ghostel buffer of any workspace, in its home workspace.
Popup rules still place it, split or not: a terminal is brought next to
something else only by `+switch-buffer-global'."
  (interactive)
  (require 'ghostel)
  (let ((buffer (+ghostel--read "Ghostel buffer: "
                                (seq-filter (lambda (buffer)
                                              (provided-mode-derived-p
                                               (buffer-local-value 'major-mode buffer)
                                               'ghostel-mode))
                                            (buffer-list)))))
    (+show-buffer-in buffer (+buffer-home-workspace buffer) #'pop-to-buffer)))

(defun +ghostel/term-here (arg)
  "Open a ghostel terminal in the current window at project root.
If prefix ARG is non-nil, cd into `default-directory' instead.  Returns
the ghostel buffer."
  (interactive "P")
  (require 'ghostel)
  (let* ((default-directory (if arg
                                default-directory
                              (or (doom-project-root) default-directory)))
         display-buffer-alist
         (buffer (save-window-excursion (ghostel))))
    (switch-to-buffer buffer)
    buffer))

;;; Links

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

(defun +ghostel-open-link-in-work-window-a (fn url)
  "Open URL from a terminal in the window you work in.
FN is `ghostel--open-link', which hands a file reference to
`find-file-other-window' and takes whichever window that lands on -
another popup as readily as anything else."
  (if-let* (((derived-mode-p 'ghostel-mode))
            (window (+terminal-work-window)))
      (let ((display-buffer-overriding-action
             (list #'+terminal-display-in-selected-window)))
        (with-selected-window window (funcall fn url)))
    (funcall fn url)))

;;; Glyphs

(defun +ghostel-glyph-natural-size-a (&rest _)
  "Draw the glyphs of the last repaint at their font size.
Ghostel grows an icon with a space after it to fill two cells; the cells
stay claimed, the icon keeps the `face-font-rescale-alist' size."
  (when-let* ((region ghostel--repainted-region))
    (with-silent-modifications
      (let ((pos (car region))
            (end (min (cdr region) (point-max))))
        (while (< pos end)
          (let ((next (next-single-property-change pos 'display nil end))
                (spec (get-text-property pos 'display)))
            (when-let* (((consp (car-safe spec)))
                        (height (cadr (assq 'height spec)))
                        ((> height 1.0)))
              (put-text-property pos next 'display
                                 (list (assq 'min-width spec) '(height 1.0))))
            (setq pos next)))))))

(defvar +ghostel-glyph-substitutes '((?⏵ . "▶"))
  "Characters whose only fonts ghostel shrinks to fit a row, by the text drawn instead.")

(defun +ghostel-substitute-glyphs-a (&rest _)
  "Draw the characters of `+ghostel-glyph-substitutes' in the last repaint."
  (when-let* ((region ghostel--repainted-region))
    (with-silent-modifications
      (save-excursion
        (goto-char (car region))
        (let ((chars (concat (mapcar #'car +ghostel-glyph-substitutes)))
              (end (min (cdr region) (point-max))))
          (while (progn (skip-chars-forward (concat "^" chars) end)
                        (< (point) end))
            (put-text-property (point) (1+ (point)) 'display
                               (alist-get (char-after) +ghostel-glyph-substitutes))
            (forward-char 1)))))))

(defun +ghostel--set-glyph-height (beg end spec height new)
  "Redisplay BEG..END with display SPEC scaled from HEIGHT to NEW."
  (put-text-property
   beg end 'display
   (append (mapcar (lambda (part)
                     (if (eq (car-safe part) 'height) (list 'height new) part))
                   spec)
           ;; A glyph held below its cells sits on the baseline, low.
           (and (< new height) '((raise 0.1))))))

(defvar +ghostel--glyph-specs (make-hash-table :test #'equal)
  "Capped display specs of ghostel glyphs, by text, face, spec and font state.")

(defun +ghostel--glyph-specs-reset (&rest _)
  "Forget cached glyph specs, which the fonts may have outgrown."
  (clrhash +ghostel--glyph-specs))

(defun +ghostel--glyph-font-state ()
  "Return what a glyph's natural width depends on beyond its text.
The frame's cell width and font set the pixel it is measured against,
and a terminal frame measures in character cells rather than pixels."
  (list (framep (selected-frame))
        (frame-char-width)
        (frame-parameter nil 'font)))

(add-hook 'after-setting-font-hook #'+ghostel--glyph-specs-reset)
(add-hook 'doom-load-theme-hook #'+ghostel--glyph-specs-reset)

(defun +ghostel--cap-glyph (beg end spec height slot)
  "Cap the glyph at BEG..END drawn by SPEC at HEIGHT within SLOT pixels."
  (let ((fit (min 1.0 height))
        (room (* slot (- end beg))))
    (unless (= fit height)
      (+ghostel--set-glyph-height beg end spec height fit))
    (let ((drawn (string-pixel-width (buffer-substring beg end))))
      (when (> drawn room)
        (+ghostel--set-glyph-height
         beg end spec height (* fit (/ (float room) drawn) 0.95))))))

(defun +ghostel-cap-glyph-height-a (&rest _)
  "Keep each glyph ghostel scales within its font size and its cells.
Ghostel fits a glyph to the cells it claims, scaling up as well as down,
so an icon claiming two cells would outgrow the `face-font-rescale-alist'
size every other buffer draws it at; and its rounding can leave a glyph
a pixel wider than its cells, which truncates the row.  Only the screen
rows of the last repaint are visited, and each glyph is measured once
per font state, a terminal frame measuring no pixels."
  (when-let* ((region ghostel--repainted-region)
              ((display-graphic-p)))
    (with-silent-modifications
      (let* ((state (+ghostel--glyph-font-state))
             (end (min (cdr region) (point-max)))
             (pos (max (car region)
                       (save-excursion
                         (goto-char (point-max))
                         (forward-line (- ghostel--term-rows))
                         (point)))))
        (while (and (< pos end)
                    (setq pos (text-property-not-all pos end 'display nil)))
          (let ((next (next-single-property-change pos 'display nil end))
                (spec (get-text-property pos 'display)))
            (when-let* (((consp spec))
                        (height (cadr (assq 'height spec)))
                        ((numberp height))
                        (slot (car-safe (car-safe (cadr (assq 'min-width spec)))))
                        ((numberp slot)))
              (let* ((key (list (buffer-substring-no-properties pos next)
                                (get-text-property pos 'face) spec state))
                     (capped (gethash key +ghostel--glyph-specs)))
                (if capped
                    (put-text-property pos next 'display capped)
                  (+ghostel--cap-glyph pos next spec height slot)
                  (puthash key (get-text-property pos 'display)
                           +ghostel--glyph-specs))))
            (setq pos next)))))))

(provide '+ghostel)
;;; +ghostel.el ends here
