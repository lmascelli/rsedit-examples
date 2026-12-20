;;; studio-welcome --- the Welcome page: how to start, and the files of late.
;;;
;;; A page of links: a new file, a file or a folder to open, Quick Open and
;;; the command palette, each with its key, and the files opened last.
;;; Return or a click on a line follows it, a digit opens a recent file.
;;; User manual: the `studio' page.

(require 'commands)
(require 'recent-files)
(require 'spyglass-core)

(defvar studio-welcome-recent 8 "How many recent files the Welcome page lists.")
(defvar studio-welcome-items
  '(("New File..." studio-new-file)
    ("Open File..." find-file)
    ("Open Folder..." studio-open-folder)
    ("Quick Open..." studio-quick-open)
    ("Command Palette..." studio-command-palette)
    ("Open Settings" studio-open-settings)
    ("Keyboard Shortcuts" studio-keyboard-shortcuts))
  "The links of the Welcome page's Start list, as (LABEL COMMAND).")

(defconst studio-welcome-buffer "Welcome")

(make-mode 'studio-welcome-mode)

(defun studio--welcome-recent-files ()
  "The recent files the Welcome page lists."
  (let ((found nil) (files (recent-files)))
    (while (and files (< (length found) studio-welcome-recent))
      (setq found (append found (list (car files))))
      (setq files (cdr files)))
    found))

(defun studio--key-name (name)
  "The key NAME, of a chord without its modifiers, as the workbench editors
write it."
  (if (string-prefix-p "<" name)
      (let ((inner (substring name 1 (- (length name) 1))))
        (cond ((equal inner "ret") "Enter") ((equal inner "esc") "Escape")
              ((equal inner "next") "PageDown") ((equal inner "prior") "PageUp")
              ((equal inner "backspace") "Backspace") ((equal inner "delete") "Delete")
              (t (concat (upcase (substring inner 0 1)) (substring inner 1)))))
      (upcase name)))

(defun studio-key-label (key)
  "KEY, such as \"C-k C-o\" or \"<f1>\", written as the workbench editors
write their keys: Ctrl+K Ctrl+O, F1."
  (string-join
   (mapcar (lambda (chord)
             (let ((shown nil) (rest chord) (going t))
               (while going
                 (cond ((and (> (length rest) 2) (string-prefix-p "C-" rest))
                        (setq shown (cons "Ctrl" shown)) (setq rest (substring rest 2)))
                       ((and (> (length rest) 2) (string-prefix-p "M-" rest))
                        (setq shown (cons "Alt" shown)) (setq rest (substring rest 2)))
                       ((and (> (length rest) 2) (string-prefix-p "S-" rest))
                        (setq shown (cons "Shift" shown)) (setq rest (substring rest 2)))
                       (t (setq going nil))))
               (string-join (reverse (cons (studio--key-name rest) shown)) "+")))
           (split-string key " "))
   " "))

(defun studio--key-of (command)
  "The key of COMMAND to show: its first in `studio-keys', or else the first
that runs it, or the empty string."
  (let ((found nil))
    (dolist (binding studio-keys)
      (if (and (not found) (eq (nth 1 binding) command)) (setq found (car binding))))
    (unless found
      (let ((keys (where-is command)))
        (if keys (setq found (format "%s" (car keys))))))
    (if found (studio-key-label found) "")))

