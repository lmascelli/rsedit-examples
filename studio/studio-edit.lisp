;;; studio-edit --- editing as the workbench editors do it.
;;;
;;; Copy and cut take the line when nothing is selected, and a line copied
;;; whole is pasted above the cursor's; what is typed, pasted or deleted
;;; replaces the selection; Home goes to the first character of the line,
;;; then to its start; C-d selects the word and then adds its next
;;; occurrence as a cursor; untitled buffers, a save that asks for a name,
;;; and closing an editor. User manual: the `studio' page.

(require 'commands)
(require 'indent)
(require 'spyglass-dashboard)

(setq studio--line-copy nil) ; the text of the last line copied whole

;; ---------------------------------------------------------------------------
;; Lines and selections
;; ---------------------------------------------------------------------------

(defun studio--line-start ()
  "Where the line point is on begins."
  (let ((here (point)))
    (beginning-of-line)
    (let ((start (point))) (goto-char here) start)))

(defun studio--line-end ()
  "Where the line point is on ends, past its newline when it has one."
  (let ((here (point)))
    (end-of-line)
    (let ((end (if (< (point) (point-max)) (+ (point) 1) (point))))
      (goto-char here)
      end)))

(defun studio--line-text ()
  "The line point is on, with a newline at its end."
  (let ((text (buffer-substring (studio--line-start) (studio--line-end))))
    (if (string-suffix-p "\n" text) text (concat text "\n"))))

(defun studio--delete-selection ()
  "Delete the selection, when there is one, and say whether there was."
  (if (use-region-p)
      (let ((start (region-beginning)) (end (region-end)))
        (deactivate-mark)
        (delete-region start end)
        (goto-char start)
        t)
      nil))

(defvar studio-replacing-commands
  '(self-insert newline newline-and-indent insert-pasted-text yank)
  "The commands that, run with a selection, type over it: the selection is
deleted before they run.")

(defun studio--replace-selection ()
  "Before a command of `studio-replacing-commands', delete the selection, so
that what it types takes its place."
  (when (and (minor-mode-p 'studio-edit-keys-mode)
             (memq this-command studio-replacing-commands)
             (use-region-p)
             (not (buffer-read-only-p)))
    (studio--delete-selection)))

