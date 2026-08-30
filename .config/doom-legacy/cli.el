;;; cli.el -*- lexical-binding: t; -*-

(with-eval-after-load 'doom-cli-env
  (add-to-list 'doom-env-deny "^CLAUDE")
  (add-to-list 'doom-env-deny "^ANTHROPIC"))
