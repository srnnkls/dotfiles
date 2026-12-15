;;; +llm.el -*- lexical-binding: t; -*-

;;; gptel

(defun +gptel-openai-api-key ()
  "Return the OpenAI API key from 1Password."
  (+1password-with-account-auth
    (auth-source-pick-first-password :host "api.openai.com" :user "srnnkls/api-key")))

(defun +gptel-gemini-api-key ()
  "Return the Gemini API key from 1Password."
  (+1password-with-account-auth
    (auth-source-pick-first-password :host "generativelanguage.googleapis.com" :user "getml-playground/api-key")))

(use-package! gptel
  :commands (gptel gptel-send)
  :config
  (map! :map gptel-mode-map
        :niv "C-c C-<return>" #'gptel-send)
  (gptel-make-gemini "Gemini" :key #'+gptel-gemini-api-key :stream t)
  (setopt gptel-backend
          (gptel-make-openai "OpenAI"
            :key #'+gptel-openai-api-key
            :stream t
            :models '(gpt-5.2))
          gptel-model 'gpt-5.2
          gptel-default-mode 'org-mode
          gptel-prompt-prefix-alist
          '((markdown-mode . "# ")
            (org-mode . "* ")
            (text-mode . "# ")))
  (load! "lisp/+gptel"))

(use-package! gptel-magit
  :hook (magit-mode . gptel-magit-install)
  :config
  (setopt gptel-magit-backend +gptel-claude-code-magit-backend
          gptel-magit-model 'sonnet))

;;; Model picker

(defun +gptel--get-models ()
  "Return (NAME BACKEND MODEL) for each model of each known backend.
NAME, the completion candidate, is BACKEND's name and MODEL's joined by a colon."
  (cl-loop
   for (name . backend) in gptel--known-backends
   nconc (cl-loop for model in (gptel-backend-models backend)
                  collect (list (concat name ":" (gptel--model-name model))
                                backend
                                model))))

(defun +gptel--format-model-annotation (model-plist)
  "Return the completion annotation of MODEL-PLIST, one aligned column per detail.
Nil when MODEL-PLIST names no detail."
  (when (plistp model-plist)
    (let* ((description    (plist-get model-plist :description))
           (capabilities   (plist-get model-plist :capabilities))
           (context-window (plist-get model-plist :context-window))
           (input-cost     (plist-get model-plist :input-cost))
           (output-cost    (plist-get model-plist :output-cost))
           (cutoff-date    (plist-get model-plist :cutoff-date)))
      (when (or description capabilities context-window input-cost output-cost cutoff-date)
        (concat
         (propertize " " 'display '(space :align-to 40))
         (if description (truncate-string-to-width description 70 nil t t t) "")
         (propertize " " 'display '(space :align-to 112))
         (if capabilities (truncate-string-to-width (prin1-to-string capabilities) 21 nil t t t) "")
         (propertize " " 'display '(space :align-to 134))
         (if context-window (format "%5dk" context-window) "")
         (propertize " " 'display '(space :align-to 142))
         (if input-cost (format "$%5.2f in" input-cost) "")
         (if (and input-cost output-cost) "," "")
         (propertize " " 'display '(space :align-to 153))
         (if output-cost (format "$%6.2f out" output-cost) "")
         (propertize " " 'display '(space :align-to 166))
         (if cutoff-date cutoff-date ""))))))

(defun +gptel--marginalia-annotate-model (cand)
  "Return the annotation of gptel model candidate CAND."
  (when-let* ((entry (assoc cand (+gptel--get-models))))
    (+gptel--format-model-annotation (nth 2 entry))))

(after! gptel
  (after! marginalia
    (add-to-list 'marginalia-annotators
                 '(gptel-model +gptel--marginalia-annotate-model)))
  (map! :map gptel-mode-map
        :niv "C-c m" #'+gptel/switch-model))

;;; Rewrites

(defun gptel--rewrite-inline-diff (&optional ovs)
  "Start an inline-diff session on OVS."
  (interactive (list (gptel--rewrite-overlay-at)))
  (unless (require 'inline-diff nil t)
    (user-error "Inline diffs require the inline-diff package."))
  (when-let* ((ov-buf (overlay-buffer (or (car-safe ovs) ovs)))
              ((buffer-live-p ov-buf)))
    (with-current-buffer ov-buf
      (cl-loop for ov in (ensure-list ovs)
               for ov-beg = (overlay-start ov)
               for ov-end = (overlay-end ov)
               for response = (overlay-get ov 'gptel-rewrite)
               do (delete-overlay ov)
               (inline-diff-words
                ov-beg ov-end response)))))

(use-package! inline-diff
  :after
  gptel-rewrite)

(use-package! gptel-rewrite
  :after
  gptel
  :config
  (map! :map gptel-rewrite-mode-map
        :niv "C-c i" #'gptel--rewrite-inline-diff)
  (when (boundp 'gptel--rewrite-dispatch-actions)
    (add-to-list
     'gptel--rewrite-dispatch-actions '(?i "inline-diff")
     'append)))

;;; Commit messages

(defvar +gptel-commit-model 'gemini-flash-lite-latest
  "Gemini model `+gptel-create-commit-message' asks.")

(after! git-commit
  (map! :map git-commit-mode-map
        "C-c C-<return>" #'+gptel-create-commit-message))

;;; Copilot

(defun +copilot-enable-in-file-h ()
  "Enable `copilot-mode' in a buffer visiting a file."
  (when buffer-file-name
    (copilot-mode +1)))

(use-package! copilot
  :commands copilot-mode
  :init
  (add-hook 'prog-mode-hook #'+copilot-enable-in-file-h)
  :config
  (setq copilot-indent-offset-warning-disable t
        copilot-max-char-warning-disable t)
  (let ((node-bin (string-trim
                   (shell-command-to-string "mise which node 2>/dev/null")))
        (server-bin (string-trim
                     (shell-command-to-string "mise which copilot-language-server 2>/dev/null"))))
    (when (and (file-exists-p node-bin) (file-exists-p server-bin))
      (setq copilot-server-executable node-bin
            copilot-server-args (list server-bin "--stdio"))))
  (map! :map copilot-completion-map
        "<tab>" #'copilot-accept-completion
        "TAB" #'copilot-accept-completion
        "C-TAB" #'copilot-accept-completion-by-word
        "C-<tab>" #'copilot-accept-completion-by-word
        "M-p" #'copilot-previous-completion
        "M-n" #'copilot-next-completion))
