;;; +tty.el -*- lexical-binding: t; -*-

;;; Ghostty super plane

(load! "lisp/+tty-super")
(map! :nivg "s-<escape>" #'+ghostty/toggle-mode)

;;; Mouse

(add-hook 'tty-setup-hook #'xterm-mouse-mode)

(defun +mouse-paragraph-bounds (start end)
  "Return the bounds of the paragraphs START to END reach into."
  (save-excursion
    (list (progn (goto-char (min start end))
                 (backward-paragraph)
                 (skip-chars-forward " \t\n")
                 (line-beginning-position))
          (progn (goto-char (max start end))
                 (forward-paragraph)
                 (skip-chars-backward " \t\n")
                 (line-end-position)))))

(defun +mouse-start-end-a (fn start end mode)
  "Select whole paragraphs on a triple click rather than lines."
  (if (= (mod mode 3) 2)
      (+mouse-paragraph-bounds start end)
    (funcall fn start end mode)))

(defun +evil-mouse-start-end-a (fn start end mode)
  "Select whole paragraphs on a triple click rather than lines."
  (if (= (mod mode 4) 2)
      (+mouse-paragraph-bounds start end)
    (funcall fn start end mode)))

(advice-add 'mouse-start-end :around #'+mouse-start-end-a)
(after! evil
  (advice-add 'evil-mouse-start-end :around #'+evil-mouse-start-end-a))

;;; Help echo

(defun +tty-help-echo (message)
  "Show help MESSAGE in GUI frames only; terminal frames stay quiet."
  (when (display-graphic-p)
    (tooltip-show-help-non-mode message)))

(defun +tty-quiet-help-h ()
  "Turn off terminal tooltips, which a tap on anything raises."
  (when (bound-and-true-p tty-tip-mode)
    (tty-tip-mode -1))
  (setq show-help-function #'+tty-help-echo))

(add-hook 'tty-setup-hook #'+tty-quiet-help-h 95)

;;; Wheel scrolling

(defun +tty-wheel-steps (event)
  "Return the wheel steps of EVENT and of those queued behind it.
Steps queued the same way are taken now, so a flick redraws the terminal
frame once; sideways drift goes with them and anything else stays queued."
  (let ((type (event-basic-type event))
        (steps 1))
    (catch 'done
      (while (input-pending-p)
        (let* ((next (read-key))
               (next-type (event-basic-type next)))
          (cond ((eq next-type type) (cl-incf steps))
                ((memq next-type '(wheel-left wheel-right mouse-6 mouse-7)))
                (t (push next unread-command-events)
                   (throw 'done nil))))))
    steps))

(defvar +tty-wheel-slow-speed 15.0
  "Steps a second of a swipe that scrolls one row a step.")

(defvar +tty-wheel-max-step-rows 15
  "Most rows a terminal frame scrolls a wheel step.")

(defvar +tty-wheel--last 0.0
  "Time of the last wheel step a terminal frame took.")

(defun +tty-wheel-rows (steps)
  "Return the rows STEPS wheel steps scroll, more as the swipe goes faster.
The swipe's speed is STEPS over the time since the last wheel step; each
doubling past `+tty-wheel-slow-speed' takes a step from 1 row to 3, 7,
15 and on, up to `+tty-wheel-max-step-rows'."
  (let* ((now (float-time))
         (speed (/ steps (max 0.016 (- now +tty-wheel--last))))
         (rows (min +tty-wheel-max-step-rows
                    (max 1.0 (1- (* 2 (/ speed +tty-wheel-slow-speed)))))))
    (setq +tty-wheel--last now)
    (max 1 (round (* steps rows)))))

(defun +tty-wheel-scroll-a (fn event &rest args)
  "Scroll a terminal frame's window by `+tty-wheel-rows' of its wheel steps.
The terminal reports a swipe's sideways drift as horizontal wheel events."
  (let ((type (event-basic-type event)))
    (cond ((display-graphic-p) (apply fn event args))
          ((memq type '(wheel-up mouse-4 wheel-down mouse-5))
           (let ((steps (+tty-wheel-rows (+tty-wheel-steps event))))
             (with-selected-window (posn-window (event-start event))
               (ignore-errors
                 (if (memq type '(wheel-down mouse-5))
                     (scroll-up steps)
                   (scroll-down steps)))))))))

(dolist (fn '(mwheel-scroll mac-mwheel-scroll))
  (advice-add fn :around #'+tty-wheel-scroll-a))

(defun +ghostel-trackpad-pixels (event)
  "Return the pixels EVENT scrolls, or nil for a wheel without pixel data.
emacs-mac keeps them in the event's plist, other builds in its PIXEL-DELTA."
  (let ((plist (nth 3 event)))
    (if-let* ((dy (and (listp plist) (plist-get plist :scrolling-delta-y))))
        (abs dy)
      (when-let* ((delta (nth 4 event)))
        (abs (cdr delta))))))

(defvar +ghostel-wheel-notch-rows 15
  "Rows one slow mouse-wheel notch scrolls a terminal.")

(defvar +ghostel-wheel-notch-events 8
  "Events a high-resolution mouse wheel sends for one notch.")

(defvar +ghostel-wheel-spin-gain 8
  "Most times `+ghostel-wheel-notch-rows' a fast spin scrolls a notch.")

(defvar +ghostel-wheel-spin-curve 2
  "Power of the wheel's speed a notch's rows grow with.")

(defvar +ghostel-wheel-spin-window 1.0
  "Seconds over which the wheel's recent events make its speed.")

(defvar-local +ghostel--wheel-notch nil
  "Direction, time, speed and rows not yet sent of the mouse-wheel spin.")

(defun +ghostel-wheel-notch-rows (event)
  "Return the rows mouse-wheel EVENT scrolls, or nil for another wheel.
A high-resolution wheel sends `+ghostel-wheel-notch-events' events without
a gesture phase for a notch; each counts for an equal share of
`+ghostel-wheel-notch-rows', more as the wheel spins faster, by its speed
to the power `+ghostel-wheel-spin-curve' up to `+ghostel-wheel-spin-gain'
times.  The speed is the events of the last
`+ghostel-wheel-spin-window' seconds, so it falls as the wheel slows.  A
spin from rest sends its first row at once."
  (when-let* ((plist (nth 3 event))
              ((consp plist))
              ((eq (plist-get plist :phase) 'none))
              ((not (plist-get plist :scrolling-delta-y))))
    (pcase-let* ((type (event-basic-type event))
                 (now (float-time))
                 (`(,speed ,pending)
                  (pcase +ghostel--wheel-notch
                    (`(,(pred (eq type)) ,time ,speed ,pending)
                     (list (* speed (exp (/ (- time now) +ghostel-wheel-spin-window)))
                           (if (< (- now time) 0.25) pending nil)))
                    (_ (list 0.0 nil))))
                 (speed (1+ speed))
                 (slow (* 1.5 +ghostel-wheel-notch-events))
                 (gain (min +ghostel-wheel-spin-gain
                            (max 1.0 (expt (/ speed slow) +ghostel-wheel-spin-curve))))
                 (share (/ (* gain +ghostel-wheel-notch-rows) +ghostel-wheel-notch-events))
                 (pending (+ share (or pending (- 1 share))))
                 (rows (truncate pending)))
      (setq +ghostel--wheel-notch (list type now speed (- pending rows)))
      rows)))

(defun +ghostel-scroll-forward-a (fn event button)
  "Scroll herdr's history with EVENT in normal state as insert state does.
Insert state hands a GUI trackpad's pixels to the terminal, which herdr
scrolls by; a terminal frame's wheel steps go by `+tty-wheel-rows', and
the steps queued behind EVENT are sent with it, or queued again for the
buffer's own scrolling when the terminal takes none.  A mouse-wheel notch scrolls
`+ghostel-wheel-notch-rows'."
  (let ((history (and (not (ghostel--terminal-input-mode-p))
                      (fboundp 'herdr--scroll-history-p)
                      (herdr--scroll-history-p)))
        (rows nil))
    (cond ((not (display-graphic-p (window-frame (posn-window (event-start event)))))
           (let ((steps (+tty-wheel-steps event)))
             (if (funcall fn event button)
                 (progn (dotimes (_ (1- (+tty-wheel-rows steps)))
                          (funcall fn event button))
                        t)
               (dotimes (_ (1- steps)) (push event unread-command-events))
               nil)))
          ((setq rows (+ghostel-wheel-notch-rows event))
           (if (zerop rows)
               (or history
                   (and (ghostel--terminal-input-mode-p)
                        (ghostel--mouse-tracking-p ghostel--term)))
             (let ((sent nil))
               (dotimes (_ rows sent)
                 (setq sent (or (funcall fn event button) sent))))))
          ((and history (+ghostel-trackpad-pixels event))
           (let ((ghostel--input-mode 'semi-char))
             (funcall fn event button)))
          (t (funcall fn event button)))))

(after! ghostel
  (advice-add 'ghostel--forward-scroll-event :around #'+ghostel-scroll-forward-a
              '((depth . -90))))

;;; Kitty keyboard protocol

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

(defun +kkp--translate-C-i (&rest _)
  "Return [C-i] for a C-i that is not TAB, in a GUI frame or a KKP terminal.
The tty module's KKP translation takes the global map's entry from the
GUI one, which leaves C-i a TAB in every GUI frame."
  (let ((keys (this-single-command-raw-keys)))
    (if (and (> (length keys) 0)
             (if (display-graphic-p)
                 (not (or (cl-position 'tab keys) (cl-position 'kp-tab keys)))
               (and (kkp--this-terminal-has-active-kkp-p)
                    (> (length keys) 2)
                    (equal (cl-subseq keys -3) [27 91 49])))
             (key-binding (vconcat (cl-subseq keys 0 -1) [C-i]) nil t))
        [C-i]
      [?\C-i])))

(after! kkp
  (define-key key-translation-map [?\C-i] #'+kkp--translate-C-i))

;;; Client frames

(setq multiple-terminals-merge-keyboards t)

(defun +term-frame-p (frame)
  "Return non-nil when FRAME is an emacsclient tty frame.
The daemon's own initial frame is a tty frame too, but carries no client."
  (and (frame-live-p frame)
       (frame-parameter frame 'client)
       (not (display-graphic-p frame))))

(defun +term-gui-frame ()
  "Return the GUI frame a tty frame mirrors, the focused one first."
  (let ((frames (cl-remove-if-not
                 (lambda (f) (and (display-graphic-p f) (frame-visible-p f)))
                 (frame-list))))
    (or (cl-find-if #'frame-focus-state frames) (car frames))))

(defun +term-workspace-associate-a (fn frame &optional new-frame-p)
  "Put tty frames in the workspace the GUI shows, or in main without one.
`+workspaces-associate-frame-fn' mints a fresh #N workspace per client frame."
  (if (+term-frame-p frame)
      (when (bound-and-true-p persp-mode)
        (set-frame-parameter frame '+term-existing (buffer-list))
        (let ((gui (+term-gui-frame)))
          (with-selected-frame frame
            (+workspace-switch (if gui
                                   (with-selected-frame gui (+workspace-current-name))
                                 +workspaces-main)
                               t)
            (persp-set-frame-buffer-predicate frame))))
    (funcall fn frame new-frame-p)))

(advice-add '+workspaces-associate-frame-fn :around #'+term-workspace-associate-a)

(defun +term-mirror-gui (frame)
  "Show in tty FRAME what the GUI frame shows.
A phone frame takes only the selected buffer; the GUI's layout does not fit."
  (when-let* ((gui (+term-gui-frame)))
    (let ((state (window-state-get (frame-root-window gui)))
          (buffer (window-buffer (frame-selected-window gui))))
      (with-selected-frame frame
        (unless (and (not (frame-parameter frame '+phone))
                     (ignore-errors
                       (window-state-put state (frame-root-window frame) 'safe)
                       t))
          (delete-other-windows)
          (switch-to-buffer buffer 'norecord))
        (when-let* ((window (get-buffer-window buffer frame)))
          (select-window window))))))

;;; Leaving a client frame

(defvar +term-quit-kills-buffers t
  "When non-nil, :q in a tty frame ends its client and kills the buffers it opened.
A buffer counts as opened there when it was created during the session and
shown in the frame; buffers with a live process or shown in another frame stay.")

(defun +term-record-buffers-h (frame)
  "Remember every buffer tty FRAME shows."
  (when (+term-frame-p frame)
    (let ((seen (frame-parameter frame '+term-buffers)))
      (dolist (window (window-list frame 'nomini))
        (cl-pushnew (window-buffer window) seen))
      (set-frame-parameter frame '+term-buffers seen))))

(add-hook 'window-buffer-change-functions #'+term-record-buffers-h)

(defun +term-session-buffers (frame)
  "Return the buffers tty FRAME opened that nothing else holds."
  (let ((existing (frame-parameter frame '+term-existing)))
    (cl-remove-if
     (lambda (buffer)
       (or (not (buffer-live-p buffer))
           (memq buffer existing)
           (get-buffer-process buffer)
           (cl-some (lambda (window) (not (eq (window-frame window) frame)))
                    (get-buffer-window-list buffer nil t))))
     (frame-parameter frame '+term-buffers))))

(defun +term-quit (&optional force)
  "End the selected tty frame's client and kill the buffers it opened.
Unsaved file buffers refuse without FORCE, as :q does."
  (let* ((frame (selected-frame))
         (buffers (+term-session-buffers frame)))
    (unless force
      (when-let* ((dirty (cl-find-if (lambda (b) (and (buffer-file-name b)
                                                      (buffer-modified-p b)))
                                     buffers)))
        (user-error "No write since last change in %s (add ! to override)"
                    (buffer-name dirty))))
    (let ((kill-buffer-query-functions
           (remq 'server-kill-buffer-query-function kill-buffer-query-functions)))
      (dolist (buffer buffers)
        (with-current-buffer buffer (set-buffer-modified-p nil))
        (kill-buffer buffer)))
    (server-delete-client (frame-parameter frame 'client))))

(defun +term-quit-a (fn &optional force)
  "Quit the tty session instead of a window when `+term-quit-kills-buffers'."
  (if (and +term-quit-kills-buffers (+term-frame-p (selected-frame)))
      (+term-quit force)
    (funcall fn force)))

(advice-add 'evil-quit :around #'+term-quit-a)

(defun +term-skip-wconf-save-a (fn &optional frame &rest args)
  "Keep tty frames from saving their layout into the workspace the GUI shares.
Without a GUI frame the tty frame owns the layout, and a phone frame's
single window never fits the workspace's."
  (let ((frame (or frame (selected-frame))))
    (unless (and (+term-frame-p frame)
                 (or (frame-parameter frame '+phone) (+term-gui-frame)))
      (apply fn frame args))))

(advice-add 'persp-frame-save-state :around #'+term-skip-wconf-save-a)

(defun +term-kill-workspace-a (fn name)
  "Ask before killing workspace NAME while another tty frame shows it.
On yes those frames move to main, or off main to the first other workspace."
  (let ((frames (and (+workspace-exists-p name)
                     (cl-remove-if-not
                      (lambda (frame)
                        (and (+term-frame-p frame) (not (eq frame (selected-frame)))))
                      (persp-frames-with-persp (persp-get-by-name name))))))
    (when frames
      (unless (y-or-n-p (format "Workspace %s is open on %s; kill it anyway? "
                                name
                                (if (cl-some (lambda (f) (frame-parameter f '+phone)) frames)
                                    "the phone"
                                  "a terminal frame")))
        (user-error "Kept workspace %s" name))
      (when-let* ((dest (if (equal name +workspaces-main)
                            (cl-find name (+workspace-list-names) :test-not #'equal)
                          +workspaces-main)))
        (dolist (frame frames)
          (with-selected-frame frame
            (+workspace-switch dest t)))))
    (funcall fn name)))

(advice-add '+workspace/kill :around #'+term-kill-workspace-a)

;;; Terminal sizing

(defun +term-size-for-selected-frame (process windows)
  "Size PROCESS to the smallest of WINDOWS on the selected frame.
A terminal shown on the phone and in the GUI follows whichever is in use.
Rows a window leaves under the phone's chrome show history, not the terminal.
A window showing the terminal's view counts as showing the terminal."
  (let* ((view (bound-and-true-p +evil-ghostel-view))
         (windows (append windows
                          (and (buffer-live-p view) (get-buffer-window-list view 'nomini t))))
         (windows (or (cl-remove-if-not (lambda (window) (eq (window-frame window) (selected-frame)))
                                        windows)
                      windows)))
    (when-let* ((size (window-adjust-process-window-size-smallest process windows)))
      (cons (car size)
            (cl-loop for window in windows
                     minimize (- (with-selected-window window (floor (window-screen-lines)))
                                 (+phone-top-rows-under-chrome window)))))))

(defun +term-ghostel-size-a (fn &rest args)
  "Size ghostel terminals to the selected frame's windows."
  (let ((window-adjust-process-window-size-function #'+term-size-for-selected-frame))
    (apply fn args)))

(defun +term-ghostel-refit-h (&optional _frame)
  "Refit the ghostel terminals the selected frame shows."
  (dolist (window (window-list (selected-frame) 'nomini))
    (when (with-current-buffer (window-buffer window)
            (or (derived-mode-p 'ghostel-mode)
                (bound-and-true-p +evil-ghostel-view-mode)))
      (ghostel--adjust-size window))))

(after! ghostel
  (advice-add 'ghostel-window-size :around #'+term-ghostel-size-a)
  (add-hook 'window-selection-change-functions #'+term-ghostel-refit-h)
  (add-function :after after-focus-change-function #'+term-ghostel-refit-h)
  (setq ghostel--pixel-anchor-supported-p nil))

;;; File routing and popups

(defun +term-route-files-to-main-a (fn files)
  "Send the files a tty client hands over to main.
Temp files stay where the edit was asked for."
  (if (and (+term-frame-p (selected-frame))
           (cl-some (lambda (entry)
                      (let ((file (car-safe entry)))
                        (and (stringp file)
                             (not (+workspace-route--temp-file-p file)))))
                    files))
      +workspaces-main
    (funcall fn files)))

(after! +workspaces
  (advice-add '+workspace-route-destination-for-files :around #'+term-route-files-to-main-a))

(defun +popup-normalize-copy-a (args)
  "Hand `+popup--normalize-alist' a copy of the rule's alist.
It clamps the width to the selected frame in place, so one popup in a narrow
tty frame narrows that rule for every frame after it."
  (cons (copy-tree (car args)) (cdr args)))

(advice-add '+popup--normalize-alist :filter-args #'+popup-normalize-copy-a)

;;; Server visits

(defun +server-execute-in-frame-a (fn proc files nowait commands evalexprs dontkill frame tty-name)
  "Visit the client's files in the client's own FRAME.
`server-execute' hands `server-switch-buffer' whatever frame happens to be
selected, so with a GUI frame around, `et' opens a tty frame and then shows the
file in the GUI window instead."
  (if (frame-live-p frame)
      (with-selected-frame frame
        (funcall fn proc files nowait commands evalexprs dontkill frame tty-name)
        (when (and (+term-frame-p frame) (not files) (not commands))
          (+term-mirror-gui frame)))
    (funcall fn proc files nowait commands evalexprs dontkill frame tty-name)))

(advice-add 'server-execute :around #'+server-execute-in-frame-a)
