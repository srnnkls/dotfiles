;;; lisp/+phone-top-rows.el -*- lexical-binding: t; -*-

;; Rootshell can extend its grid under the status bar and tab header of a
;; phone, where the soft edge dissolves whatever the top rows hold.  A
;; program on the alternate screen opts in with `ESC ] 7502 ; N ESC \',
;; "at most N of my top rows may sit under your chrome", and Rootshell
;; answers `ESC ] 7502 ; K ESC \' with the K rows it actually extended.
;; Those K rows of every window at the top of the frame then hold history
;; or blank padding, never live terminal rows, point, or a header line.

(require 'cl-lib)
(require 'seq)

(defvar ghostel--term-rows)
(defvar +evil-ghostel-view-mode)
(defvar +evil-ghostel--term)
(declare-function +term-ghostel-refit-h "config" (&optional frame))

(defcustom +phone-top-rows 8
  "Most top rows a phone frame lets Rootshell put under its chrome.
Rootshell clamps the count to the rows its chrome covers, so a larger
value costs nothing on a shorter strip."
  :type 'natnum
  :group 'frames)

(defconst +phone-top-rows--sequence "\e]7502;"
  "Prefix of the declaration Emacs sends and of the report it gets back.")

(defconst +phone-top-rows--report-limit 8
  "Most characters a report carries between its prefix and terminator.")

(defvar +phone-top-rows--pads nil
  "Alist of window to the overlay padding its first rows.")

(defvar +phone-top-rows--margins nil
  "Alist of buffer to the `scroll-margin' binding it had before a top window.
The binding is (LOCAL-P . VALUE).")

(defun +phone-top-rows--rootshell-phone-p (frame)
  "Non-nil when FRAME is a phone frame on a Rootshell terminal."
  (and (frame-parameter frame '+phone)
       (not (display-graphic-p frame))
       (equal (getenv "LC_TERMINAL" frame) "rootshell")))

(defun +phone-top-rows--terminals ()
  "Return the live terminals that declare top rows."
  (seq-filter (lambda (terminal)
                (and (eq (terminal-live-p terminal) t)
                     (terminal-parameter terminal '+phone-top-rows-declared)))
              (terminal-list)))

(defun +phone-top-rows--frames (terminal)
  "Return the frames on TERMINAL."
  (seq-filter (lambda (frame) (eq (frame-terminal frame) terminal))
              (frame-list)))

(defun +phone-top-rows--top-window-p (window)
  "Non-nil when WINDOW's first row is the first row of its terminal."
  (let ((frame (window-frame window)))
    (and (not (window-minibuffer-p window))
         (not (frame-parent frame))
         (zerop (cadr (window-edges window))))))

(defun +phone-top-rows-under-chrome (window)
  "Return the rows of WINDOW that sit under its terminal's chrome."
  (if (+phone-top-rows--top-window-p window)
      (or (terminal-parameter (frame-terminal (window-frame window))
                              '+phone-top-rows-reported)
          0)
    0))

;;; Declaration

(defun +phone-top-rows--declaration (rows)
  "Return the sequence declaring ROWS."
  (format "%s%d\e\\" +phone-top-rows--sequence rows))

(defun +phone-top-rows--declaration-p (string)
  "Non-nil when STRING is a top-rows declaration."
  (string-prefix-p +phone-top-rows--sequence string))

(defun +phone-top-rows--declare (terminal rows)
  "Declare ROWS to TERMINAL now and after each of its alternate-screen entries.
Emacs sends `tty-mode-set-strings' after entering the alternate screen:
at a resume after suspension and at every terminal mode reset."
  (unless (eql rows (terminal-parameter terminal '+phone-top-rows-declared))
    (let ((declaration (+phone-top-rows--declaration rows)))
      (set-terminal-parameter terminal '+phone-top-rows-declared rows)
      (set-terminal-parameter
       terminal 'tty-mode-set-strings
       (cons declaration
             (seq-remove #'+phone-top-rows--declaration-p
                         (terminal-parameter terminal 'tty-mode-set-strings))))
      (send-string-to-terminal declaration terminal))))

(defun +phone-top-rows--fixed-row-p (window)
  "Non-nil when WINDOW draws a header or tab line on its first row."
  (or (> (window-header-line-height window) 0)
      (> (window-tab-line-height window) 0)))

(defun +phone-top-rows--wanted (terminal)
  "Return the rows TERMINAL may put under its chrome.
None while a tab bar, menu bar, header line or tab line holds the first
row, since that row does not scroll."
  (let ((top (seq-filter #'+phone-top-rows--top-window-p
                         (window-list (tty-top-frame terminal) 'nomini))))
    (if (and top (not (seq-some #'+phone-top-rows--fixed-row-p top)))
        +phone-top-rows
      0)))

;;; Report

(defun +phone-top-rows--read-report ()
  "Read a report's text up to its BEL or ESC \\ terminator; nil if malformed."
  (let (chars event)
    (while (and (<= (length chars) +phone-top-rows--report-limit)
                (setq event (read-event nil nil 0.5))
                (not (eql event ?\a))
                (not (and (eql event ?\\) (eql (car chars) ?\e))))
      (push event chars))
    (when (and event (eql (car chars) ?\e))
      (pop chars))
    (let ((text (and (seq-every-p #'characterp chars)
                     (concat (nreverse chars)))))
      (and text (string-match-p "\\`[0-9]+\\'" text)
           (string-to-number text)))))

(defun +phone-top-rows-decode-report (_prompt)
  "Take a top-rows report from the terminal and refit to it.
Bound in `input-decode-map'; the empty key it returns keeps the report
away from the command loop."
  (when-let* ((rows (+phone-top-rows--read-report))
              (frame (if (frame-live-p last-event-frame)
                         last-event-frame
                       (selected-frame)))
              (terminal (frame-terminal frame))
              ((terminal-parameter terminal '+phone-top-rows-declared)))
    (unless (eql rows (terminal-parameter terminal '+phone-top-rows-reported))
      (set-terminal-parameter terminal '+phone-top-rows-reported rows)
      (+phone-top-rows-refresh)
      (when (and (eq (frame-terminal (selected-frame)) terminal)
                 (fboundp '+term-ghostel-refit-h))
        (+term-ghostel-refit-h))))
  [])

(defun +phone-top-rows--read-osc (map)
  "Read an OSC reply through MAP, the `input-decode-map' entries after ESC ].
Return what MAP's handler returns.  When none matches, return ESC ] and
queue the events read after it, so typed keys stay keys."
  (let ((binding map)
        (keys nil))
    (while (keymapp binding)
      (let ((event (read-event nil nil 0.5)))
        (if (null event)
            (setq binding nil)
          (push event keys)
          (setq binding (lookup-key binding (vector event))))))
    (if (functionp binding)
        (funcall binding nil)
      (setq unread-command-events
            (append (mapcar (lambda (event) (cons 'no-record event))
                            (nreverse keys))
                    unread-command-events))
      [?\e ?\]])))

(defun +phone-top-rows--osc-filter (map)
  "Decode the OSC reply that follows ESC ] through MAP in one step.
`read-key-sequence' stops at ESC ] wherever a keymap binds M-], as
ghostel's does, before a longer decoding could match."
  (if (equal (this-single-command-keys) [?\e ?\]])
      (lambda (_prompt) (+phone-top-rows--read-osc map))
    map))

(defun +phone-top-rows--listen (frame)
  "Decode top-rows reports on FRAME's terminal."
  (with-selected-frame frame
    (define-key input-decode-map +phone-top-rows--sequence
                #'+phone-top-rows-decode-report)
    (define-key input-decode-map "\e]"
                `(menu-item "" ,(lookup-key input-decode-map "\e]")
                            :filter +phone-top-rows--osc-filter))))

;;; Pads

(defun +phone-top-rows--grid-rows (buffer)
  "Return the live terminal rows ending BUFFER, nil when it is no terminal."
  (with-current-buffer buffer
    (cond ((derived-mode-p 'ghostel-mode) (or ghostel--term-rows 0))
          ((and (bound-and-true-p +evil-ghostel-view-mode)
                (buffer-live-p +evil-ghostel--term))
           (or (buffer-local-value 'ghostel--term-rows +evil-ghostel--term)
               0)))))

(defun +phone-top-rows--history (buffer limit)
  "Return the lines BUFFER holds above its live terminal rows, at most LIMIT.
A buffer that is no terminal has none."
  (if-let* ((grid (+phone-top-rows--grid-rows buffer)))
      (with-current-buffer buffer
        (let ((from (save-excursion
                      (goto-char (point-max))
                      (forward-line (- (+ grid limit)))
                      (point))))
          (min limit (max 0 (- (count-lines from (point-max)) grid)))))
    0))

(defun +phone-top-rows--pad-rows (window)
  "Return the blank rows WINDOW needs above its buffer's first line."
  (let ((rows (+phone-top-rows-under-chrome window)))
    (if (> rows 0)
        (- rows (+phone-top-rows--history (window-buffer window) rows))
      0)))

(defun +phone-top-rows--drop-pad (window)
  "Remove WINDOW's pad."
  (when-let* ((entry (assq window +phone-top-rows--pads)))
    (delete-overlay (cdr entry))
    (setq +phone-top-rows--pads (delq entry +phone-top-rows--pads))))

(defun +phone-top-rows--pad (window)
  "Pad WINDOW's first rows so its live terminal rows start below the chrome.
The pad shows only while WINDOW starts at `point-min'."
  (let ((rows (+phone-top-rows--pad-rows window)))
    (if (= rows 0)
        (+phone-top-rows--drop-pad window)
      (let* ((buffer (window-buffer window))
             (start (with-current-buffer buffer (point-min)))
             (overlay (or (alist-get window +phone-top-rows--pads)
                          (let ((overlay (make-overlay start start buffer)))
                            (overlay-put overlay 'window window)
                            (push (cons window overlay) +phone-top-rows--pads)
                            overlay)))
             (pad (make-string rows ?\n)))
        (unless (and (eq (overlay-buffer overlay) buffer)
                     (= (overlay-start overlay) start))
          (move-overlay overlay start start buffer))
        (unless (equal (overlay-get overlay 'before-string) pad)
          (overlay-put overlay 'before-string pad))))))

(defun +phone-top-rows-anchor-h (window _force)
  "Pad WINDOW for the rows its terminal holds now, before it is anchored.
Never vetoes the anchor."
  (+phone-top-rows--pad window)
  nil)

;;; Scroll margin

(defun +phone-top-rows--set-margin (buffer rows)
  "Keep point ROWS lines clear of the edges of BUFFER's windows."
  (with-current-buffer buffer
    (unless (assq buffer +phone-top-rows--margins)
      (push (cons buffer (cons (local-variable-p 'scroll-margin) scroll-margin))
            +phone-top-rows--margins))
    (unless (eql scroll-margin rows)
      (setq-local scroll-margin rows))))

(defun +phone-top-rows--restore-margin (entry)
  "Give the buffer of ENTRY in `+phone-top-rows--margins' its margin back."
  (pcase-let ((`(,buffer ,local-p . ,value) entry))
    (when (buffer-live-p buffer)
      (with-current-buffer buffer
        (if local-p
            (setq-local scroll-margin value)
          (kill-local-variable 'scroll-margin))))))

;;; Refresh

(defun +phone-top-rows-refresh (&rest _)
  "Fit every declaring terminal's top rows to what its windows show.
Declares no rows while fixed UI holds the first row, pads each top
window, and keeps point out of the rows under the chrome."
  (let ((margins nil))
    (dolist (terminal (+phone-top-rows--terminals))
      (+phone-top-rows--declare terminal (+phone-top-rows--wanted terminal))
      (dolist (frame (+phone-top-rows--frames terminal))
        (dolist (window (window-list frame 'nomini))
          (+phone-top-rows--pad window)
          (let ((rows (+phone-top-rows-under-chrome window))
                (buffer (window-buffer window)))
            (when (and (> rows 0) (not (+phone-top-rows--grid-rows buffer)))
              (setf (alist-get buffer margins)
                    (max rows (alist-get buffer margins 0))))))))
    (dolist (entry +phone-top-rows--pads)
      (unless (and (window-live-p (car entry))
                   (> (+phone-top-rows-under-chrome (car entry)) 0))
        (+phone-top-rows--drop-pad (car entry))))
    (pcase-dolist (`(,buffer . ,rows) margins)
      (+phone-top-rows--set-margin buffer rows))
    (dolist (entry +phone-top-rows--margins)
      (unless (assq (car entry) margins)
        (+phone-top-rows--restore-margin entry)
        (setq +phone-top-rows--margins
              (delq entry +phone-top-rows--margins))))))

;;; Setup

(defun +phone-top-rows-frame-h (frame)
  "Declare top rows to the terminal of Rootshell phone FRAME; take its reports."
  (when (+phone-top-rows--rootshell-phone-p frame)
    (let ((terminal (frame-terminal frame)))
      (unless (terminal-parameter terminal '+phone-top-rows-declared)
        (+phone-top-rows--listen frame)
        (+phone-top-rows--declare terminal
                                  (+phone-top-rows--wanted terminal))))))

(add-hook 'after-make-frame-functions #'+phone-top-rows-frame-h)
(add-hook 'window-buffer-change-functions #'+phone-top-rows-refresh)
(add-hook 'window-configuration-change-hook #'+phone-top-rows-refresh)
(with-eval-after-load 'ghostel
  (add-hook 'ghostel-inhibit-anchor-functions #'+phone-top-rows-anchor-h))

(provide '+phone-top-rows)
;;; +phone-top-rows.el ends here
