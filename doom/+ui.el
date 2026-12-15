;;; +ui.el -*- lexical-binding: t; -*-

;;; Line truncation

;; Windows without a right fringe draw truncation as this glyph.
(unless standard-display-table
  (setq standard-display-table (make-display-table)))
;; A glyph without a face is drawn on the frame's default background, which
;; ignores solaire's remapped `default'; inheriting `default' picks up the remap.
(defface +truncation-glyph '((t :inherit (shadow default)))
  "Face of the line truncation glyph.")
(set-display-table-slot standard-display-table 0 (make-glyph-code ?› '+truncation-glyph))

;; Windows with a fringe draw truncation there; the same chevrons match the glyph.
(define-fringe-bitmap '+truncation-right
  [#b00100000 #b00010000 #b00001000 #b00000100 #b00001000 #b00010000 #b00100000]
  nil nil 'center)
(define-fringe-bitmap '+truncation-left
  [#b00000100 #b00001000 #b00010000 #b00100000 #b00010000 #b00001000 #b00000100]
  nil nil 'center)
(defface +truncation-fringe '((t :inherit (shadow fringe)))
  "Face of the fringe truncation chevrons.")
(set-fringe-bitmap-face '+truncation-right '+truncation-fringe)
(set-fringe-bitmap-face '+truncation-left '+truncation-fringe)
(setf (alist-get 'truncation (default-value 'fringe-indicator-alist))
      '(+truncation-left +truncation-right))
;; Doom's 1px right fringe in magit buffers clips the chevron away.
(setq +magit-fringe-size '(13 . 8))

;;; Theme

(defvar +light-theme 'doom-one-light
  "Theme loaded while macOS is in light mode.")

(defvar +dark-theme 'doom-one
  "Theme loaded while macOS is in dark mode.")

(defun +macos-dark-appearance-p ()
  "Return non-nil when macOS is in dark mode (emacs-mac port).
`mac-application-state' returns nil until this instance opens a GUI frame, so a
daemon serving only terminal clients has to ask the defaults database instead."
  (if-let* ((state (and (fboundp 'mac-application-state)
                        (mac-application-state))))
      (equal (plist-get state :appearance) "NSAppearanceNameDarkAqua")
    (string-prefix-p "Dark" (shell-command-to-string
                             "defaults read -g AppleInterfaceStyle 2>/dev/null"))))

(defun +sync-appearance (&rest _)
  "Load the theme matching the current macOS appearance."
  (let ((theme (if (+macos-dark-appearance-p) +dark-theme +light-theme)))
    (unless (eq theme (car custom-enabled-themes))
      (mapc #'disable-theme custom-enabled-themes)
      (load-theme theme t))))

(when (boundp 'mac-effective-appearance-change-hook)
  (add-hook 'mac-effective-appearance-change-hook #'+sync-appearance))
(add-hook 'doom-after-init-hook #'+sync-appearance)
(add-hook 'server-after-make-frame-hook #'+sync-appearance)

(custom-theme-set-faces! +light-theme
  '((warning doom-modeline-buffer-file doom-modeline-buffer-modified)
    :foreground "#d19600"))
(custom-theme-set-faces! +dark-theme
  '((herdr-status-label-foreground doom-modeline-buffer-file doom-modeline-buffer-modified)
    :foreground "#e5c07b"))
