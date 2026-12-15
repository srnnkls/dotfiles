;;; test_herdr_peers.el --- Tests for +herdr-peers.el -*- lexical-binding: t; -*-

;;; Commentary:

;; Run with:
;;   emacs -Q --batch -l tests/bootstrap.el -l tests/test_herdr_peers.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'subr-x)

(defvar herdr-status--entries nil)
(defvar herdr-status-counted-states '("working" "blocked"))
(defvar herdr-status-state-order '("working" "blocked" "idle" "done"))
(defvar herdr-status-attached-glyph "▎")
(defvar peers-test--sections nil)
(defvar peers-test--rows nil)
(defvar peers-test--stopped nil)

(cl-defstruct peers-test-section type value parent)

(defmacro oref (object slot)
  `(cl-case ',slot
     (type (peers-test-section-type ,object))
     (value (peers-test-section-value ,object))
     (parent (peers-test-section-parent ,object))))

(defmacro magit-insert-section (spec &rest body)
  (let ((type (nth 0 spec)) (value (nth 1 spec)) (hide (nth 2 spec)))
    `(progn
       (push (list ',type ,value ,hide) peers-test--sections)
       ,@body)))

(defun magit-insert-heading (&rest args)
  (insert (apply #'concat args) "\n"))

(defmacro magit-insert-section-body (&rest body)
  `(progn ,@body))

(defmacro herdr-with-session (_session &rest body)
  `(progn ,@body))

(defvar peers-test--current-section nil)
(defun magit-current-section () peers-test--current-section)

(defun herdr--entry-server (entry)
  (or (alist-get 'server_key entry) "/socket"))

(defun herdr-entry-directory (entry)
  (or (alist-get 'foreground_cwd entry) (alist-get 'cwd entry)))

(defun herdr--entry-label (entry)
  (or (alist-get 'name entry) (alist-get 'pane_id entry)))

(defun herdr--entry-target (entry)
  (cons (herdr--entry-server entry) (alist-get 'terminal_id entry)))

(defun herdr-status--state (entry)
  (or (alist-get 'agent_status entry) "unknown"))

(defun herdr-status--state-summary (entries)
  (when-let* ((counts (delq nil
                            (mapcar (lambda (state)
                                      (let ((count (cl-count state entries
                                                             :key #'herdr-status--state
                                                             :test #'equal)))
                                        (when (> count 0)
                                          (format "%d %s" count state))))
                                    herdr-status-counted-states))))
    (concat "  · " (string-join counts " · "))))

(defun herdr-status--widths (entries) (list (length entries) 6 6))

(defun herdr-status--state-column (entry)
  (format "[%s]" (herdr-status--state entry)))

(defun herdr-status--agents (entries)
  (cl-remove-if-not (lambda (entry) (alist-get 'agent entry)) entries))

(defun herdr-status--insert-agent (entry &rest _)
  (push entry peers-test--rows)
  (insert "row " (herdr--entry-label entry) "\n"))

(defun herdr-status--insert-body (_entry &rest _) nil)
(defun herdr-status-refresh () nil)
(defun herdr-agent-stop (target) (push target peers-test--stopped))

(provide 'magit-section)

(load (expand-file-name "../doom/lisp/+herdr-peers.el"
                        (file-name-directory (or load-file-name buffer-file-name)))
      nil t)

;;; One dispatcher and the peers it started

(defun peers-test--agent (terminal &rest props)
  "Return an agent entry on TERMINAL, PROPS taking precedence."
  (copy-tree
   (append props
           `((agent . "claude")
             (server_key . "/socket")
             (terminal_id . ,terminal)
             (name . ,terminal)
             (agent_status . "idle")
             (cwd . "/p/tropos")))))

(defun peers-test--peer (terminal parent round &rest props)
  "Return a peer on TERMINAL that PARENT started in ROUND, PROPS taking precedence."
  (apply #'peers-test--agent terminal
         (append props
                 `((parent . ,parent)
                   (tokens . ((source . "peer") (round . ,round)))))))

(defun peers-test--reset (&rest entries)
  "Publish ENTRIES as the dashboard's snapshot."
  (setq peers-test--sections nil
        peers-test--rows nil
        peers-test--stopped nil
        peers-test--current-section nil
        herdr-status--entries entries))

(defun peers-test--one-round ()
  "Publish a dispatcher and a settled two-peer round it started."
  (peers-test--reset
   (peers-test--agent "t1")
   (peers-test--peer "t2" "t1" "tropos-review"
                     '(tokens . ((source . "peer") (round . "tropos-review")
                                 (report . "written"))))
   (peers-test--peer "t3" "t1" "tropos-review")))

(defun peers-test--rounds (entry)
  "Return ENTRY's rounds as (ROUND . MEMBER-LABELS)."
  (mapcar (lambda (round)
            (cons (car round) (mapcar #'herdr--entry-label (cdr round))))
          (+herdr-peers-of entry herdr-status--entries)))

(ert-deftest peers-nest-under-the-terminal-that-started-them ()
  (peers-test--one-round)
  (should (equal (peers-test--rounds (nth 0 herdr-status--entries))
                 '(("tropos-review" "t2" "t3"))))
  (should-not (peers-test--rounds (nth 1 herdr-status--entries))))

(ert-deftest peers-group-into-rounds-in-the-order-they-appear ()
  (peers-test--reset
   (peers-test--agent "t1")
   (peers-test--peer "t2" "t1" "tropos-scope")
   (peers-test--peer "t3" "t1" "tropos-review")
   (peers-test--peer "t4" "t1" "tropos-scope"))
  (should (equal (peers-test--rounds (car herdr-status--entries))
                 '(("tropos-scope" "t2" "t4") ("tropos-review" "t3")))))

(ert-deftest peers-are-only-children-labelled-as-peers ()
  (peers-test--reset
   (peers-test--agent "t1")
   (peers-test--agent "t2" '(parent . "t1"))
   (peers-test--agent "t3" '(parent . "t1") '(tokens . ((round . "tropos-review"))))
   (peers-test--agent "t4" '(parent . "t1") '(tokens . ((source . "peer")))))
  (should-not (peers-test--rounds (car herdr-status--entries)))
  (with-temp-buffer
    (+herdr-peers--insert (car herdr-status--entries))
    (should (equal (buffer-string) ""))
    (should-not peers-test--sections))
  (should (equal (mapcar #'herdr--entry-label
                         (herdr-status--agents herdr-status--entries))
                 '("t1" "t2" "t3" "t4"))))

(ert-deftest peers-belong-to-their-parent-on-its-own-server ()
  (peers-test--reset
   (peers-test--agent "t1")
   (peers-test--agent "t1" '(server_key . "/other"))
   (peers-test--peer "t2" "t1" "tropos-review" '(server_key . "/other")))
  (should-not (peers-test--rounds (nth 0 herdr-status--entries)))
  (should (equal (peers-test--rounds (nth 1 herdr-status--entries))
                 '(("tropos-review" "t2")))))

(ert-deftest peers-leave-the-flat-agent-list ()
  (peers-test--one-round)
  (should (equal (mapcar #'herdr--entry-label
                         (herdr-status--agents herdr-status--entries))
                 '("t1"))))

(ert-deftest peers-whose-parent-is-gone-stay-in-the-flat-agent-list ()
  (peers-test--reset
   (peers-test--agent "t1")
   (peers-test--peer "t2" "t9" "tropos-review"))
  (should (equal (mapcar #'herdr--entry-label
                         (herdr-status--agents herdr-status--entries))
                 '("t1" "t2"))))

;;; What the round says about itself

(defun peers-test--render (entry)
  "Return the lines drawing ENTRY's peers."
  (with-temp-buffer
    (+herdr-peers--insert entry)
    (split-string (substring-no-properties (buffer-string)) "\n" t)))

(ert-deftest peers-a-settled-round-says-what-it-reported ()
  (peers-test--one-round)
  (let ((lines (peers-test--render (car herdr-status--entries))))
    (should (equal (nth 0 lines) " [idle] Peers  · 2 peers  · settled"))
    (should (equal (nth 1 lines)
                   " [idle]   tropos-review  · 2 peers  · settled  · 1 report")))
  (should (equal (mapcar #'car (reverse peers-test--sections))
                 '(+herdr-peers +herdr-peers-round)))
  (should (equal (mapcar #'cadr (reverse peers-test--sections))
                 '(("/socket" . "t1") ("t1" . "tropos-review"))))
  (should (cl-every (lambda (section) (eq (nth 2 section) t)) peers-test--sections))
  (should (equal (mapcar #'herdr--entry-label (reverse peers-test--rows))
                 '("t2" "t3"))))

(ert-deftest peers-a-working-round-stays-open-and-carries-its-state ()
  (peers-test--one-round)
  (setf (alist-get 'agent_status (nth 1 herdr-status--entries)) "working")
  (let ((lines (peers-test--render (car herdr-status--entries))))
    (should (equal (nth 0 lines) " [working] Peers  · 2 peers  · 1 working"))
    (should (string-prefix-p " [working]   tropos-review" (nth 1 lines)))
    (should-not (string-match-p "settled" (string-join lines))))
  (should (cl-every (lambda (section) (null (nth 2 section))) peers-test--sections)))

(ert-deftest peers-several-rounds-share-one-peers-section ()
  (peers-test--reset
   (peers-test--agent "t1")
   (peers-test--peer "t2" "t1" "tropos-review" '(agent_status . "blocked"))
   (peers-test--peer "t3" "t1" "tropos-scope"))
  (let ((lines (peers-test--render (car herdr-status--entries))))
    (should (equal (nth 0 lines)
                   " [blocked] Peers  · 2 rounds  · 2 peers  · 1 blocked"))
    (should (string-prefix-p " [blocked]   tropos-review" (nth 1 lines)))
    (should (string-prefix-p " [idle]   tropos-scope" (nth 3 lines)))))

(ert-deftest peers-a-row-without-an-agent-draws-no-peers ()
  (peers-test--one-round)
  (should-not (peers-test--render
               (cl-remove 'agent (car herdr-status--entries) :key #'car))))

;;; Closing a round

(defun peers-test--close (section &optional force)
  (let ((peers-test--current-section section))
    (cl-letf (((symbol-function 'yes-or-no-p) (lambda (&rest _) t)))
      (+herdr-peers/close-round force))))

(defun peers-test--round-section (round)
  (make-peers-test-section :type '+herdr-peers-round :value (cons "t1" round)))

(ert-deftest peers-a-settled-round-is-closed-from-the-dashboard ()
  (peers-test--one-round)
  (peers-test--close (peers-test--round-section "tropos-review"))
  (should (equal (reverse peers-test--stopped)
                 '(("/socket" . "t2") ("/socket" . "t3")))))

(ert-deftest peers-closing-a-round-leaves-the-others ()
  (peers-test--reset
   (peers-test--agent "t1")
   (peers-test--peer "t2" "t1" "tropos-review")
   (peers-test--peer "t3" "t1" "tropos-scope")
   (peers-test--peer "t4" "t9" "tropos-review"))
  (peers-test--close (peers-test--round-section "tropos-review"))
  (should (equal peers-test--stopped '(("/socket" . "t2")))))

(ert-deftest peers-a-round-under-a-peer-row-is-the-one-closed ()
  (peers-test--one-round)
  (peers-test--close (make-peers-test-section
                      :type 'herdr-status-agent
                      :parent (peers-test--round-section "tropos-review")))
  (should (= (length peers-test--stopped) 2)))

(ert-deftest peers-a-working-round-is-closed-only-on-insistence ()
  (peers-test--one-round)
  (setf (alist-get 'agent_status (nth 1 herdr-status--entries)) "blocked")
  (let ((section (peers-test--round-section "tropos-review")))
    (should-error (peers-test--close section) :type 'user-error)
    (should-not peers-test--stopped)
    (peers-test--close section t)
    (should (= (length peers-test--stopped) 2))))

(ert-deftest peers-the-peers-heading-closes-the-only-round-under-it ()
  (peers-test--one-round)
  (peers-test--close (make-peers-test-section
                      :type '+herdr-peers :value '("/socket" . "t1")))
  (should (= (length peers-test--stopped) 2)))

(ert-deftest peers-the-peers-heading-asks-which-round-when-several ()
  (peers-test--reset
   (peers-test--agent "t1")
   (peers-test--peer "t2" "t1" "tropos-review")
   (peers-test--peer "t3" "t1" "tropos-scope"))
  (should-error (peers-test--close (make-peers-test-section
                                    :type '+herdr-peers :value '("/socket" . "t1")))
                :type 'user-error)
  (should-not peers-test--stopped))

(ert-deftest peers-a-row-outside-a-round-closes-nothing ()
  (peers-test--one-round)
  (should-error (peers-test--close (make-peers-test-section :type 'herdr-status-agent))
                :type 'user-error)
  (should-error (peers-test--close (peers-test--round-section "gone"))
                :type 'user-error)
  (should-not peers-test--stopped))

;;; test_herdr_peers.el ends here