(add-hook nil "pre-command-hook" 'studio--replace-selection)

;; ---------------------------------------------------------------------------
;; The clipboard
;; ---------------------------------------------------------------------------

(defcommand studio-copy () nil
  "Copy the selection, or the whole line when nothing is selected."
  (if (use-region-p)
      (progn (kill-ring-save)
             (setq studio--line-copy nil))
      (let ((line (studio--line-text)))
        (kill-new line)
        (setq studio--line-copy line)
        (message "Line copied"))))

(defcommand studio-cut () nil
  "Cut the selection, or the whole line when nothing is selected."
  (if (use-region-p)
      (progn (kill-region)
             (setq studio--line-copy nil))
      (let ((line (studio--line-text)))
        (kill-new line)
        (setq studio--line-copy line)
        (delete-region (studio--line-start) (studio--line-end)))))

(defcommand studio-paste () nil
  "Paste what was copied last over the selection, or at point; a line copied
whole goes above the line point is on, as it was copied."
  (let ((text (current-kill)))
    (cond ((null text) (message "Nothing to paste"))
          ((and studio--line-copy (equal text studio--line-copy) (not (use-region-p)))
           (let ((column (current-column)))
             (goto-char (studio--line-start))
             (insert text)
             (goto-char (+ (studio--line-start) (min column (length text))))))
          (t (studio--delete-selection)
             (insert text)))))

;; ---------------------------------------------------------------------------
;; Selecting
;; ---------------------------------------------------------------------------

(defcommand studio-select-all () nil
  "Select the whole buffer."
  (goto-char (point-max))
  (set-mark (point-min)))

(defcommand studio-select-line () nil
  "Select the line point is on; pressed again, the next one too."
  (if (use-region-p)
      (goto-char (studio--line-end))
      (progn (goto-char (studio--line-start))
             (set-mark (point))
             (goto-char (studio--line-end)))))

(defcommand studio-add-next-occurrence () nil
  "Select the word at point; with a selection, add a cursor at the next place
the same text is, as C-d does in the workbench editors."
  (if (use-region-p)
      (mc/mark-next-like-this)
      (let ((bounds (bounds-of-thing-at-point 'symbol)))
        (if bounds
            (progn (goto-char (nth 1 bounds)) (set-mark (car bounds)))
            (message "No word here")))))

(defcommand studio-select-all-occurrences () nil
  "Add a cursor at every place the selection, or the word at point, is."
  (unless (use-region-p) (studio-add-next-occurrence))
  (if (use-region-p) (mc/mark-all-like-this)))

(defcommand studio-escape () nil
  "Take away the extra cursors, then the selection, then whatever is asked."
  (cond ((minor-mode-p 'multiple-cursors-mode) (mc/clear))
        ((use-region-p) (deactivate-mark))
        (t (keyboard-quit))))

;; ---------------------------------------------------------------------------
;; Moving and deleting
;; ---------------------------------------------------------------------------

(defcommand studio-home () nil
  "Go to the first character of the line that is not a blank, or to the start
of the line when point is there already."
  (let ((here (point)))
    (back-to-indentation)
    (if (= (point) here) (beginning-of-line))))

(defun studio--underneath (key)
  "What KEY would run in the current buffer without `studio-edit-keys-mode',
the major mode's or the global binding: a form, or nil."
  (let ((found nil))
    (minor-mode-off 'studio-edit-keys-mode)
    (unwind-protect (setq found (key-binding key))
      (minor-mode-on 'studio-edit-keys-mode))
    (if found (nth 1 found) nil)))

(defun studio-run-underneath (key)
  "Run what KEY would run without `studio-edit-keys-mode'."
  (let ((target (studio--underneath key)))
    (cond ((null target) nil)
          ((symbolp target) (call-interactively target))
          ((and (consp target) (symbolp (car target)) (null (cdr target))
                (commandp (car target)))
           (call-interactively (car target)))
          (t (eval target)))))

(defcommand studio-backspace () nil
  "Delete the selection, or do what Backspace does: delete the character
before point."
  (unless (studio--delete-selection)
    (studio-run-underneath "<backspace>")))

(defcommand studio-delete () nil
  "Delete the selection, or the character after point."
  (unless (studio--delete-selection)
    (studio-run-underneath "<delete>")))

(defcommand studio-delete-line () nil
  "Delete the line point is on, whatever is selected."
  (deactivate-mark)
  (delete-region (studio--line-start) (studio--line-end)))

(defcommand studio-copy-line-down () nil
  "Put a copy of the line below it, and go to the copy."
  (deactivate-mark)
  (duplicate-line)
  (next-line))

(defcommand studio-copy-line-up () nil
  "Put a copy of the line above it, and stay on the copy."
  (deactivate-mark)
  (duplicate-line))

(defcommand studio-indent () nil
  "Shift the selection, or the line, right by one indentation step."
  (indent-rigidly-right))

(defcommand studio-outdent () nil
  "Shift the selection, or the line, left by one indentation step."
  (indent-rigidly-left))

(defcommand studio-toggle-word-wrap () nil
  "Wrap long lines at the window's edge, or stop."
  (visual-line-mode))

;; ---------------------------------------------------------------------------
;; Files and editors
;; ---------------------------------------------------------------------------

(defun studio--untitled-name ()
  "The first name Untitled-N no buffer has."
  (let ((n 1))
    (while (member (format "Untitled-%d" n) (all-buffer-names)) (setq n (+ n 1)))
    (format "Untitled-%d" n)))

(defun studio-untitled-p (&optional buffer)
  "Whether BUFFER, the current one by default, is one `studio-new-file' made."
  (let ((name (or buffer (current-buffer))))
    (and (string-prefix-p "Untitled-" name) (null (buffer-file-name name)))))

(defcommand studio-new-file () nil
  "Open a new untitled editor; saving it asks for a name."
  (let ((name (studio--untitled-name)))
    (buffer-create name)
    (switch-to-buffer name)))

(defcommand studio-save () nil
  "Save the buffer to its file, or ask for one when it has none."
  (if (buffer-file-name)
      (save-buffer)
      (call-interactively 'write-file)))

(defcommand studio-save-as () nil
  "Save the buffer to a file asked for."
  (call-interactively 'write-file))

(setq studio--discard nil) ; the untitled buffer C-w was pressed on once

(defcommand studio-close-editor () nil
  "Close the editor: kill its buffer, asking first when a file has unsaved
changes; an untitled one with changes is closed when this is pressed twice."
  (let ((name (current-buffer)))
    (cond ((and (studio-untitled-p name) (buffer-modified-p)
                (not (equal studio--discard name)))
           (setq studio--discard name)
           (message "%s has unsaved changes: C-s saves it, C-w again closes it" name))
          (t (setq studio--discard nil)
             (if (studio-untitled-p name)
                 (kill-buffer-without-saving name)
                 (kill-buffer name))))))

(defcommand studio-open-settings () nil
  "Open init.lisp, where the editor is configured."
  (find-file (expand-file-name "init.lisp" (spyglass--config-directory))))

(defcommand studio-open-folder (folder) ("fOpen folder: ")
  "Show FOLDER in the explorer, and make it the place files are looked for."
  (let ((dir (file-name-as-directory (expand-file-name folder))))
    (if (file-directory-p dir)
        (progn (setq studio-explorer-folder dir)
               (set-buffer-directory dir)
               (studio-explorer-show t)
               (message "Folder %s" dir))
        (message "%s is no folder" folder))))

(provide 'studio-edit)
