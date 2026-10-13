;;; lisp/+embark.el -*- lexical-binding: t; -*-

(require 'embark)

;;; The action a target type last got

(defvar +embark-act-mru-alist nil
  "The action last run on each target type.")

(defvar +embark-act-mru-exclude
  '(embark-act embark-act-all embark-dwim +embark-act-mru embark-become
    embark-collect embark-export embark-select embark-cycle
    embark-toggle-quit embark-keymap-help +embark-set-window)
  "Actions that never become a target type's remembered one.
These steer towards an action rather than being one, so remembering
them would aim the key at itself.")

(defun +embark-act-mru-record (type action)
  "Remember ACTION as the one a TYPE target last got.
A repeatable action moves or marks and hands the next target to
`embark-act' itself, which is a session of its own rather than a choice
about what this kind of target is for.  An anonymous action has no name
to reach for again."
  (when (and type
             action
             (symbolp action)
             (not (memq action +embark-act-mru-exclude))
             (not (embark--action-repeatable-p action)))
    (setf (alist-get type +embark-act-mru-alist) action)
    action))

(defun +embark-act-mru--record-a (action target &optional _quit)
  "Remember ACTION against the type of TARGET."
  (+embark-act-mru-record (plist-get target :type) action))

(advice-add 'embark--act :before #'+embark-act-mru--record-a)

(defun +embark-act-mru-overrides ()
  "Return the default action overrides, remembered actions first.
`embark--default-action' takes the first entry a type matches, so the
configured overrides stay in place for every type nothing is remembered
for."
  (append +embark-act-mru-alist embark-default-action-overrides))

;;;###autoload
(defun +embark-act-mru (&optional arg)
  "Run the action this target's type last got, or its default action.
`embark-act' is where an action gets chosen; this reaches for the one
chosen last for a target of this kind, and answers exactly as
`embark-dwim' does while there is nothing to reach for.  ARG is passed
on, so it still toggles whether the minibuffer quits.
`+embark-act-mru-reset' forgets everything and hands the key back to
`embark-dwim'."
  (interactive "P")
  (let ((embark-default-action-overrides (+embark-act-mru-overrides)))
    (embark-dwim arg)))

;;;###autoload
(defun +embark-act-mru-reset ()
  "Forget the remembered actions, making `+embark-act-mru' `embark-dwim' again."
  (interactive)
  (let ((forgotten (length +embark-act-mru-alist)))
    (setq +embark-act-mru-alist nil)
    (message "Forgot %d remembered action%s" forgotten
             (if (= forgotten 1) "" "s"))))

;;;###autoload
(defun +embark-act-at-mouse (event)
  "Run `embark-act' on the target at the position of mouse EVENT."
  (interactive "e")
  (mouse-set-point event)
  (call-interactively #'embark-act))

(provide '+embark)
;;; +embark.el ends here
