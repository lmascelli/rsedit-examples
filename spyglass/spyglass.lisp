;;; spyglass --- the whole plugin: pickers, their keys, the start page.
;;;
;;; (require 'spyglass) loads the picker, the sources it ships and the start
;;; page; `spyglass-mode' then puts the pickers on keys of their own, under
;;; `spyglass-prefix', and in place of a few of the editor's, as
;;; `spyglass-replace-keys' lists. User manual: the `spyglass' page.

(require 'spyglass-core)
(require 'spyglass-sources)
(require 'spyglass-dashboard)

(defvar spyglass-replace-keys
  '(("C-x b" spyglass-buffers)
    ("M-g r" spyglass-recent-files)
    ("C-x p f" spyglass-find-files)
    ("M-s l" spyglass-lines)
    ("C-c t" spyglass-themes))
  "The keys `spyglass-mode' gives to the pickers in place of what they run
without it, as (KEY COMMAND); nil leaves the editor's keys alone.")

(setq spyglass--replaced nil) ; (KEY . WHAT-IT-RAN) of the keys taken

(defun spyglass--global-binding (key)
  "What KEY runs in the global keymap: a command's name, an expression, or
nil."
  (let ((found (key-binding key)))
    (if (and found (equal (nth 2 found) "global"))
        (let ((target (nth 1 found)))
          ;; A command is answered as a form of its name alone.
          (if (and (consp target) (null (cdr target)) (symbolp (car target)))
              (car target)
              target))
        nil)))

(defcommand spyglass-mode (&optional arg) ("P")
  "Turn on, or off, the pickers' keys: the prefix `spyglass-prefix', C-c f,
and the keys of `spyglass-replace-keys'. With no argument the other way from
how it is, with a positive one on, with zero or a negative one off.

Example:
  (spyglass-mode 1)"
  (let ((on (cond ((null arg) (null spyglass--replaced))
                  ((and (numberp arg) (<= arg 0)) nil)
                  (t t))))
    (if on
        (progn
          (spyglass-setup-keys)
          (unless spyglass--replaced
            (dolist (binding spyglass-replace-keys)
              (setq spyglass--replaced
                    (cons (cons (car binding) (spyglass--global-binding (car binding)))
                          spyglass--replaced))
              (define-key nil (car binding) (nth 1 binding)))
            (if (null spyglass--replaced) (setq spyglass--replaced '(none)))))
        (progn
          (condition-case nil (define-key nil spyglass-prefix nil) (error nil))
          (dolist (old spyglass--replaced)
            (unless (eq old 'none) (define-key nil (car old) (cdr old))))
          (setq spyglass--replaced nil)))
    (message "spyglass-mode %s" (if on "on" "off"))
    on))

(provide 'spyglass)
