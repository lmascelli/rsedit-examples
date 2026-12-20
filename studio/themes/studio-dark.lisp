;;; studio-dark --- the dark workbench the studio plugin was drawn for.
;;;
;;; A charcoal page with light grey text; blue for what the language says,
;;; pale yellow for what you call, teal for what things are, salmon for
;;; what is quoted and a muted green for comments. The side bar and the tab
;;; bar are a shade darker than the page, the tab being edited takes the
;;; page's colour, and the status line is a strip of blue with white text.
;;;
;;; Entry format: (FACE FOREGROUND BACKGROUND ATTRIBUTES) -- the same four
;;; arguments `set-face' takes, so a theme is written the way a face is set.

(put 'studio-dark-theme 'faces
     '(;; The page itself
       (default             "#d4d4d4" "#1e1e1e" nil)
       (region              nil       "#264f78" nil)
       (hl-line             nil       "#2a2d2e" nil)
       (minibuffer-prompt   "#3794ff" nil       ("bold"))
       (fill-column-indicator "#404040" nil     nil)
       (truncation-indicator "#858585" nil      nil)

       ;; Furniture: the gutter, the status line, the rule between windows
       (line-number         "#6e7681" nil       nil)
       (line-number-current "#cccccc" nil       nil)
       (mode-line           "#ffffff" "#007acc" nil)
       (mode-line-inactive  "#cccccc" "#3c3c3c" nil)
       (mode-line-buffer    "#ffffff" nil       ("bold"))
       (mode-line-mode      "#ffffff" nil       nil)
       (mode-line-position  "#ffffff" nil       nil)
       (mode-line-project   "#ffffff" nil       nil)
       (mode-line-findings  "#ffffff" nil       nil)
       (window-separator    "#444444" nil       nil)
       (tab-bar             "#969696" "#252526" nil)
       (tab-bar-tab         "#ffffff" "#1e1e1e" ("bold"))
       (tab-bar-tab-inactive "#969696" "#2d2d2d" nil)

       ;; The menus a terminal draws
       (menu                "#cccccc" "#252526" nil)
       (menu-selected       "#ffffff" "#04395e" nil)
       (menu-disabled       "#6e7681" "#252526" nil)

       ;; The grammar
       (keyword             "#569cd6" nil       nil)
       (type                "#4ec9b0" nil       nil)
       (function            "#dcdcaa" nil       nil)
       (builtin             "#c586c0" nil       nil)
       (string              "#ce9178" nil       nil)
       (comment             "#6a9955" nil       nil)
       (doc-comment         "#6a9955" nil       nil)
       (attribute           "#9cdcfe" nil       nil)
       (preprocessor        "#c586c0" nil       nil)
       (error               "#f14c4c" nil       ("bold"))

       ;; Marks: search and replace, result listings, inline previews
       (replace-match       "#ffffff" "#9e6a03" nil)
       (lazy-highlight      nil       "#623315" nil)
       (isearch-current     "#ffffff" "#9e6a03" ("bold"))
       (show-paren-match    nil       "#3a3d41" ("bold"))
       (show-paren-mismatch "#ffffff" "#f14c4c" ("bold"))
       (trailing-whitespace nil       "#5a1d1d" nil)
       (results-here        nil       "#04395e" nil)
       (results-target      nil       "#2a2d2e" nil)
       (finding-error       "#f14c4c" nil       ("underline"))
       (finding-error-sign  "#f14c4c" nil       ("bold"))
       (finding-warning     "#cca700" nil       ("underline"))
       (finding-warning-sign "#cca700" nil      ("bold"))
       (finding-info        "#3794ff" nil       ("underline"))
       (finding-info-sign   "#3794ff" nil       ("bold"))
       (finding-hint        "#6e7681" nil       ("underline"))
       (finding-hint-sign   "#6e7681" nil       ("bold"))
       (preview             "#858585" nil       ("italic"))
       (completion-match    "#18a3ff" nil       ("bold"))
       (completion-annotation "#858585" nil     nil)
       (manpage-bold        "#dcdcaa" nil       ("bold"))
       (manpage-underline   "#4ec9b0" nil       ("underline"))

       ;; The side bar
       (studio-sidebar-title   "#bbbbbb" nil       ("bold"))
       (studio-sidebar-root    "#cccccc" nil       ("bold"))
       (studio-sidebar-chevron "#c5c5c5" nil       nil)
       (studio-sidebar-folder  "#cccccc" nil       nil)
       (studio-sidebar-file    "#cccccc" nil       nil)
       (studio-sidebar-active  "#ffffff" "#37373d" ("bold"))
       (studio-welcome-title   "#cccccc" nil       ("bold"))
       (studio-welcome-heading "#cccccc" nil       ("bold"))
       (studio-welcome-link    "#3794ff" nil       nil)
       (studio-welcome-key     "#858585" nil       nil)
       (studio-welcome-path    "#858585" nil       nil)

       ;; The pickers: Quick Open and the command palette
       (spyglass-border        "#454545" nil       nil)
       (spyglass-prompt-border "#007acc" nil       nil)
       (spyglass-title         "#ffffff" "#007acc" ("bold"))
       (spyglass-results-title "#ffffff" "#3c3c3c" ("bold"))
       (spyglass-preview-title "#ffffff" "#3c3c3c" ("bold"))
       (spyglass-prompt-prefix "#3794ff" nil       ("bold"))
       (spyglass-counter       "#858585" nil       nil)
       (spyglass-hint          "#6e7681" nil       nil)
       (spyglass-selection     "#ffffff" "#04395e" nil)
       (spyglass-caret         "#3794ff" "#04395e" ("bold"))
       (spyglass-match         "#2aaaff" nil       ("bold"))
       (spyglass-mark          "#cca700" nil       ("bold"))
       (spyglass-annotation    "#858585" nil       nil)
       (spyglass-preview-line  nil       "#264f78" nil)
       (spyglass-line-number   "#6e7681" nil       nil)
       (spyglass-empty         "#858585" nil       ("italic"))
       (spyglass-icon          "#519aba" nil       nil)
       (spyglass-icon-directory "#c5c5c5" nil      nil)
       (spyglass-icon-code     "#e37933" nil       nil)
       (spyglass-icon-lisp     "#a074c4" nil       nil)
       (spyglass-icon-text     "#519aba" nil       nil)
       (spyglass-icon-config   "#cbcb41" nil       nil)
       (spyglass-icon-script   "#8dc149" nil       nil)
       (spyglass-icon-media    "#a074c4" nil       nil)
       (spyglass-icon-special  "#6e7681" nil       nil)
       (spyglass-logo-1        "#3794ff" nil       ("bold"))
       (spyglass-logo-2        "#3794ff" nil       ("bold"))
       (spyglass-logo-3        "#3794ff" nil       ("bold"))
       (spyglass-logo-4        "#3794ff" nil       ("bold"))
       (spyglass-logo-5        "#3794ff" nil       ("bold"))
       (spyglass-logo-6        "#3794ff" nil       ("bold"))
       (spyglass-dashboard-key "#ffffff" "#007acc" ("bold"))
       (spyglass-dashboard-heading "#cccccc" nil   ("bold"))))
