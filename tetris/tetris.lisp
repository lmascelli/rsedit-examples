;;; tetris.lisp --- Tetris for rsedit.

;; This section enumerate the other modules needed by this plugin.
;; The `'command module is needed to use the `defcommand macro.
(require 'commands)

;; Define a name for the buffer that will host the tetris game
(defconst tetris--buffer "*tetris*")

;; Tetris will be a buffer where keys have a special behaviour,
;; different from those of programming modes for example. For this
;; reason we need to create a new mode for bind the new key maps.
(make-mode 'tetris-mode)

(defcommand tetris () nil ; This will be a command that the use can invoke with M-x,
  ; nil means that no parameter will be prompted for
  "Open the Tetris buffer."
  (buffer-create tetris--buffer 'tetris-mode) ; Create a buffer named tetris--buffer in tetris-mode
  (switch-to-buffer tetris--buffer) ; switch to that buffer
  (unless (buffer-get 'tetris-board)
    (buffer-put 'tetris-board (tetris--emptry-board))) ; create the tetris grid and asoociate id
  ; to the buffer
  (unless (buffer-get 'tetris-rows)
    (tetris--prepare-display))
  (unless (buffer-get 'tetris-shape)
    (tetris--spawn))
  (tetris--draw)
  )

(defun tetris--emptry-board ()
  "Return a new empty board with twenty rows and ten cells."
  (let ((rows nil))
    (dotimes (i 20)
      (setq rows (cons "          " rows)))
    rows))

(defun tetris--prepare-display ()
  "Create the frame and remember where each row is drawn."
  (set-buffer-read-only nil)
  (clear-buffer)
  (insert "TETRIS\n\n+--------------------+\n")

  (let ((anchors nil))
    (dotimes (y 20)
      (insert "|")
      (setq anchors (cons (point) anchors)) ; register the point between || so we can draw from it later
      (insert "|\n"))
    (buffer-put 'tetris-rows (reverse anchors)))

  (insert "+--------------------+\n")
  (goto-char (point-min))
  (set-buffer-modified-p nil)
  (set-buffer-read-only t))

(defun tetris--draw ()
  "Display the board and the active piece."
  (clear-virtual-text 'tetris)

  (let ((board (buffer-get 'tetris-board))
        (anchors (buffer-get 'tetris-rows)))
    (dotimes (y 20)
      (dotimes (x 10)
        (let* ((cell (substring (nth y board) x (1+ x)))
               (active (tetris--active-cell-p x y)))
          (make-virtual-text
           (nth y anchors)
           (if (or active (not (string= cell " ")))
               "[]" " .")
           (if active 'type 'comment)
           0
           'tetris))))))

(defconst tetris--shape-t
          '((1 0)
            (0 1) (1 1) (2 1)))

(defun tetris--spawn ()
  "Place a T piece near the top of the board."
  (buffer-put 'tetris-shape tetris--shape-t)
  (buffer-put 'tetris-x 3)
  (buffer-put 'tetris-y 0))

(defun tetris--active-cell-p (x y)
  "Return true when the active piece occupies board cell X, Y."
  (let ((local-x (- x (buffer-get 'tetris-x)))
        (local-y (- y (buffer-get 'tetris-y))))
    (not (null (member (list local-x local-y)
                       (buffer-get 'tetris-shape))))))

(defun tetris--fits (shape x y)
  "Return true when SHAPE can occupy position X, Y."
  (let ((ok t)
        (board (buffer-get 'tetris-board)))
    (dolist (cell shape)
      (let ((cx (+ x (car cell)))
            (cy (+ y (nth 1 cell))))
        (unless
          (and (>= cx 0) (< cx 10)
               (>= cy 0) (< cy 20)
               (string=
                (substring (nth cy board) cx (1+ cx))
                " "))
          (setq ok nil))))
    ok))

;; This statement declare the plugin module and tells the loader
;; that tetris has been loaded.
(provide 'tetris)