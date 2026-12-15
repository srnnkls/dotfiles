;;; autoload/windows.el -*- lexical-binding: t; -*-

;;;###autoload
(defun +fit-window-to-content ()
  "Adjust the current window's width to fit the longest line in the buffer."
  (interactive)
  (let ((max-line-width
         (save-excursion
           (goto-char (point-min))
           (let ((max-width 0))
             (while (not (eobp))
               (let ((line-width (progn
                                   (end-of-line)
                                   (current-column))))
                 (when (> line-width max-width)
                   (setq max-width line-width)))
               (forward-line 1))
             max-width))))
    (when (> max-line-width (window-body-width))
      (let ((size (- (1+ max-line-width) (window-body-width))))
        (condition-case nil
            (enlarge-window-horizontally size)
          (error (message "Unable to resize the window")))))))

(defun +window--fill-frame (window)
  "Grow WINDOW to fill its frame, shrinking every other window to a sliver."
  (let ((window-min-height 1)
        (window-min-width 1))
    (set-frame-parameter (window-frame window) '+window-full-frame
                         (cons window (current-window-configuration
                                       (window-frame window))))
    (window-resize window (window-max-delta window nil 'preserved) nil 'preserved)
    (window-resize window (window-max-delta window t 'preserved) t 'preserved)))

(defun +window--restore-layout (frame)
  "Restore FRAME's layout from before a window went full frame.
Windows keep the buffer, start and point they have now and the selected
window stays selected; windows opened since close."
  (let ((selected (frame-selected-window frame))
        (views (mapcar (lambda (window)
                         (list window (window-buffer window)
                               (window-start window) (window-point window)))
                       (window-list frame 'nomini))))
    (set-window-configuration (cdr (frame-parameter frame '+window-full-frame)))
    (set-frame-parameter frame '+window-full-frame nil)
    (pcase-dolist (`(,window ,buffer ,start ,point) views)
      (when (window-live-p window)
        (unless (eq (window-buffer window) buffer)
          (set-window-buffer window buffer))
        (set-window-start window start t)
        (set-window-point window point)))
    (when (window-live-p selected)
      (select-window selected))))

;;;###autoload
(defun +window/toggle-full-frame ()
  "Show the selected window full frame, popup or not, and back.
In a window other than the full-frame one, move full frame to it."
  (interactive)
  (let ((window (selected-window))
        (full (car (frame-parameter nil '+window-full-frame))))
    (when (window-live-p full)
      (+window--restore-layout (window-frame full)))
    (when (and (window-live-p window) (not (eq window full)))
      (+window--fill-frame window))))

;;;###autoload
(defun +window/move-divider-right (&optional count)
  "Move the selected window's vertical divider COUNT columns right.
The divider is the right edge when a window sits there, else the left edge."
  (interactive "p")
  (let ((window (selected-window)))
    (if (window-in-direction 'right window t)
        (adjust-window-trailing-edge window count t)
      (when-let* ((left (window-in-direction 'left window t)))
        (adjust-window-trailing-edge left count t)))))

;;;###autoload
(defun +window/move-divider-left (&optional count)
  "Move the selected window's vertical divider COUNT columns left."
  (interactive "p")
  (+window/move-divider-right (- count)))

(defun +popup--rule-width (window)
  "Return the width WINDOW's popup rule gives it, in columns, or nil."
  (when-let* ((rule (display-buffer-assq-regexp
                     (buffer-name (+ws-pin--source (window-buffer window)))
                     display-buffer-alist nil))
              ((memq '+popup-buffer (ensure-list (car rule))))
              (width (alist-get 'window-width (+popup--normalize-alist (cdr rule))))
              ((numberp width)))
    (if (integerp width)
        width
      (round (* width (window-total-width (frame-root-window window)))))))

;;;###autoload
(defun +popup/reset-widths ()
  "Size every left and right popup to the width its popup rule gives it."
  (interactive)
  (dolist (window (+popup-windows))
    (when-let* (((memq (window-parameter window 'window-side) '(left right)))
                (width (+popup--rule-width window)))
      (ignore-errors
        (window-resize window (- width (window-total-width window)) t 'safe)))))

;;;###autoload
(defun +window/ace-window-prefix ()
  "Display the buffer of the next command in a window picked with `ace-window'.
The next command is the one invoked right after this one, ignoring
minibuffer reads.  With `switch-to-buffer-obey-display-actions' non-nil,
`switch-to-buffer' commands follow it too."
  (interactive)
  (display-buffer-override-next-command
   (lambda (_buffer _alist)
     (cons (aw-select (propertize " ACE" 'face 'mode-line-highlight)) 'reuse))
   nil "[ace-window]")
  (message "Use `ace-window' to display next command buffer..."))

;;;###autoload
(defun +select-next-window ()
  "Select the next window."
  (interactive)
  (select-window (next-window)))

;;;###autoload
(defun +select-previous-window ()
  "Select the previous window."
  (interactive)
  (select-window (previous-window)))

(defun +scroll-other-window-with (command)
  "Call COMMAND interactively in the window `other-window-for-scrolling' picks."
  (with-selected-window (other-window-for-scrolling)
    (call-interactively command)))

;;;###autoload
(defun +scroll-other-window-half-down ()
  "Scroll the other window down half a page."
  (interactive)
  (+scroll-other-window-with #'evil-scroll-down))

;;;###autoload
(defun +scroll-other-window-half-up ()
  "Scroll the other window up half a page."
  (interactive)
  (+scroll-other-window-with #'evil-scroll-up))

;;;###autoload
(defun +scroll-other-window-page-down ()
  "Scroll the other window down a page."
  (interactive)
  (+scroll-other-window-with #'evil-scroll-page-down))

;;;###autoload
(defun +scroll-other-window-page-up ()
  "Scroll the other window up a page."
  (interactive)
  (+scroll-other-window-with #'evil-scroll-page-up))
