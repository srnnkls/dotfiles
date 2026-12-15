;;; lisp/+herdr-peers.el --- Peer rounds under their dispatcher -*- lexical-binding: t; -*-

(require 'cl-lib)
(require 'magit-section)

(defconst +herdr-peers-live-states '("working" "blocked")
  "Peer states that keep a round from having settled.")

(defvar-local +herdr-peers--cache nil
  "The entries the peer attribution was computed from, and its result.")

;;; Reading a round out of the dashboard's own snapshot

(defun +herdr-peers-token (entry name)
  "Return the label NAME on ENTRY."
  (alist-get name (alist-get 'tokens entry)))

(defun +herdr-peers-round (entry)
  "Return the peer round ENTRY runs in: its `round' label under `source=peer'."
  (and (equal (+herdr-peers-token entry 'source) "peer")
       (+herdr-peers-token entry 'round)))

(defun +herdr-peers--dispatched-by-p (peer entry)
  "Return non-nil when PEER is a child of ENTRY's terminal."
  (and (equal (alist-get 'parent peer) (alist-get 'terminal_id entry))
       (equal (alist-get 'server_key peer) (alist-get 'server_key entry))))

(defun +herdr-peers-of (entry entries)
  "Return the peer rounds ENTRY dispatched among ENTRIES.
Each is (ROUND . MEMBERS), in the order the rounds first appear."
  (unless (+herdr-peers-round entry)
    (let (rounds)
      (dolist (other entries)
        (when-let* ((round (+herdr-peers-round other))
                    ((+herdr-peers--dispatched-by-p other entry)))
          (push other (alist-get round rounds nil nil #'equal))))
      (nreverse (mapcar (lambda (round) (cons (car round) (nreverse (cdr round))))
                        rounds)))))

(defun +herdr-peers--nested ()
  "Return the entries drawn as a peer under their dispatcher.
Derived from the snapshot the last refresh took, so a round that has
already been cleaned up leaves nothing behind."
  (let ((entries herdr-status--entries))
    (if (and +herdr-peers--cache (eq (car +herdr-peers--cache) entries))
        (cdr +herdr-peers--cache)
      (let ((nested (cl-remove-if-not
                     (lambda (peer)
                       (and (+herdr-peers-round peer)
                            (cl-some (lambda (entry)
                                       (+herdr-peers--dispatched-by-p peer entry))
                                     entries)))
                     entries)))
        (setq +herdr-peers--cache (cons entries nested))
        nested))))

;;; Drawing a round under its dispatcher

(defun +herdr-peers-live-p (members)
  "Return non-nil while a peer in MEMBERS is still working or blocked."
  (cl-some (lambda (member)
             (member (herdr-status--state member) +herdr-peers-live-states))
           members))

(defun +herdr-peers--outcomes (members)
  "Return how many reports MEMBERS wrote, or nil."
  (let ((written (cl-count "written" members
                           :key (lambda (member) (+herdr-peers-token member 'report))
                           :test #'equal)))
    (when (> written 0)
      (propertize (format "  · %d report%s" written (if (= 1 written) "" "s"))
                  'font-lock-face 'herdr-status-meta))))

(defun +herdr-peers-state (members)
  "Return the state MEMBERS are in: the most pressing one any of them reports."
  (let ((states (mapcar #'herdr-status--state members)))
    (or (cl-find-if (lambda (state) (member state states))
                    herdr-status-state-order)
        "unknown")))

(defun +herdr-peers--state-column (members)
  "Return the state glyph of MEMBERS, on the column the agent rows use."
  (concat (make-string (string-width (or herdr-status-attached-glyph "")) ?\s)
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

(defun +herdr-peers--heading (round members)
  "Return the heading of ROUND, drawn from its MEMBERS."
  (concat
   (+herdr-peers--state-column members)
   "  "
   (propertize round 'font-lock-face 'herdr-status-label)
   (+herdr-peers--count members)
   (+herdr-peers--states members)
   (+herdr-peers--outcomes members)))

(defun +herdr-peers--insert-round (round members widths)
  "Insert ROUND as one collapsible section over its MEMBERS, on WIDTHS.
A round still working stays open across a refresh, the way a working
agent does."
  (magit-insert-section (+herdr-peers-round
                         (cons (alist-get 'parent (car members)) round)
                         (not (+herdr-peers-live-p members)))
    (magit-insert-heading (+herdr-peers--heading round members))
    (magit-insert-section-body
      (dolist (member members)
        (herdr-status--insert-agent member widths)))))

(defun +herdr-peers--insert (entry)
  "Insert every peer round ENTRY dispatched, or nothing where it started none."
  (when (alist-get 'agent entry)
    (when-let* ((rounds (+herdr-peers-of entry herdr-status--entries)))
      (let ((members (apply #'append (mapcar #'cdr rounds)))
            (widths (herdr-status--widths
                     (herdr-status--agents herdr-status--entries))))
        (magit-insert-section (+herdr-peers (herdr--entry-target entry)
                                            (not (+herdr-peers-live-p members)))
          (magit-insert-heading (+herdr-peers--peers-heading rounds members))
          (magit-insert-section-body
            (pcase-dolist (`(,round . ,round-members) rounds)
              (+herdr-peers--insert-round round round-members widths))))))))

(defun +herdr-peers--insert-body-a (entry &rest _)
  "Open ENTRY's expanded body on the peer rounds it dispatched."
  (+herdr-peers--insert entry))

(defun +herdr-peers--drop-nested-a (agents)
  "Return AGENTS without the peers drawn under their dispatcher."
  (if-let* ((nested (+herdr-peers--nested)))
      (cl-remove-if (lambda (agent) (memq agent nested)) agents)
    agents))

;;; Closing a round

(defun +herdr-peers--key-at-point ()
  "Return the (DISPATCHER . ROUND) of the peer round at point.
A peers section stands for the single round under it; where it holds
several, the round to close is the one to point at."
  (let ((section (magit-current-section)))
    (while (and section
                (not (memq (oref section type) '(+herdr-peers +herdr-peers-round))))
      (setq section (oref section parent)))
    (pcase (and section (oref section type))
      ('+herdr-peers-round (oref section value))
      ('+herdr-peers
       (when-let* ((entry (cl-find (oref section value) herdr-status--entries
                                   :key #'herdr--entry-target :test #'equal))
                   (rounds (+herdr-peers-of entry herdr-status--entries)))
         (if (cdr rounds)
             (user-error "Point at the round to close")
           (cons (alist-get 'terminal_id entry) (caar rounds))))))))

(defun +herdr-peers--members (key)
  "Return the entries of the round KEY, a (DISPATCHER . ROUND), names."
  (cl-remove-if-not (lambda (entry)
                      (and (equal (alist-get 'parent entry) (car key))
                           (equal (+herdr-peers-round entry) (cdr key))))
                    herdr-status--entries))

(defun +herdr-peers/close-round (&optional force)
  "Stop the peers of the round at point.
One whose peers have not all settled is left alone unless FORCE, the
prefix argument, says otherwise."
  (interactive "P")
  (let* ((key (or (+herdr-peers--key-at-point)
                  (user-error "No peer round at point")))
         (members (+herdr-peers--members key))
         (round (cdr key)))
    (unless members
      (user-error "Round %s is gone already" round))
    (when (and (+herdr-peers-live-p members) (not force))
      (user-error "%s still has a peer running; C-u closes it anyway" round))
    (when (yes-or-no-p (format "Close %s and its %d peer%s? "
                               round (length members)
                               (if (= 1 (length members)) "" "s")))
      (dolist (member members)
        (herdr-agent-stop (herdr--entry-target member)))
      (herdr-status-refresh)
      (message "Closed %s" round))))

(advice-add 'herdr-status--insert-body :before #'+herdr-peers--insert-body-a)
(advice-add 'herdr-status--agents :filter-return #'+herdr-peers--drop-nested-a)

(provide '+herdr-peers)
;;; +herdr-peers.el ends here
