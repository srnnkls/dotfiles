;;; test_evil_ghostel.el --- Tests for +evil-ghostel.el -*- lexical-binding: t; -*-

;;; Commentary:

;; Run with:
;;   emacs -Q --batch -l tests/bootstrap.el -l tests/test_evil_ghostel.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'cl-lib)
(require 'ert)

(require 'evil)
(require 'ghostel)
(require 'evil-ghostel)

(load (expand-file-name "../doom/lisp/+evil-ghostel.el"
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

(ert-deftest +evil-ghostel-test-input-reads-what-the-terminal-shows ()
  "An agent terminal reads its box, a shell its prompt row, a dead one nothing."
  (cl-letf (((symbol-function 'ghostel-alt-screen-p) #'ignore)
            ((symbol-function 'ghostel--cursor-row-input-start) (lambda () 3))
            ((symbol-function '+evil-ghostel--shell-input-end)
             (lambda (_beg _cursor) (point-max))))
    (+evil-ghostel-test--with-terminal nil
      (insert "$ echo hi")
      (setq-local ghostel--cursor-char-pos (point-max))
      (should (equal (plist-get (+evil-ghostel--input) :text) "echo hi"))
      (delete-process ghostel--process)
      (should-not (+evil-ghostel--input)))
    (+evil-ghostel-test--with-terminal t
      (insert "──────────\n❯ ab cd\n──────────\n")
      (let* ((beg (save-excursion (goto-char (point-min)) (line-beginning-position 2)))
             (end (save-excursion (goto-char beg) (line-end-position))))
        (setq-local ghostel--cursor-char-pos (+ beg 4))
        (cl-letf (((symbol-function '+ghostel--agent-input-bounds)
                   (lambda () (cons beg end))))
          (should (equal (plist-get (+evil-ghostel--input) :text) "ab cd")))))))

(ert-deftest +evil-ghostel-test-send-per-source ()
  "A line break reaches an agent and a shell as paste."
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
                     '((:string "ab") (:paste "\n") (:string "cd"))))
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

(ert-deftest +evil-ghostel-test-zle-report-decodes-the-line ()
  "zsh's report unescapes backslash, newline and tab, and settles a sent line."
  (with-temp-buffer
    (setq-local +evil-ghostel--zle-pending "a\\b\nc\td")
    (+evil-ghostel--zle-report "a\\\\b\\nc\\td" "3")
    (should (equal +evil-ghostel--zle '("a\\b\nc\td" . 3)))
    (should (+evil-ghostel--zle-settled-p))
    (+evil-ghostel--zle-finish)
    (should-not +evil-ghostel--zle)))

(ert-deftest +evil-ghostel-test-push-sets-the-zle-line ()
  "A shell that reports its line gets the whole new line, not keys."
  (let ((term (generate-new-buffer " *ghostel-test-term*"))
        sent keys)
    (unwind-protect
        (with-temp-buffer
          (setq-local +evil-ghostel--term term)
          (setq-local +evil-ghostel--synced "ab\ncd")
          (setq-local +evil-ghostel--cursor 0)
          (setq-local +evil-ghostel--beg (copy-marker 1))
          (setq-local +evil-ghostel--end (copy-marker 6 t))
          (insert "ab cd")
          (goto-char 3)
          (with-current-buffer term
            (setq-local +evil-ghostel--zle '("ab\ncd" . 0)))
          (cl-letf (((symbol-function 'ghostel--send-string)
                     (lambda (string) (push string sent)))
                    ((symbol-function '+evil-ghostel--send-shell)
                     (lambda (k) (push k keys))))
            (+evil-ghostel--push "ab cd"))
          (should (equal sent '("\e[9001~2;5;ab cd")))
          (should-not keys)
          (with-current-buffer term
            (should (equal +evil-ghostel--zle-pending "ab cd"))
            (should-not (+evil-ghostel--zle-settled-p))))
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

(defconst +evil-ghostel-test-rows
  '("❯ alpha bravo charlie delta echo foxtrot golf hotel india juliet kilo lima mike november oscar papa quebec romeo"
    "  sierra tango uniform victor whiskey xray yankee zulu one two three four five six seven eight"
    "  second line"
    "  xyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy"
    "  yyyyyyyyyyyyyyyz end[Pasted text #1 +29 lines] tail ")
  "An agent's box at 118 columns, as Claude Code drew it.")

(ert-deftest +evil-ghostel-test-agent-text ()
  (should (equal (+evil-ghostel--agent-text +evil-ghostel-test-rows 118)
                 (concat "alpha bravo charlie delta echo foxtrot golf hotel india juliet kilo lima mike november oscar papa quebec romeo"
                         " sierra tango uniform victor whiskey xray yankee zulu one two three four five six seven eight"
                         "\nsecond line\nx" (make-string 130 ?y)
                         "z end[Pasted text #1 +29 lines] tail"))))

(ert-deftest +evil-ghostel-test-agent-offset ()
  (let ((text (+evil-ghostel--agent-text +evil-ghostel-test-rows 118)))
    (should (equal (substring text (+evil-ghostel--agent-offset +evil-ghostel-test-rows 118 1 2))
                   (substring text (string-search "sierra" text))))
    (should (= (+evil-ghostel--agent-offset +evil-ghostel-test-rows 118 0 2) 0))
    (should (= (+evil-ghostel--agent-offset +evil-ghostel-test-rows 118 4 99) (length text)))))

(ert-deftest +evil-ghostel-test-units ()
  (should (= (+evil-ghostel--units "ab[Pasted text #1 +29 lines]cd") 5))
  (should (= (+evil-ghostel--units "ab[Image #2]cd" 2) 2))
  (should (= (+evil-ghostel--units "ab[Image #2]cd" 12) 3)))

(ert-deftest +evil-ghostel-test-diff ()
  (should (equal (+evil-ghostel--diff "echo hello world" "echo bye world") '(5 10 "bye")))
  (should (equal (+evil-ghostel--diff "abc" "abc") '(3 3 "")))
  (should (equal (+evil-ghostel--diff "abc" "abXc") '(2 2 "X")))
  (should (equal (+evil-ghostel--diff "a[Image #1]b" "a[Imab") '(1 11 "[Ima"))))

(ert-deftest +evil-ghostel-test-wrap-draws-the-box-rows ()
  (with-temp-buffer
    (insert (+evil-ghostel--agent-text +evil-ghostel-test-rows 118))
    (setq +evil-ghostel--beg (copy-marker (point-min))
          +evil-ghostel--end (copy-marker (point-max) t)
          +evil-ghostel--width 118)
    (+evil-ghostel--wrap)
    (let ((shown (mapconcat (lambda (pos)
                              (let ((display (get-text-property pos 'display)))
                                (if (stringp display)
                                    display
                                  (buffer-substring-no-properties pos (1+ pos)))))
                            (number-sequence (point-min) (1- (point-max)))
                            "")))
      (should (equal (mapcar #'string-trim (split-string shown "\n"))
                     (mapcar (lambda (row) (string-trim (substring row 2)))
                             +evil-ghostel-test-rows))))))

(ert-deftest +evil-ghostel-test-wrap-prompts-only-the-first-row ()
  (with-temp-buffer
    (insert (+evil-ghostel--agent-text +evil-ghostel-test-rows 118))
    (setq +evil-ghostel--beg (copy-marker (point-min))
          +evil-ghostel--end (copy-marker (point-max) t)
          +evil-ghostel--width 118
          +evil-ghostel--kind 'agent)
    (+evil-ghostel--decorate)
    (let ((starts (list (point-min))))
      (dolist (pos (number-sequence (point-min) (1- (point-max))))
        (let ((display (get-text-property pos 'display)))
          (when (or (eq (char-after pos) ?\n)
                    (and (stringp display) (string-suffix-p "\n" display)))
            (push (1+ pos) starts))))
      (should (equal (mapcar (lambda (pos) (get-text-property pos 'line-prefix))
                             (nreverse starts))
                     '("❯ " "  " "  " "  " "  "))))))

(defun +evil-ghostel-test--prompt-row (typed)
  "Insert a shell row with TYPED input and a right prompt, marked as zsh marks them.
Return the position the input starts at."
  (insert (propertize " ~/dotfiles ❯ " 'ghostel-prompt t))
  (let ((beg (point)))
    (insert (propertize typed 'ghostel-input t)
            (make-string 20 ?\s)
            (propertize "srnnkls@gmb-006" 'ghostel-input t))
    beg))

(ert-deftest +evil-ghostel-test-shell-input-leaves-out-the-right-prompt ()
  (with-temp-buffer
    (let ((beg (+evil-ghostel-test--prompt-row "echo a  b")))
      (should (equal (buffer-substring-no-properties
                      beg (+evil-ghostel--shell-input-end beg (+ beg 9)))
                     "echo a  b"))))
  (with-temp-buffer
    (let ((beg (+evil-ghostel-test--prompt-row "")))
      (should (= (+evil-ghostel--shell-input-end beg beg) beg)))))

(ert-deftest +evil-ghostel-test-windows-include-view ()
  (let ((term (generate-new-buffer " *test-ghostel-term*"))
        (view (generate-new-buffer " *test-ghostel-view*")))
    (unwind-protect
        (progn
          (with-current-buffer term
            (setq major-mode 'ghostel-mode))
          (with-current-buffer view
            (setq +evil-ghostel--term term)
            (+evil-ghostel-view-mode 1))
          (cl-letf (((symbol-function 'ghostel--daemon-dummy-frame-p) #'ignore)
                    ((symbol-function 'walk-windows)
                     (lambda (fn &optional _minibuf _all-frames)
                       (funcall fn 'win-view)
                       (funcall fn 'win-term)))
                    ((symbol-function 'window-buffer)
                     (lambda (w) (if (eq w 'win-view) view term)))
                    ((symbol-function 'window-frame) #'identity))
            (should (equal (ghostel--windows term t) '(win-term win-view)))
            (should (equal (ghostel--windows nil t) '(win-term win-view)))))
      (kill-buffer view)
      (kill-buffer term))))

(ert-deftest +evil-ghostel-test-render-window-prefers-graphical-view ()
  (let ((term (generate-new-buffer " *test-ghostel-term*"))
        (view (generate-new-buffer " *test-ghostel-view*")))
    (unwind-protect
        (progn
          (with-current-buffer term
            (setq major-mode 'ghostel-mode))
          (with-current-buffer view
            (setq +evil-ghostel--term term)
            (+evil-ghostel-view-mode 1))
          (cl-letf (((symbol-function 'ghostel--daemon-dummy-frame-p) #'ignore)
                    ((symbol-function 'walk-windows)
                     (lambda (fn &optional _minibuf _all-frames)
                       (funcall fn 'win-phone)
                       (funcall fn 'win-gui)))
                    ((symbol-function 'window-buffer)
                     (lambda (w) (if (eq w 'win-gui) view term)))
                    ((symbol-function 'window-frame)
                     (lambda (w) (if (eq w 'win-gui) 'frame-gui 'frame-phone)))
                    ((symbol-function 'display-graphic-p)
                     (lambda (&optional f) (eq f 'frame-gui))))
            (should (eq (ghostel--get-render-window term) 'win-gui))))
      (kill-buffer view)
      (kill-buffer term))))

(ert-deftest +evil-ghostel-test-window-size-sees-selected-frame-view ()
  (let ((term (generate-new-buffer " *test-ghostel-term*"))
        (view (generate-new-buffer " *test-ghostel-view*")))
    (unwind-protect
        (progn
          (with-current-buffer term
            (setq major-mode 'ghostel-mode))
          (with-current-buffer view
            (setq +evil-ghostel--term term)
            (+evil-ghostel-view-mode 1))
          (cl-letf (((symbol-function 'ghostel--daemon-dummy-frame-p) #'ignore)
                    ((symbol-function 'walk-windows)
                     (lambda (fn &optional _minibuf _all-frames)
                       (funcall fn 'win-phone)
                       (funcall fn 'win-gui)))
                    ((symbol-function 'window-buffer)
                     (lambda (w) (if (eq w 'win-gui) view term)))
                    ((symbol-function 'window-frame)
                     (lambda (w) (if (eq w 'win-gui) 'frame-gui 'frame-phone)))
                    ((symbol-function 'selected-frame) (lambda () 'frame-gui)))
            (let ((window-adjust-process-window-size-function
                   (lambda (_proc windows)
                     (let ((on-selected
                            (cl-remove-if-not
                             (lambda (w) (eq (window-frame w) (selected-frame)))
                             windows)))
                       (if (memq 'win-gui (or on-selected windows))
                           '(153 . 94)
                         '(54 . 31))))))
              (with-current-buffer term
                (should (equal (ghostel-window-size) '(153 . 94)))))))
      (kill-buffer view)
      (kill-buffer term))))

(ert-deftest +evil-ghostel-test-fill-updates-width ()
  (let ((term (generate-new-buffer " *test-ghostel-term*")))
    (unwind-protect
        (with-temp-buffer
          (setq +evil-ghostel--term term
                +evil-ghostel--beg (make-marker)
                +evil-ghostel--end (make-marker)
                +evil-ghostel--width 54)
          (+evil-ghostel--fill '(:beg 1 :end 1 :width 153) "hi")
          (should (= +evil-ghostel--width 153)))
      (kill-buffer term))))

(ert-deftest +evil-ghostel-test-passthrough-meta-keys ()
  (let ((term (generate-new-buffer " *test-ghostel-term*"))
        (mode-map (make-sparse-keymap)))
    (evil-define-key* 'normal mode-map
                      (kbd "M-m") #'ignore
                      (kbd "M-e") #'ignore)
    (unwind-protect
        (progn
          (with-current-buffer term
            (use-local-map mode-map))
          (let ((map (+evil-ghostel--passthrough-map term 'normal)))
            (should (eq (lookup-key map (kbd "M-m")) #'+evil-ghostel-passthrough))
            (should (eq (lookup-key map [27 ?m]) #'+evil-ghostel-passthrough))
            (should (eq (lookup-key map (kbd "M-e")) #'+evil-ghostel-passthrough))
            (should (eq (lookup-key map [27 ?e]) #'+evil-ghostel-passthrough))
            (should-not (lookup-key map (kbd "M-x")))))
      (kill-buffer term))))

(ert-deftest +evil-ghostel-test-dnd-forwards-to-term ()
  (let ((term (generate-new-buffer " *test-ghostel-term*"))
        (view (generate-new-buffer " *test-ghostel-view*"))
        handled)
    (unwind-protect
        (progn
          (with-current-buffer view
            (setq +evil-ghostel--term term
                  +evil-ghostel--sent-at 999999)
            (+evil-ghostel--setup-dnd term)
            (+evil-ghostel-view-mode 1)
            (should (eq (cdr (assoc "^file:///" dnd-protocol-alist))
                        #'+evil-ghostel--dnd-handle-file))
            (cl-letf (((symbol-function 'ghostel--dnd-handle-file)
                       (lambda (uri action)
                         (setq handled (list (current-buffer) uri action))
                         'private)))
              (should (eq (+evil-ghostel--dnd-handle-file "file:///tmp/pic.png" 'private)
                          'private))
              (should (= +evil-ghostel--sent-at 0))
              (should (equal handled (list term "file:///tmp/pic.png" 'private))))))
      (kill-buffer view)
      (kill-buffer term))))

(ert-deftest +evil-ghostel-test-drop-event-forwards-to-term ()
  (let ((term (generate-new-buffer " *test-ghostel-term*"))
        (view (generate-new-buffer " *test-ghostel-view*"))
        sent)
    (unwind-protect
        (progn
          (with-current-buffer view
            (setq +evil-ghostel--term term
                  +evil-ghostel--sent-at 999999)
            (+evil-ghostel-view-mode 1)
            (should (eq (lookup-key +evil-ghostel-view-mode-map [drag-n-drop])
                        #'+evil-ghostel--drop))
            (cl-letf (((symbol-function 'ghostel--dnd-send-files)
                       (lambda (files)
                         (setq sent (list (current-buffer) files)))))
              (+evil-ghostel--drop
               '(drag-n-drop (nil 1 (0 . 0) 0) (file copy "/tmp/pic.png")))
              (should (= +evil-ghostel--sent-at 0))
              (should (equal sent (list term '("/tmp/pic.png")))))))
      (kill-buffer view)
      (kill-buffer term))))

(provide 'test_evil_ghostel)
;;; test_evil_ghostel.el ends here
