;;; studio-workbench --- the explorer, the terminal panel, an editor a tab.
;;;
;;; The explorer is a window on the left with the folder's tree, its folders
;;; opened and closed in place; the panel a strip along the bottom with a
;;; terminal; and every file opened goes in a tab of its own, named after
;;; its buffer, or back to the tab it is in already. Both the explorer and
;;; the panel are in every tab, as they are in the workbench editors.
;;; User manual: the `studio' page.

(require 'commands)
(require 'tabs)
(require 'term)
(require 'project)
(require 'spyglass-core)

(defvar studio-explorer-width 30 "How many columns the explorer is wide.")
(defvar studio-panel-height 12 "How many rows the terminal panel is high.")
(defvar studio-explorer-folder nil
  "The folder the explorer shows, or nil for the project of the file being
edited, or else its directory. Open Folder sets it.")
(defvar studio-explorer-hidden '(".git/" ".hg/" ".svn/" ".DS_Store")
  "The names the explorer leaves out, a folder's with its / at the end.")

(defconst studio--explorer-buffer "*Explorer*")
(setq studio--explorer-visible nil)  ; whether the explorer is in every tab
(setq studio--panel-visible nil)     ; whether the panel is
(setq studio--terminal nil)          ; the panel's terminal buffer
(setq studio--explorer-open nil)     ; the folders opened in the tree
(setq studio--explorer-rows nil)     ; (PATH FOLDER-P) of each row drawn
(setq studio--explorer-root nil)     ; the folder drawn
(setq studio--explorer-active nil)   ; the file being edited
(setq studio--last-editor nil)       ; the window an editor was last focused in
(setq studio--on nil)                ; whether studio-mode is on

(define-buffer-role 'studio-sidebar :parent 'view)


;; ---------------------------------------------------------------------------
;; Windows
;; ---------------------------------------------------------------------------

(defun studio--sidebar-buffer-p (name)
  "Whether the buffer NAME is the explorer's or the panel's."
  (or (equal name studio--explorer-buffer)
      (and studio--terminal (equal name studio--terminal))))

(defun studio--windows-showing (name)
  "The windows of this tab that show the buffer NAME."
  (let ((found nil))
    (dolist (window (window-list))
      (if (equal (window-buffer window) name) (setq found (cons window found))))
    (reverse found)))

(defun studio--editor-window ()
  "The window files open in: the one an editor was focused in last, when it
is in this tab, or else the first that is neither the explorer nor the
panel."
  (if (and studio--last-editor (member studio--last-editor (window-list))
           (not (studio--sidebar-buffer-p (window-buffer studio--last-editor))))
      studio--last-editor
      (let ((found nil))
        (dolist (window (window-list))
          (if (and (not found) (not (studio--sidebar-buffer-p (window-buffer window))))
              (setq found window)))
        (or found (selected-window)))))

(defun studio--focus-editor ()
  "Give the focus to the editor window."
  (select-window (studio--editor-window)))

(defun studio--selection-changed (window previous)
  "Remember WINDOW when it shows an editor, so that files open there."
  (if (and window (not (studio--sidebar-buffer-p (window-buffer window))))
      (setq studio--last-editor window)))

(add-hook nil "window-selection-change-functions" 'studio--selection-changed)

;; ---------------------------------------------------------------------------
;; The explorer
;; ---------------------------------------------------------------------------

(make-mode 'studio-explorer-mode)

(defun studio--emit (text face)
  "Insert TEXT, drawn in FACE when FACE is not nil."
  (let ((start (point)))
    (insert text)
    (if (and face (> (point) start)) (make-overlay start (point) face 10 'studio))))

(defun studio--folder-root ()
  "The folder the explorer shows."
  (file-name-as-directory
   (expand-file-name
    (or studio-explorer-folder
        (let ((root (project-root)))
          (if (stringp root) root nil))
        (buffer-directory)))))

(defun studio--explorer-names (folder)
  "The names in FOLDER, its folders first, but the hidden ones."
  (let ((kept nil))
    (dolist (name (condition-case nil (list-dir folder 'type) (error nil)))
      (unless (member name studio-explorer-hidden) (setq kept (cons name kept))))
    (reverse kept)))

(defun studio--explorer-insert (folder depth)
  "Insert the rows of FOLDER's entries, DEPTH deep, and of the folders
opened among them."
  (dolist (name (studio--explorer-names folder))
    (let* ((path (concat folder name))
           (folder-p (string-suffix-p "/" name))
           (open (member path studio--explorer-open))
           (shown (if folder-p (substring name 0 (- (length name) 1)) name))
           (icon (spyglass-file-icon path))
           (start (point)))
      (insert "\n")
      (setq start (point))
      (insert (spyglass--spaces (+ 1 (* 2 depth))))
      (studio--emit (if folder-p (if open "▾ " "▸ ") "  ") 'studio-sidebar-chevron)
      (when (and spyglass-icons (not folder-p))
        (studio--emit (car icon) (cdr icon))
        (insert " "))
      (studio--emit shown (if folder-p 'studio-sidebar-folder 'studio-sidebar-file))
      (if (equal path studio--explorer-active)
          (make-overlay start (point) 'studio-sidebar-active 20 'studio))
      (setq studio--explorer-rows (cons (list path folder-p) studio--explorer-rows))
      (if (and folder-p open) (studio--explorer-insert path (+ depth 1))))))

(defun studio--explorer-row-line (path)
  "The line the row of PATH is on, or nil."
  (let ((line 3) (found nil))
    (dolist (row studio--explorer-rows)
      (if (and (not found) (equal (car row) path)) (setq found line))
      (setq line (+ line 1)))
    found))

(defun studio--explorer-render (&optional keep)
  "Draw the explorer again, the cursor on the row of KEEP, a path, or on the
file being edited."
  (when (member studio--explorer-buffer (all-buffer-names))
    (let ((root (studio--folder-root)))
      (setq studio--explorer-root root)
      (with-current-buffer studio--explorer-buffer
        (lambda ()
          (set-buffer-read-only nil)
          (remove-overlays 'studio)
          (clear-buffer)
          (setq studio--explorer-rows nil)
          (studio--emit " EXPLORER" 'studio-sidebar-title)
          (insert "\n")
          (studio--emit (concat " ▾ " (upcase (file-name-nondirectory (directory-file-name root))))
                        'studio-sidebar-root)
          (studio--explorer-insert root 0)
          (setq studio--explorer-rows (reverse studio--explorer-rows))
          (let ((line (or (studio--explorer-row-line (or keep studio--explorer-active)) 3)))
            (goto-line line))
          (set-buffer-modified-p nil)
          (set-buffer-read-only t))))))

(defun studio--explorer-buffer ()
  "The explorer's buffer, made when there is none."
  (unless (member studio--explorer-buffer (all-buffer-names))
    (buffer-create studio--explorer-buffer :mode 'studio-explorer-mode :role 'studio-sidebar))
  studio--explorer-buffer)

(defun studio-explorer-show (&optional focus)
  "Show the explorer on the left of this tab, and give it the focus when
FOCUS."
  (setq studio--explorer-visible t)
  (let ((shown (car (studio--windows-showing studio--explorer-buffer))))
    (if shown
        (if focus (select-window shown))
        (let ((editor (studio--editor-window))
              (before (window-list)))
          (select-window editor)
          (split-window-right studio-explorer-width)
          (let ((right nil))
            (dolist (window (window-list))
              (unless (member window before) (setq right window)))
            (switch-to-buffer (studio--explorer-buffer))
            (studio--explorer-render)
            (setq studio--last-editor right)
            (unless focus (select-window right)))))))

(defun studio-explorer-hide ()
  "Close the explorer in this tab."
  (setq studio--explorer-visible nil)
  (dolist (window (studio--windows-showing studio--explorer-buffer))
    (if (> (count-windows) 1) (delete-window window)))
  (studio--focus-editor))

(defcommand studio-toggle-explorer () nil
  "Show the explorer, or close it."
  (if (studio--windows-showing studio--explorer-buffer)
      (studio-explorer-hide)
      (studio-explorer-show)))

(defcommand studio-focus-explorer () nil
  "Show the explorer and go to it; from the explorer, go back to the editor."
  (if (equal (current-buffer) studio--explorer-buffer)
      (studio--focus-editor)
      (studio-explorer-show t)))

(defcommand studio-focus-editor () nil
  "Go to the editor, from the explorer or the panel."
  (studio--focus-editor))

(defun studio--explorer-row ()
  "The (PATH FOLDER-P) of the row point is on, or nil."
  (let ((line (line-number-at-point)))
    (if (>= line 3) (nth (- line 3) studio--explorer-rows) nil)))

(defun studio--explorer-toggle-folder (path)
  "Open the folder PATH in the tree, or close it."
  (setq studio--explorer-open
        (if (member path studio--explorer-open)
            (let ((kept nil))
              (dolist (open studio--explorer-open)
                (unless (equal open path) (setq kept (cons open kept))))
              kept)
            (cons path studio--explorer-open)))
  (studio--explorer-render path))

(defcommand studio-explorer-activate () nil
  "Open the folder on this row of the explorer, or close it, or open its
file in the editor."
  (let ((row (studio--explorer-row)))
    (cond ((null row) nil)
          ((nth 1 row) (studio--explorer-toggle-folder (car row)))
          (t (studio--focus-editor)
             (find-file (car row))))))

(defcommand studio-explorer-expand () nil
  "Open the folder on this row, or go down a row."
  (let ((row (studio--explorer-row)))
    (if (and row (nth 1 row) (not (member (car row) studio--explorer-open)))
        (studio--explorer-toggle-folder (car row))
        (next-line))))

(defcommand studio-explorer-collapse () nil
  "Close the folder on this row, or go to the folder this row is in."
  (let ((row (studio--explorer-row)))
    (cond ((null row) nil)
          ((and (nth 1 row) (member (car row) studio--explorer-open))
           (studio--explorer-toggle-folder (car row)))
          (t (let ((parent (file-name-directory (directory-file-name (car row)))))
               (let ((line (studio--explorer-row-line parent)))
                 (if line (goto-line line))))))))

(defcommand studio-explorer-refresh () nil
  "Read the folders again."
  (studio--explorer-render (car (studio--explorer-row))))

(dolist (binding '(("<ret>" studio-explorer-activate) ("<space>" studio-explorer-activate)
                   ("o" studio-explorer-activate) ("<right>" studio-explorer-expand)
                   ("<left>" studio-explorer-collapse) ("g" studio-explorer-refresh)
                   ("n" move-next-line) ("p" move-previous-line)
                   ("q" studio-toggle-explorer)))
  (define-key 'studio-explorer-mode (car binding) (nth 1 binding)))

(defun studio--explorer-clicked ()
  "A click on a row of the explorer opens it, as Return does."
  (if (and (equal (current-buffer) studio--explorer-buffer)
           (eq this-command 'mouse-set-point))
      (studio-explorer-activate)))

(add-hook nil "post-command-hook" 'studio--explorer-clicked)

(defun studio--explorer-reveal (path)
  "Open the folders above PATH in the tree and draw its row lit."
  (setq studio--explorer-active path)
  (let ((root studio--explorer-root))
    (when (and root path (string-prefix-p root path))
      (let ((folder (file-name-directory path)))
        (while (and folder (string-prefix-p root folder) (not (equal folder root)))
          (unless (member folder studio--explorer-open)
            (setq studio--explorer-open (cons folder studio--explorer-open)))
          (setq folder (file-name-directory (directory-file-name folder)))))))
  (if (studio--windows-showing studio--explorer-buffer) (studio--explorer-render)))

;; ---------------------------------------------------------------------------
;; The panel
;; ---------------------------------------------------------------------------

(defun studio--panel-window ()
  "The window of this tab that shows the panel's terminal, or nil."
  (if studio--terminal (car (studio--windows-showing studio--terminal)) nil))

(defun studio-panel-show (&optional focus)
  "Show the terminal panel along the bottom, a terminal in it, and give it the
focus when FOCUS."
  (setq studio--panel-visible t)
  (let ((shown (studio--panel-window)))
    (if shown
        (if focus (select-window shown))
        (let* ((editor (studio--editor-window))
               (strip (display-buffer-at-bottom (window-buffer editor) studio-panel-height)))
          (select-window strip)
          (if (and studio--terminal (member studio--terminal (all-buffer-names)))
              (switch-to-buffer studio--terminal)
              (setq studio--terminal (term)))
          (unless focus (select-window editor))))))

(defun studio-panel-hide ()
  "Close the panel in this tab."
  (setq studio--panel-visible nil)
  (dolist (window (if studio--terminal (studio--windows-showing studio--terminal) nil))
    (if (> (count-windows) 1) (delete-window window)))
  (studio--focus-editor))

(defcommand studio-toggle-panel () nil
  "Show the terminal panel and go to it; from the terminal, close the panel."
  (let ((shown (studio--panel-window)))
    (cond ((null shown) (studio-panel-show t))
          ((equal (selected-window) shown) (studio-panel-hide))
          (t (select-window shown)))))

(defcommand studio-new-terminal () nil
  "Open another terminal in the panel."
  (studio-panel-show t)
  (setq studio--terminal (term)))

;; ---------------------------------------------------------------------------
;; An editor a tab
;; ---------------------------------------------------------------------------

(defvar studio-tab-per-editor t
  "Whether every file opened goes in a tab of its own, or to the tab it is in
already.")

(defun studio--editor-buffer-p (name)
  "Whether the buffer NAME is an editor, which has a tab: a buffer to edit,
but *scratch*."
  (and name (member name (all-buffer-names))
       (eq (buffer-role name) 'editing)
       (not (equal name "*scratch*"))))

(defun studio--tab-of (name)
  "The tab, other than the selected one, whose editor is NAME, or nil."
  (let ((found nil) (here (selected-tab)))
    (dolist (tab (tab-list))
      (if (and (not found) (not (equal tab here)) (equal (tab-get 'studio-editor tab) name))
          (setq found tab)))
    found))

(defun studio--claim (name)
  "Make NAME the selected tab's editor, and the tab's name its."
  (tab-put 'studio-editor name)
  (condition-case nil (tab-rename name) (error nil)))

(defun studio--decorate ()
  "Give the selected tab the explorer and the panel when they are shown."
  (cond ((and studio--explorer-visible
              (not (studio--windows-showing studio--explorer-buffer)))
         (studio-explorer-show))
        ((and (not studio--explorer-visible)
              (studio--windows-showing studio--explorer-buffer))
         (studio-explorer-hide)))
  (cond ((and studio--panel-visible (not (studio--panel-window)))
         (studio-panel-show))
        ((and (not studio--panel-visible) (studio--panel-window))
         (studio-panel-hide))))

(defun studio--new-tab-for (name)
  "Open the buffer NAME in a tab of its own, made from the editor window."
  (tab-new)
  (studio--focus-editor)
  (switch-to-buffer name)
  (studio--claim name)
  (studio--decorate)
  (studio--focus-editor))

(defun studio--window-changed (window)
  "When WINDOW comes to show another editor, put it in a tab of its own, or
go to the tab that has it already."
  (when (and studio-tab-per-editor studio--on
             (member window (window-list)))
    (let* ((name (window-buffer window))
           (old (tab-get 'studio-editor))
           (old-live (studio--editor-buffer-p old)))
      (cond ((not (studio--editor-buffer-p name))
             (unless (or old-live (studio--sidebar-buffer-p name))
               (condition-case nil (tab-rename name) (error nil))))
            ((equal name old) nil)
            ((studio--tab-of name)
             (let ((owner (studio--tab-of name)) (here (selected-tab)))
               (select-window window)
               (if old-live (switch-to-buffer old))
               (tab-select owner)
               (if (and (not old-live) (> (length (tab-list)) 1)) (tab-close here))))
            (old-live
             (select-window window)
             (switch-to-buffer old)
             (studio--new-tab-for name))
            (t (studio--claim name))))
    (let ((file (buffer-file-name (window-buffer window))))
      (if file (studio--explorer-reveal file)))))

(add-hook nil "window-buffer-change-functions" 'studio--window-changed)

(defun studio--tab-made ()
  "A tab made or selected gets the explorer and the panel, or loses them, as
they are shown or not."
  (if studio--on (studio--decorate)))

(add-hook nil "after-make-tab-hook" 'studio--tab-made)
(add-hook nil "after-select-tab-hook" 'studio--tab-made)

(defun studio--buffer-renamed ()
  "Follow a buffer renamed: the tab of an editor takes its new name, and the
panel's terminal, which a shell names after its title, is still known."
  (if (and studio--terminal (equal studio--terminal renamed-buffer-old-name))
      (setq studio--terminal (current-buffer)))
  (dolist (tab (tab-list))
    (when (equal (tab-get 'studio-editor tab) renamed-buffer-old-name)
      (tab-put 'studio-editor (current-buffer) tab)
      (condition-case nil (tab-rename (current-buffer) tab) (error nil)))))

(add-hook nil "after-rename-buffer-hook" 'studio--buffer-renamed)

(defun studio--buffer-closed ()
  "Close the tab of an editor closed, while another tab is left."
  (when studio--on
    (dolist (tab (tab-list))
      (if (and (equal (tab-get 'studio-editor tab) closed-buffer-name)
               (> (length (tab-list)) 1))
          (tab-close tab)))))

(add-hook nil "after-close-hook" 'studio--buffer-closed)

(provide 'studio-workbench)
