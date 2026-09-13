;;; lisp/+herdr-peers.el --- Peer rounds under their dispatcher -*- lexical-binding: t; -*-

(require 'cl-lib)

(defconst +herdr-peers-tab-prefix "peer-"
  "Label prefix of the herdr tab a peer round runs in.")

(defconst +herdr-peers-live-states '("working" "blocked")
  "Peer states that keep a round from having settled.")

(defvar-local +herdr-peers--cache nil
  "The entries the peer attribution was computed from, and its result.")

;;; Reading a round out of the dashboard's own snapshot

(defun +herdr-peers--agents (entries)
  "Return the ENTRIES running an agent."
  (cl-remove-if-not (lambda (entry) (alist-get 'agent entry)) entries))

(defun +herdr-peers--tab-key (entry)
  "Return the server and tab ENTRY runs in."
  (cons (herdr--entry-server entry) (alist-get 'tab_id entry)))

(defun +herdr-peers--tab (entry tabs)
  "Return ENTRY's tab record, looked up in TABS."
  (gethash (+herdr-peers--tab-key entry) tabs))

(defun +herdr-peers-round (entry tabs)
  "Return the label of the peer round ENTRY runs in, or nil.
TABS resolves the tab it occupies."
  (when-let* ((label (alist-get 'label (+herdr-peers--tab entry tabs)))
              ((string-prefix-p +herdr-peers-tab-prefix label)))
    label))

(defun +herdr-peers-token (entry name)
  "Return the value peer metadata reported for token NAME on ENTRY."
  (alist-get name (alist-get 'tokens entry)))

(defun +herdr-peers--directory (entry)
  "Return the directory ENTRY works in, for comparison."
  (when-let* ((directory (herdr-entry-directory entry)))
    (directory-file-name (expand-file-name directory))))

(defun +herdr-peers--beside-p (a b)
  "Return non-nil when entries A and B share a server and a workspace."
  (and (equal (herdr--entry-server a) (herdr--entry-server b))
       (equal (alist-get 'workspace_id a) (alist-get 'workspace_id b))))

(defun +herdr-peers--group (peers tabs)
  "Return PEERS as an alist of round tab to its members, in tab order.
TABS resolves each tab record."
  (let (keys)
    (dolist (peer peers)
      (let ((key (+herdr-peers--tab-key peer)))
        (unless (member key keys) (push key keys))))
    (mapcar (lambda (key)
              (cons (gethash key tabs)
                    (cl-remove-if-not
                     (lambda (peer) (equal (+herdr-peers--tab-key peer) key))
                     peers)))
            (sort (nreverse keys)
                  (lambda (a b)
                    (< (or (alist-get 'number (gethash a tabs)) 0)
                       (or (alist-get 'number (gethash b tabs)) 0)))))))

(defun +herdr-peers-of (entry entries tabs)
  "Return the peer rounds ENTRY dispatched, grouped by their tab.
A round runs in the workspace of the pane that started it, in that
pane's working directory.  The workspace alone names the dispatcher
where it is the only agent outside a peer tab; where it is not, the
directory tells them apart, and rounds matching no dispatcher's
directory are shown under each of them rather than nowhere."
  (unless (+herdr-peers-round entry tabs)
    (let* ((agents (+herdr-peers--agents entries))
           (beside (cl-remove-if-not (lambda (other)
                                       (+herdr-peers--beside-p entry other))
                                     agents))
           (peers (cl-remove-if-not (lambda (other)
                                      (+herdr-peers-round other tabs))
                                    beside))
           (dispatchers (cl-set-difference beside peers))
           (directories (mapcar #'+herdr-peers--directory dispatchers)))
      (when (and (cdr dispatchers)
                 (cl-some (lambda (peer)
                            (member (+herdr-peers--directory peer) directories))
                          peers))
        (setq peers (cl-remove-if-not
                     (lambda (peer)
                       (equal (+herdr-peers--directory peer)
                              (+herdr-peers--directory entry)))
                     peers)))
      (+herdr-peers--group peers tabs))))

(defun +herdr-peers--attributed (entries tabs)
  "Return the ENTRIES drawn as a peer under a dispatcher."
  (let (nested)
    (dolist (entry (+herdr-peers--agents entries))
      (pcase-dolist (`(,_tab . ,members) (+herdr-peers-of entry entries tabs))
        (dolist (member members)
          (cl-pushnew member nested))))
    nested))

(defun +herdr-peers--state ()
  "Return this dashboard's tab index and the peers nested under a dispatcher.
Both are derived from the snapshot the last refresh took, so a round
that has already been cleaned up leaves nothing behind."
  (let ((entries herdr-status--entries))
    (if (and +herdr-peers--cache (eq (car +herdr-peers--cache) entries))
        (cdr +herdr-peers--cache)
      (let* ((tabs (herdr-status--snapshot-index
                    'tabs 'tab_id herdr-status--session-records))
             (state (list tabs (+herdr-peers--attributed entries tabs))))
        (setq +herdr-peers--cache (cons entries state))
        state))))

;;; Drawing a round under its dispatcher

(defun +herdr-peers-live-p (members)
  "Return non-nil while a peer in MEMBERS is still working or blocked."
  (cl-some (lambda (member)
             (member (herdr-status--state member) +herdr-peers-live-states))
           members))

(defun +herdr-peers--outcomes (members)
  "Return what the peers in MEMBERS reported for themselves, or nil."
  (when-let* ((statuses (delq nil (mapcar (lambda (member)
                                            (+herdr-peers-token member 'status))
                                          members)))
              (counts (mapcar (lambda (status)
                                (format "%d %s"
                                        (cl-count status statuses :test #'equal)
                                        status))
                              (delete-dups (copy-sequence statuses)))))
    (propertize (concat "  · " (string-join counts " · "))
                'font-lock-face 'herdr-status-meta)))

(defun +herdr-peers-state (members)
  "Return the state MEMBERS are in: the most pressing one any of them reports."
  (let ((states (mapcar #'herdr-status--state members)))
    (or (cl-find-if (lambda (state) (member state states))
                    herdr-status-state-order)
        "unknown")))

(defun +herdr-peers--state-column (members)
  "Return the state glyph of MEMBERS, on the column the agent rows use."
  (concat (make-string (string-width herdr-status-attached-glyph) ?\s)
          (herdr-status--state-column
           `((agent . "peer") (agent_status . ,(+herdr-peers-state members))))
          " "))

(defun +herdr-peers--count (members)
  "Return how many peers MEMBERS are, for a heading."
  (propertize (format "  · %d peer%s" (length members)
                      (if (= 1 (length members)) "" "s"))
              'font-lock-face 'herdr-status-meta))

(defun +herdr-peers--states (members)
  "Return what MEMBERS are doing, or that they have all settled."
  (or (herdr-status--state-summary members)
      (propertize "  · settled" 'font-lock-face 'herdr-status-meta)))

(defun +herdr-peers--peers-heading (rounds members)
  "Return the heading over the ROUNDS an agent dispatched, holding MEMBERS."
  (concat (+herdr-peers--state-column members)
          (propertize "Peers" 'font-lock-face 'magit-section-heading)
          (when (cdr rounds)
            (propertize (format "  · %d rounds" (length rounds))
                        'font-lock-face 'herdr-status-meta))
          (+herdr-peers--count members)
          (+herdr-peers--states members)))

(defun +herdr-peers--heading (tab members)
  "Return the heading of the round TAB holds, drawn from its MEMBERS."
  (concat
   (+herdr-peers--state-column members)
   "  "
   (propertize (or (alist-get 'label tab) "peers")
               'font-lock-face 'herdr-status-label)
   (+herdr-peers--count members)
   (+herdr-peers--states members)
   (+herdr-peers--outcomes members)))

(defun +herdr-peers--insert-round (tab members widths tabs workspaces)
  "Insert the round TAB holds as one collapsible section over its MEMBERS.
WIDTHS, TABS, and WORKSPACES draw a member on the same columns as the
agent list.  A round still working stays open across a refresh, the way
a working agent does."
  (magit-insert-section (+herdr-peers-round
                         (+herdr-peers--tab-key (car members))
                         (not (+herdr-peers-live-p members)))
    (magit-insert-heading (+herdr-peers--heading tab members))
    (magit-insert-section-body
      (dolist (member members)
        (herdr-status--insert-agent member widths tabs workspaces)))))

(defun +herdr-peers--insert (entry)
  "Insert every peer round ENTRY dispatched, or nothing where it started none.
The rounds sit in one section of their own, open while a peer of any of
them is still running."
  (when (alist-get 'agent entry)
    (pcase-let ((`(,tabs ,_nested) (+herdr-peers--state)))
      (when-let* ((rounds (+herdr-peers-of entry herdr-status--entries tabs)))
        (let ((members (apply #'append (mapcar #'cdr rounds)))
              (widths (herdr-status--widths
                       (+herdr-peers--agents herdr-status--entries)))
              (workspaces (herdr-status--snapshot-index
                           'workspaces 'workspace_id
                           herdr-status--session-records)))
          (magit-insert-section (+herdr-peers (herdr--entry-target entry)
                                              (not (+herdr-peers-live-p members)))
            (magit-insert-heading (+herdr-peers--peers-heading rounds members))
            (magit-insert-section-body
              (pcase-dolist (`(,tab . ,round) rounds)
                (+herdr-peers--insert-round tab round widths tabs workspaces)))))))))

(defun +herdr-peers--insert-body-a (entry &rest _)
  "Open ENTRY's expanded body on the peer rounds it dispatched."
  (+herdr-peers--insert entry))

(defun +herdr-peers--drop-nested-a (agents)
  "Return AGENTS without the peers drawn under their dispatcher."
  (pcase-let ((`(,_tabs ,nested) (+herdr-peers--state)))
    (if nested
        (cl-remove-if (lambda (agent) (memq agent nested)) agents)
      agents)))

;;; Closing a round herdr still holds

(defun +herdr-peers--dispatcher (target)
  "Return the agent entry TARGET names."
  (cl-find target herdr-status--entries
           :key #'herdr--entry-target :test #'equal))

(defun +herdr-peers--key-at-point ()
  "Return the tab of the peer round at point.
A peer row stands for the round holding it, and a peers section for the
single round under it; where it holds several, the round to close is the
one to say."
  (let ((section (magit-current-section)))
    (while (and section
                (not (memq (oref section type) '(+herdr-peers +herdr-peers-round))))
      (setq section (oref section parent)))
    (pcase (and section (oref section type))
      ('+herdr-peers-round (oref section value))
      ('+herdr-peers
       (when-let* ((entry (+herdr-peers--dispatcher (oref section value)))
                   (rounds (+herdr-peers-of entry herdr-status--entries
                                            (car (+herdr-peers--state)))))
         (if (cdr rounds)
             (user-error "Point at the round to close")
           (+herdr-peers--tab-key (car (cdar rounds)))))))))

(defun +herdr-peers--members (key)
  "Return the entries running in the tab KEY names."
  (cl-remove-if-not (lambda (entry)
                      (equal (+herdr-peers--tab-key entry) key))
                    herdr-status--entries))

(defun +herdr-peers/close-round (&optional force)
  "Close the herdr tab of the peer round at point.
A round is meant to be cleaned up when it ends, and a tab left behind
is closed from here.  One whose peers have not all settled is left
alone unless FORCE, the prefix argument, says otherwise."
  (interactive "P")
  (let* ((key (or (+herdr-peers--key-at-point)
                  (user-error "No peer round at point")))
         (members (+herdr-peers--members key))
         (label (or (alist-get 'label (+herdr-peers--tab (car members)
                                                         (car (+herdr-peers--state))))
                    (cdr key))))
    (unless members
      (user-error "Round %s is gone already" label))
    (when (and (+herdr-peers-live-p members) (not force))
      (user-error "%s still has a peer running; C-u closes it anyway" label))
    (when (yes-or-no-p (format "Close %s and its %d peer%s? "
                               label (length members)
                               (if (= 1 (length members)) "" "s")))
      (herdr-with-session (alist-get 'session (car members))
        (herdr-api-tab-close (cdr key)))
      (herdr-status-refresh)
      (message "Closed %s" label))))

(advice-add 'herdr-status--insert-body :before #'+herdr-peers--insert-body-a)
(advice-add 'herdr-status--agents :filter-return #'+herdr-peers--drop-nested-a)

(provide '+herdr-peers)
;;; +herdr-peers.el ends here
