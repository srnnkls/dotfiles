;;; autoload/llm.el -*- lexical-binding: t; -*-

;;;###autoload
(defun +gptel/switch-model ()
  "Read a model of any known backend and make it and its backend current."
  (interactive)
  (let* ((models-alist (+gptel--get-models))
         (current (when (and gptel-backend gptel-model (gptel--model-name gptel-model))
                    (concat (gptel-backend-name gptel-backend) ":" (gptel--model-name gptel-model))))
         (choice (completing-read "Select model: " models-alist nil t nil nil current 'gptel-model)))
    (when (and choice (not (string-empty-p choice)))
      (let ((entry (assoc choice models-alist)))
        (if (and entry (nth 1 entry) (nth 2 entry))
            (progn
              (gptel--set-with-scope 'gptel-backend (nth 1 entry))
              (gptel--set-with-scope 'gptel-model (nth 2 entry))
              (message "Switched to model: %s (Backend: %s)"
                       (gptel--model-name (nth 2 entry))
                       (gptel-backend-name (nth 1 entry))))
          (message "Could not set model: Invalid selection or model data corrupted."))))))

;;;###autoload
(defun +gptel-create-commit-message ()
  "Generate a commit message for the staged changes with `+gptel-commit-model'."
  (interactive)
  (let ((diff-text
         (with-temp-buffer
           (magit-insert-staged-changes)
           (buffer-substring-no-properties (point-min) (point-max)))))
    (if (string-empty-p (string-trim diff-text))
        (message "No staged changes to generate commit message from.")
      (require 'gptel)
      (let ((gptel-backend (gptel-get-backend "Gemini"))
            (gptel-model +gptel-commit-model))
        (gptel-request diff-text
                       :system (concat "Generate a concise and conventional commit message for the following diff. "
                                       "Follow the Conventional Commits specification (e.g., feat:, fix:, chore:). "
                                       "The subject line should be 50 characters or less. "
                                       "If a body is needed, separate it from the subject with a blank line. "
                                       "Output only the commit message itself.")
                       :callback
                       (lambda (response info)
                         (if (not response)
                             (message "gptel: Commit message generation failed. Status: %s" (plist-get info :status))
                           (let ((trimmed-response (string-trim response))
                                 (commit-buffer-name "COMMIT_EDITMSG"))
                             (if (and (get-buffer commit-buffer-name)
                                      (string= (buffer-name (current-buffer)) commit-buffer-name))
                                 (insert trimmed-response)
                               (kill-new trimmed-response))))))))))
