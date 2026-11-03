;;; test_evil_ghostel.el --- Tests for +evil-ghostel.el -*- lexical-binding: t; -*-

;;; Commentary:

;; Run with:
;;   emacs -Q --batch -l tests/test_evil_ghostel.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'cl-lib)
(require 'ert)

;; The addon loads against straight's builds of this Emacs.
(dolist (dir (file-expand-wildcards
              (expand-file-name
               (format "~/.config/emacs/.local/straight/build-%s/*"
                       emacs-version))))
  (add-to-list 'load-path dir))

(require 'evil)
(require 'ghostel)
(require 'evil-ghostel)

(load (expand-file-name "../.config/doom/lisp/+evil-ghostel.el"
                        (file-name-directory (or load-file-name buffer-file-name)))
      nil t)

(defmacro +evil-ghostel-test--with-terminal (agent &rest body)
  "Run BODY in a terminal buffer, an agent terminal when AGENT."
  (declare (indent 1))
  `(with-temp-buffer
     (setq-local evil-ghostel-mode t)
     (setq-local ghostel--term 'term)
     (setq-local ghostel--cursor-char-pos 1)
     (setq-local ghostel--process
                 (make-pipe-process :name "ghostel-test" :noquery t))
     (setq-local herdr-agent-terminal-mode (and ,agent t))
     (unwind-protect (progn ,@body)
       (delete-process ghostel--process))))

(ert-deftest +evil-ghostel-test-source-dispatch ()
  "An agent terminal takes the agent source, any other the shell source."
  (+evil-ghostel-test--with-terminal t
    (should (eq (+evil-ghostel--terminal-source) +evil-ghostel-agent-source)))
  (+evil-ghostel-test--with-terminal nil
    (should (eq (+evil-ghostel--terminal-source) +evil-ghostel-shell-source))))

(ert-deftest +evil-ghostel-test-input-follows-source ()
  "The terminal's source answers for its input."
  (cl-letf (((symbol-function '+evil-ghostel--agent-input)
             (lambda () '(:kind agent)))
            ((symbol-function '+evil-ghostel--shell-input)
             (lambda () '(:kind shell))))
    (+evil-ghostel-test--with-terminal t
      (should (eq (plist-get (+evil-ghostel--input) :kind) 'agent)))
    (+evil-ghostel-test--with-terminal nil
      (should (eq (plist-get (+evil-ghostel--input) :kind) 'shell)))))

(ert-deftest +evil-ghostel-test-send-per-source ()
  "A line break reaches an agent as Shift+Return and a shell as paste."
  (let (log)
    (cl-letf (((symbol-function 'ghostel--send-string)
               (lambda (string) (push (list :string string) log)))
              ((symbol-function 'ghostel--send-encoded)
               (lambda (key modifiers) (push (list :key key modifiers) log)))
              ((symbol-function 'ghostel--paste-text)
               (lambda (string) (push (list :paste string) log))))
      (funcall (+evil-ghostel-source-send +evil-ghostel-agent-source)
               '("ab\ncd"))
      (should (equal (nreverse log)
                     '((:string "ab") (:key "return" "shift") (:string "cd"))))
      (setq log nil)
      (funcall (+evil-ghostel-source-send +evil-ghostel-shell-source)
               '("ab\ncd"))
      (should (equal (nreverse log)
                     '((:string "ab") (:paste "\n") (:string "cd")))))))

(ert-deftest +evil-ghostel-test-push-resolves-source-at-send ()
  "A view sends through the source its terminal reports now."
  (let ((term (generate-new-buffer " *ghostel-test-term*"))
        calls)
    (unwind-protect
        (with-temp-buffer
          (setq-local +evil-ghostel--term term)
          (setq-local +evil-ghostel--synced "ab")
          (setq-local +evil-ghostel--cursor 1)
          (setq-local +evil-ghostel--beg (copy-marker 1))
          (setq-local +evil-ghostel--end (copy-marker 3))
          (insert "ab")
          (goto-char 2)
          (cl-letf (((symbol-function '+evil-ghostel--send-agent)
                     (lambda (_keys) (push :agent calls)))
                    ((symbol-function '+evil-ghostel--send-shell)
                     (lambda (_keys) (push :shell calls))))
            (with-current-buffer term
              (setq-local herdr-agent-terminal-mode t))
            (+evil-ghostel--push "ac")
            (with-current-buffer term
              (setq-local herdr-agent-terminal-mode nil))
            (setq +evil-ghostel--synced "ac")
            (+evil-ghostel--push "ad")
            (should (equal (nreverse calls) '(:agent :shell)))))
      (kill-buffer term))))

(ert-deftest +evil-ghostel-test-fit-ends-on-the-last-line ()
  "A fitted window's last row holds the buffer's last line."
  (with-temp-buffer
    (insert (mapconcat #'number-to-string (number-sequence 1 100) "\n"))
    (let ((window (selected-window)))
      (unwind-protect
          (progn
            (set-window-buffer window (current-buffer))
            (setq-local +evil-ghostel--kind 'agent)
            (+evil-ghostel--fit window)
            (should (= (count-lines (window-start window) (point-max))
                       (window-body-height window))))
        (set-window-buffer window "*scratch*")))))

(ert-deftest +evil-ghostel-test-pin-decision ()
  "A window that showed the end is pinned; one scrolled above is not."
  (with-temp-buffer
    (insert (mapconcat #'number-to-string (number-sequence 1 100) "\n"))
    (let ((window (selected-window)))
      (unwind-protect
          (progn
            (set-window-buffer window (current-buffer))
            (setq-local +evil-ghostel--kind 'agent)
            (+evil-ghostel--fit window)
            (should (+evil-ghostel--pin-p window))
            (set-window-start window (point-min))
            (should-not (+evil-ghostel--pin-p window)))
        (set-window-buffer window "*scratch*")))))

(ert-deftest +evil-ghostel-test-pin-follows-new-output ()
  "Rows appended while pinned keep the window ending on the new last line."
  (with-temp-buffer
    (insert (mapconcat #'number-to-string (number-sequence 1 100) "\n"))
    (let ((window (selected-window)))
      (unwind-protect
          (progn
            (set-window-buffer window (current-buffer))
            (setq-local +evil-ghostel--kind 'agent)
            (+evil-ghostel--fit window)
            (let ((pin (+evil-ghostel--pin-p window))
                  (start (window-start window)))
              (goto-char (point-max))
              (insert "\n101\n102\n103")
              (when pin
                (+evil-ghostel--fit window))
              (should (> (window-start window) start))
              (should (= (count-lines (window-start window) (point-max))
                         (window-body-height window)))))
        (set-window-buffer window "*scratch*")))))

(defvar +evil-ghostel-test--ran nil
  "Buffers `+evil-ghostel-test--send-escape' ran in.")

(defun +evil-ghostel-test--send-escape ()
  "Stand in for a command that only sends the terminal a key."
  (interactive)
  (push (current-buffer) +evil-ghostel-test--ran))

(ert-deftest +evil-ghostel-test-terminal-command-keeps-the-view ()
  "A key the terminal sends its program runs there, the view kept."
  (let ((term (generate-new-buffer " *ghostel-test-term*"))
        (+evil-ghostel-terminal-commands '(+evil-ghostel-test--send-escape))
        (+evil-ghostel-test--ran nil)
        left)
    (unwind-protect
        (progn
          (with-current-buffer term
            (use-local-map (let ((map (make-sparse-keymap)))
                             (define-key map [escape] #'+evil-ghostel-test--send-escape)
                             map)))
          (with-temp-buffer
            (insert "before\nab")
            (setq-local +evil-ghostel--term term)
            (setq-local +evil-ghostel--beg (copy-marker 8))
            (setq-local +evil-ghostel--end (copy-marker 10))
            (goto-char 3)
            (cl-letf (((symbol-function 'this-command-keys-vector)
                       (lambda () [escape]))
                      ((symbol-function '+evil-ghostel--leave)
                       (lambda (_window) (setq left t))))
              (+evil-ghostel-passthrough))
            (should (equal +evil-ghostel-test--ran (list term)))
            (should-not left)
            (should (= (point) 3))))
      (kill-buffer term))))

(ert-deftest +evil-ghostel-test-view-position-keeps-the-text ()
  "A terminal position lands on the same text in the view."
  (with-temp-buffer
    (insert "before\n❯ hello\nafter\n")
    (setq-local +evil-ghostel--beg (copy-marker 10))
    (setq-local +evil-ghostel--end (copy-marker 15))
    (let ((input '(:beg 10 :end 22 :cursor 2 :point 4)))
      (should (= (+evil-ghostel--view-position input 3) 3))
      (should (= (+evil-ghostel--view-position input 12) 14))
      (should (= (+evil-ghostel--view-position input 25) 18))
      (should (= (+evil-ghostel--view-position
                  (plist-put (copy-sequence input) :point nil) 12)
                 12)))))

(ert-deftest +evil-ghostel-test-agent-input-reports-point ()
  "An agent's input says where point stands in it, and nil outside."
  (with-temp-buffer
    (insert "──────────\n❯ ab cd\n──────────\n")
    (let* ((beg (save-excursion (goto-char (point-min)) (line-beginning-position 2)))
           (end (save-excursion (goto-char beg) (line-end-position))))
      (setq-local ghostel--cursor-char-pos (+ beg 4))
      (cl-letf (((symbol-function '+ghostel--agent-input-bounds)
                 (lambda () (cons beg end))))
        (goto-char (+ beg 6))
        (let ((input (+evil-ghostel--agent-input)))
          (should (equal (plist-get input :text) "ab cd"))
          (should (= (plist-get input :cursor) 2))
          (should (= (plist-get input :point) 4)))
        (goto-char (point-min))
        (should-not (plist-get (+evil-ghostel--agent-input) :point))))))

(ert-deftest +evil-ghostel-test-shell-input-reports-point ()
  "A shell's input says where point stands in it, and nil outside."
  (with-temp-buffer
    (insert "$ echo hi")
    (setq-local ghostel--cursor-char-pos (point-max))
    (cl-letf (((symbol-function 'ghostel-alt-screen-p) #'ignore)
              ((symbol-function 'ghostel--cursor-row-input-start) (lambda () 3))
              ((symbol-function '+evil-ghostel--shell-input-end)
               (lambda (_beg _cursor) (point-max))))
      (goto-char 5)
      (let ((input (+evil-ghostel--shell-input)))
        (should (equal (plist-get input :text) "echo hi"))
        (should (= (plist-get input :cursor) 7))
        (should (= (plist-get input :point) 2)))
      (goto-char 1)
      (should-not (plist-get (+evil-ghostel--shell-input) :point)))))

(provide 'test_evil_ghostel)
;;; test_evil_ghostel.el ends here
