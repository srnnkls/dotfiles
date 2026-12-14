;;; lisp/+tty-super.el -*- lexical-binding: t; -*-

(require 'cl-lib)

(defconst +tty-super-modifier-bits
  '((shift . 1) (meta . 2) (control . 4) (super . 8) (hyper . 16))
  "The bit each modifier contributes to a CSI u sequence's modifier field.
The field itself is one plus the sum of the bits, as the kitty keyboard
protocol has it, so a terminal teaching Emacs about super alone reports
9.  Encoding the chords this way rather than in private sequences means a
terminal that grows real support for the protocol speaks the same
language these entries already decode.")

(defconst +tty-super-named-keys
  '((return . 13) (tab . 9) (backspace . 127))
  "Keys a CSI u sequence reports by their control code rather than as text.")

(defconst +tty-super-modifier-sets
  '((super) (super shift) (super meta))
  "The modifier combinations a terminal is taught to report.
Control with super is left out and nothing here is bound to it: a
terminal handing its command chords to Emacs needs somewhere to put its
own, and that plane is where they go.")

(defun +tty-super-base-codes ()
  "Return the character codes a terminal reports a chord's base key as.
Upper case is a shifted lower case key rather than a key of its own, and
a terminal reports the key."
  (cons ?\s (append (number-sequence ?! ?@)
                    (number-sequence ?\[ ?~))))

(defun +tty-super-modifier-field (modifiers)
  "Return the CSI u modifier field for MODIFIERS."
  (1+ (cl-loop for modifier in modifiers
               sum (or (alist-get modifier +tty-super-modifier-bits) 0))))

(defun +tty-super-sequence (code modifiers)
  "Return the CSI u sequence reporting key CODE held with MODIFIERS."
  (format "\e[%d;%du" code (+tty-super-modifier-field modifiers)))

(defun +tty-super-event (base modifiers)
  "Return the Emacs event for BASE held with MODIFIERS.
BASE is a character or a key symbol.  Shift on a letter is that letter's
upper case rather than a modifier, which is how Emacs spells it and so
how the chord was bound."
  (if (and (memq 'shift modifiers) (characterp base) (<= ?a base ?z))
      (event-convert-list (append (remq 'shift modifiers) (list (upcase base))))
    (event-convert-list (append modifiers (list base)))))

(defun +tty-super-bindings ()
  "Return an alist of CSI u sequence to the event it stands for.
A shifted punctuation or digit key depends on the keyboard layout, so
only letters are reported with shift."
  (cl-loop for modifiers in +tty-super-modifier-sets
           nconc
           (cl-loop for (base . code) in (append
                                          (mapcar (lambda (code) (cons code code))
                                                  (+tty-super-base-codes))
                                          +tty-super-named-keys)
                    unless (and (memq 'shift modifiers)
                                (characterp base)
                                (not (<= ?a base ?z)))
                    collect (cons (+tty-super-sequence code modifiers)
                                  (+tty-super-event base modifiers)))))

(defun +tty-super-needed-p ()
  "Return non-nil when nothing else is decoding this terminal's chords.
A terminal that answers the kitty keyboard protocol has `kkp' doing it
already, negotiated rather than assumed, and two decoders on one terminal
is one too many.  What is left is the terminals that answer nothing and
have to be told by hand what they send."
  (and (not (display-graphic-p))
       (not (and (fboundp 'kkp--this-terminal-has-active-kkp-p)
                 (kkp--this-terminal-has-active-kkp-p)))))

(defun +tty-super-setup ()
  "Teach this terminal to report the super chords as themselves.
A terminal sends one byte for Return whatever is held with it, so the
chords have to arrive as sequences of their own and be decoded back into
the events the bindings are written against."
  (when (+tty-super-needed-p)
    (pcase-dolist (`(,sequence . ,event) (+tty-super-bindings))
      (define-key input-decode-map sequence (vector event)))))

(defun +tty-super-teardown ()
  "Stop decoding the super chords on this terminal."
  (unless (display-graphic-p)
    (pcase-dolist (`(,sequence . ,_) (+tty-super-bindings))
      (define-key input-decode-map sequence nil))))

;;;###autoload
(define-minor-mode +tty-super-mode
  "Decode the super chords a terminal reports as CSI u sequences.
Turning this off is the way out when a sequence decodes into the wrong
event: the terminal keeps sending it, but Emacs stops claiming to know
what it means.  Reaching the terminal's own command shortcuts is the
terminal's side of the bargain, not this one's."
  :global t
  :init-value nil
  (if +tty-super-mode
      (progn
        (add-hook 'tty-setup-hook #'+tty-super-setup 90)
        (+tty-super-setup))
    (remove-hook 'tty-setup-hook #'+tty-super-setup)
    (+tty-super-teardown)))

;; (+tty-super-mode 1)

(defun +tty-super--rows ()
  "Return a row per bound super chord: its key, sequence, and command."
  (cl-loop for (sequence . event) in (+tty-super-bindings)
           for command = (key-binding (vector event))
           when (and command (not (eq command 'undefined)))
           collect (list (key-description (vector event))
                         (substring sequence 1)
                         (concat "\\e" (substring sequence 1))
                         (if (symbolp command) (symbol-name command) "anonymous"))))

;;;###autoload
(defun +tty-super-list-sequences ()
  "Show what a terminal has to send for each super chord that is bound.
The escape column drops the leading escape, which is what iTerm2's own
field expects; the literal column is the whole string, for a terminal
that takes one."
  (interactive)
  (let ((rows (+tty-super--rows)))
    (with-current-buffer (get-buffer-create "*tty super sequences*")
      (let ((inhibit-read-only t))
        (erase-buffer)
        (insert (format "%-20s %-12s %-14s %s\n" "Key" "iTerm2" "Literal" "Command"))
        (insert (make-string 72 ?-) "\n")
        (dolist (row rows)
          (insert (apply #'format "%-20s %-12s %-14s %s\n" row)))
        (insert (format "\n%d chord%s\n" (length rows)
                        (if (= (length rows) 1) "" "s"))))
      (goto-char (point-min))
      (special-mode)
      (pop-to-buffer (current-buffer)))))

(defconst +ghostty-mode-program (expand-file-name "~/.local/bin/ghostty-mode")
  "The script that swaps which of Ghostty and Emacs owns the super plane.")

;;;###autoload
(defun +ghostty/toggle-mode (&optional mode)
  "Flip which of Ghostty and Emacs owns the super plane, and say which won.
MODE, which a prefix argument reads, picks one outright instead of
flipping.  The chord that calls this is one neither plane claims, so it
arrives whichever of them is in force."
  (interactive
   (list (when current-prefix-arg
           (completing-read "Ghostty mode: " '("passthrough" "capture") nil t))))
  (unless (file-executable-p +ghostty-mode-program)
    (user-error "No ghostty-mode script at %s" +ghostty-mode-program))
  (with-temp-buffer
    (let* ((status (call-process +ghostty-mode-program nil t nil (or mode "toggle")))
           (output (string-trim (buffer-string))))
      (unless (zerop status)
        (user-error "ghostty-mode: %s" output))
      (message "Ghostty: %s" output))))

(provide '+tty-super)
;;; +tty-super.el ends here
