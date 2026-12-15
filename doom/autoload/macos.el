;;; autoload/macos.el -*- lexical-binding: t; -*-

;; `mac-option-modifier' maps every Option key at once, so Option-u composes here.
;;;###autoload
(defun +mac-dead-key (shown accent)
  "Insert ACCENT composed with the key typed after it.
SHOWN is the spacing form of ACCENT, prompted while reading that key.  A key
that does not compose is inserted after the bare accent."
  (interactive)
  (require 'ucs-normalize)
  (let* ((key (read-key (string shown)))
         (composed (and (characterp key)
                        (ucs-normalize-NFC-string
                         (concat (string key) (string accent))))))
    (if (and composed (= 1 (length composed)))
        (insert composed)
      (insert shown)
      (when key (setq unread-command-events (list key))))))

;;;###autoload
(defun +macos/lock-screen ()
  "Lock the screen, standing in for the Cmd-Ctrl-Q that Emacs now keeps."
  (interactive)
  (call-process "/usr/bin/python3" nil 0 nil "-c"
                "import ctypes; ctypes.CDLL('/System/Library/PrivateFrameworks/login.framework/Versions/Current/login').SACLockScreenImmediate()"))
