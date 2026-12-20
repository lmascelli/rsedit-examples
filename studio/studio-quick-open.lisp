;;; studio-quick-open --- one picker for files, commands, symbols and lines.
;;;
;;; Quick Open lists the project's files; what is typed after > is matched
;;; against the commands instead, as the command palette does, after @
;;; against the definitions of the file being edited, and after : it is a
;;; line number to go to. The palette, Go to Symbol and Go to Line are this
;;; one picker, opened with their prefix typed. User manual: the `studio'
;;; page.

(require 'spyglass-core)
(require 'spyglass-sources)

(defun studio--line-count (buffer)
  "How many lines the buffer BUFFER has."
  (with-current-buffer buffer
    (lambda () (car (position-to-line-column (point-max))))))

(defun studio--line-items (query)
  "The one candidate for the line number QUERY, or nil."
  (let* ((text (string-trim query))
         (number (if (string-match-p "^[0-9]+$" text) (string-to-number text) nil))
         (origin (spyglass-origin)))
    (cond ((or (null origin) (not (member origin (all-buffer-names)))) nil)
          ((null number) nil)
          (t (let ((last (studio--line-count origin)))
               (list (cons (format "Go to line %d of %d" (min (max number 1) last) last)
                           (min (max number 1) last))))))))

(spyglass-define-source 'studio-line
  :opens t
  :title "Go to Line"
  :live t
  :items 'studio--line-items
  :preview (lambda (item) (list 'buffer (spyglass-origin) (cdr item)))
  :action (lambda (item how) (spyglass-open-buffer (spyglass-origin) (cdr item) how))
  :empty "Type the number of a line to go to")

(defun studio--define-quick-open ()
  "Define Quick Open from the files source, with the prefixes of the other
pickers."
  (apply 'spyglass-define-source
   'studio-quick-open
   (append (list :title "Quick Open — > commands, @ symbols, : line"
                 :prefixes '((">" . commands) ("@" . definitions) (":" . studio-line)))
           (spyglass-source 'files))))

(studio--define-quick-open)

(defcommand studio-quick-open () nil
  "Go to a file of the project by any part of its name; begin with > for a
command, @ for a symbol of this file, : for a line."
  (spyglass-pick 'studio-quick-open))

(defcommand studio-command-palette () nil
  "Run a command chosen by any part of its name: Quick Open with > typed."
  (spyglass-pick 'studio-quick-open ">"))

(defcommand studio-goto-symbol () nil
  "Go to a definition of this file: Quick Open with @ typed."
  (spyglass-pick 'studio-quick-open "@"))

(defcommand studio-goto-line () nil
  "Go to a line of this file by its number: Quick Open with : typed."
  (spyglass-pick 'studio-quick-open ":"))

(provide 'studio-quick-open)
