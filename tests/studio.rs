//! The studio plugin, loaded with spyglass, which it needs, as the editor
//! loads them: the keys and the look `studio-mode' takes and gives back, the
//! explorer, the panel, a tab for each file, the editing commands, Quick Open
//! and the manual page.
mod common;

use common::{Ctx, editor_with, plugin_dir, run};
use risp::LispExp;
use rsedit_core::Env;
use std::path::PathBuf;
use std::sync::Arc;

/// An editor with studio required, its mode on, and `term' standing in for
/// a shell: a buffer of role terminal named *term*, shown where the focus
/// is, which the tests can rename as a shell names its terminal.
fn studio() -> (Ctx, Arc<Env<Ctx>>) {
    let (ctx, env) = editor_with(&["studio", "spyglass"]);
    run(
        r#"(require 'studio)
           (defun term (&optional arg)
             (let ((name (if (member "*term*" (all-buffer-names)) "*term<2>*" "*term*")))
               (buffer-create name :role 'terminal)
               (switch-to-buffer name)
               name))
           (studio-mode 1)"#,
        &env,
        &ctx,
    );
    ctx.tick(&env);
    (ctx, env)
}

/// What SRC evaluates to, written with `%S', a string with its quotes.
fn show(src: &str, env: &Arc<Env<Ctx>>, ctx: &Ctx) -> String {
    match run(&format!("(format \"%S\" (list (progn {src})))"), env, ctx) {
        LispExp::String(text) => {
            let text = text.to_string();
            text[1..text.len() - 1].to_string()
        }
        other => panic!("{src} gave {other:?}"),
    }
}

/// A folder of the temporary directory with a few files, made afresh: a
/// project of its own, as the explorer and Quick Open read one.
fn project(name: &str) -> PathBuf {
    let root = std::env::temp_dir().join(format!("studio-test-{name}-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&root);
    std::fs::create_dir_all(root.join("src")).unwrap();
    std::fs::create_dir_all(root.join(".git")).unwrap();
    std::fs::write(root.join("src/main.rs"), "fn main() {}\n").unwrap();
    std::fs::write(root.join("README.md"), "one\ntwo\nthree\n").unwrap();
    std::fs::write(root.join("notes.txt"), "notes\n").unwrap();
    root
}

fn path(root: &std::path::Path, file: &str) -> String {
    root.join(file).display().to_string()
}

#[test]
fn the_mode_takes_the_keys_and_the_look_and_gives_them_back() {
    let (ctx, env) = editor_with(&["studio", "spyglass"]);
    run("(require 'studio)", &env, &ctx);
    let probe = r#"(list (key-binding "C-s") (key-binding "C-c") (key-binding "<backspace>")
                         (key-binding "C-j") current-theme mode-line-format tab-bar-show
                         tab-bar-label-format term-keymap-exceptions global-hl-line-mode
                         global-whitespace-mode
                         (mapcar (lambda (menu) (if (consp menu) (car menu) menu)) (menu-bar-items)))"#;
    let before = show(probe, &env, &ctx);

    run("(studio-mode 1)", &env, &ctx);
    assert_eq!(
        show(
            r#"(list (key-binding "C-s") (key-binding "C-c") (key-binding "C-k C-o")
                     (key-binding "C-j"))"#,
            &env,
            &ctx
        ),
        r#"(("C-s" (studio-save) "minor") ("C-c" (studio-copy) "minor") ("C-k C-o" (studio-open-folder) "minor") ("C-j" (studio-toggle-panel) "minor"))"#
    );
    assert_eq!(show("current-theme", &env, &ctx), "\"studio-dark\"");
    assert_eq!(show("tab-bar-show", &env, &ctx), "t");
    assert_eq!(
        show("(member \"C-j\" term-keymap-exceptions)", &env, &ctx),
        "(\"C-j\" \"<f1>\")",
        "the terminal passes the panel's keys on"
    );
    let menus = show(
        "(mapcar (lambda (menu) (if (consp menu) (car menu) menu)) (menu-bar-items))",
        &env,
        &ctx,
    );
    for menu in ["Selection", "View", "Go", "Terminal"] {
        assert!(menus.contains(menu), "{menu} in {menus}");
    }

    run("(studio-mode 0)", &env, &ctx);
    assert_eq!(show(probe, &env, &ctx), before, "everything as it was");
}

#[test]
fn a_mode_of_its_own_keeps_its_keys_under_the_editing_keys() {
    let (ctx, env) = studio();
    run(
        r#"(make-mode 'probe-mode)
           (setq probed nil)
           (defcommand probe-tab () nil (setq probed 'tab))
           (define-key 'probe-mode "<tab>" 'probe-tab)
           (buffer-create "probe" :mode 'probe-mode)
           (switch-to-buffer "probe")"#,
        &env,
        &ctx,
    );
    assert_eq!(
        show("(nth 1 (key-binding \"<tab>\"))", &env, &ctx),
        "(studio-tab)"
    );
    ctx.run_named_command("studio-tab", &env);
    assert_eq!(show("probed", &env, &ctx), "tab", "the mode's Tab runs");
}

#[test]
fn the_explorer_lists_the_folder_and_opens_folders_in_place() {
    let (ctx, env) = studio();
    let root = project("explorer");
    run(
        &format!("(setq studio-explorer-folder \"{}/\")", root.display()),
        &env,
        &ctx,
    );
    ctx.run_named_command("studio-toggle-explorer", &env);
    assert_eq!(
        show("(mapcar 'window-buffer (window-list))", &env, &ctx),
        "(\"*Explorer*\" \"*scratch*\")",
        "the explorer on the left"
    );
    assert_eq!(
        show("(window-buffer (selected-window))", &env, &ctx),
        "\"*scratch*\"",
        "the focus stays in the editor"
    );
    let listing = |ctx: &Ctx, env: &Arc<Env<Ctx>>| {
        show(
            "(mapcar (lambda (row) (file-name-nondirectory (directory-file-name (car row)))) studio--explorer-rows)",
            env,
            ctx,
        )
    };
    assert_eq!(
        listing(&ctx, &env),
        "(\"src\" \"README.md\" \"notes.txt\")",
        "folders first, .git left out"
    );

    run(
        r#"(select-window (car (studio--windows-showing "*Explorer*")))
           (goto-line 3)"#,
        &env,
        &ctx,
    );
    ctx.run_named_command("studio-explorer-activate", &env);
    assert_eq!(
        listing(&ctx, &env),
        "(\"src\" \"main.rs\" \"README.md\" \"notes.txt\")",
        "the folder opened under its row"
    );
    run("(goto-line 4)", &env, &ctx);
    ctx.run_named_command("studio-explorer-activate", &env);
    ctx.tick(&env);
    assert_eq!(
        show(
            "(list (current-buffer) (tab-get 'studio-editor))",
            &env,
            &ctx
        ),
        "(\"main.rs\" \"main.rs\")",
        "the file opened in the editor, which is the tab's"
    );
    assert!(
        show(
            "(with-current-buffer \"*Explorer*\" (lambda () (buffer-string)))",
            &env,
            &ctx
        )
        .starts_with("\" EXPLORER\\n ▾ STUDIO-TEST-EXPLORER"),
        "the title, and the folder's name in capitals"
    );
}

#[test]
fn each_file_has_a_tab_and_a_file_open_already_brings_its_tab_up() {
    let (ctx, env) = studio();
    let root = project("tabs");
    run(
        &format!("(find-file \"{}\")", path(&root, "README.md")),
        &env,
        &ctx,
    );
    ctx.tick(&env);
    assert_eq!(
        show("(tab-list)", &env, &ctx),
        "(0)",
        "the first file takes *scratch*'s place"
    );
    run(
        &format!("(find-file \"{}\")", path(&root, "notes.txt")),
        &env,
        &ctx,
    );
    ctx.tick(&env);
    assert_eq!(
        show(
            "(list (tab-list) (selected-tab) (mapcar (lambda (tab) (tab-get 'studio-editor tab)) (tab-list)) (tab-name (selected-tab)))",
            &env,
            &ctx
        ),
        "((0 1) 1 (\"README.md\" \"notes.txt\") \"notes.txt\")",
        "the second in a tab of its own, named after it"
    );
    run("(switch-to-buffer \"README.md\")", &env, &ctx);
    ctx.tick(&env);
    assert_eq!(
        show(
            "(list (tab-list) (selected-tab) (window-buffer (selected-window)))",
            &env,
            &ctx
        ),
        "((0 1) 0 \"README.md\")",
        "back to the tab that has it"
    );
    ctx.run_named_command("studio-close-editor", &env);
    ctx.tick(&env);
    assert_eq!(
        show("(list (tab-list) (tab-get 'studio-editor))", &env, &ctx),
        "((1) \"notes.txt\")",
        "closing the file closes its tab"
    );
}

#[test]
fn the_panel_opens_a_terminal_and_closes_from_it_even_renamed() {
    let (ctx, env) = studio();
    ctx.run_named_command("studio-toggle-panel", &env);
    assert_eq!(
        show(
            "(list (mapcar 'window-buffer (window-list)) (current-buffer))",
            &env,
            &ctx
        ),
        "((\"*scratch*\" \"*term*\") \"*term*\")",
        "a terminal along the bottom, with the focus"
    );
    run(
        "(with-current-buffer \"*term*\" (lambda () (rename-buffer \"bash: ~\")))",
        &env,
        &ctx,
    );
    ctx.run_named_command("studio-toggle-panel", &env);
    assert_eq!(
        show(
            "(list (mapcar 'window-buffer (window-list)) (current-buffer))",
            &env,
            &ctx
        ),
        "((\"*scratch*\") \"*scratch*\")",
        "the panel closed, the focus back in the editor"
    );
    ctx.run_named_command("studio-toggle-panel", &env);
    assert_eq!(
        show("(mapcar 'window-buffer (window-list))", &env, &ctx),
        "(\"*scratch*\" \"bash: ~\")",
        "the same terminal again"
    );
}

#[test]
fn copy_takes_the_line_and_what_is_typed_replaces_the_selection() {
    let (ctx, env) = studio();
    run(
        r#"(insert "  alpha\nbeta\ngamma")
           (goto-line 1)"#,
        &env,
        &ctx,
    );
    ctx.run_named_command("studio-copy", &env);
    run("(goto-line 3)", &env, &ctx);
    ctx.run_named_command("studio-paste", &env);
    assert_eq!(
        show("(buffer-string)", &env, &ctx),
        "\"  alpha\\nbeta\\n  alpha\\ngamma\"",
        "a line copied whole goes above"
    );

    run("(goto-line 2) (set-mark (point)) (end-of-line)", &env, &ctx);
    ctx.run_named_command("studio-copy", &env);
    run(
        "(goto-line 1) (end-of-line) (set-mark (- (point) 5))",
        &env,
        &ctx,
    );
    ctx.run_named_command("yank", &env);
    assert_eq!(
        show("(buffer-string)", &env, &ctx),
        "\"  beta\\nbeta\\n  alpha\\ngamma\"",
        "the paste took the selection's place"
    );

    ctx.run_named_command("studio-home", &env);
    assert_eq!(show("(current-column)", &env, &ctx), "2");
    ctx.run_named_command("studio-home", &env);
    assert_eq!(show("(current-column)", &env, &ctx), "0");
}

#[test]
fn quick_open_turns_into_the_picker_its_prefix_names() {
    let (ctx, env) = studio();
    let root = project("quick");
    run(
        &format!(
            "(find-file \"{}\") (spyglass-pick 'studio-quick-open)",
            path(&root, "README.md")
        ),
        &env,
        &ctx,
    );
    let title = |input: &str| {
        show(
            &format!("(spyglass--match \"{input}\") (spyglass--opt :title)"),
            &env,
            &ctx,
        )
    };
    assert_eq!(title(">save"), "\"Commands\"");
    assert_eq!(title("@"), "\"Definitions\"");
    assert_eq!(title(":2"), "\"Go to Line\"");
    assert_eq!(
        show("spyglass--matches", &env, &ctx),
        "((\"Go to line 2 of 4\" . 2))"
    );
    assert!(title("rea").starts_with("\"Quick Open"));
}

/// A language's module names its faces as it loads, after the theme: the
/// editor leaves the ones the theme names as the theme says.
#[test]
fn the_theme_holds_when_a_language_names_its_faces() {
    let (ctx, env) = studio();
    run(
        r#"(make-mode 'probe-lang-mode)
           (define-face 'doc-comment "bright-cyan" nil '("italic"))
           (buffer-create "probe.x" :mode 'probe-lang-mode)"#,
        &env,
        &ctx,
    );
    assert_eq!(
        show("(face-style 'doc-comment)", &env, &ctx),
        "(\"#6a9955\" nil)"
    );
}

#[test]
fn the_welcome_page_writes_the_keys_as_the_workbench_editors_do() {
    let (ctx, env) = studio();
    assert_eq!(
        show(
            "(mapcar 'studio-key-label '(\"C-k C-o\" \"<f1>\" \"C-S-p\" \"M-S-<down>\" \"C--\"))",
            &env,
            &ctx
        ),
        "(\"Ctrl+K Ctrl+O\" \"F1\" \"Ctrl+Shift+P\" \"Alt+Shift+Down\" \"Ctrl+-\")"
    );
    ctx.run_named_command("studio-welcome", &env);
    let page = show("(buffer-string)", &env, &ctx);
    assert!(
        page.contains("Quick Open...                 Ctrl+P"),
        "{page}"
    );
    assert_eq!(
        show(
            "(cdr (assoc (line-number-at-point) (buffer-get 'studio--targets)))",
            &env,
            &ctx
        ),
        "studio-new-file",
        "the cursor on the first link"
    );
}

#[test]
fn the_manual_lists_every_public_name() {
    let dir = plugin_dir("studio");
    let manual = std::fs::read_to_string(dir.join("man/studio.txt")).unwrap();
    let synopsis = &manual[manual.find("SYNOPSIS").unwrap()..manual.find("DESCRIPTION").unwrap()];
    assert!(manual.lines().all(|line| line.chars().count() <= 80));
    for entry in std::fs::read_dir(&dir).unwrap() {
        let file = entry.unwrap().path();
        if file.extension().is_none_or(|ext| ext != "lisp") {
            continue;
        }
        for line in std::fs::read_to_string(&file).unwrap().lines() {
            for head in ["(defun studio-", "(defcommand studio-", "(defvar studio-"] {
                if let Some(rest) = line.strip_prefix(head) {
                    let name = format!(
                        "studio-{}",
                        rest.split(|c: char| c == ' ' || c == ')').next().unwrap()
                    );
                    if !name.contains("--") {
                        assert!(
                            synopsis.contains(&format!("({name})"))
                                || synopsis.contains(&format!("({name} "))
                                || synopsis.lines().any(|l| l.trim() == name),
                            "{name} of {} is in the SYNOPSIS",
                            file.display()
                        );
                    }
                }
            }
        }
    }
}
