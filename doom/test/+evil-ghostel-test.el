;;; test/+evil-ghostel-test.el -*- lexical-binding: t; -*-

(require 'ert)
(require '+evil-ghostel)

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
