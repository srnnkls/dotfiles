;;; test_server_claim.el --- Tests for lisp/+server.el -*- lexical-binding: t; -*-

;;; Commentary:

;; Run with:
;;   emacs -Q --batch -l tests/bootstrap.el -l tests/test_server_claim.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'server)

(load (expand-file-name "../doom/lisp/+server.el"
                        (file-name-directory (or load-file-name buffer-file-name)))
      nil t)

(ert-deftest +server-claim-socket-claims-a-free-socket-once ()
  (let* ((server-socket-dir (make-temp-file "server-claim-" t))
         (server-name "claim-test")
         (server-process nil)
         (+server-claim-timer nil))
    (unwind-protect
        (progn
          (+server-claim-socket-h)
          (should (process-live-p server-process))
          (should (file-exists-p (expand-file-name server-name server-socket-dir)))
          (should (timerp +server-claim-timer))
          (let ((claimed server-process))
            (+server-claim-socket-h)
            (should (eq claimed server-process))))
      (ignore-errors (server-force-delete server-name))
      (when (timerp +server-claim-timer) (cancel-timer +server-claim-timer))
      (delete-directory server-socket-dir t))))

(ert-deftest +server-claim-socket-leaves-a-foreign-server-alone-until-it-exits ()
  (let* ((server-socket-dir (make-temp-file "server-claim-" t))
         (server-name "foreign-test")
         (server-process nil)
         (+server-claim-timer nil)
         (starts 0)
         (server-start-original (symbol-function 'server-start))
         (foreign (make-network-process
                   :name "foreign-server" :server t :family 'local :noquery t
                   :service (expand-file-name server-name server-socket-dir))))
    (unwind-protect
        (cl-letf (((symbol-function 'server-start)
                   (lambda (&rest args)
                     (cl-incf starts)
                     (apply server-start-original args))))
          (+server-claim-socket-h)
          (should (= starts 0))
          (should-not server-process)
          (should (process-live-p foreign))
          (delete-process foreign)
          (+server-claim-socket-h)
          (should (= starts 1))
          (should (process-live-p server-process)))
      (delete-process foreign)
      (ignore-errors (server-force-delete server-name))
      (when (timerp +server-claim-timer) (cancel-timer +server-claim-timer))
      (delete-directory server-socket-dir t))))

;;; test_server_claim.el ends here
