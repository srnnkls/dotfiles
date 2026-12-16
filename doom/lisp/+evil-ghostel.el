;;; lisp/+evil-ghostel.el -*- lexical-binding: t; -*-

(require 'evil)
(require 'evil-ghostel)

;;; Input: what the line editor holds, read off the screen

(defconst +evil-ghostel-atom-regexp
  "\\[\\(?:Pasted text #[0-9]+\\(?: \\+[0-9]+ lines\\)?\\|Image #[0-9]+\\)\\]"
  "A placeholder an agent's line editor moves over and deletes as one.")

(defun +evil-ghostel--atoms (string)
  "Return the (BEG . END) spans of the placeholders in STRING."
  (let ((start 0) atoms)
    (while (string-match +evil-ghostel-atom-regexp string start)
      (push (cons (match-beginning 0) (match-end 0)) atoms)
      (setq start (match-end 0)))
    (nreverse atoms)))

(defun +evil-ghostel--units (string &optional end)
  "Return how many keys move over STRING up to END.
A placeholder counts once."
  (let ((end (or end (length string))))
    (- end
       (seq-reduce (lambda (sum atom)
                     (if (<= (cdr atom) end)
                         (+ sum (- (cdr atom) (car atom) 1))
                       sum))
                   (+evil-ghostel--atoms string)
                   0))))

(defun +evil-ghostel--agent-text (rows width)
  "Return the input the box ROWS hold, as a string.
Each row carries two columns of prompt.  A row as long as WIDTH breaks
a word, one that leaves no room for the next row's first word wraps at
a space the box does not draw, and any other row ends a line, as does
one before a word too long for any row."
  (let ((lines (mapcar (lambda (row)
                         (string-trim-right
                          (if (> (length row) 2) (substring row 2) "")))
                       rows))
        (text ""))
    (while lines
      (let ((line (pop lines)))
        (setq text (concat text line))
        (when lines
          (let ((next-word (car (split-string (car lines) " "))))
            (setq text
                  (concat text
                          (cond ((>= (+ 2 (length line)) width) "")
                                ((and (< (+ 2 (length next-word)) width)
                                      (> (+ 2 (length line) 1 (length next-word)) width))
                                 " ")
                                (t "\n"))))))))
    text))

(defun +evil-ghostel--agent-offset (rows width row column)
  "Return the offset into the text of ROWS at ROW and COLUMN."
  (let ((line (string-trim-right (substring (nth row rows) (min 2 (length (nth row rows)))))))
    (+ (- (length (+evil-ghostel--agent-text (seq-take rows (1+ row)) width))
          (length line))
       (min (max 0 (- column 2)) (length line)))))

(defun +evil-ghostel--agent-input ()
  "Return the input of an agent's box around the terminal cursor, or nil.
Its :point is where point stands in the input, nil when outside it."
  (when-let* ((bounds (+ghostel--agent-input-bounds)))
    (let ((pos (point)))
      (save-excursion
        (let* ((beg (car bounds))
               (end (cdr bounds))
               (rows (split-string (buffer-substring-no-properties beg end) "\n"))
               (width (progn (goto-char beg)
                             (forward-line -1)
                             (- (- (line-end-position) (line-beginning-position)) 2)))
               (offset (lambda (at)
                         (goto-char at)
                         (+evil-ghostel--agent-offset
                          rows width
                          (- (line-number-at-pos at) (line-number-at-pos beg))
                          (- at (line-beginning-position))))))
          (list :kind 'agent
                :origin 'agent
                :beg beg
                :end end
                :width width
                :text (+evil-ghostel--agent-text rows width)
                :cursor (funcall offset ghostel--cursor-char-pos)
                :point (and (<= beg pos end) (funcall offset pos))))))))

(defun +evil-ghostel--shell-input-end (beg cursor)
  "Return where the input from BEG ends, the cursor at CURSOR, or nil.
A shell marking its input marks a right prompt drawn after it too, so
only the marked run starting at BEG is input; none there means the
input ends at the cursor, as an empty one after a marked prompt does.
A greyed suggestion past the cursor is not input either."
  (let ((eol (save-excursion (goto-char cursor) (line-end-position))))
    (cond ((get-text-property beg 'ghostel-input)
           (let ((end (next-single-property-change beg 'ghostel-input nil eol)))
             (if (and (< cursor end) (evil-ghostel--suggestion-p cursor end))
                 cursor
               end)))
          ((text-property-any beg eol 'ghostel-input t) cursor)
          ((and (> beg (point-min)) (get-text-property (1- beg) 'ghostel-prompt)) cursor)
          (t (evil-ghostel--input-end)))))

(defun +evil-ghostel--prompt-end (bol eol)
  "Return the position past the last prompt character from BOL to EOL, or nil."
  (let ((pos eol))
    (while (and (> pos bol) (not (get-text-property (1- pos) 'ghostel-prompt)))
      (setq pos (1- pos)))
    (and (> pos bol) pos)))

(defun +evil-ghostel--input-row-p ()
  "Non-nil when point's row can continue the input of the row above.
It is empty, starts with input, or is flagged a continuation; the flag
alone misses the second row of an input."
  (or (= (line-beginning-position) (line-end-position))
      (get-text-property (line-beginning-position) 'ghostel-input)
      (ghostel--prompt-continuation-p)))

(defun +evil-ghostel--row-prompt-end ()
  "Return the position past the prompt on point's row, or nil."
  (+evil-ghostel--prompt-end (line-beginning-position) (line-end-position)))

(defun +evil-ghostel--shell-rows (cursor)
  "Return the rows of the shell input around CURSOR as (START . EOL), or nil.
The first row is the prompt's, its START past the prompt; the others
continue it.  A row drawing a prompt of its own begins a new input, and
empty rows below the cursor's are the screen's, not the input's."
  (save-excursion
    (goto-char cursor)
    (let ((cursor-bol (line-beginning-position))
          start rows)
      (while (and (not (setq start (if (= (line-beginning-position) cursor-bol)
                                       (ghostel--cursor-row-input-start)
                                     (+evil-ghostel--row-prompt-end))))
                  (+evil-ghostel--input-row-p)
                  (zerop (forward-line -1))))
      (when start
        (push (cons start (line-end-position)) rows)
        (while (and (zerop (forward-line 1))
                    (< (line-end-position) (point-max))
                    (+evil-ghostel--input-row-p)
                    (not (+evil-ghostel--row-prompt-end)))
          (push (cons (line-beginning-position) (line-end-position)) rows))
        (while (and (cdr rows)
                    (> (caar rows) cursor-bol)
                    (= (caar rows) (cdar rows)))
          (pop rows))
        (nreverse rows)))))

(defun +evil-ghostel--row-input-end (start eol cursor)
  "Return where the input from START ends on its row up to EOL.
On the cursor's row that is past the cursor, short of a suggestion.
Blanks the line editor left when the row shrank are not input."
  (save-excursion
    (if (<= start cursor eol)
        (progn
          (goto-char (max cursor (or (+evil-ghostel--shell-input-end start cursor) cursor)))
          (skip-chars-backward " \t" cursor))
      (goto-char (if (get-text-property start 'ghostel-input)
                     (next-single-property-change start 'ghostel-input nil eol)
                   start))
      (skip-chars-backward " \t" start))
    (point)))

(defvar-local +evil-ghostel--zle nil
  "The line zsh edits as (TEXT . CURSOR), while it reports one.")

(defvar-local +evil-ghostel--zle-pending nil
  "A line sent to zsh that zsh has not reported back yet.")

(defun +evil-ghostel--zle-settled-p ()
  "Non-nil when zsh's report is its word on the line, no line in flight."
  (and +evil-ghostel--zle (not +evil-ghostel--zle-pending)))

(defun +evil-ghostel--zle-report (text cursor)
  "Take TEXT and CURSOR as the line zsh edits.
TEXT escapes backslash, newline and tab with a backslash."
  (let ((text (replace-regexp-in-string
               "\\\\\\(.\\)"
               (lambda (escape)
                 (pcase (aref escape 1) (?n "\n") (?t "\t") (char (string char))))
               text t t)))
    (when (equal text +evil-ghostel--zle-pending)
      (setq +evil-ghostel--zle-pending nil))
    (setq +evil-ghostel--zle (cons text (string-to-number cursor)))))

(defun +evil-ghostel--zle-finish ()
  "Forget zsh's line once zsh stops editing it."
  (setq +evil-ghostel--zle nil
        +evil-ghostel--zle-pending nil))

(dolist (cmd '(("+evil-ghostel-zle" +evil-ghostel--zle-report)
               ("+evil-ghostel-zle-finish" +evil-ghostel--zle-finish)))
  (add-to-list 'ghostel-eval-cmds cmd))

(defun +evil-ghostel--zle-set (text cursor)
  "Make TEXT zsh's line, its cursor at CURSOR, when zsh reports its line.
Return non-nil when zsh took it."
  (when +evil-ghostel--zle
    (ghostel--send-string (format "\e[9001~%d;%d;%s" cursor (length text) text))
    (setq +evil-ghostel--zle-pending text
          +evil-ghostel--zle (cons text cursor))))

(defun +evil-ghostel--shell-input ()
  "Return the input from a shell prompt down its continued rows, or nil.
Its :point is where point stands in the input, nil when outside it."
  (when-let* (((not (ghostel-alt-screen-p)))
              ((not ghostel--command-running))
              (cursor ghostel--cursor-char-pos)
              (rows (+evil-ghostel--shell-rows cursor)))
    (let* ((spans (mapcar (lambda (row)
                            (cons (car row)
                                  (+evil-ghostel--row-input-end (car row) (cdr row) cursor)))
                          rows))
           (seps (mapcar (lambda (row)
                           (if (get-text-property (cdr row) 'ghostel-wrap) "" "\n"))
                         rows))
           (offset (lambda (pos)
                     (let ((sum 0) (prev 0) found)
                       (cl-loop for (from . to) in spans
                                for sep in seps
                                until found
                                do (cond ((< pos from) (setq found (- sum prev)))
                                         ((<= pos to) (setq found (+ sum (- pos from))))
                                         (t (setq sum (+ sum (- to from) (length sep))
                                                  prev (length sep)))))
                       found)))
           (beg (car (car spans)))
           (end (cdr (car (last spans))))
           (text (if +evil-ghostel--zle
                     (car +evil-ghostel--zle)
                   (mapconcat #'identity
                              (cl-mapcar (lambda (span sep)
                                           (concat (buffer-substring-no-properties
                                                    (car span) (cdr span))
                                                   sep))
                                         spans (append (butlast seps) '("")))
                              ""))))
      (list :kind 'shell
            :origin 'shell
            :beg beg
            :end end
            :text text
            :cursor (min (length text) (if +evil-ghostel--zle
                                           (cdr +evil-ghostel--zle)
                                         (funcall offset cursor)))
            :point (and (<= beg (point) end)
                        (min (length text) (funcall offset (point))))))))

(cl-defstruct (+evil-ghostel-source
               (:constructor +evil-ghostel-source-create))
  "How one kind of terminal reports and takes its input.
DETECT is called in the terminal buffer and returns non-nil when this
source owns that terminal.  INPUT returns the input plist, or nil when
the terminal shows no input to edit.  SET, when given, takes the whole
input and cursor at once and returns non-nil when the terminal's
editor took them.  SEND takes the keys a change became otherwise,
typing them the way this terminal's editor reads them."
  detect
  input
  set
  send)

(defconst +evil-ghostel-agent-source
  (+evil-ghostel-source-create
   :detect (lambda () (bound-and-true-p herdr-agent-terminal-mode))
   :input #'+evil-ghostel--agent-input
   :send #'+evil-ghostel--send-agent)
  "The boxed input of an agent pane.")

(defconst +evil-ghostel-shell-source
  (+evil-ghostel-source-create
   :detect (lambda () t)
   :input #'+evil-ghostel--shell-input
   :set #'+evil-ghostel--zle-set
   :send #'+evil-ghostel--send-shell)
  "The input on a shell prompt's row, the source every terminal falls to.")

(defconst +evil-ghostel-sources
  (list +evil-ghostel-agent-source +evil-ghostel-shell-source)
  "Sources of terminal input, each asked in turn.")

(defun +evil-ghostel--terminal-source ()
  "Return the source owning this terminal's input, or nil."
  (seq-find (lambda (source) (funcall (+evil-ghostel-source-detect source)))
            +evil-ghostel-sources))

(defun +evil-ghostel--input ()
  "Return the input the terminal cursor is in, or nil."
  (when (and (bound-and-true-p evil-ghostel-mode)
             ghostel--term
             ghostel--process
             (process-live-p ghostel--process)
             ghostel--cursor-char-pos)
    (when-let* ((source (+evil-ghostel--terminal-source)))
      (funcall (+evil-ghostel-source-input source)))))

;;; Sync: one diff per command

(defun +evil-ghostel--diff (old new)
  "Return (START END TEXT): replace OLD's START to END with TEXT to get NEW.
The span grows to whole placeholders, which go as one."
  (let* ((max (min (length old) (length new)))
         (start (or (seq-find (lambda (i) (/= (aref old i) (aref new i)))
                              (number-sequence 0 (1- max)))
                    max))
         (suffix (let ((n 0))
                   (while (and (< n (- (length old) start))
                               (< n (- (length new) start))
                               (= (aref old (- (length old) n 1))
                                  (aref new (- (length new) n 1))))
                     (setq n (1+ n)))
                   n))
         (end (- (length old) suffix)))
    (dolist (atom (+evil-ghostel--atoms old))
      (when (and (< (car atom) start) (< start (cdr atom)))
        (setq start (car atom)))
      (when (and (< (car atom) end) (< end (cdr atom)))
        (setq end (cdr atom))))
    (list start end (substring new start (+ (length new) (- end (length old)))))))

(defun +evil-ghostel--keys (from to)
  "Return the arrows that move the cursor from unit FROM to unit TO."
  (make-list (abs (- to from)) (if (> to from) 'right 'left)))

(defun +evil-ghostel--send (keys newline)
  "Send KEYS to the terminal, a line break as NEWLINE does.
A key is a symbol naming it, or a string of text to type."
  (dolist (key keys)
    (cond ((symbolp key)
           (ghostel--send-encoded (symbol-name key) ""))
          ((not (string-search "\n" key))
           (ghostel--send-string key))
          (t
           (let ((lines (split-string key "\n")))
             (ghostel--send-string (pop lines))
             (dolist (line lines)
               (funcall newline)
               (ghostel--send-string line)))))))

(defun +evil-ghostel--send-agent (keys)
  "Send KEYS to an agent's editor, a line break pasted."
  (+evil-ghostel--send keys (lambda () (ghostel--paste-text "\n"))))

(defun +evil-ghostel--send-shell (keys)
  "Send KEYS to a shell's line editor, a line break pasted."
  (+evil-ghostel--send keys (lambda () (ghostel--paste-text "\n"))))

;;; The view

(defvar-local +evil-ghostel-view nil
  "The view buffer standing in for this terminal while it is edited.")

(defvar-local +evil-ghostel--term nil
  "The terminal buffer this view edits.")

(defvar-local +evil-ghostel--kind nil
  "The kind of input this view edits, `shell' or `agent'.")

(defvar-local +evil-ghostel--beg nil
  "Marker at the start of the input in this view.")

(defvar-local +evil-ghostel--end nil
  "Marker at the end of the input in this view.")

(defvar-local +evil-ghostel--synced nil
  "The input as the terminal last got it.")

(defvar-local +evil-ghostel--cursor nil
  "Where the terminal's cursor stands in `+evil-ghostel--synced', in units.")

(defvar-local +evil-ghostel--history nil
  "Inputs before each command's change, newest first.")

(defvar-local +evil-ghostel--future nil
  "Inputs undone, newest first.")

(defvar-local +evil-ghostel--merge nil
  "Non-nil when the next change the terminal reports joins the last step.")

(defvar-local +evil-ghostel--sent-at 0
  "When this view last sent the terminal keys.")

(defvar-local +evil-ghostel--width nil
  "How wide the agent's box draws a row, its prompt included.")

(defvar-local +evil-ghostel--origin nil
  "Where in the terminal the input this view edits begins.")

(defvar-local +evil-ghostel--dedicated nil
  "The window's dedication before the view took it.")

(defvar +evil-ghostel--leaving nil
  "Non-nil while the view hands its terminal back for insert state.")

(defvar-keymap +evil-ghostel-view-mode-map
  :doc "Keymap of `+evil-ghostel-view-mode'.")

(define-minor-mode +evil-ghostel-view-mode
  "Edit a terminal's input as text."
  :keymap +evil-ghostel-view-mode-map)

(defun +evil-ghostel--text ()
  "Return the input in this view."
  (buffer-substring-no-properties +evil-ghostel--beg +evil-ghostel--end))

(defun +evil-ghostel--atom-guard (beg end)
  "Refuse a change from BEG to END that cuts into a placeholder.
A line editor only deletes one whole."
  (let ((input (marker-position +evil-ghostel--beg)))
    (dolist (atom (+evil-ghostel--atoms (+evil-ghostel--text)))
      (let ((a (+ input (car atom)))
            (b (+ input (cdr atom))))
        (when (or (< a beg b) (< a end b))
          (user-error "A placeholder goes whole or not at all"))))))

(defun +evil-ghostel--guard-atoms ()
  "Guard the placeholders in this view's input against cuts."
  (let ((inhibit-read-only t)
        (inhibit-modification-hooks t)
        (beg (marker-position +evil-ghostel--beg))
        (guard (list #'+evil-ghostel--atom-guard)))
    (remove-text-properties beg +evil-ghostel--end
                            '(modification-hooks nil insert-in-front-hooks nil))
    (dolist (atom (+evil-ghostel--atoms (+evil-ghostel--text)))
      (add-text-properties (+ beg (car atom)) (+ beg (cdr atom))
                           (list 'modification-hooks guard
                                 'insert-in-front-hooks guard)))))

(defun +evil-ghostel--recreates-atom-p (old new)
  "Return non-nil when turning OLD into NEW would type a placeholder."
  (string-match-p +evil-ghostel-atom-regexp (nth 2 (+evil-ghostel--diff old new))))

(defun +evil-ghostel--decorate ()
  "Draw an agent's prompt and indent in front of the input's lines."
  (+evil-ghostel--guard-atoms)
  (when (eq +evil-ghostel--kind 'agent)
    (let ((inhibit-read-only t)
          (inhibit-modification-hooks t))
      (save-excursion
        (goto-char +evil-ghostel--beg)
        (let ((first t))
          (while (progn
                   (put-text-property (line-beginning-position)
                                      (min (1+ (line-end-position)) (point-max))
                                      'line-prefix (if first "❯ " "  "))
                   (setq first nil)
                   (and (zerop (forward-line 1))
                        (<= (point) +evil-ghostel--end)))))
        (+evil-ghostel--wrap)))))

(defun +evil-ghostel--wrap ()
  "Break the input's long lines where the agent's box would.
The breaks are drawn, not text: the view truncates rows as the
terminal does, and a word that does not fit starts the next row.  A
drawn newline starts a screen line of its own, which shows the
`line-prefix' of the text after it."
  (let ((room (- (or +evil-ghostel--width (window-body-width)) 2)))
    (remove-text-properties +evil-ghostel--beg +evil-ghostel--end '(display nil))
    (goto-char +evil-ghostel--beg)
    (while (< (point) +evil-ghostel--end)
      (let ((row (point))
            (eol (min (line-end-position) +evil-ghostel--end)))
        (if (<= (- eol row) room)
            (goto-char (min (1+ eol) +evil-ghostel--end))
          (let* ((limit (+ row room))
                 (space (save-excursion
                          (goto-char limit)
                          (and (search-backward " " row t) (point)))))
            (if (and space (> space row))
                (progn (put-text-property space (1+ space) 'display "\n")
                       (goto-char (1+ space)))
              (put-text-property (1- limit) limit 'display
                                 (concat (buffer-substring-no-properties (1- limit) limit)
                                         "\n"))
              (goto-char limit))
            (put-text-property (point) (min (1+ eol) +evil-ghostel--end)
                               'line-prefix "  ")))))))

(defun +evil-ghostel--insert-terminal (from to)
  "Insert the terminal's text FROM to TO, read-only."
  (let ((start (point)))
    (insert-buffer-substring +evil-ghostel--term from to)
    (add-text-properties start (point) '(read-only t rear-nonsticky t))))

(defun +evil-ghostel--fill (input text)
  "Fill this view with the terminal, holding TEXT where INPUT is.
Undo goes off again first: `evil-with-undo' turns it on and, when its
command leaves for the terminal, turns it back off there instead."
  (buffer-disable-undo)
  (let ((inhibit-read-only t)
        (inhibit-modification-hooks t)
        (end-of-term (with-current-buffer +evil-ghostel--term (point-max))))
    (erase-buffer)
    (+evil-ghostel--insert-terminal 1 (plist-get input :beg))
    (set-marker +evil-ghostel--beg (point))
    (insert text)
    (let ((end (point)))
      (+evil-ghostel--insert-terminal (plist-get input :end) end-of-term)
      (set-marker +evil-ghostel--end end))
    (when-let* ((width (plist-get input :width)))
      (setq +evil-ghostel--width width))
    (+evil-ghostel--decorate)))

(defun +evil-ghostel--sync ()
  "Send the terminal this view's input as one diff, cursor at point."
  (let ((text (+evil-ghostel--text)))
    (when (+evil-ghostel--recreates-atom-p +evil-ghostel--synced text)
      (+evil-ghostel--replace +evil-ghostel--synced)
      (user-error "A placeholder cannot be typed back"))
    (setq +evil-ghostel--merge nil)
    (+evil-ghostel--remember text)
    (+evil-ghostel--push text)))

(defun +evil-ghostel--remember (text)
  "Make the change from the synced input to TEXT one step of undo."
  (unless (equal text +evil-ghostel--synced)
    (unless (or +evil-ghostel--merge
                (equal (car +evil-ghostel--history) +evil-ghostel--synced))
      (push +evil-ghostel--synced +evil-ghostel--history))
    (setq +evil-ghostel--future nil)))

(defun +evil-ghostel--edit-keys (old new cursor target)
  "Return the keys turning OLD into NEW, the cursor from unit CURSOR to TARGET."
  (let (keys)
    (unless (equal new old)
      (pcase-let* ((`(,start ,end ,text) (+evil-ghostel--diff old new))
                   (at (+evil-ghostel--units old start)))
        (setq keys (append (+evil-ghostel--keys cursor at)
                           (make-list (- (+evil-ghostel--units old end) at) 'delete)
                           (and (> (length text) 0) (list text)))
              cursor (+ at (+evil-ghostel--units text)))))
    (append keys (+evil-ghostel--keys cursor target))))

(defun +evil-ghostel--push (text)
  "Make the terminal's input TEXT, its cursor at point.
The terminal takes the whole input at once where its source can set it,
else the keys of the change."
  (let* ((target (+evil-ghostel--units
                  text (min (length text) (max 0 (- (point) +evil-ghostel--beg)))))
         (keys (+evil-ghostel--edit-keys +evil-ghostel--synced text
                                         +evil-ghostel--cursor target)))
    (setq +evil-ghostel--synced text
          +evil-ghostel--cursor target)
    (when keys
      (setq +evil-ghostel--sent-at (float-time))
      (with-current-buffer +evil-ghostel--term
        (let* ((source (+evil-ghostel--terminal-source))
               (set (+evil-ghostel-source-set source)))
          (unless (and set (funcall set text target))
            (funcall (+evil-ghostel-source-send source) keys)))))))

(defun +evil-ghostel--post-command-h ()
  "Send the terminal what this command changed."
  (when (and +evil-ghostel-view-mode
             (eq (window-buffer (selected-window)) (current-buffer))
             (buffer-live-p +evil-ghostel--term)
             (not (evil-visual-state-p)))
    (+evil-ghostel--sync)
    (+evil-ghostel--decorate)))

(defun +evil-ghostel--replace (text)
  "Replace this view's input with TEXT, point where they first differ."
  (let ((start (car (+evil-ghostel--diff (+evil-ghostel--text) text)))
        (inhibit-read-only t)
        (inhibit-modification-hooks t))
    (save-excursion
      (goto-char +evil-ghostel--beg)
      (delete-region +evil-ghostel--beg +evil-ghostel--end)
      (insert text)
      (set-marker +evil-ghostel--end (point)))
    (goto-char (min (+ +evil-ghostel--beg start) +evil-ghostel--end))
    (+evil-ghostel--decorate)
    (+evil-ghostel--push text)))

(defun +evil-ghostel-undo (count)
  "Undo COUNT changes to the input."
  (interactive "p")
  (dotimes (_ count)
    (if-let* ((text (car +evil-ghostel--history)))
        (progn (when (+evil-ghostel--recreates-atom-p (+evil-ghostel--text) text)
                 (user-error "Undo would type back a placeholder"))
               (pop +evil-ghostel--history)
               (push (+evil-ghostel--text) +evil-ghostel--future)
               (+evil-ghostel--replace text))
      (user-error "No further undo information"))))

(defun +evil-ghostel-redo (count)
  "Redo COUNT undone changes to the input."
  (interactive "p")
  (dotimes (_ count)
    (if-let* ((text (car +evil-ghostel--future)))
        (progn (when (+evil-ghostel--recreates-atom-p (+evil-ghostel--text) text)
                 (user-error "Redo would type back a placeholder"))
               (pop +evil-ghostel--future)
               (push (+evil-ghostel--text) +evil-ghostel--history)
               (+evil-ghostel--replace text))
      (user-error "No further redo information"))))

(defun +evil-ghostel--term-position (pos)
  "Return where POS in this view lies in its terminal.
Text before the input is the terminal's own, text after it is shifted
by the input's length, and a spot inside the input is the terminal's
cursor."
  (cond ((< pos +evil-ghostel--beg) pos)
        ((> pos +evil-ghostel--end)
         (+ (with-current-buffer +evil-ghostel--term
              (plist-get (+evil-ghostel--input) :end))
            (- pos +evil-ghostel--end)))
        (t (buffer-local-value 'ghostel--cursor-char-pos +evil-ghostel--term))))

(defun +evil-ghostel--view-position (input pos)
  "Return where POS in the terminal lies in this view, filled from INPUT.
Text before the input is the terminal's own, text after it is shifted
by the input's length, and a spot inside the input keeps its place in
the input's text, point's own or else the cursor's."
  (cond ((< pos (plist-get input :beg)) pos)
        ((> pos (plist-get input :end))
         (min (point-max) (+ +evil-ghostel--end (- pos (plist-get input :end)))))
        (t (min +evil-ghostel--end
                (+ +evil-ghostel--beg (or (plist-get input :point)
                                          (plist-get input :cursor)))))))

(defvar +evil-ghostel-view-commands '(herdr-message-send-here)
  "Terminal commands that run in the view, anchored at its point.
What they ask of the buffer they run in is answered for the terminal,
at the same text.")

(defvar +evil-ghostel-terminal-commands '(+ghostel/escape-to-terminal)
  "Terminal commands that only send the program keys.
They run in the terminal while the view keeps the window and point.")

(defvar +evil-ghostel--source nil
  "The terminal, point and mark a view command speaks for, or nil.")

(defun +evil-ghostel--view-source ()
  "Return the terminal, point and mark this view speaks for, or nil.
The mark is there only while a selection is."
  (when +evil-ghostel--term
    (list +evil-ghostel--term
          (+evil-ghostel--term-position (point))
          (and (or (evil-visual-state-p) (use-region-p))
               (+evil-ghostel--term-position (mark))))))

(defun +evil-ghostel-passthrough ()
  "Run in the terminal what this key does in its normal or visual state.
The window goes back to the terminal first, with point and a selection
carried over, so the command finds it as it always does.  A command of
`+evil-ghostel-view-commands' stays in the view instead, and one of
`+evil-ghostel-terminal-commands' runs in the terminal without the
window."
  (interactive)
  (let* ((keys (this-command-keys-vector))
         (window (selected-window))
         (source (+evil-ghostel--view-source))
         (term (nth 0 source))
         (point (nth 1 source))
         (mark (nth 2 source))
         (type (and (evil-visual-state-p) (evil-visual-type)))
         (command (with-current-buffer term (key-binding keys t))))
    (cond ((memq command +evil-ghostel-view-commands)
           (let ((+evil-ghostel--source source))
             (setq this-command command)
             (call-interactively command nil keys)))
          ((memq command +evil-ghostel-terminal-commands)
           (setq this-command command)
           (with-current-buffer term
             (call-interactively command nil keys)))
          (t (+evil-ghostel--hand-over keys window term point type mark)))))

(defun +evil-ghostel--hand-over (keys window term point type mark)
  "Run KEYS in TERM, given back WINDOW, at POINT with a TYPE selection to MARK."
  (when type
    (evil-exit-visual-state))
  (+evil-ghostel--leave window)
  (with-current-buffer term
    (goto-char point)
    (set-window-point window point)
    (when type
      (evil-visual-make-selection mark point type))
    (when-let* ((command (key-binding keys t))
                ((commandp command)))
      (setq this-command command)
      (call-interactively command nil keys))))

(defun +evil-ghostel--buffer-target-a (fn buffer)
  "Answer for the terminal a view BUFFER stands in for."
  (funcall fn (or (buffer-local-value '+evil-ghostel--term buffer) buffer)))

(defun +evil-ghostel--context-a (fn &rest args)
  "Take a view command's context from its terminal, at the same text.
A command reaching the view by a key of its own, not through
`+evil-ghostel-passthrough', speaks for the terminal as well."
  (if-let* ((source (or +evil-ghostel--source (+evil-ghostel--view-source))))
      (pcase-let ((`(,term ,point ,mark) source))
        (with-current-buffer term
          (save-mark-and-excursion
            (goto-char point)
            (let ((transient-mark-mode t))
              (when mark
                (set-mark mark)
                (setq mark-active t))
              (apply fn args)))))
    (apply fn args)))

(with-eval-after-load 'herdr-agent
  (advice-add 'herdr-agent-buffer-target :around #'+evil-ghostel--buffer-target-a)
  (advice-add 'herdr-message--context :around #'+evil-ghostel--context-a))

(defun +evil-ghostel--app-wheel-p ()
  "Non-nil when the wheel belongs to the app on the terminal's alternate screen.
Such an app tracks the mouse and scrolls its own screen, which holds no
scrollback for Emacs to scroll."
  (and (not (ghostel--terminal-input-mode-p))
       (ghostel-alt-screen-p)
       (ghostel--mouse-tracking-p ghostel--term)))

(defun +evil-ghostel--app-wheel-a (fn event button)
  "Forward EVENT as BUTTON to an alternate-screen app in normal state too."
  (if (+evil-ghostel--app-wheel-p)
      (let ((ghostel--input-mode 'semi-char))
        (funcall fn event button))
    (funcall fn event button)))

(advice-add 'ghostel--forward-scroll-event :around #'+evil-ghostel--app-wheel-a
            '((depth . -95)))

(defun +evil-ghostel-wheel (event)
  "Scroll with EVENT as the terminal does, else scroll this view.
In normal state a terminal gives its wheel to whatever scrolls past its
screen, herdr's history or an alternate-screen app, and the window goes
back to the terminal, whose screen that scrolls.  A shell's scrollback
is in the view."
  (interactive "e")
  (let ((term +evil-ghostel--term)
        (window (selected-window)))
    (if (with-current-buffer term
          (or (+evil-ghostel--app-wheel-p)
              (and (not (ghostel--terminal-input-mode-p))
                   (fboundp 'herdr--scroll-history-p)
                   (herdr--scroll-history-p))))
        (progn
          (+evil-ghostel--leave window)
          (with-current-buffer term
            (ghostel--forward-scroll-event
             event (if (memq (event-basic-type event) '(wheel-up mouse-4)) 4 5))))
      (let ((command (let ((+evil-ghostel-view-mode nil))
                       (key-binding
                        (vector (event-convert-list
                                 (append (cl-set-difference (event-modifiers event)
                                                            '(double triple))
                                         (list (event-basic-type event)))))
                        t))))
        (when (commandp command)
          (setq this-command command)
          (call-interactively command nil (this-command-keys-vector)))))))

(dolist (event '([wheel-up] [wheel-down] [mouse-4] [mouse-5]))
  (define-key +evil-ghostel-view-mode-map event #'+evil-ghostel-wheel))

(defvar dnd-protocol-alist)
(defvar yank-media-preferred-types)
(declare-function dnd-open-local-file "dnd" (uri action))
(declare-function yank-media-handler "yank-media" (types handler))

(defun +evil-ghostel--prepare-drop ()
  "Clear view state that would ignore or overwrite a terminal drop."
  (when (evil-visual-state-p)
    (evil-exit-visual-state))
  (setq +evil-ghostel--sent-at 0))

(defun +evil-ghostel--dnd-handle-file (uri action)
  "Forward a file drop of URI with ACTION from this view to its terminal."
  (if (and (bound-and-true-p +evil-ghostel-view-mode)
           (buffer-live-p +evil-ghostel--term))
      (let ((term +evil-ghostel--term))
        (+evil-ghostel--prepare-drop)
        (with-current-buffer term
          (ghostel--dnd-handle-file uri action)))
    (dnd-open-local-file uri action)))

(defun +evil-ghostel--yank-media-data (mimetype data)
  "Forward clipboard DATA of MIMETYPE from this view to its terminal."
  (unless (and (bound-and-true-p +evil-ghostel-view-mode)
               (buffer-live-p +evil-ghostel--term))
    (user-error "View has no live terminal"))
  (let ((term +evil-ghostel--term))
    (+evil-ghostel--prepare-drop)
    (with-current-buffer term
      (ghostel--yank-media-data mimetype data))))

(defun +evil-ghostel--drop (event)
  "Forward a drag-and-drop EVENT on a view to its terminal."
  (interactive "e")
  (let* ((window (posn-window (nth 1 event)))
         (buf (if (windowp window) (window-buffer window) (current-buffer))))
    (if-let* (((buffer-live-p buf))
              ((buffer-local-value '+evil-ghostel-view-mode buf))
              (term (buffer-local-value '+evil-ghostel--term buf))
              ((buffer-live-p term)))
        (let ((arg (nth 2 event)))
          (when (and arg (not (eq arg 'lambda)))
            (with-current-buffer buf
              (+evil-ghostel--prepare-drop))
            (let ((type (car arg))
                  (objects (cddr arg)))
              (with-current-buffer term
                (if (eq type 'file)
                    (ghostel--dnd-send-files objects)
                  (ghostel-paste-string (mapconcat #'identity objects "\n")))))))
      (ghostel--drop event))))

(defun +evil-ghostel--setup-dnd (term)
  "Set up drag-and-drop and media paste in this view for TERM."
  (setq-local dnd-protocol-alist
              (append '(("^file:///" . +evil-ghostel--dnd-handle-file)
                        ("^file://"  . +evil-ghostel--dnd-handle-file)
                        ("^file:"    . +evil-ghostel--dnd-handle-file))
                      (default-value 'dnd-protocol-alist)))
  (when (fboundp 'yank-media-handler)
    (yank-media-handler '("image/.*" application/pdf)
                        #'+evil-ghostel--yank-media-data))
  (when (boundp 'yank-media-preferred-types)
    (setq-local yank-media-preferred-types
                (buffer-local-value 'yank-media-preferred-types term))))

(dolist (key '([drag-n-drop]
               [mode-line drag-n-drop]
               [header-line drag-n-drop]
               [left-fringe drag-n-drop]
               [right-fringe drag-n-drop]))
  (define-key +evil-ghostel-view-mode-map key #'+evil-ghostel--drop))

(defun +evil-ghostel--collect-keys (map prefix)
  "Return the keys under PREFIX that MAP binds to commands of its own.
Remaps and evil's motions and operators stay with the view, which edits
the input itself."
  (let (keys)
    (map-keymap
     (lambda (event binding)
       (let ((key (vconcat prefix (vector event))))
         (cond ((eq event 'remap))
               ((keymapp binding)
                (setq keys (append (+evil-ghostel--collect-keys binding key) keys)))
               ((and (commandp binding)
                     (not (and (symbolp binding)
                               (evil-get-command-properties binding))))
                (push key keys)))))
     map)
    keys))

(defun +evil-ghostel--passthrough-map (term state)
  "Return a keymap handing TERM's own STATE keys to TERM."
  (let ((map (make-sparse-keymap)))
    (with-current-buffer term
      (dolist (mode-map (cons (current-local-map) (current-minor-mode-maps)))
        (when-let* (((keymapp mode-map))
                    (aux (evil-get-auxiliary-keymap mode-map state)))
          (dolist (key (+evil-ghostel--collect-keys aux []))
            (define-key map key #'+evil-ghostel-passthrough)))))
    map))

(defun +evil-ghostel--on-line-of (pos)
  "Return non-nil when point is on the line POS is on."
  (= (line-beginning-position)
     (save-excursion (goto-char pos) (line-beginning-position))))

(evil-define-motion +evil-ghostel-beginning-of-line ()
  "Move to the start of the input on its first line, else of the line."
  :type exclusive
  (if (+evil-ghostel--on-line-of +evil-ghostel--beg)
      (goto-char +evil-ghostel--beg)
    (evil-beginning-of-line)))

(evil-define-motion +evil-ghostel-first-non-blank ()
  "Move to the first non-blank of the input on its first line."
  :type exclusive
  (if (+evil-ghostel--on-line-of +evil-ghostel--beg)
      (progn (goto-char +evil-ghostel--beg)
             (skip-chars-forward " \t" +evil-ghostel--end))
    (evil-first-non-blank)))

(evil-define-motion +evil-ghostel-end-of-line (count)
  "Move to the end of the input on its last line, else of the line."
  :type inclusive
  (if (+evil-ghostel--on-line-of +evil-ghostel--end)
      (goto-char (max +evil-ghostel--beg (1- +evil-ghostel--end)))
    (evil-end-of-line count)))

(evil-define-key* '(normal visual operator motion) +evil-ghostel-view-mode-map
  [remap evil-beginning-of-line] #'+evil-ghostel-beginning-of-line
  [remap evil-first-non-blank] #'+evil-ghostel-first-non-blank
  [remap evil-end-of-line] #'+evil-ghostel-end-of-line)

(evil-define-key* 'normal +evil-ghostel-view-mode-map
  [remap evil-undo] #'+evil-ghostel-undo
  [remap evil-redo] #'+evil-ghostel-redo
  [remap undo-fu-only-undo] #'+evil-ghostel-undo
  [remap undo-fu-only-redo] #'+evil-ghostel-redo)

(defun +evil-ghostel--view-for (term)
  "Return TERM's view buffer, made if need be."
  (or (and (buffer-live-p (buffer-local-value '+evil-ghostel-view term))
           (buffer-local-value '+evil-ghostel-view term))
      (let ((view (get-buffer-create (format " *evil-ghostel: %s*" (buffer-name term)))))
        (with-current-buffer view
          (setq +evil-ghostel--term term
                +evil-ghostel--beg (make-marker)
                +evil-ghostel--end (make-marker))
          (set-marker-insertion-type +evil-ghostel--end t)
          (buffer-disable-undo)
          (setq-local truncate-lines t
                      filter-buffer-substring-function #'ghostel--filter-buffer-substring)
          (+evil-ghostel--setup-dnd term)
          (+evil-ghostel-view-mode 1)
          (evil-local-mode 1)
          (add-hook 'post-command-hook #'+evil-ghostel--post-command-h nil t)
          (add-hook 'evil-insert-state-entry-hook #'+evil-ghostel--insert-h nil t))
        (with-current-buffer term
          (setq +evil-ghostel-view view)
          (add-hook 'kill-buffer-hook #'+evil-ghostel--kill-view-h nil t))
        view)))

(defun +evil-ghostel--kill-view-h ()
  "Kill this terminal's view with it."
  (when (buffer-live-p +evil-ghostel-view)
    (kill-buffer +evil-ghostel-view)))

(defun +evil-ghostel--fit-start (window)
  "Return the start showing the screen's bottom in WINDOW, or nil.
A graphical window takes the terminal's pixel anchor, its top row partly
scrolled off alike; a text frame measures rows."
  (if-let* (((display-graphic-p (window-frame window)))
            (anchor (ghostel--pixel-anchor window (point-max))))
      (car anchor)
    (save-excursion
      (goto-char (point-max))
      (when (and (bolp) (not (bobp)))
        (backward-char))
      (vertical-motion (- 1 (window-body-height window)) window)
      (point))))

(defun +evil-ghostel--pin-p (window)
  "Non-nil when WINDOW is at or past the screen's bottom before a refill.
Such a window stays pinned; one scrolled above the screen keeps its
place, so moving off the bottom is not undone."
  (let ((start (+evil-ghostel--fit-start window)))
    (and start (>= (window-start window) start))))

(defun +evil-ghostel--fit (window)
  "Keep an agent's screen bottom on WINDOW's last line, as the terminal does.
The screen fills the window, and an input wrapping one line more than
the box did would push its last rows out.  A graphical window takes the
terminal's pixel anchor, its top row partly scrolled off alike."
  (when (eq +evil-ghostel--kind 'agent)
    (if-let* (((display-graphic-p (window-frame window)))
              (anchor (ghostel--pixel-anchor window (point-max))))
        (progn (set-window-start window (car anchor) t)
               (ghostel--set-window-vscroll window (nth 1 anchor) t t))
      (set-window-start window (+evil-ghostel--fit-start window) t))))

(defun +evil-ghostel--swap (window to)
  "Show TO in WINDOW, keeping its start and dedication."
  (let ((start (window-start window))
        (dedicated (window-dedicated-p window)))
    (set-window-dedicated-p window nil)
    (set-window-buffer window to t)
    (set-window-start window (min start (with-current-buffer to (point-max))) t)
    (set-window-dedicated-p window dedicated)))

(defvar-local +evil-ghostel--insert-from nil
  "The input as it stood when insert state began in this terminal.")

(defun +evil-ghostel--insert-from-h ()
  "Note the input insert state begins on, which undo goes back to.
An insert begun in the view starts from what the view sent."
  (unless +evil-ghostel--leaving
    (setq +evil-ghostel--insert-from
          (plist-get (+evil-ghostel--input) :text))))

(defun +evil-ghostel-enter-h ()
  "Edit the terminal's input in its view when normal state begins on it.
The view shows what the terminal showed: point stays on the same text
and the window keeps its place, following the bottom if it was there."
  (when-let* (((not +evil-ghostel--leaving))
              (window (get-buffer-window (current-buffer)))
              ((eq window (selected-window)))
              (input (+evil-ghostel--input)))
    (let* ((term (current-buffer))
           (view (+evil-ghostel--view-for term))
           (text (plist-get input :text))
           (point (window-point window))
           (pinned (+evil-ghostel--pin-p window))
           (vscroll (window-vscroll window t)))
      (with-current-buffer view
        (let ((same (and +evil-ghostel--synced
                         (equal +evil-ghostel--origin (plist-get input :origin))))
              (from (buffer-local-value '+evil-ghostel--insert-from term)))
          (unless same
            (setq +evil-ghostel--history nil
                  +evil-ghostel--future nil))
          (when from
            (setq +evil-ghostel--synced from))
          (when (or same from)
            (+evil-ghostel--remember text)
            (setq +evil-ghostel--merge t))
          (with-current-buffer term
            (setq +evil-ghostel--insert-from nil)))
        (dolist (var '(face-remapping-alist mode-line-format header-line-format line-spacing))
          (set (make-local-variable var) (buffer-local-value var term)))
        (dolist (hook '(window-state-change-functions window-size-change-functions))
          (dolist (fn (buffer-local-value hook term))
            (when (functionp fn)
              (add-hook hook fn nil t))))
        (setq-local evil-normal-state-local-map (+evil-ghostel--passthrough-map term 'normal)
                    evil-visual-state-local-map (+evil-ghostel--passthrough-map term 'visual))
        (setq +evil-ghostel--width (plist-get input :width))
        (setq +evil-ghostel--origin (plist-get input :origin)
              +evil-ghostel--kind (plist-get input :kind)
              +evil-ghostel--synced text
              +evil-ghostel--cursor (+evil-ghostel--units text (plist-get input :cursor)))
        (+evil-ghostel--fill input text)
        (goto-char (+evil-ghostel--view-position input point)))
      (let ((inhibit-redisplay t))
        (+evil-ghostel--swap window view)
        (set-window-point window (with-current-buffer view (point)))
        (with-current-buffer view
          (set-window-vscroll window vscroll t)
          (when pinned
            (+evil-ghostel--fit window))
          (evil-normal-state))))))

(defun +evil-ghostel--leave (window)
  "Hand WINDOW back to the terminal this view edits."
  (+evil-ghostel--swap window +evil-ghostel--term))

(defun +evil-ghostel--insert-h ()
  "Carry insert state over to the terminal, its cursor at point."
  (let ((window (get-buffer-window (current-buffer) t))
        (changed (not (equal (+evil-ghostel--text) +evil-ghostel--synced))))
    (+evil-ghostel--sync)
    (setq +evil-ghostel--merge changed)
    (let ((+evil-ghostel--leaving t))
      (+evil-ghostel--leave window)
      (with-current-buffer (window-buffer window)
        (when (memq ghostel--input-mode '(copy emacs))
          (ghostel-readonly-exit))
        (evil-insert-state)))
    (evil-change-state 'normal)))

(defun +evil-ghostel--leave-a (fn &rest args)
  "Keep evil-ghostel's insert entry from moving a cursor the view placed."
  (unless +evil-ghostel--leaving
    (apply fn args)))

(defun +evil-ghostel--adopt (input)
  "Take the terminal's INPUT as this view's, one step of undo."
  (let ((text (plist-get input :text)))
    (+evil-ghostel--remember text)
    (setq +evil-ghostel--merge t
          +evil-ghostel--synced text
          +evil-ghostel--cursor (+evil-ghostel--units text (plist-get input :cursor)))
    (+evil-ghostel--fill input text)
    (goto-char (+ +evil-ghostel--beg (plist-get input :cursor)))))

(defun +evil-ghostel--return-h (buffer)
  "Edit BUFFER's input in its view again once it shows one in normal state.
Not while the wheel scrolls it, which passes the input by on the way."
  (when-let* (((buffer-live-p buffer))
              ((not (and (consp last-input-event)
                         (memq (event-basic-type last-input-event)
                               '(wheel-up wheel-down wheel-left wheel-right
                                 mouse-4 mouse-5)))))
              (window (get-buffer-window buffer))
              ((eq window (selected-window))))
    (with-current-buffer buffer
      (when (and (bound-and-true-p evil-ghostel-mode)
                 (memq #'+evil-ghostel-enter-h evil-normal-state-entry-hook)
                 (evil-normal-state-p))
        (+evil-ghostel-enter-h)))))

(defun +evil-ghostel--field-open-p (view)
  "Return non-nil while a cera field is open over VIEW.
The field holds markers and overlays into the view's text, so the view
leaves its text alone until the field closes."
  (and (fboundp 'cera-field-open-p) (cera-field-open-p view)))

(defun +evil-ghostel--redraw-a (buffer &rest _)
  "Refresh the terminal text in BUFFER's view, or end it once it is gone.
An input the terminal shows half a second after the view last sent it
anything is the line editor's word on it.  A view scrolled off its input
keeps its place."
  (+evil-ghostel--return-h buffer)
  (when-let* (((buffer-live-p buffer))
              (view (buffer-local-value '+evil-ghostel-view buffer))
              ((buffer-live-p view))
              (window (get-buffer-window view t)))
    (with-current-buffer view
      (unless (or (evil-visual-state-p) (evil-operator-state-p)
                  (+evil-ghostel--field-open-p view))
        (if-let* ((input (with-current-buffer buffer (+evil-ghostel--input))))
            (if (and (not (equal (plist-get input :text) +evil-ghostel--synced))
                     (or (with-current-buffer buffer (+evil-ghostel--zle-settled-p))
                         (> (float-time) (+ +evil-ghostel--sent-at 0.5))))
                (progn (+evil-ghostel--adopt input)
                       (set-window-point window (point))
                       (+evil-ghostel--fit window))
            (let ((offset (- (point) +evil-ghostel--beg))
                  (inside (<= +evil-ghostel--beg (point) +evil-ghostel--end))
                  (line (line-number-at-pos))
                  (column (current-column))
                  (start (window-start window))
                  (pin (+evil-ghostel--pin-p window)))
              (+evil-ghostel--fill input (+evil-ghostel--text))
              (if inside
                  (goto-char (+ +evil-ghostel--beg offset))
                (goto-char (point-min))
                (forward-line (1- line))
                (move-to-column column))
              (set-window-point window (point))
              (set-window-start window (min start (point-max)) t)
              (when pin
                (+evil-ghostel--fit window))))
          (run-with-timer 0.6 nil #'+evil-ghostel--leave-if-gone view))))))

(defun +evil-ghostel--leave-if-gone (view)
  "End VIEW when its terminal still shows no input.
A prompt redrawn in place is missing for a frame."
  (when-let* (((buffer-live-p view))
              (window (get-buffer-window view t))
              (term (buffer-local-value '+evil-ghostel--term view))
              ((buffer-live-p term))
              ((not (+evil-ghostel--field-open-p view)))
              ((not (with-current-buffer term (+evil-ghostel--input)))))
    (with-current-buffer view
      (+evil-ghostel--leave window))))

(defun +evil-ghostel--operator-range-a (fn &rest args)
  "Keep a range or text object inside the input it starts in."
  (if (and +evil-ghostel-view-mode
           (<= +evil-ghostel--beg (point) +evil-ghostel--end))
      (save-restriction
        (narrow-to-region +evil-ghostel--beg +evil-ghostel--end)
        (apply fn args))
    (apply fn args)))

(defun +evil-ghostel--windows-a (fn &optional buffer all-frames)
  "Include windows showing a terminal's view alongside the terminal's own."
  (let ((windows (funcall fn buffer all-frames))
        extra)
    (walk-windows
     (lambda (window)
       (let ((view (window-buffer window)))
         (when (and (buffer-local-value '+evil-ghostel-view-mode view)
                    (let ((term (buffer-local-value '+evil-ghostel--term view)))
                      (and (buffer-live-p term)
                           (or (null buffer) (eq term buffer))))
                    (not (ghostel--daemon-dummy-frame-p (window-frame window)))
                    (not (memq window windows)))
           (push window extra))))
     'no-minibuf all-frames)
    (append windows (nreverse extra))))

(defun +evil-ghostel--showing-term (window fn)
  "Call FN in the terminal while WINDOW shows it in place of its view.
Glyphs and sizes are measured only for a window showing the buffer."
  (let* ((view (window-buffer window))
         (term (buffer-local-value '+evil-ghostel--term view))
         (start (window-start window))
         (vscroll (window-vscroll window t))
         (point (window-point window))
         (dedicated (window-dedicated-p window))
         (inhibit-redisplay t))
    (unwind-protect
        (progn
          (set-window-dedicated-p window nil)
          (set-window-buffer window term t)
          (with-current-buffer term
            (funcall fn)))
      (set-window-buffer window view t)
      (set-window-start window start t)
      (set-window-vscroll window vscroll t)
      (set-window-point window point)
      (set-window-dedicated-p window dedicated))))

(defun +evil-ghostel--render-in-term-a (fn &rest args)
  "Render the terminal in its own buffer while its view holds the window."
  (let ((window (selected-window)))
    (if (buffer-local-value '+evil-ghostel-view-mode (window-buffer window))
        (+evil-ghostel--showing-term
         window
         (lambda ()
           (funcall fn ghostel--term
                    (or (nth 1 args)
                        ghostel--repair-pending
                        (eq ghostel--input-mode 'line))
                    (or (nth 2 args)
                        ghostel--force-next-redraw))))
      (apply fn args))))

(defun +evil-ghostel--adjust-size-a (fn window &rest args)
  "Size the terminal to WINDOW while its view holds WINDOW."
  (if-let* (((window-live-p window))
            (view (window-buffer window))
            ((buffer-local-value '+evil-ghostel-view-mode view))
            (term (buffer-local-value '+evil-ghostel--term view))
            ((buffer-live-p term)))
      (let ((+evil-ghostel--leaving t)
            (before (with-current-buffer term
                      (list ghostel--term-cols ghostel--term-rows
                            (buffer-chars-modified-tick)))))
        (+evil-ghostel--showing-term window (lambda () (apply fn window args)))
        (unless (equal before (with-current-buffer term
                                (list ghostel--term-cols ghostel--term-rows
                                      (buffer-chars-modified-tick))))
          (+evil-ghostel--redraw-a term)))
    (apply fn window args)))

(defun +evil-ghostel--in-term-a (fn &rest args)
  "Call FN with ARGS in the terminal a view stands in for."
  (if (bound-and-true-p +evil-ghostel-view-mode)
      (with-current-buffer +evil-ghostel--term
        (apply fn args))
    (apply fn args)))

(defun +evil-ghostel--measuring-a (fn &rest args)
  "Answer nil while a range is measured in the input alone.
The input narrowed to is one row, whose edges are not the screen's, so
moving past them must not scroll herdr's history."
  (unless (and (bound-and-true-p +evil-ghostel-view-mode)
               (buffer-narrowed-p))
    (apply fn args)))

(with-eval-after-load 'herdr
  (dolist (fn '(herdr--scroll-history-p herdr--scroll-history herdr--scroll-history-to))
    (advice-add fn :around #'+evil-ghostel--in-term-a))
  (advice-add 'herdr--scroll-history-p :around #'+evil-ghostel--measuring-a
              '((depth . -100))))

(defun +evil-ghostel--clamp-range-a (range)
  "Clamp an operator's RANGE to the input it overlaps.
A line range that no longer spans whole lines, as one on a shell
prompt's row does, changes characters instead."
  (if-let* (((bound-and-true-p +evil-ghostel-view-mode))
            (beg (car range))
            (end (cadr range))
            ((< beg +evil-ghostel--end))
            ((> end +evil-ghostel--beg)))
      (let ((from (max beg +evil-ghostel--beg))
            (to (min end +evil-ghostel--end)))
        (setcar range from)
        (setcar (cdr range) to)
        (when (and (eq (nth 2 range) 'line)
                   (not (and (save-excursion (goto-char from) (bolp))
                             (save-excursion (goto-char to) (or (bolp) (eolp))))))
          (setcar (nthcdr 2 range) 'exclusive))
        range)
    range))

(defun +evil-ghostel--clamp-args-a (args)
  "Clamp the range in an operator's ARGS, BEG END TYPE first, to the input.
Operators widen a selection to whole lines on their own."
  (let ((range (+evil-ghostel--clamp-range-a
                (list (nth 0 args) (nth 1 args) (nth 2 args)))))
    (append range (nthcdr 3 args))))

(defun +evil-ghostel--focused-a (fn buffer)
  "Count terminal BUFFER focused while its view holds the focused window."
  (or (funcall fn buffer)
      (when-let* ((view (buffer-local-value '+evil-ghostel-view buffer))
                  ((buffer-live-p view)))
        (funcall fn view))))

(defun +evil-ghostel--agent-input-row-p ()
  "Non-nil when the terminal's cursor sits on an agent's input row.
An agent draws its own caret, hides the terminal's cursor, and parks
that hidden cursor elsewhere while it shows a list."
  (and (bound-and-true-p herdr-agent-terminal-mode)
       ghostel--cursor-char-pos
       (save-excursion
         (goto-char ghostel--cursor-char-pos)
         (goto-char (line-beginning-position))
         (looking-at-p "❯"))))

(defun +evil-ghostel--reset-cursor-point-a (fn &rest args)
  "Leave point off an agent's parked cursor while typing.
The agent hides the cursor this would follow; its caret is drawn
elsewhere, so following the parked cell drags point below the input."
  (if (and (memq evil-state '(insert emacs))
           (null ghostel--cursor-style)
           (bound-and-true-p herdr-agent-terminal-mode)
           (not (+evil-ghostel--agent-input-row-p)))
      nil
    (apply fn args)))

(defun +evil-ghostel-setup-h ()
  "Edit the input in a view whenever normal state begins on it."
  (if (bound-and-true-p evil-ghostel-mode)
      (progn
        (add-hook 'evil-normal-state-entry-hook #'+evil-ghostel-enter-h 90 t)
        (add-hook 'evil-insert-state-entry-hook #'+evil-ghostel--insert-from-h 90 t))
    (remove-hook 'evil-normal-state-entry-hook #'+evil-ghostel-enter-h t)
    (remove-hook 'evil-insert-state-entry-hook #'+evil-ghostel--insert-from-h t)))

(add-hook 'evil-ghostel-mode-hook #'+evil-ghostel-setup-h)
(advice-add 'evil-ghostel--insert-state-entry :around #'+evil-ghostel--leave-a)
(advice-add 'evil-ghostel--reset-cursor-point :around
            #'+evil-ghostel--reset-cursor-point-a)
(advice-add 'ghostel--redraw-now :after #'+evil-ghostel--redraw-a)
(advice-add 'ghostel-buffer-focused-p :around #'+evil-ghostel--focused-a)
(advice-add 'ghostel--windows :around #'+evil-ghostel--windows-a)
(advice-add 'ghostel--redraw :around #'+evil-ghostel--render-in-term-a '((depth . -100)))
(advice-add 'ghostel--adjust-size :around #'+evil-ghostel--adjust-size-a)
(advice-add 'evil-operator-range :filter-return #'+evil-ghostel--clamp-range-a)
(dolist (fn '(evil-change evil-delete))
  (advice-add fn :filter-args #'+evil-ghostel--clamp-args-a))
(dolist (fn '(evil-motion-range
              evil-select-inner-object evil-select-inner-restricted-object
              evil-select-an-object evil-select-a-restricted-object
              evil-select-block evil-select-paren evil-select-quote
              evil-select-quote-thing evil-select-xml-tag))
  (advice-add fn :around #'+evil-ghostel--operator-range-a))

;;; Escape and control keys

(defun +herdr/send-ctrl-b ()
  "Send one C-b to the program in a herdr pane, or pass it through elsewhere.
The client Emacs attaches a herdr terminal through keeps C-b as its own
detach escape, hardcoded and deaf to the configured prefix, and holds
the first of every pair back.  Sending the byte twice is how that client
is told to let exactly one through; `C-b q' is the detach it would read
instead, so the pair is the only safe spelling."
  (interactive)
  (if (and (bound-and-true-p herdr-terminal-id)
           (evil-ghostel--terminal-live-p))
      (ghostel-send-string "\x02\x02")
    (evil-ghostel--passthrough-ctrl "b")))

(defun +ghostel--escape-to-terminal-p ()
  "Return non-nil when a plain ESC here goes to the terminal, not to evil."
  (pcase evil-ghostel--escape-mode
    ('terminal t)
    ('auto (ghostel-alt-screen-p))))

(defun +ghostel/escape-other ()
  "Do with ESC what a plain ESC here does not.
Where ESC goes to the terminal this leaves insert state, and where it
leaves insert state this sends it to the terminal."
  (interactive)
  (if (+ghostel--escape-to-terminal-p)
      (evil-force-normal-state)
    (ghostel-send-key "escape")))

(defun +ghostel/escape-to-terminal ()
  "Send ESC to the terminal from normal state."
  (interactive)
  (ghostel-send-key "escape"))

;;; Cursor and read-only state

(defvar-local +ghostel--drawn-cursor-overlay nil
  "Overlay painting over the cursor a program draws into its own text.")

(defun +ghostel--mask-drawn-cursor ()
  "Paint over the block a program draws in place of the hidden cursor.
A program that hides the terminal cursor draws a static block of its own
at the same cell, which would sit under the thin Emacs cursor."
  (let ((pos ghostel--cursor-char-pos))
    (if (and pos
             (null ghostel--cursor-style)
             (ghostel--terminal-input-mode-p)
             (< pos (point-max))
             (plist-get (ensure-list (get-text-property pos 'face)) :background))
        (if +ghostel--drawn-cursor-overlay
            (move-overlay +ghostel--drawn-cursor-overlay pos (1+ pos))
          (setq +ghostel--drawn-cursor-overlay (make-overlay pos (1+ pos) nil t))
          (overlay-put +ghostel--drawn-cursor-overlay 'face 'default))
      (when +ghostel--drawn-cursor-overlay
        (delete-overlay +ghostel--drawn-cursor-overlay)
        (setq +ghostel--drawn-cursor-overlay nil)))))

(defun +ghostel-cursor-h ()
  "Let evil alone shape the cursor, thin wherever keys reach the terminal."
  (when evil-ghostel-mode
    (setq-local ghostel-ignore-cursor-change t)
    (setq-local evil-emacs-state-cursor (list 'bar #'+evil-emacs-cursor-fn))
    (evil-refresh-cursor)))

(defun +ghostel-refresh-cursor-a (&rest _)
  "Keep the evil cursor alone in a terminal buffer."
  (when (bound-and-true-p evil-ghostel-mode)
    (ghostel--cursor-blink-stop)
    (evil-refresh-cursor)
    (+ghostel--mask-drawn-cursor)))

(defun +ghostel--enter-readonly-h ()
  "Enter the read-only input mode on normal state entry."
  (when (eq ghostel--input-mode 'semi-char)
    (ghostel-readonly-enter)))

(defun +ghostel--leave-readonly-h ()
  "Return to terminal input on insert or Emacs state entry.
Point keeps its column on the cursor row, which evil-ghostel then drives
the terminal cursor to."
  (when (memq ghostel--input-mode '(copy emacs))
    (let ((column (and ghostel--cursor-char-pos
                       (= (line-number-at-pos)
                          (line-number-at-pos ghostel--cursor-char-pos))
                       (current-column))))
      (ghostel-readonly-exit)
      (when (and column ghostel--cursor-char-pos)
        (goto-char ghostel--cursor-char-pos)
        (move-to-column column)))))

(defun +ghostel-readonly-in-normal-h ()
  "Keep this terminal read-only while evil is in normal state."
  (if evil-ghostel-mode
      (progn
        (add-hook 'evil-normal-state-entry-hook #'+ghostel--enter-readonly-h nil t)
        (add-hook 'evil-insert-state-entry-hook #'+ghostel--leave-readonly-h -10 t)
        (add-hook 'evil-emacs-state-entry-hook #'+ghostel--leave-readonly-h -10 t))
    (remove-hook 'evil-normal-state-entry-hook #'+ghostel--enter-readonly-h t)
    (remove-hook 'evil-insert-state-entry-hook #'+ghostel--leave-readonly-h t)
    (remove-hook 'evil-emacs-state-entry-hook #'+ghostel--leave-readonly-h t)))

;;; Clicks on the input

(defun +ghostel--agent-input-bounds ()
  "Return the start and end of the agent's input box around the cursor.
The box is the run of rows between the two rules drawn around it."
  (save-excursion
    (goto-char ghostel--cursor-char-pos)
    (let ((rule "^─"))
      (when (re-search-backward rule nil t)
        (let ((beg (line-beginning-position 2)))
          (goto-char ghostel--cursor-char-pos)
          (when (re-search-forward rule nil t)
            (cons beg (line-end-position 0))))))))

(defun +ghostel--click-target (event)
  "Return where a click EVENT moves the terminal's cursor, or nil.
In an agent pane that is a spot in its input box, past the two columns
of its prompt.  In a shell it is a spot on the cursor's row, past the
prompt."
  (let ((pos (posn-point (event-end event))))
    (when (and pos
               (= (event-click-count event) 1)
               (eq (posn-window (event-end event)) (selected-window))
               (bound-and-true-p evil-ghostel-mode)
               (evil-ghostel--terminal-live-p)
               ghostel--cursor-char-pos)
      (save-excursion
        (goto-char pos)
        (cond
         ((bound-and-true-p herdr-agent-terminal-mode)
          (when-let* ((bounds (+ghostel--agent-input-bounds))
                      ((<= (car bounds) pos (cdr bounds))))
            (max pos (+ (line-beginning-position) 2))))
         ((and (not (ghostel-alt-screen-p))
               (= (line-beginning-position)
                  (save-excursion (goto-char ghostel--cursor-char-pos)
                                  (line-beginning-position))))
          (max pos (or (evil-ghostel--input-start) pos))))))))

(defun +ghostel-click-to-move-press-a (fn event &rest args)
  "Keep a click that moves the terminal's cursor from the program.
Every other press, and one that focuses its window or frame, goes to FN."
  (let ((frame (window-frame (posn-window (event-start event)))))
    (if (and (eq (posn-window (event-start event)) (selected-window))
             (not (frame-parameter frame 'ghostel--frame-refocused))
             (frame-focus-state frame)
             (+ghostel--click-target event))
        (setq ghostel--mouse-press-was-selected t)
      (apply fn event args))))

(defun +ghostel-click-to-move-a (fn event &rest args)
  "Move the terminal's cursor to a click on its input.
Rows go first, then the column on the row they reach.  Every other
click, and one that only focuses the window, goes to FN."
  (if-let* (((bound-and-true-p ghostel--mouse-press-was-selected))
            (pos (+ghostel--click-target event)))
      (progn
        (deactivate-mark)
        (evil-ghostel-goto-input-position pos)
        (evil-ghostel-goto-input-position pos))
    (apply fn event args)))

(defun +evil-ghostel-goto-input-position-a (fn pos)
  "Count a move along the cursor's row in characters.
A glyph the terminal draws two cells wide is one Emacs column, which
throws off the column count FN goes by."
  (if (and ghostel--term
           ghostel--cursor-char-pos
           (= (save-excursion (goto-char pos) (line-beginning-position))
              (save-excursion (goto-char ghostel--cursor-char-pos)
                              (line-beginning-position))))
      (let* ((cursor ghostel--cursor-char-pos)
             (pos (if (> pos cursor)
                      (min pos (or (evil-ghostel--input-end) pos))
                    pos))
             (dx (- pos cursor)))
        (dotimes (_ (abs dx))
          (ghostel--send-encoded (if (> dx 0) "right" "left") ""))
        (unless (zerop dx)
          (evil-ghostel--sync-render))
        (goto-char pos)
        t)
    (funcall fn pos)))

(add-hook 'evil-ghostel-mode-hook #'+ghostel-cursor-h)
(add-hook 'evil-ghostel-mode-hook #'+ghostel-readonly-in-normal-h)
(advice-add 'ghostel--apply-cursor-style :after #'+ghostel-refresh-cursor-a)
(advice-add 'ghostel--enter-readonly-state :after #'+ghostel-refresh-cursor-a)
(advice-add 'ghostel-mouse-press-or-copy-mode :around #'+ghostel-click-to-move-press-a)
(advice-add 'ghostel-mouse-release-or-set-point :around #'+ghostel-click-to-move-a)
(advice-add 'evil-ghostel-goto-input-position :around #'+evil-ghostel-goto-input-position-a)

(provide '+evil-ghostel)
;;; +evil-ghostel.el ends here
