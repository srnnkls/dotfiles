;;; test_herdr_peers.el --- Tests for +herdr-peers.el -*- lexical-binding: t; -*-

;;; Commentary:

;; Run with:
;;   emacs -Q --batch -l tests/test_herdr_peers.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'subr-x)

(defvar herdr-status--entries nil)
(defvar herdr-status--session-records nil)
(defvar herdr-status-counted-states '("working" "blocked"))
(defvar herdr-status-state-order '("working" "blocked" "idle" "done"))
(defvar herdr-status-attached-glyph "▎")
(defvar peers-test--sections nil)
(defvar peers-test--rows nil)
(defvar peers-test--closed nil)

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

(defun herdr-status--snapshot-index (field key servers)
  (let ((table (make-hash-table :test #'equal)))
    (dolist (server servers table)
      (dolist (record (alist-get field (alist-get 'snapshot server)))
        (puthash (cons (alist-get 'key server) (alist-get key record))
                 record table)))))

(defun herdr-status--agents (entries)
  (cl-remove-if-not (lambda (entry) (alist-get 'agent entry)) entries))

(defun herdr-status--insert-agent (entry &rest _)
  (push entry peers-test--rows)
  (insert "row " (herdr--entry-label entry) "\n"))

(defun herdr-status--insert-body (_entry &rest _) nil)
(defun herdr-status-refresh () nil)
(defun herdr-api-tab-close (tab-id) (push tab-id peers-test--closed))

(load (expand-file-name "../.config/doom/lisp/+herdr-peers.el"
                        (file-name-directory (or load-file-name buffer-file-name)))
      nil t)

;;; A workspace holding one dispatcher and one round of two peers

(defun peers-test--agent (pane tab &rest props)
  (copy-tree
   (append props
           `((agent . "claude")
             (server_key . "/socket")
             (pane_id . ,pane)
             (name . ,pane)
             (terminal_id . ,(concat "term_" pane))
             (tab_id . ,tab)
             (workspace_id . ,(car (split-string tab ":")))
             (agent_status . "idle")
             (cwd . "/p/tropos")))))

(defun peers-test--tabs (&rest tabs)
  "Publish TABS, each a list of tab id, label, and number, as the snapshot."
  (setq herdr-status--session-records
        `(((key . "/socket")
           (reachable . t)
           (snapshot . ((tabs . ,(mapcar (lambda (tab)
                                           `((tab_id . ,(nth 0 tab))
                                             (label . ,(nth 1 tab))
                                             (number . ,(nth 2 tab))))
                                         tabs))
                        (workspaces . nil)))))))

(defun peers-test--reset ()
  (setq peers-test--sections nil
        peers-test--rows nil
        peers-test--closed nil
        peers-test--current-section nil
        herdr-status--entries nil))

(defun peers-test--tabs-index ()
  (herdr-status--snapshot-index 'tabs 'tab_id herdr-status--session-records))

(defun peers-test--one-round ()
  "Publish a dispatcher and a settled two-peer round beside it."
  (peers-test--reset)
  (peers-test--tabs '("w1:t1" "1" 1) '("w1:t2" "peer-tropos-review" 2))
  (setq herdr-status--entries
        (list (peers-test--agent "w1:p1" "w1:t1")
              (peers-test--agent "w1:p2" "w1:t2"
                                 '(tokens . ((peer . "codex-high")
                                             (role . "reviewer")
                                             (status . "ok"))))
              (peers-test--agent "w1:p3" "w1:t2"
                                 '(tokens . ((peer . "gemini")
                                             (role . "reviewer")
                                             (status . "error")))))))

(ert-deftest peers-nest-under-the-agent-that-dispatched-them ()
  (peers-test--one-round)
  (let* ((tabs (peers-test--tabs-index))
         (entries herdr-status--entries)
         (rounds (+herdr-peers-of (nth 0 entries) entries tabs)))
    (should (= (length rounds) 1))
    (should (equal (alist-get 'label (car (car rounds))) "peer-tropos-review"))
    (should (equal (mapcar #'herdr--entry-label (cdr (car rounds)))
                   '("w1:p2" "w1:p3")))
    (should-not (+herdr-peers-of (nth 1 entries) entries tabs))))

(ert-deftest peers-outside-a-peer-tab-are-not-peers ()
  (peers-test--reset)
  (peers-test--tabs '("w1:t1" "1" 1) '("w1:t2" "scratch" 2))
  (setq herdr-status--entries
        (list (peers-test--agent "w1:p1" "w1:t1")
              (peers-test--agent "w1:p2" "w1:t2")))
  (should-not (+herdr-peers-of (car herdr-status--entries)
                               herdr-status--entries
                               (peers-test--tabs-index)))
  (with-temp-buffer
    (+herdr-peers--insert (car herdr-status--entries))
    (should (equal (buffer-string) ""))
    (should-not peers-test--sections))
  (should (equal (mapcar #'herdr--entry-label
                         (herdr-status--agents herdr-status--entries))
                 '("w1:p1" "w1:p2"))))

(ert-deftest peers-leave-the-flat-agent-list ()
  (peers-test--one-round)
  (should (equal (mapcar #'herdr--entry-label
                         (herdr-status--agents herdr-status--entries))
                 '("w1:p1"))))

(ert-deftest peers-in-another-workspace-belong-to-nobody-here ()
  (peers-test--reset)
  (peers-test--tabs '("w1:t1" "1" 1) '("w2:t1" "peer-sira-scope" 1))
  (setq herdr-status--entries
        (list (peers-test--agent "w1:p1" "w1:t1")
              (peers-test--agent "w2:p1" "w2:t1")))
  (should-not (+herdr-peers-of (car herdr-status--entries)
                               herdr-status--entries
                               (peers-test--tabs-index)))
  (should (= (length (herdr-status--agents herdr-status--entries)) 2)))

(ert-deftest peers-follow-the-working-directory-of-their-dispatcher ()
  (peers-test--reset)
  (peers-test--tabs '("w1:t1" "1" 1) '("w1:t2" "2" 2)
                    '("w1:t3" "peer-tropos-review" 3)
                    '("w1:t4" "peer-herdr-scope" 4))
  (setq herdr-status--entries
        (list (peers-test--agent "w1:p1" "w1:t1" '(cwd . "/p/tropos"))
              (peers-test--agent "w1:p2" "w1:t2" '(cwd . "/p/herdr"))
              (peers-test--agent "w1:p3" "w1:t3" '(cwd . "/p/tropos"))
              (peers-test--agent "w1:p4" "w1:t4" '(cwd . "/p/herdr"))))
  (let ((tabs (peers-test--tabs-index))
        (entries herdr-status--entries))
    (should (equal (mapcar (lambda (round) (alist-get 'label (car round)))
                           (+herdr-peers-of (nth 0 entries) entries tabs))
                   '("peer-tropos-review")))
    (should (equal (mapcar (lambda (round) (alist-get 'label (car round)))
                           (+herdr-peers-of (nth 1 entries) entries tabs))
                   '("peer-herdr-scope")))))

(ert-deftest peers-matching-no-dispatcher-directory-show-under-each ()
  (peers-test--reset)
  (peers-test--tabs '("w1:t1" "1" 1) '("w1:t2" "2" 2)
                    '("w1:t3" "peer-tropos-review" 3))
  (setq herdr-status--entries
        (list (peers-test--agent "w1:p1" "w1:t1" '(cwd . "/p/tropos"))
              (peers-test--agent "w1:p2" "w1:t2" '(cwd . "/p/herdr"))
              (peers-test--agent "w1:p3" "w1:t3"
                                 '(cwd . "/p/tropos/.worktrees/review"))))
  (let ((tabs (peers-test--tabs-index))
        (entries herdr-status--entries))
    (dolist (dispatcher (list (nth 0 entries) (nth 1 entries)))
      (should (equal (mapcar #'herdr--entry-label
                             (cdr (car (+herdr-peers-of dispatcher entries tabs))))
                     '("w1:p3"))))))

;;; What the round says about itself

(defun peers-test--render (entry)
  "Return the lines drawing ENTRY's peers, most recent section first."
  (with-temp-buffer
    (+herdr-peers--insert entry)
    (split-string (substring-no-properties (buffer-string)) "\n" t)))

(ert-deftest peers-a-settled-round-says-what-it-reported ()
  (peers-test--one-round)
  (let ((lines (peers-test--render (car herdr-status--entries))))
    (should (equal (nth 0 lines) " [idle] Peers  · 2 peers  · settled"))
    (should (string-match-p "\\` \\[idle\\]   peer-tropos-review  · 2 peers  · settled  · 1 ok · 1 error\\'"
                            (nth 1 lines))))
  (should (equal (mapcar #'car (reverse peers-test--sections))
                 '(+herdr-peers +herdr-peers-round)))
  (should (cl-every (lambda (section) (eq (nth 2 section) t)) peers-test--sections))
  (should (equal (mapcar #'herdr--entry-label (reverse peers-test--rows))
                 '("w1:p2" "w1:p3"))))

(ert-deftest peers-a-working-round-stays-open-and-carries-its-state ()
  (peers-test--one-round)
  (setf (alist-get 'agent_status (nth 1 herdr-status--entries)) "working")
  (let ((lines (peers-test--render (car herdr-status--entries))))
    (should (equal (nth 0 lines) " [working] Peers  · 2 peers  · 1 working"))
    (should (string-prefix-p " [working]   peer-tropos-review" (nth 1 lines)))
    (should-not (string-match-p "settled" (string-join lines))))
  (should (cl-every (lambda (section) (null (nth 2 section))) peers-test--sections)))

(ert-deftest peers-several-rounds-share-one-peers-section ()
  (peers-test--reset)
  (peers-test--tabs '("w1:t1" "1" 1) '("w1:t2" "peer-tropos-review" 2)
                    '("w1:t3" "peer-tropos-scope" 3))
  (setq herdr-status--entries
        (list (peers-test--agent "w1:p1" "w1:t1")
              (peers-test--agent "w1:p2" "w1:t2" '(agent_status . "blocked"))
              (peers-test--agent "w1:p3" "w1:t3")))
  (let ((lines (peers-test--render (car herdr-status--entries))))
    (should (equal (nth 0 lines)
                   " [blocked] Peers  · 2 rounds  · 2 peers  · 1 blocked"))
    (should (string-prefix-p " [blocked]   peer-tropos-review" (nth 1 lines)))
    (should (string-prefix-p " [idle]   peer-tropos-scope" (nth 3 lines)))))

;;; Closing what a round left behind

(defun peers-test--close (section &optional force)
  (let ((peers-test--current-section section))
    (cl-letf (((symbol-function 'yes-or-no-p) (lambda (&rest _) t)))
      (+herdr-peers/close-round force))))

(ert-deftest peers-a-settled-round-is-closed-from-the-dashboard ()
  (peers-test--one-round)
  (peers-test--close (make-peers-test-section
                      :type '+herdr-peers-round :value '("/socket" . "w1:t2")))
  (should (equal peers-test--closed '("w1:t2"))))

(ert-deftest peers-a-round-under-a-peer-row-is-the-one-closed ()
  (peers-test--one-round)
  (let ((round (make-peers-test-section
                :type '+herdr-peers-round :value '("/socket" . "w1:t2"))))
    (peers-test--close (make-peers-test-section
                        :type 'herdr-status-agent :parent round)))
  (should (equal peers-test--closed '("w1:t2"))))

(ert-deftest peers-a-working-round-is-closed-only-on-insistence ()
  (peers-test--one-round)
  (setf (alist-get 'agent_status (nth 1 herdr-status--entries)) "blocked")
  (let ((section (make-peers-test-section
                  :type '+herdr-peers-round :value '("/socket" . "w1:t2"))))
    (should-error (peers-test--close section) :type 'user-error)
    (should-not peers-test--closed)
    (peers-test--close section t)
    (should (equal peers-test--closed '("w1:t2")))))

(ert-deftest peers-the-peers-heading-closes-the-only-round-under-it ()
  (peers-test--one-round)
  (peers-test--close (make-peers-test-section
                      :type '+herdr-peers :value '("/socket" . "term_w1:p1")))
  (should (equal peers-test--closed '("w1:t2"))))

(ert-deftest peers-the-peers-heading-asks-which-round-when-several ()
  (peers-test--reset)
  (peers-test--tabs '("w1:t1" "1" 1) '("w1:t2" "peer-tropos-review" 2)
                    '("w1:t3" "peer-tropos-scope" 3))
  (setq herdr-status--entries
        (list (peers-test--agent "w1:p1" "w1:t1")
              (peers-test--agent "w1:p2" "w1:t2")
              (peers-test--agent "w1:p3" "w1:t3")))
  (should-error (peers-test--close (make-peers-test-section
                                    :type '+herdr-peers
                                    :value '("/socket" . "term_w1:p1")))
                :type 'user-error)
  (should-not peers-test--closed))

(ert-deftest peers-a-row-outside-a-round-closes-nothing ()
  (peers-test--one-round)
  (should-error (peers-test--close (make-peers-test-section
                                    :type 'herdr-status-agent))
                :type 'user-error)
  (should-error (peers-test--close (make-peers-test-section
                                    :type '+herdr-peers-round
                                    :value '("/socket" . "w1:t9")))
                :type 'user-error)
  (should-not peers-test--closed))

;;; test_herdr_peers.el ends here
