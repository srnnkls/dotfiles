;;; +phone.el -*- lexical-binding: t; -*-

;; `e --phone' tags a tty frame with the `+phone' frame parameter.

;;; Workspace switches

(defun +phone-remember-buffer-h (&rest _)
  "Remember the buffer a phone frame shows in the workspace it leaves."
  (let ((frame (selected-frame)))
    (when-let* (((frame-parameter frame '+phone))
                (name (safe-persp-name (get-frame-persp frame))))
      (set-frame-parameter
       frame '+phone-buffers
       (cons (cons name (window-buffer (get-mru-window frame t)))
             (assoc-delete-all name (frame-parameter frame '+phone-buffers)))))))

(defun +phone-restore-buffer-h (frame persp &optional _new-frame-p)
  "Show phone FRAME the buffer it left PERSP on, in place of PERSP's layout."
  (when (frame-parameter frame '+phone)
    (with-selected-frame frame
      (let ((buffer (alist-get (safe-persp-name persp)
                               (frame-parameter frame '+phone-buffers)
                               nil nil #'equal)))
        (delete-other-windows)
        (set-window-buffer nil (if (and (buffer-live-p buffer) (not (minibufferp buffer)))
                                   buffer
                                 (or (car (persp-buffer-list-restricted frame 2.5))
                                     (doom-fallback-buffer))))))
    t))

(add-hook 'persp-before-deactivate-functions #'+phone-remember-buffer-h)
(add-hook 'persp-restore-window-conf-filter-functions #'+phone-restore-buffer-h)

;;; Popups


(defvar +phone-popup-style 'full
  "How a phone frame shows popups.
`full': the popup fills the frame, and a mode line tag toggles between it
and the buffer it covers.  `overlay': the popup is a side window that
leaves the window underneath `window-safe-min-width' columns.")

(defvar +phone-popup-min-width 0.98
  "Least width of a left or right popup in a phone frame, as a frame fraction.
The window underneath keeps `window-safe-min-width' columns.")

(defun +phone-notify-size-change (window)
  "Run WINDOW's buffer-local size change functions.
Redisplay counts a resize made inside `window-size-change-functions' as
already seen, so a terminal in WINDOW would keep its old width."
  (dolist (fn (buffer-local-value 'window-size-change-functions (window-buffer window)))
    (unless (eq fn t)
      (funcall fn window))))

(defun +phone-widen-side-windows-h (frame)
  "Hold left and right side windows in phone FRAME to `+phone-popup-min-width'.
A layout restored into the narrow frame scales its GUI-sized windows down."
  (when (and (eq +phone-popup-style 'overlay) (frame-parameter frame '+phone))
    (let* ((cols (frame-width frame))
           (floor (min (- cols window-safe-min-width)
                       (round (* +phone-popup-min-width cols)))))
      (dolist (window (window-list frame 'nomini))
        (when (memq (window-parameter window 'window-side) '(left right))
          (let ((delta (- floor (window-total-width window))))
            (when (and (> delta 0)
                       (ignore-errors (window-resize window delta t t) t))
              (+phone-notify-size-change window))))))))

(add-hook 'window-size-change-functions #'+phone-widen-side-windows-h)

(defun +phone-clipboard-a (selection value)
  "Copy VALUE to the phone's clipboard too when a phone frame sets SELECTION.
xclip turns off Emacs's own OSC 52 support, which Rootshell takes."
  (when (and (eq selection 'CLIPBOARD) (frame-parameter nil '+phone))
    (send-string-to-terminal
     (format "\e]52;c;%s\a"
             (base64-encode-string (encode-coding-string value 'utf-8-unix) t)))))

(after! xclip
  (advice-add 'xclip-set-selection :before #'+phone-clipboard-a))

(defun +phone-quiet-buffer-p (buffer _action)
  "Return non-nil for log BUFFER a phone frame leaves to the echo area."
  (and (frame-parameter nil '+phone)
       (string-match-p "\\`\\*envrc\\*" (if (bufferp buffer) (buffer-name buffer) buffer))))

(defun +phone-quiet-rule-h ()
  "Keep `+phone-quiet-buffer-p' ahead of the rules `+popup-mode' installs."
  (add-to-list 'display-buffer-alist
               '(+phone-quiet-buffer-p display-buffer-no-window (allow-no-window . t))))

(+phone-quiet-rule-h)
(add-hook '+popup-mode-hook #'+phone-quiet-rule-h)

(defun +phone-full-p (&optional frame)
  "Return non-nil when FRAME shows popups full frame."
  (and (eq +phone-popup-style 'full) (frame-parameter frame '+phone)))

(defun +phone-popup-window (frame)
  "Return the window FRAME shows its popup in: the selected one, unless a side
window or the minibuffer."
  (let ((window (frame-selected-window frame)))
    (when (window-minibuffer-p window)
      (setq window (or (with-selected-frame frame (minibuffer-selected-window))
                       (frame-first-window frame))))
    (if (or (window-minibuffer-p window) (window-parameter window 'window-side))
        (get-largest-window frame)
      window)))

(defun +phone-set-window-buffer (window buffer)
  "Show BUFFER in WINDOW and record it as the most recent buffer.
`switch-to-buffer' would follow a pinned buffer to its workspace, and
the restored layout's popups would fold back into here in turn."
  (set-window-buffer window buffer)
  (select-window window))

(defun +phone-show (window buffer)
  "Show popup BUFFER in WINDOW, remembering the buffer it covers."
  (let ((frame (window-frame window))
        (under (window-buffer window)))
    (unless (eq under buffer)
      (unless (eq under (frame-parameter frame '+phone-popup))
        (set-frame-parameter frame '+phone-under under))
      (+phone-set-window-buffer window buffer))
    (set-frame-parameter frame '+phone-popup buffer)
    window))

(defun +phone-popup-buffer-a (fn buffer &optional alist)
  "Show popups in a full phone frame as its one window."
  (if (+phone-full-p)
      (let ((frame (selected-frame)))
        (+phone-flatten frame)
        (select-window (+phone-show (+phone-popup-window frame) buffer)))
    (funcall fn buffer alist)))

(advice-add '+popup-buffer :around #'+phone-popup-buffer-a)

(defun +phone-flatten (frame)
  "Fold a full phone FRAME's popup windows into its popup.
A side window that was selected keeps the frame showing its buffer."
  (let* ((sides (cl-remove-if-not #'+popup-window-p (window-list frame 'nomini)))
         (selected (frame-selected-window frame))
         (popup (car (or (memq selected sides) sides))))
    (when popup
      (let ((buffer (window-buffer popup))
            (raise (memq selected sides)))
        (dolist (window sides)
          (when (window-live-p window)
            (ignore-errors (delete-window window))))
        (if raise
            (select-window (+phone-show (+phone-popup-window frame) buffer))
          (set-frame-parameter frame '+phone-popup buffer))))))

(defun +phone-under (frame)
  "Return the buffer full phone FRAME's popup covers."
  (let ((under (frame-parameter frame '+phone-under)))
    (if (buffer-live-p under)
        under
      (other-buffer (frame-parameter frame '+phone-popup) t frame))))

(defun +phone-toggle-popup (&optional event)
  "Toggle the popup of the frame EVENT or the selected window is in.
A full phone frame swaps between its popup and the buffer it covers;
any other frame hides or restores its popup windows."
  (interactive (list last-nonmenu-event))
  (let* ((window (if (mouse-event-p event)
                     (posn-window (event-start event))
                   (selected-window)))
         (frame (window-frame window)))
    (if (not (+phone-full-p frame))
        (with-selected-frame frame (+popup/toggle))
      (let ((popup (frame-parameter frame '+phone-popup)))
        (unless (buffer-live-p popup)
          (user-error "No popup to toggle"))
        (if (eq (window-buffer window) popup)
            (+phone-set-window-buffer window (+phone-under frame))
          (+phone-show window popup))
        (select-window window)))))

(map! :g "s-'" #'+phone-toggle-popup)

;;; Mode line tags

(defun +phone-workspace-buffer-p (buffer)
  "Return non-nil when BUFFER belongs to the current workspace.
Status buffers such as magit's and herdr's are never added to it, so
one whose directory lies in the workspace's project belongs too.  A
remote directory is never asked, since asking opens a connection."
  (or (+workspace-contains-buffer-p buffer)
      (let ((directory (buffer-local-value 'default-directory buffer)))
        (and (not (file-remote-p directory))
             (equal (ignore-errors (+workspace-for-file directory))
                    (+workspace-current-name))))))

(defvar +phone-trail-limit 20
  "Most buffers a phone frame's workspace remembers settling on.")

(defun +phone--trail (frame)
  "Return the buffers settled on in FRAME's workspace, newest first."
  (alist-get (+workspace-current-name) (frame-parameter frame '+phone-trail)
             nil nil #'equal))

(defun +phone--settle-h ()
  "Record the selected window's buffer as settled on in its phone workspace.
While a minibuffer is open nothing has settled, so its previews and
clicks pass unrecorded.  A terminal's view counts as the terminal."
  (let ((frame (selected-frame)))
    (when (and (frame-parameter frame '+phone)
               (not (active-minibuffer-window)))
      (let ((buffer (+ws-pin--source (window-buffer (selected-window))))
            (trail (+phone--trail frame)))
        (unless (or (eq buffer (car trail))
                    (string-prefix-p " " (buffer-name buffer))
                    (not (+phone-workspace-buffer-p buffer)))
          (let ((trails (frame-parameter frame '+phone-trail)))
            (setf (alist-get (+workspace-current-name) trails nil nil #'equal)
                  (seq-take (cons buffer
                                  (cl-remove-if (lambda (old)
                                                  (or (eq old buffer)
                                                      (not (buffer-live-p old))))
                                                trail))
                            +phone-trail-limit))
            (set-frame-parameter frame '+phone-trail trails)))))))

(add-hook 'post-command-hook #'+phone--settle-h)

(defun +phone-recent-buffers (window)
  "Return WINDOW's workspace buffers, most recently settled on first, minus its own.
Buffers never settled on follow in the frame's buffer order."
  (let ((own (+ws-pin--source (window-buffer window)))
        (frame (window-frame window)))
    (cl-remove-if (lambda (buffer)
                    (or (eq buffer own)
                        (not (buffer-live-p buffer))
                        (string-prefix-p " " (buffer-name buffer))
                        (not (+phone-workspace-buffer-p buffer))))
                  (seq-uniq (append (+phone--trail frame) (buffer-list frame))))))

(defun +phone-pick-recent (event)
  "Show in EVENT's window a buffer read from its workspace's recent ones."
  (interactive "e")
  (let* ((window (posn-window (event-start event)))
         (frame (window-frame window))
         (names (mapcar #'buffer-name (+phone-recent-buffers window)))
         (buffer (get-buffer
                  (completing-read
                   "Back to: "
                   (lambda (string pred action)
                     (if (eq action 'metadata)
                         '(metadata (category . buffer) (display-sort-function . identity))
                       (complete-with-action action names string pred)))
                   nil t))))
    (with-selected-window window
      (switch-to-buffer buffer))
    (unless (eq buffer (frame-parameter frame '+phone-popup))
      (set-frame-parameter frame '+phone-under buffer))
    (select-window window)))

(defun +phone-back (event)
  "Show in EVENT's window the workspace buffer settled on before its own."
  (interactive "e")
  (let ((window (posn-window (event-start event))))
    (when-let* ((buffer (+phone--previous-buffer window)))
      (with-selected-window window
        (switch-to-buffer buffer))
      (select-window window))))

(defvar-keymap +phone-popup-tag-map
  :doc "Mouse map of the mode line popup tag."
  "<mode-line> <mouse-1>" #'+phone-back
  "<mode-line> <mouse-2>" #'+phone-back
  "<mode-line> s-<mouse-1>" #'+phone-pick-recent)

(defun +phone-leader-command (key)
  "Call the command leader KEY runs, in the window clicked."
  (let ((command (lookup-key doom-leader-map key)))
    (call-interactively (or (command-remapping command) command))))

(defun +mode-line-buffer-name-click (event)
  "Switch workspace buffer from the mode line buffer name."
  (interactive "e")
  (with-selected-window (posn-window (event-start event))
    (+phone-leader-command ",")))

(defun +mode-line-buffer-name-super-click (event)
  "Switch to any buffer from the mode line buffer name."
  (interactive "e")
  (with-selected-window (posn-window (event-start event))
    (+phone-leader-command "<")))

(keymap-set mode-line-buffer-identification-keymap "<mode-line> <mouse-1>" #'+mode-line-buffer-name-click)
(keymap-set mode-line-buffer-identification-keymap "<mode-line> <mouse-2>" #'+mode-line-buffer-name-click)
(keymap-set mode-line-buffer-identification-keymap "<mode-line> s-<mouse-1>" #'+mode-line-buffer-name-super-click)

(defvar herdr--recent-session-targets)

(defun +phone--unsettled-previous (own)
  "Return where back leads from OWN in a workspace nothing settled in yet.
That is the workspace's herdr-status, and from there herdr's most recently
used terminal of the workspace."
  (let ((status (and (fboundp 'herdr-status-workspace-buffer-name)
                     (get-buffer (herdr-status-workspace-buffer-name)))))
    (if (and status (not (eq own status)))
        status
      (cl-loop for (server . terminal) in (bound-and-true-p herdr--recent-session-targets)
               for buffer = (herdr-terminal-buffer terminal server)
               thereis (and (buffer-live-p buffer)
                            (not (eq buffer own))
                            (+phone-workspace-buffer-p buffer)
                            buffer)))))

(defun +phone--previous-buffer (window)
  "Return the buffer settled on in WINDOW's workspace before its own."
  (let ((own (+ws-pin--source (window-buffer window))))
    (or (seq-find (lambda (buffer) (and (buffer-live-p buffer) (not (eq buffer own))))
                  (+phone--trail (window-frame window)))
        (+phone--unsettled-previous own))))

(defun +phone-popup-tag ()
  "Return the mode line tag naming the buffer shown before the one being drawn."
  (when-let* ((buffer (+phone--previous-buffer (selected-window)))
              ((buffer-live-p buffer)))
    (propertize (format " ◀ %s "
                        (truncate-string-to-width
                         (string-trim (buffer-name buffer) "[ *]+\\(?:herdr \\(?:agent\\|pane\\): \\)?" "[ *]+")
                         14 nil nil "…"))
                'face 'mode-line-emphasis
                'mouse-face 'mode-line-highlight
                'local-map +phone-popup-tag-map)))

(defun +mode-line-switch-workspace (event)
  "Switch workspace from a click on the mode line workspace tag."
  (interactive "e")
  (with-selected-window (posn-window (event-start event))
    (+phone-leader-command (kbd "TAB TAB"))))

(defvar-keymap +mode-line-workspace-tag-map
  :doc "Mouse map of the mode line workspace tag."
  "<mode-line> <mouse-1>" #'+mode-line-switch-workspace
  "<mode-line> <mouse-2>" #'+mode-line-switch-workspace)

(defun +mode-line-workspace-tag ()
  "Return the mode line tag numbering the drawn window's workspace in a circle."
  (when-let* ((name (safe-persp-name (get-current-persp (window-frame))))
              (i (cl-position name (+workspace-list-names) :test #'equal)))
    (propertize (concat (nerd-icons-mdicon
                         (if (< i 9)
                             (format "nf-md-numeric_%d_circle" (1+ i))
                           "nf-md-numeric_9_plus_circle")
                         :face (if (facep 'herdr-status-label-foreground)
                                   'herdr-status-label-foreground
                                 'warning))
                        " ")
                'mouse-face 'mode-line-highlight
                'help-echo name
                'local-map +mode-line-workspace-tag-map)))

(defun +mode-line-add-workspace-tag-a (bar)
  "Return the mode line BAR followed by the workspace tag."
  (concat bar (+mode-line-workspace-tag)))

(after! doom-modeline
  (advice-add 'doom-modeline-segment--bar :filter-return #'+mode-line-add-workspace-tag-a))

;;; Frame setup

(defvar +phone-mode-line-format
  '(:eval (list (or (+phone-popup-tag) "") (default-value 'mode-line-format)))
  "Mode line of phone frame windows, popup buffers included.")

(defvar +phone-flatten-runs nil
  "Times of the latest popup folds, newest first.")

(defun +phone-flatten-later (frame)
  "Fold FRAME's popups, unless folding has run away with itself.
A fold that shows a buffer can restore a layout holding another popup;
more than five folds within a second stop with a message instead."
  (when (frame-live-p frame)
    (set-frame-parameter frame '+phone-flatten-pending nil)
    (let ((now (float-time)))
      (setq +phone-flatten-runs
            (cons now (seq-take-while (lambda (time) (< (- now time) 1.0))
                                      +phone-flatten-runs)))
      (if (> (length +phone-flatten-runs) 5)
          (message "Phone popup folding stopped: it kept re-triggering itself")
        (with-selected-frame frame (+phone-flatten frame))))))

(defun +phone-frame-h (frame)
  "Give phone FRAME's windows the popup tag; keep a full one on one window."
  (when (and (frame-live-p frame) (frame-parameter frame '+phone))
    (when (and (+phone-full-p frame)
               (not (frame-parameter frame '+phone-flatten-pending))
               (cl-some #'+popup-window-p (window-list frame 'nomini)))
      (set-frame-parameter frame '+phone-flatten-pending t)
      (run-at-time 0 nil #'+phone-flatten-later frame))
    (dolist (window (window-list frame 'nomini))
      (unless (window-parameter window 'mode-line-format)
        (set-window-parameter window 'mode-line-format +phone-mode-line-format)))))

(add-hook 'window-state-change-functions #'+phone-frame-h)

;;; Backdrop

(defun +phone-backdrop-color (window)
  "Return the background WINDOW's buffer paints, solaire's when it is dimmed."
  (with-current-buffer (window-buffer window)
    (face-background (if (bound-and-true-p solaire-mode) 'solaire-default-face 'default)
                     (window-frame window) t)))

(defun +phone-unsolaire (frame)
  "Draw solaire's dimmed buffers and the mode line in FRAME on the plain background.
Rootshell paints its status bar and keyboard tray in its theme's background,
which only the plain one matches."
  (dolist (face '(default fringe hl-line))
    (let ((solaire (intern (format "solaire-%s-face" face))))
      (when (facep solaire)
        (set-face-background solaire (face-background face frame t) frame))))
  (let ((plain (face-background 'default frame t)))
    (dolist (face '(mode-line mode-line-active mode-line-inactive header-line
                    solaire-mode-line-face solaire-mode-line-active-face
                    solaire-mode-line-inactive-face solaire-header-line-face))
      (when (facep face)
        (set-face-background face plain frame)))))

(defun +phone-backdrop-h (&optional frame force)
  "Paint phone FRAME's terminal padding the selected window's background.
FORCE resends the colour after a theme change."
  (let ((frame (or frame (selected-frame))))
    (when (and (frame-live-p frame) (frame-parameter frame '+phone)
               (eq (terminal-live-p (frame-terminal frame)) t))
      (when (or force (null (frame-parameter frame '+phone-backdrop)))
        (+phone-unsolaire frame))
      (let ((color (+phone-backdrop-color (frame-selected-window frame))))
        (when (and (stringp color) (string-prefix-p "#" color)
                   (or force (not (equal color (frame-parameter frame '+phone-backdrop)))))
          (set-frame-parameter frame '+phone-backdrop color)
          (send-string-to-terminal (format "\e]11;%s\a" color) (frame-terminal frame)))))))

(defun +phone-backdrop-refresh-h ()
  "Repaint every phone frame's padding in the new theme."
  (dolist (frame (frame-list))
    (+phone-backdrop-h frame t)))

(defun +phone-backdrop-reset-h (frame)
  "Give the terminal its own background back when phone FRAME goes."
  (when (and (frame-parameter frame '+phone)
             (eq (terminal-live-p (frame-terminal frame)) t))
    (send-string-to-terminal "\e]111\a" (frame-terminal frame))))

(add-hook 'window-buffer-change-functions #'+phone-backdrop-h)
(add-hook 'window-selection-change-functions #'+phone-backdrop-h)
(add-hook 'doom-load-theme-hook #'+phone-backdrop-refresh-h)
(add-hook 'delete-frame-functions #'+phone-backdrop-reset-h)

;;; Rows under the chrome

(load! "lisp/+phone-top-rows")

;;; Taps

(defun +phone-strip-tap-a (fn event &rest args)
  "Toggle the popup when a tap lands on the strip an overlay popup leaves."
  (let* ((posn (event-start event))
         (window (posn-window posn))
         (frame (and (windowp window) (window-frame window))))
    (if (and frame
             (frame-parameter frame '+phone)
             (not (+phone-full-p frame))
             (null (posn-area posn))
             (not (window-parameter window 'window-side))
             (cl-some #'+popup-window-p (window-list frame 'nomini)))
        (+phone-toggle-popup event)
      (apply fn event args))))

(dolist (fn '(mouse-drag-region evil-mouse-drag-region))
  (advice-add fn :around #'+phone-strip-tap-a))

(defun +phone-echo-area-click (event)
  "Open *Messages* from a click on the echo area, except in a phone frame.
On a phone the echo area sits right under the mode line a thumb aims for."
  (interactive "e")
  (unless (frame-parameter (window-frame (posn-window (event-start event))) '+phone)
    (view-echo-area-messages)))

(keymap-set minibuffer-inactive-mode-map "<mouse-1>" #'+phone-echo-area-click)

;;; Super key

(defun +phone-super-event (event)
  "Return EVENT with super, ESC as the escape key the chords are bound to."
  (event-apply-modifier (if (eq event ?\e) 'escape event) 'super 23 "s-"))

(defun +phone-super-prefix (_prompt)
  "Hand C-x @ s to `+phone-super-next', which reads with the full decoder."
  [+phone-super-next])

(defun +phone-super-next ()
  "Run the next key, or tap, with super, prompting \"s-\".
A second C-x @ s in a row locks super on instead."
  (interactive)
  (let ((keys (read-key-sequence-vector "s-")))
    (if (equal keys [+phone-super-next])
        (+phone-super-lock)
      (when (let ((event (aref keys (1- (length keys)))))
              (and (consp event) (memq 'down (event-modifiers event))))
        (setq keys (read-key-sequence-vector nil)))
      (let* ((keys (+phone-super-keys keys))
             (command (key-binding keys t)))
        (if (commandp command)
            (progn (setq last-command-event (aref keys (1- (length keys)))
                         this-command command)
                   (call-interactively command nil keys))
          (message "%s is undefined" (key-description keys)))))))

(global-set-key [+phone-super-next] #'+phone-super-next)

(defun +phone-super-keys (keys)
  "Return KEYS with super on its last event, the one an area prefix leads to."
  (let ((keys (copy-sequence keys)))
    (aset keys (1- (length keys)) (+phone-super-event (aref keys (1- (length keys)))))
    keys))

(keymap-set function-key-map "C-x @ s" #'+phone-super-prefix)

(defvar +phone-super-locked nil
  "The terminal whose keys all get super, or nil.")

(defun +phone-super-locked-key ()
  "Run the command bound to the key just typed, with super."
  (interactive)
  (let* ((keys (vector (+phone-super-event last-input-event)))
         (command (key-binding keys)))
    (if (commandp command)
        (progn (setq this-command command)
               (call-interactively command nil keys))
      (message "%s is undefined" (key-description keys)))))

(defun +phone-super-lock-binding (command)
  "Return COMMAND as a binding that exists only while super is locked here."
  `(menu-item "" ,command :filter ,(lambda (cmd) (and (+phone-super-locked-here-p) cmd))))

(defvar +phone-super-lock-map
  (let ((map (make-sparse-keymap)))
    (define-key map [t] `(menu-item "" +phone-super-locked-key
                          :filter ,(lambda (cmd)
                                     (and (+phone-super-locked-here-p)
                                          (not (consp last-input-event))
                                          cmd))))
    (define-key map (kbd "C-x @ s") (+phone-super-lock-binding #'+phone-super-unlock))
    (define-key map (kbd "C-g") (+phone-super-lock-binding #'+phone-super-unlock))
    map)
  "Keymap active while super is locked; mouse events pass through.
Its bindings vanish once the lock is off, so a copy left behind is inert.")

(defun +phone-super-locked-here-p ()
  "Return non-nil while the selected frame's terminal is super-locked."
  (eq +phone-super-locked (frame-terminal)))

(defun +phone-super-lock ()
  "Give every key super until C-x @ s comes again."
  (interactive)
  (let ((terminal (frame-terminal)))
    (setq +phone-super-locked terminal)
    (when (eq (terminal-live-p terminal) t)
      (send-string-to-terminal "\e]12;#ff8800\a" terminal))
    (set-transient-map +phone-super-lock-map #'+phone-super-locked-here-p))
  (message "s- locked"))

(defun +phone-super-unlock ()
  "Stop giving keys super."
  (interactive)
  (when (eq (terminal-live-p +phone-super-locked) t)
    (send-string-to-terminal "\e]112\a" +phone-super-locked))
  (setq +phone-super-locked nil)
  (message "s- unlocked"))

(add-to-list 'global-mode-string
             '(:eval (when (+phone-super-locked-here-p) " s-🔒")))
