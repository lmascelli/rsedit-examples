;;; studio --- the editor dressed and driven as the workbench editors are.
;;;
;;; (require 'studio) loads the plugin; `studio-mode' then puts on its keys
;;; -- C-c and C-v to copy and paste, C-s to save, C-p for Quick Open, C-b
;;; for the explorer, C-` for the terminal -- its theme, its status line,
;;; tab bar and menus, and opens every file in a tab of its own. Turned off,
;;; it gives back every key and setting it took. User manual: the `studio'
;;; page.

(require 'commands)
(require 'spyglass)
(require 'studio-edit)
(require 'studio-workbench)
(require 'studio-quick-open)
(require 'studio-welcome)

;; ---------------------------------------------------------------------------
;; Faces, for the themes that do not name them
;; ---------------------------------------------------------------------------

(define-face 'studio-sidebar-title "bright-white" nil '("bold"))
(define-face 'studio-sidebar-root nil nil '("bold"))
(define-face 'studio-sidebar-chevron nil nil nil)
(define-face 'studio-sidebar-folder nil nil nil)
(define-face 'studio-sidebar-file nil nil nil)
(define-face 'studio-sidebar-active nil nil '("reverse"))
(define-face 'studio-welcome-title "bright-white" nil '("bold"))
(define-face 'studio-welcome-heading nil nil '("bold"))
(define-face 'studio-welcome-link "bright-blue" nil nil)
(define-face 'studio-welcome-key "bright-black" nil nil)
(define-face 'studio-welcome-path "bright-black" nil nil)

;; ---------------------------------------------------------------------------
;; The keys
;; ---------------------------------------------------------------------------

(make-minor-mode 'studio-keys-mode)
(make-minor-mode 'studio-edit-keys-mode)

(define-globalized-minor-mode studio-global-keys-mode studio-keys-mode nil
  "Turn `studio-keys-mode', the workbench's keys, on in every buffer that
admits it, or off in all of them.")

(define-globalized-minor-mode studio-global-edit-keys-mode studio-edit-keys-mode nil
  "Turn `studio-edit-keys-mode', the workbench's editing keys, on in every
buffer to edit, or off in all of them.")

(defvar studio-keys
  '(;; Files and editors
    ("C-n" studio-new-file) ("C-o" find-file) ("C-s" studio-save)
    ("C-S-s" studio-save-as) ("C-k s" save-some-buffers) ("C-w" studio-close-editor)
    ("C-<f4>" studio-close-editor) ("C-q" quit) ("C-," studio-open-settings)
    ("C-k C-o" studio-open-folder) ("C-<next>" tab-next) ("C-<prior>" tab-previous)
    ;; Undo, the clipboard, the selection
    ("C-z" undo) ("C-y" redo) ("C-S-z" redo) ("C-x" studio-cut) ("C-c" studio-copy)
    ("C-v" studio-paste) ("C-a" studio-select-all) ("C-l" studio-select-line)
    ("C-d" studio-add-next-occurrence) ("C-S-l" studio-select-all-occurrences)
    ;; Find and replace
    ("C-f" isearch-forward) ("<f3>" isearch-forward) ("S-<f3>" isearch-backward)
    ("C-h" query-replace) ("C-S-f" project-grep) ("C-S-h" project-grep)
    ;; Lines
    ("C-/" comment-line) ("C-7" comment-line) ("C-S-k" studio-delete-line)
    ("M-<up>" move-line-up) ("M-<down>" move-line-down)
    ("M-S-<up>" studio-copy-line-up) ("M-S-<down>" studio-copy-line-down)
    ("C-<ret>" open-line-below) ("C-S-<ret>" open-line-above)
    ("C-]" studio-indent) ("C-5" studio-indent)
    ("M-z" studio-toggle-word-wrap) ("C-{" fold-close) ("C-}" fold-open)
    ("C-k C-0" fold-all) ("C-k C-j" unfold-all) ("C-k C-l" fold-toggle)
    ;; Words
    ("C-<left>" backward-word) ("C-<right>" forward-word)
    ("C-<backspace>" backward-kill-word) ("C-<delete>" kill-word)
    ;; Code
    ("C-<space>" completion-at-point) ("C-S-<space>" lsp-signature-help)
    ("<f12>" lsp-find-definition) ("S-<f12>" lsp-find-references) ("<f2>" lsp-rename)
    ("M-<left>" lsp-go-back) ("C-." lsp-code-action) ("M-S-f" lsp-format-buffer)
    ("C-k C-i" lsp-hover) ("<f8>" next-error) ("S-<f8>" previous-error)
    ;; Go to
    ("C-p" studio-quick-open) ("C-e" studio-quick-open) ("C-r" find-recent-file)
    ("C-S-p" studio-command-palette) ("<f1>" studio-command-palette)
    ("C-S-o" studio-goto-symbol) ("C-t" lsp-workspace-symbols) ("C-g" studio-goto-line)
    ;; The workbench
    ("C-b" studio-toggle-explorer) ("C-S-e" studio-focus-explorer)
    ("C-`" studio-toggle-panel) ("C-j" studio-toggle-panel) ("C-~" studio-new-terminal)
    ("C-\\" split-window-right) ("C-4" split-window-right) ("C-S-m" findings-list)
    ("C-k C-t" spyglass-themes) ("C-k C-s" studio-keyboard-shortcuts)
    ("C-=" text-scale-increase) ("C--" text-scale-decrease) ("C-0" studio-focus-explorer) ("C-1" studio-focus-editor))
  "The keys of `studio-keys-mode', as (KEY COMMAND). A terminal that speaks
only the old protocol sends C-/ as C-7, C-\\ as C-4 and C-] as C-5, C-` as
C-<space>, and C-S- with a letter as C- alone: those keys are listed both
ways where they can be.")

(defvar studio-edit-keys
  '(("<home>" studio-home) ("<backspace>" studio-backspace) ("<delete>" studio-delete)
    ("<esc>" studio-escape) ("<tab>" studio-tab) ("S-<tab>" studio-outdent))
  "The keys of `studio-edit-keys-mode', which only the buffers to edit
have, as (KEY COMMAND).")

(defvar studio-global-keys
  '(("C-`" studio-toggle-panel) ("C-j" studio-toggle-panel)
    ("<f1>" studio-command-palette))
  "The keys `studio-mode' puts in the global keymap as well, and among the
keys the terminal of the panel passes on to the editor, so that they work
there too.")

(defcommand studio-tab () nil
  "Indent the selection by one step, or do what Tab does."
  (if (use-region-p) (indent-rigidly-right) (studio-run-underneath "<tab>")))

(defcommand studio-reset-zoom () nil
  "Draw the text at its own size again."
  (text-scale-adjust 0))

(defcommand studio-keyboard-shortcuts () nil
  "List the keys and what they run."
  (describe-bindings))

(defun studio--bind (mode bindings)
  "Bind each (KEY COMMAND) of BINDINGS in the keymap of MODE."
  (dolist (binding bindings)
    (define-key mode (car binding) (nth 1 binding))))

(studio--bind 'studio-keys-mode studio-keys)
(studio--bind 'studio-edit-keys-mode studio-edit-keys)

;; ---------------------------------------------------------------------------
;; What studio-mode changes, and gives back
;; ---------------------------------------------------------------------------

(defvar studio-theme "studio-dark"
  "The theme `studio-mode' selects, or nil to keep the one in force.")

(defvar studio-mode-line-format
  '((" ⎇ %P" 55 mode-line-project " %P")
    ("  %!" 65 mode-line-findings)
    ("  %*" 90 nil)
    mode-line-format-right-align
    ("Ln %l, Col %c" 95 mode-line-position "%l:%c")
    ("   %e" 15 nil)
    ("   %M " 40 mode-line-mode " %M "))
  "The status line `studio-mode' shows: the project and the findings on the
left; the line, the column, the coding and the mode on the right.")

(defvar studio-settings
  '((tab-bar-show t) (tab-bar-label-format "%n") (menu-bar-mode t) (mouse-mode t))
  "The variables `studio-mode' sets, as (VARIABLE VALUE), and puts back.")

(defvar studio-global-modes
  '((global-display-line-numbers-mode . 1) (global-hl-line-mode . 1)
    (global-electric-pair-mode . 1) (global-whitespace-mode . 0))
  "The global modes `studio-mode' turns on, with 1, or off, with 0, and back.")

(defvar studio-menus
  '((("File" "New File") studio-new-file)
    (("File" "Open Folder...") studio-open-folder)
    (("File" "Preferences" "Settings") studio-open-settings)
    (("File" "Preferences" "Keyboard Shortcuts") studio-keyboard-shortcuts)
    (("File" "Preferences" "Color Theme...") spyglass-themes)
    (("File" "Close Editor") studio-close-editor)
    (("Selection" "Select All") studio-select-all)
    (("Selection" "Select Line") studio-select-line)
    (("Selection" "--") nil)
    (("Selection" "Copy Line Up") studio-copy-line-up)
    (("Selection" "Copy Line Down") studio-copy-line-down)
    (("Selection" "Move Line Up") move-line-up)
    (("Selection" "Move Line Down") move-line-down)
    (("Selection" "-- ") nil)
    (("Selection" "Add Next Occurrence") studio-add-next-occurrence)
    (("Selection" "Select All Occurrences") studio-select-all-occurrences)
    (("View" "Command Palette...") studio-command-palette)
    (("View" "--") nil)
    (("View" "Explorer") studio-toggle-explorer)
    (("View" "Problems") findings-list)
    (("View" "Terminal") studio-toggle-panel)
    (("View" "-- ") nil)
    (("View" "Word Wrap") studio-toggle-word-wrap)
    (("View" "Zoom In") text-scale-increase)
    (("View" "Zoom Out") text-scale-decrease)
    (("View" "Reset Zoom") studio-reset-zoom)
    (("Go" "Go to File...") studio-quick-open)
    (("Go" "Go to Symbol in Editor...") studio-goto-symbol)
    (("Go" "Go to Symbol in Workspace...") lsp-workspace-symbols)
    (("Go" "Go to Line...") studio-goto-line)
    (("Go" "--") nil)
    (("Go" "Go to Definition") lsp-find-definition)
    (("Go" "Go to References") lsp-find-references)
    (("Go" "Go Back") lsp-go-back)
    (("Go" "-- ") nil)
    (("Go" "Next Problem") next-error)
    (("Go" "Previous Problem") previous-error)
    (("Terminal" "New Terminal") studio-new-terminal)
    (("Terminal" "Toggle Terminal") studio-toggle-panel)
    (("Help" "Welcome") studio-welcome)
    (("Help" "Studio Manual") (manpage "studio")))
  "The menu entries `studio-mode' adds, as (PATH COMMAND), and takes away
when it is turned off. A label that begins with -- is a separator.")

(setq studio--saved nil) ; (VARIABLE . VALUE) of what studio-mode set

(defun studio--remember (variable)
  "Keep VARIABLE's value, the first time, for `studio-mode' to put back."
  (unless (assq variable studio--saved)
    (setq studio--saved
          (cons (cons variable (if (boundp variable) (eval variable) nil)) studio--saved))))

(defun studio--set (variable value)
  "Set VARIABLE to VALUE, keeping what it was."
  (studio--remember variable)
  (eval (list 'setq variable (list 'quote value))))

(defun studio--put-back ()
  "Put back each variable studio-mode set, and each global mode it turned."
  (dolist (saved studio--saved)
    (let ((mode (assq (car saved) studio-global-modes)))
      (if mode
          (unless (eq (and (eval (car saved)) t) (and (cdr saved) t))
            (funcall (car saved) (if (cdr saved) 1 0)))
          (eval (list 'setq (car saved) (list 'quote (cdr saved)))))))
  (setq studio--saved nil))

(defun studio--menus (on)
  "Add studio's menu entries when ON, or take them away: a menu of studio's
own goes whole."
  (dolist (entry studio-menus)
    (let ((path (car entry)))
      (cond (on (menu-bar-add path (nth 1 entry)))
            ((member (car path) studio--own-menus) (menu-bar-remove (car path)))
            (t (menu-bar-remove path))))))

(defconst studio--own-menus '("Selection" "View" "Go" "Terminal")
  "The menus studio adds, which go whole when it is turned off.")

(defun studio--global-keys (on)
  "Put studio's global keys in the global keymap when ON, or put back what
they ran."
  (dolist (binding studio-global-keys)
    (if on
        (progn
          (unless (assoc (car binding) studio--global-saved)
            (setq studio--global-saved
                  (cons (cons (car binding) (spyglass--global-binding (car binding)))
                        studio--global-saved)))
          (define-key nil (car binding) (nth 1 binding)))
        (let ((old (assoc (car binding) studio--global-saved)))
          (if (and old (eq (spyglass--global-binding (car binding)) (nth 1 binding)))
              (define-key nil (car binding) (cdr old))))))
  (unless on (setq studio--global-saved nil)))

(setq studio--global-saved nil)

(defun studio--turn-on ()
  "Put on studio's keys, look and workbench."
  ;; The global keys first: what they ran is read from the global keymap,
  ;; which the modes would hide.
  (studio--global-keys t)
  (set-minor-mode-policy 'studio-keys-mode 'allow :role 'view)
  (studio-global-keys-mode 1)
  (studio-global-edit-keys-mode 1)
  (studio--set 'term-keymap-exceptions
               (let ((keys term-keymap-exceptions))
                 (dolist (binding studio-global-keys)
                   (unless (member (car binding) keys)
                     (setq keys (append keys (list (car binding))))))
                 keys))
  (studio--set 'mode-line-format studio-mode-line-format)
  (dolist (setting studio-settings) (studio--set (car setting) (nth 1 setting)))
  (dolist (mode studio-global-modes)
    (studio--remember (car mode))
    (funcall (car mode) (cdr mode)))
  (when studio-theme
    (studio--remember 'current-theme)
    (select-theme studio-theme))
  (studio--menus t)
  (studio--claim-current))

(defun studio--turn-off ()
  "Take off studio's keys, look and workbench, and put back what it took."
  (studio--menus nil)
  (studio-global-edit-keys-mode 0)
  (studio-global-keys-mode 0)
  (set-minor-mode-policy 'studio-keys-mode 'inherit :role 'view)
  (studio--global-keys nil)
  (let ((theme (assq 'current-theme studio--saved)))
    (when theme
      (setq studio--saved (studio--without 'current-theme studio--saved))
      (if (cdr theme) (select-theme (cdr theme)) (reset-theme))))
  (studio--put-back)
  (if (studio--windows-showing studio--explorer-buffer) (studio-explorer-hide))
  (if (studio--panel-window) (studio-panel-hide))
  (setq studio--explorer-visible nil)
  (setq studio--panel-visible nil))

(defun studio--without (key alist)
  "ALIST without the entry of KEY."
  (let ((kept nil))
    (dolist (entry alist)
      (unless (eq (car entry) key) (setq kept (cons entry kept))))
    (reverse kept)))

(defun studio--claim-current ()
  "Make the buffer of the selected tab its editor, when it is one."
  (let ((name (window-buffer (studio--editor-window))))
    (if (studio--editor-buffer-p name) (studio--claim name))))

;; A language module names its faces with `define-face' as it loads, the
;; first time a file of it is opened, and that draws them as it ships them even
;; where the theme in force says otherwise: the theme's word is put back.
(setq studio--modes-seen nil)

(defun studio--keep-theme ()
  "Draw the faces of the theme in force as it says again, the first time a
buffer has its major mode."
  (when (and studio--on current-theme (not (memq (major-mode) studio--modes-seen)))
    (setq studio--modes-seen (cons (major-mode) studio--modes-seen))
    (dolist (entry (get (theme--symbol current-theme) 'faces))
      (set-face (nth 0 entry) (nth 1 entry) (nth 2 entry) (nth 3 entry)))))

(add-hook nil "major-mode-hook" 'studio--keep-theme)

(defcommand studio-mode (&optional arg) ("P")
  "Turn on, or off, the workbench: its keys, as `studio-keys' lists, its
theme, status line, tab bar and menus, the explorer on C-b and the terminal
panel on C-`, and a tab for each file opened. With no argument the other
way from how it is, with a positive one on, with zero or a negative one
off. Turned off, it puts back every key and setting it changed.

Example:
  (studio-mode 1)"
  (let ((on (cond ((null arg) (not studio--on))
                  ((and (numberp arg) (<= arg 0)) nil)
                  (t t))))
    (cond ((and on (not studio--on)) (setq studio--on t) (studio--turn-on))
          ((and (not on) studio--on) (studio--turn-off) (setq studio--on nil)))
    (message "studio-mode %s" (if on "on" "off"))
    on))

(provide 'studio)
