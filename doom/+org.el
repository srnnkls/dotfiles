;;; +org.el -*- lexical-binding: t; -*-

;;; Appearance

;; Doom's +pretty flag enables org-modern.
(after! org-modern
  (setq org-modern-table nil)
  (setq org-modern-star 'replace
        org-modern-replace-stars "◉○✸•◦"))

(defun +org-blank-leading-stars ()
  "Blank a headline's leading stars, keeping the columns they occupy.
`org-modern-hide-stars' switches itself off under `org-indent-mode', leaving
the stars to `org-hide'.  A ligature font composes `**' into one glyph that
renders in the final star's level face, so the colour trick alone shows
through; a display string suppresses the composition outright."
  (let ((beg (match-beginning 1))
        (end (match-end 1)))
    (when (> end beg)
      (put-text-property beg end 'display (make-string (- end beg) ?\s))))
  nil)

(defun +org-blank-leading-stars-h ()
  "Blank the leading stars of headlines in this buffer."
  (font-lock-add-keywords
   nil '(("^\\(\\*+\\)\\* " (0 (+org-blank-leading-stars)))) 'append))

(add-hook 'org-mode-hook #'+org-blank-leading-stars-h)

(use-package! org-modern-indent
  :after org
  :config
  (add-hook 'org-mode-hook #'org-modern-indent-mode 90))

;;; Presentations

(after! org-tree-slide
  (map! :map org-tree-slide-mode-map
        :g "C-SPC" #'org-tree-slide-move-next-tree
        :g "C-S-SPC" #'org-tree-slide-move-previous-tree
        :g "C-l" #'org-tree-slide-move-next-tree
        :g "C-h" #'org-tree-slide-move-previous-tree
        :g "C-<up>" #'org-tree-slide-content
        :g "C-<down>" #'org-tree-slide-display-header-toggle
        :g "C-<return>" #'org-tree-slide-content))

;;; Keys

(map! (:leader
       (:prefix "n"
        :desc "Search in getML org files" :n "g" #'+consult/ripgrep-org-getml)))

(map! :after evil-org
      :map evil-org-mode-map
      :niv [C-i] #'better-jumper-jump-forward
      :i "C-l" (general-predicate-dispatch 'evil-delete-char
                 (org-at-table-p) 'org-table-next-field)
      :i "C-h" (general-predicate-dispatch 'delete-backward-char
                 (org-at-table-p) 'org-table-previous-field)
      :i "C-k" (general-predicate-dispatch 'kill-line
                 (org-at-table-p) '+org/table-previous-row)
      :i "C-j" (general-predicate-dispatch 'electric-newline-and-maybe-indent
                 (org-at-table-p) 'org-table-next-row)
      :niv "C-c TAB" #'org-ctrl-c-tab
      :niv "C-c <C-tab>" (general-predicate-dispatch 'org-toggle-inline-images
                           (org-at-table-p) 'org-table-shrink)
      :nv "C-k" #'kill-line
      :nv "C-j" #'electric-newline-and-maybe-indent)

(map! :after evil-org
      :desc "Sparse tree: SRC blocks" :nv "z s" (cmd! (org-occur "^#\\+BEGIN_SRC"))
      :desc "Close all blocks" :nv "z B" #'org-fold-hide-block-all
      :desc "Show all blocks" :nv "z b" #'org-show-block-all
      :niv "C-c C-q" #'org-set-tags-command
      :niv "C-c C-*" #'org-ctrl-c-star)

;;; Calendar

(defvar +org-gcal--credentials-loaded nil
  "Non-nil once the org-gcal credentials are read from 1Password.")

(defun +org-gcal-load-credentials-a ()
  "Load org-gcal credentials from 1Password (once)."
  (unless +org-gcal--credentials-loaded
    (setq org-gcal-client-id (auth-source-pick-first-password
                              :host "calendar.google.com" :user "client-id")
          org-gcal-client-secret (auth-source-pick-first-password
                                  :host "calendar.google.com" :user "client-secret")
          +org-gcal--credentials-loaded t)))

(after! org-gcal
  (advice-add 'org-gcal-sync :before #'+org-gcal-load-credentials-a)
  (advice-add 'org-gcal-fetch :before #'+org-gcal-load-credentials-a))

;;; Roam

(after! org-roam
  (setq org-roam-dailies-capture-templates
        '(("d" "default" entry "* %?"
           :if-new (file+head+olp "%<%Y-%m>.org" "\n#+title: %<%Y-%m> Journal\n\n" ("%<%Y-%m-%d %a>"))))))

(map! (:prefix-map ("s-d" . "org-roam-dailies")
       :desc "Capture today"             "T" #'org-roam-dailies-capture-today
       :desc "Capture tomorrow"          "M" #'org-roam-dailies-capture-tomorrow
       :desc "Capture yesterday"         "Y" #'org-roam-dailies-capture-yesterday
       :desc "Goto today"                "t" #'org-roam-dailies-goto-today
       :desc "Goto tomorrow"             "m" #'org-roam-dailies-goto-tomorrow
       :desc "Goto yesterday"            "y" #'org-roam-dailies-goto-yesterday
       :desc "Goto date"                 "d" #'org-roam-dailies-goto-date
       :desc "Goto previous note"        "p" #'org-roam-dailies-goto-previous-note
       :desc "Goto next note"            "n" #'org-roam-dailies-goto-next-note
       :desc "Find directory"            "f" #'org-roam-dailies-find-directory))

;;; Babel and export

(defun org-babel-execute:passthrough (body _params)
  "Return BODY as the result of a source block."
  body)

(defalias 'org-babel-execute:json 'org-babel-execute:passthrough)

(after! org
  (use-package! ox-extra
    :after-call (org-export-dispatch org-export-to-file org-export-as)
    :config
    (ox-extras-activate '(ignore-headlines)))

  (setq org-refile-targets '((nil :maxlevel . 9)
                             (org-agenda-files :maxlevel . 9))
        org-outline-path-complete-in-steps nil ; Refile in a single go
        org-refile-use-outline-path t)
  (setq org-latex-create-formula-image-program 'dvisvgm
        org-ellipsis " ... " ; ▼
        org-latex-caption-above '(table))
  (setq-default org-format-latex-options (plist-put org-format-latex-options :scale 0.8))
  (setq org-babel-inline-result-wrap "%s")
  (setq org-latex-prefer-user-labels t)
  (set-popup-rule! "^\\*Org Src" :size 0.9 :quit nil :select t :autosave t :modeline t :ttl nil)
  (setq org-babel-results-keyword "results"))

(use-package! org-ref
  :commands (org-ref-insert-cite-link org-ref-insert-ref-link
                                      org-ref-insert-label-link)
  :init
  (map! :map org-mode-map
        (:desc "References" :prefix "C-\\"
         :i "C-c" #'org-ref-insert-cite-link
         :i "C-r" #'org-ref-insert-ref-link
         :i "C-l" #'org-ref-insert-label-link)))

(defun +org-open-pdf-with-pdftools (_file link)
  "Open the PDF LINK points to with org-pdftools."
  (org-pdftools-open link))

(after! org
  (delete '("\\.pdf\\'" . default) org-file-apps)
  (add-to-list 'org-file-apps '("\\.pdf\\'" . +org-open-pdf-with-pdftools)))

;;; Writing

(use-package! academic-phrases
  :commands academic-phrases-by-section
  :init
  (map! :after evil-org
        :map evil-org-mode-map
        :i "C-c [" #'academic-phrases-by-section))

(use-package! powerthesaurus
  :commands powerthesaurus-lookup-word-dwim
  :init
  (map! :after evil-org
        :map evil-org-mode-map
        :i "C-c '" #'powerthesaurus-lookup-word-dwim))
