;;; lisp/+tty-super.el -*- lexical-binding: t; -*-

(defconst +ghostty-mode-program (expand-file-name "~/.local/bin/ghostty-mode")
  "The script that swaps which of Ghostty and Emacs owns the super plane.")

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
