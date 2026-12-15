;;; +windows.el -*- lexical-binding: t; -*-

;;; Popups

(defadvice! +popup--undedicate-window-before-kill-a (&rest _)
  "Let `kill-current-buffer' work in a popup window.
Doom dedicates popup windows with `popup', which `switch-to-prev-buffer'
treats as strong dedication and refuses."
  :before #'kill-current-buffer
  (when (eq (window-dedicated-p) 'popup)
    (set-window-dedicated-p nil nil)))

(map! :map +popup-mode-map
      "C-`" #'+popup/toggle)

;;; ace-window

(defun +window--aw-toggle-full-frame (window)
  "Select WINDOW and toggle it full frame, as an `ace-window' action."
  (aw-switch-to-window window)
  (+window/toggle-full-frame))

(after! ace-window
  (add-to-list 'aw-dispatch-alist
               '(?w +window--aw-toggle-full-frame "Full Frame")))

;;; Window prefixes, also as Embark actions

(defvar-keymap +window-prefix-map
  :doc "Keymap for various window-prefix maps"
  :suppress 'nodigits
  "S-<return>" #'+window/ace-window-prefix
  "<return>" #'same-window-prefix
  "C-<return>" #'other-window-prefix
  "v" #'evil-window-vsplit
  "s" #'+evil/window-split-and-follow)

(cl-defun +embark--call-prefix-action (&rest rest &key run type &allow-other-keys)
  "Call the `+window-prefix-map' command of the key typed, then RUN the
default action for TYPE."
  (when-let* ((cmd (keymap-lookup
                    +window-prefix-map
                    (key-description (this-command-keys-vector)))))
    (funcall cmd))
  (funcall run :action (embark--default-action type) :type type rest))

(defun +embark-set-window ()
  "Do nothing; `+embark--call-prefix-action' runs around this action."
  (interactive))

(after! embark
  (setf (alist-get '+embark-set-window embark-around-action-hooks)
        '(+embark--call-prefix-action))

  (setf (alist-get 'buffer embark-default-action-overrides) #'pop-to-buffer-same-window
        (alist-get 'file embark-default-action-overrides) #'find-file
        (alist-get 'bookmark embark-default-action-overrides) #'bookmark-jump
        (alist-get 'library embark-default-action-overrides) #'find-library)

  (map-keymap (lambda (key _command)
                (keymap-set embark-general-map (key-description (make-vector 1 key))
                            #'+embark-set-window))
              +window-prefix-map))