(defun studio--welcome-draw ()
  "Draw the Welcome page, with the cursor on its first link."
  (with-current-buffer studio-welcome-buffer
    (lambda ()
      (set-buffer-read-only nil)
      (remove-overlays 'studio)
      (clear-buffer)
      (let ((left "    ") (row 1) (targets nil) (width 36))
        (insert "\n\n") (setq row (+ row 2))
        (insert left) (studio--emit "rsedit" 'studio-welcome-title)
        (insert "\n") (setq row (+ row 1))
        (insert left) (studio--emit "Welcome" 'studio-welcome-key)
        (insert "\n\n\n") (setq row (+ row 3))
        (insert left) (studio--emit "Start" 'studio-welcome-heading)
        (insert "\n") (setq row (+ row 1))
        (dolist (item studio-welcome-items)
          (let ((label (car item)) (key (studio--key-of (nth 1 item))))
            (insert left) (insert "  ")
            (studio--emit label 'studio-welcome-link)
            (insert (spyglass--spaces (- width (string-width label) (string-width key))))
            (studio--emit key 'studio-welcome-key)
            (insert "\n")
            (setq targets (cons (cons row (nth 1 item)) targets))
            (setq row (+ row 1))))
        (let ((recent (studio--welcome-recent-files)) (digit 1))
          (insert "\n") (setq row (+ row 1))
          (insert left) (studio--emit "Recent" 'studio-welcome-heading)
          (insert "\n") (setq row (+ row 1))
          (if (null recent)
              (progn (insert left) (insert "  ")
                     (studio--emit "No recent files" 'studio-welcome-path)
                     (insert "\n")))
          (dolist (path recent)
            (let ((icon (spyglass-file-icon path)))
              (insert left) (insert "  ")
              (when spyglass-icons
                (studio--emit (car icon) (cdr icon))
                (insert " "))
              (studio--emit (file-name-nondirectory path) 'studio-welcome-link)
              (insert "  ")
              (studio--emit (spyglass--abbreviate (file-name-directory path)) 'studio-welcome-path)
              (insert "  ")
              (studio--emit (format "%d" digit) 'studio-welcome-key)
              (insert "\n")
              (setq targets (cons (cons row path) targets))
              (setq row (+ row 1))
              (setq digit (+ digit 1)))))
        (buffer-put 'studio--targets targets)
        (set-buffer-modified-p nil)
        (set-buffer-read-only t)
        (goto-line (car (car (reverse targets))))
        (forward-char 6)))))

(defun studio--welcome-run (target)
  "Follow TARGET, a command or a file's path, of the Welcome page."
  (cond ((null target) nil)
        ((stringp target) (find-file target))
        (t (call-interactively target))))

(defcommand studio-welcome-choose () nil
  "Follow the link of the Welcome page the cursor is on."
  (studio--welcome-run
   (cdr (assoc (line-number-at-point) (buffer-get 'studio--targets)))))

(defun studio--welcome-step (forward)
  "Go to the next link of the Welcome page, or the one before unless
FORWARD."
  (let ((here (line-number-at-point)) (best nil))
    (dolist (target (buffer-get 'studio--targets))
      (if (and (if forward (> (car target) here) (< (car target) here))
               (or (null best) (if forward (< (car target) best) (> (car target) best))))
          (setq best (car target))))
    (when best (goto-line best) (forward-char 6))))

(defcommand studio-welcome-next () nil
  "Go to the next link of the Welcome page."
  (studio--welcome-step t))

(defcommand studio-welcome-previous () nil
  "Go to the link of the Welcome page before this one."
  (studio--welcome-step nil))

(defcommand studio-welcome () nil
  "Show the Welcome page: how to start, and the files opened last."
  (unless (member studio-welcome-buffer (all-buffer-names))
    (buffer-create studio-welcome-buffer :mode 'studio-welcome-mode :role 'view))
  (switch-to-buffer studio-welcome-buffer)
  (studio--welcome-draw))

(dolist (binding '(("<ret>" studio-welcome-choose) ("<space>" studio-welcome-choose)
                   ("<down>" studio-welcome-next) ("n" studio-welcome-next)
                   ("<tab>" studio-welcome-next) ("<up>" studio-welcome-previous)
                   ("p" studio-welcome-previous) ("g" studio-welcome)))
  (define-key 'studio-welcome-mode (car binding) (nth 1 binding)))
(dotimes (i 9)
  (define-key 'studio-welcome-mode (number-to-string (+ i 1))
              (list 'studio--welcome-run
                    (list 'nth i (list 'studio--welcome-recent-files)))))

(defun studio--welcome-clicked ()
  "A click on a link of the Welcome page follows it."
  (if (and (equal (current-buffer) studio-welcome-buffer)
           (eq this-command 'mouse-set-point)
           (assoc (line-number-at-point) (buffer-get 'studio--targets)))
      (studio-welcome-choose)))

(add-hook nil "post-command-hook" 'studio--welcome-clicked)

(defun studio--welcome-startup ()
  "Show the Welcome page when the editor started with no file to open, on
the *scratch* or the start page it would have shown."
  (when (and studio--on (null startup-files)
             (member (current-buffer) '("*scratch*" "*Start*")))
    (studio-welcome)))

(defun studio-welcome-at-startup ()
  "Show the Welcome page whenever the editor starts with no file to open."
  (add-hook nil "editor-startup-hook" 'studio--welcome-startup))

(provide 'studio-welcome)
