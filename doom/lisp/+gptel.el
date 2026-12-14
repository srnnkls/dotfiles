;;; +gptel.el --- gptel backend driving the Claude Code CLI -*- lexical-binding: t; -*-

;;; Code:

(require 'cl-lib)
(require 'gptel)
(require 'gptel-request)

(declare-function gptel--stream-convert-markdown->org "gptel-org" (start-marker))

(defgroup +gptel-claude-code nil
  "gptel backend that shells out to the Claude Code CLI."
  :group 'gptel)

(defconst +gptel-claude-code-models
  '(sonnet opus claude-fable-5-1 haiku
    gpt-5.6-sol gpt-5.6-terra gpt-5.6-luna gpt-6-astra deepseek-flash)
  "Model names passed to `claude --model', as the local proxy routes them.
`gptel--sanitize-model' falls back to the first entry when `gptel-model'
names something this list lacks, so the always-available names come first.")

(defcustom +gptel-claude-code-program "claude"
  "Executable invoked for Claude Code requests."
  :type 'string
  :group '+gptel-claude-code)

(defcustom +gptel-claude-code-args
  '("-p" "--verbose" "--output-format" "stream-json"
    "--include-partial-messages" "--permission-prompts" "none"
    "--no-session-persistence")
  "Arguments passed to `+gptel-claude-code-program'.
`--permission-prompts none' denies anything that would prompt rather
than stalling the process.  See `claude --help' for the alternatives."
  :type '(repeat string)
  :group '+gptel-claude-code)

;;; Backend

(cl-defstruct (+gptel-claude-code (:constructor +gptel--make-claude-code)
                                  (:copier nil)
                                  (:include gptel-backend))
  program args)

(cl-defun +gptel-make-claude-code (name &key program args
                                        (models +gptel-claude-code-models)
                                        (stream t))
  "Register a Claude Code CLI backend for gptel under NAME.

PROGRAM is the `claude' executable, ARGS its argument list; both
default to `+gptel-claude-code-program' and `+gptel-claude-code-args'.

MODELS is a list of model aliases to offer, STREAM says whether
responses arrive in chunks."
  (let ((backend (+gptel--make-claude-code
                  :name name
                  :program (or program +gptel-claude-code-program)
                  :args (or args +gptel-claude-code-args)
                  :models models
                  :stream stream)))
    (prog1 backend
      (setf (alist-get name gptel--known-backends nil nil #'equal) backend))))

;;; Prompts

(defun +gptel-claude-code--render (prompts)
  "Render PROMPTS, a list of (ROLE . TEXT), as one CLI prompt.
A lone prompt is passed through verbatim; longer conversations are
tagged with their roles so the CLI can tell the turns apart."
  (if (cdr prompts)
      (mapconcat (lambda (entry)
                   (let ((role (if (eq (car entry) 'response) "assistant" "user")))
                     (format "<%s>\n%s\n</%s>" role (string-trim (cdr entry)) role)))
                 prompts "\n\n")
    (string-trim (or (cdr-safe (car prompts)) ""))))

(cl-defmethod gptel--parse-buffer ((_backend +gptel-claude-code) &optional max-entries)
  "Return the gptel buffer contents as a list of (ROLE . TEXT) pairs.
Include up to MAX-ENTRIES queries and responses."
  (let ((prompts) (prev-pt (point)))
    (if (or gptel-mode gptel-track-response)
        (while (and (or (not max-entries) (>= max-entries 0))
                    (goto-char (previous-single-property-change
                                (point) 'gptel nil (point-min)))
                    (not (= (point) prev-pt)))
          (pcase (get-char-property (point) 'gptel)
            ('response
             (when-let* ((content (gptel--trim-prefixes
                                   (buffer-substring-no-properties (point) prev-pt))))
               (unless (string-blank-p content)
                 (push (cons 'response content) prompts))))
            ('ignore)
            ('nil
             (let ((content (string-trim
                             (buffer-substring-no-properties (point) prev-pt))))
               (unless (string-blank-p content)
                 (push (cons 'prompt content) prompts)))))
          (setq prev-pt (point))
          (and max-entries (cl-decf max-entries)))
      (let ((content (string-trim (buffer-substring-no-properties (point-min) (point-max)))))
        (unless (string-blank-p content)
          (push (cons 'prompt content) prompts))))
    prompts))

(cl-defmethod gptel--request-data ((_backend +gptel-claude-code) prompts)
  "Pack PROMPTS into the plist the CLI sender consumes."
  (list :prompt (+gptel-claude-code--render prompts)
        :system (when gptel-system-prompt
                  (if (consp gptel-system-prompt)
                      (string-join gptel-system-prompt "\n\n")
                    gptel-system-prompt))))

;;; Stream parsing

(defun +gptel-claude-code--result (event info)
  "Record usage and failure from the CLI's final result EVENT into INFO."
  (when-let* ((usage (plist-get event :usage)))
    (let ((input (or (plist-get usage :input_tokens) 0))
          (output (or (plist-get usage :output_tokens) 0))
          (cached (or (plist-get usage :cache_read_input_tokens) 0))
          (cache (or (plist-get usage :cache_creation_input_tokens) 0)))
      (plist-put info :tokens (list :input (+ input cache) :output output
                                    :cached cached :cache cache))))
  (when (eq (plist-get event :is_error) t)
    (plist-put info :error
               (or (plist-get event :result) "Claude Code reported an error"))))

(defun +gptel-claude-code--event (event info)
  "Return the text EVENT contributes to the response, updating INFO.
EVENT is one decoded line of the CLI's JSONL stream.  \"assistant\"
events repeat text that the partial-message events already carried, so
only deltas and block starts are read."
  (pcase (plist-get event :type)
    ("stream_event"
     (let* ((ev (plist-get event :event))
            (delta (plist-get ev :delta)))
       (pcase (plist-get ev :type)
         ("content_block_delta"
          (when (equal (plist-get delta :type) "text_delta")
            (plist-get delta :text)))
         ("content_block_start"
          (let ((block (plist-get ev :content_block)))
            (when (equal (plist-get block :type) "tool_use")
              (format "\n\n*[%s]*\n\n" (plist-get block :name))))))))
    ("result" (+gptel-claude-code--result event info))))

(cl-defmethod gptel-curl--parse-stream ((_backend +gptel-claude-code) info)
  "Return response text accumulated in the process buffer since the last call.
INFO carries the parse position and receives usage and error data."
  (let ((chunks) (start (or (plist-get info :stream-pos) (point-min))))
    (save-excursion
      (goto-char start)
      (while (and (not (eobp))
                  (progn (end-of-line) (not (eobp)))) ;hold back partial lines
        (let ((line (string-trim (buffer-substring-no-properties
                                  (line-beginning-position) (line-end-position)))))
          (forward-line 1)
          (setq start (point))
          (unless (string-empty-p line)
            (let ((text (+gptel-claude-code--event
                         (condition-case nil (gptel--json-read-string line) (error nil))
                         info)))
              (when (stringp text) (push text chunks))))))
      (plist-put info :stream-pos start))
    (apply #'concat (nreverse chunks))))

;;; Process plumbing

(defun +gptel-claude-code--send (fsm)
  "Run the Claude Code CLI for FSM and feed its output to gptel."
  (let* ((info (gptel-fsm-info fsm))
         (backend (plist-get info :backend))
         (buffer (plist-get info :buffer))
         (data (plist-get info :data))
         (system (plist-get data :system))
         (model (plist-get info :model))
         (default-directory (if (buffer-live-p buffer)
                                (buffer-local-value 'default-directory buffer)
                              default-directory)))
    (unless (plist-get info :callback)
      (plist-put info :callback (if (plist-get info :stream)
                                    #'gptel-curl--stream-insert-response
                                  #'gptel--insert-response)))
    (when (and (plist-get info :stream)
               (buffer-live-p buffer)
               (with-current-buffer buffer
                 (and (derived-mode-p 'org-mode) gptel-org-convert-response)))
      (plist-put info :transformer
                 (gptel--stream-convert-markdown->org (plist-get info :position))))
    (condition-case err
        (let ((process (make-process
                        :name "claude-code"
                        :buffer (gptel--temp-buffer " *gptel-claude-code*")
                        :command (append (list (+gptel-claude-code-program backend))
                                         (+gptel-claude-code-args backend)
                                         (when (memq model +gptel-claude-code-models)
                                           (list "--model" (gptel--model-name model)))
                                         (when system
                                           (list "--append-system-prompt" system)))
                        :coding 'utf-8-unix
                        :connection-type 'pipe
                        :noquery t
                        :filter #'+gptel-claude-code--filter
                        :sentinel #'+gptel-claude-code--sentinel)))
          (setf (alist-get process gptel--request-alist)
                (cons fsm
                      (lambda ()
                        (set-process-sentinel process #'ignore)
                        (delete-process process)
                        (when-let* ((proc-buf (process-buffer process)))
                          (when (buffer-live-p proc-buf) (kill-buffer proc-buf))))))
          (process-send-string process (concat (plist-get data :prompt) "\n"))
          (process-send-eof process))
      (file-error
       (gptel--fsm-transition fsm)      ;WAIT -> TYPE
       (plist-put info :error
                  (format "Could not run %s: %s"
                          (+gptel-claude-code-program backend)
                          (error-message-string err)))
       (plist-put info :status "Claude Code unavailable")
       (with-demoted-errors "gptel callback error: %S"
         (funcall (plist-get info :callback) nil info))
       (gptel--fsm-transition fsm)))))  ;TYPE -> ERRS

(defun +gptel-claude-code--filter (process output)
  "Insert PROCESS's OUTPUT into its buffer and hand new text to gptel."
  (when-let* ((fsm (car (alist-get process gptel--request-alist)))
              (info (gptel-fsm-info fsm)))
    (with-current-buffer (process-buffer process)
      (save-excursion
        (goto-char (process-mark process))
        (insert output)
        (set-marker (process-mark process) (point)))
      (unless (plist-get info :http-status)
        (plist-put info :http-status "200")
        (plist-put info :status "Claude Code")
        (gptel--fsm-transition fsm))    ;WAIT -> TYPE
      (let ((text (gptel-curl--parse-stream (plist-get info :backend) info)))
        (when (and (stringp text) (not (string-empty-p text)))
          (if (plist-get info :stream)
              (with-demoted-errors "gptel callback error: %S"
                (funcall (plist-get info :callback) text info))
            (plist-put info :claude-code-response
                       (concat (plist-get info :claude-code-response) text))))))))

(defun +gptel-claude-code--sentinel (process _event)
  "Finish the gptel request running as PROCESS."
  (when-let* (((memq (process-status process) '(exit signal)))
              (fsm (car (alist-get process gptel--request-alist)))
              (info (gptel-fsm-info fsm)))
    (let ((callback (or (plist-get info :callback) #'ignore))
          (status (process-exit-status process)))
      (cond
       ((plist-get info :error)         ;reported by the CLI itself
        (with-demoted-errors "gptel callback error: %S"
          (funcall callback nil info)))
       ((not (plist-get info :http-status)) ;nothing arrived
        (gptel--fsm-transition fsm)     ;WAIT -> TYPE
        (plist-put info :error
                   (format "Claude Code produced no output (exit status %s)" status))
        (plist-put info :status "Claude Code failure")
        (with-demoted-errors "gptel callback error: %S"
          (funcall callback nil info)))
       ((plist-get info :stream)
        (with-demoted-errors "gptel callback error: %S"
          (funcall callback t info)))
       (t
        (with-demoted-errors "gptel callback error: %S"
          (funcall callback (plist-get info :claude-code-response) info))))
      (gptel--fsm-transition fsm))      ;TYPE -> next
    (setf (alist-get process gptel--request-alist nil 'remove) nil)
    (when-let* ((proc-buf (process-buffer process)))
      (when (buffer-live-p proc-buf) (kill-buffer proc-buf)))))

(defun +gptel-claude-code--handle-wait (orig fsm)
  "Send FSM's request through the CLI when its backend is a Claude Code one."
  (let ((info (gptel-fsm-info fsm)))
    (if (+gptel-claude-code-p (plist-get info :backend))
        (progn
          (+gptel-claude-code--send fsm)
          (with-current-buffer (plist-get info :buffer)
            (run-hooks 'gptel-post-request-hook)))
      (funcall orig fsm))))

(advice-add 'gptel--handle-wait :around #'+gptel-claude-code--handle-wait)

;;; Backends

(defvar +gptel-claude-code-backend nil
  "gptel backend for chatting through the Claude Code CLI.")
(setq +gptel-claude-code-backend (+gptel-make-claude-code "Claude Code"))

(defvar +gptel-claude-code-magit-backend nil
  "Non-streaming backend for callers that format a whole response.
`gptel-magit' passes `gptel-magit--format-commit-message' as its
callback, which needs the reply in a single call.")
(setq +gptel-claude-code-magit-backend
      (+gptel-make-claude-code "Claude Code (one-shot)" :stream nil))

(provide '+gptel)
;;; +gptel.el ends here