;; Emacs 31's gnus-group-news-low inherits its -empty face, which doom-themes
;; points back at it; the cycle fails every new frame.
(custom-theme-set-faces! (list +light-theme +dark-theme)
  '(gnus-group-news-low-empty :inherit gnus-group-mail-1-empty))

;;; Fonts

(setq use-default-font-for-symbols nil)
(setq doom-font (font-spec :family "Liga Monaco" :size 12))

;; Nerd Font glyphs are drawn larger than the text around them.
(add-to-list 'face-font-rescale-alist '("Symbols Nerd Font Mono" . 0.9))

(defun +ui-set-fallback-fonts-h (&rest _)
  "Add MesloLGS NF as fallback for unicode, and draw Nerd Font icons from one font.
The icons' Private Use Areas go to Symbols Nerd Font Mono, which
`face-font-rescale-alist' scales, so every icon is sized once."
  (set-fontset-font t 'unicode "MesloLGS NF" nil 'prepend)
  (dolist (range '((#xE000 . #xF8FF) (#xF0000 . #xFFFFD)))
    (set-fontset-font t range "Symbols Nerd Font Mono" nil 'prepend)))

(after! doom-themes
  (+ui-set-fallback-fonts-h))

(add-hook 'server-after-make-frame-hook #'+ui-set-fallback-fonts-h)
;; Doom's font resizing resets the fontsets and then runs this hook.
(add-hook 'after-setting-font-hook #'+ui-set-fallback-fonts-h)

(after! shr
  (set-face-attribute 'shr-text nil :inherit 'default))

(custom-set-faces! '(nobreak-space :underline nil :inherit nil))

;;; Mode line and parens

;; Collapse the minor-mode soup.
(setopt mode-line-collapse-minor-modes t)

;; Don't highlight irrelevant parens in strings/comments.
(setopt show-paren-not-in-comments-or-strings 'on-mismatch)

;;; Line highlight

(defun +hl-line-sweep-stale-overlays (&rest _)
  "Delete hl-line overlays that no live window still owns.
Doom sets `global-hl-line-sticky-flag' to `window', which parks the overlay
in a window parameter.  Deleting the window drops the parameter and with it
the only reference, stranding the overlay in the buffer, where later edits
stretch it into a grey band across several lines.  The overlays a live window
still points at are the legitimate ones; everything else is garbage."
  (when global-hl-line-mode
    (let ((live (delq nil (mapcar (lambda (window)
                                    (window-parameter window 'hl-line-overlay))
                                  (window-list-1 nil nil t)))))
      (dolist (buffer (buffer-list))
        (with-current-buffer buffer
          (dolist (overlay (overlays-in (point-min) (point-max)))
            (when (and (memq (overlay-get overlay 'face)
                             '(hl-line hl-line-nonselected))
                       (not (memq overlay live)))
              (delete-overlay overlay))))))))

(defun +hl-line-drop-window-overlay (window)
  "Delete the hl-line overlay WINDOW parks in its `hl-line-overlay' parameter."
  (when-let* ((overlay (window-parameter window 'hl-line-overlay)))
    (delete-overlay overlay)
    (set-window-parameter window 'hl-line-overlay nil)))

(defun +hl-line-drop-window-overlays (windows)
  "Delete the hl-line overlay each of WINDOWS holds."
  (dolist (window windows)
    (+hl-line-drop-window-overlay window)))

(defadvice! +hl-line-drop-overlay-before-delete-a (&optional window &rest _)
  "Collect a window's hl-line overlay while the window still points at it."
  :before #'delete-window
  (+hl-line-drop-window-overlay (or window (selected-window))))

(defadvice! +hl-line-drop-overlays-before-delete-others-a (&optional window &rest _)
  "Collect hl-line overlays before `delete-other-windows' drops the windows.
It reaches `delete-other-windows-internal' directly rather than going through
`delete-window', so the advice there never sees these."
  :before #'delete-other-windows
  (+hl-line-drop-window-overlays
   (window-list (window-frame (or window (selected-window))))))

(defun +hl-line-drop-frame-overlays-h (frame)
  "Collect the hl-line overlays held by FRAME's windows."
  (+hl-line-drop-window-overlays (window-list frame)))

(add-hook 'delete-frame-functions #'+hl-line-drop-frame-overlays-h)

;; Backstop for any path that reaches none of the above.
(run-with-idle-timer 5 t #'+hl-line-sweep-stale-overlays)

;; Emacs 31's per-window highlight already skips regions; Doom's local-mode
;; toggling only adds a second highlighter and strands a local
;; `global-hl-line-mode' that the per-window one ignores.
(after! hl-line
  (when (boundp 'global-hl-line-buffers)
    (remove-hook 'activate-mark-hook #'doom-disable-hl-line-h)
    (remove-hook 'deactivate-mark-hook #'doom-enable-hl-line-maybe-h)))

(custom-set-faces! '(hl-line-nonselected :inherit unspecified :background unspecified))

;;; Frames

(setq frame-title-format "%b")
(setq initial-frame-alist '((width . 120) (height . 40)))
(setq default-frame-alist '((width . 120) (height . 40)))

(use-package! ultra-scroll
  :hook (doom-first-input . ultra-scroll-mode)
  :init
  (setq mac-mouse-wheel-smooth-scroll t))
