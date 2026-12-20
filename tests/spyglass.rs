//! The spyglass plugin, loaded as the editor loads it, against the core it
//! stands on: floating windows without a border (`:border nil`), the mode a
//! file would open in (`auto-mode-for`), the prompt's machinery.
mod common;

use common::{Ctx, editor, floats, run};
use risp::LispExp;
use rsedit_core::{Env, RenderableWindowView};
use std::sync::Arc;

/// An editor with spyglass required.
fn spyglass() -> (Ctx, Arc<Env<Ctx>>) {
    let (ctx, env) = editor("spyglass");
    run("(require 'spyglass)", &env, &ctx);
    (ctx, env)
}

/// The panes of a picker on screen, from the bottom one to the top one.
fn panes(ctx: &Ctx, env: &Arc<Env<Ctx>>) -> Vec<RenderableWindowView> {
    floats(ctx, env, |name| {
        name.starts_with(" *spyglass") || name == "*Minibuffer*"
    })
}

const COLOURS: &str = r#"
    (setq chosen nil)
    (spyglass-define-source 'colours
      :title "Colours"
      :items (lambda () '("crimson" "cyan" "cornflower"))
      :preview (lambda (name) (list 'text (concat "A shade of " name)))
      :action (lambda (name how) (setq chosen (list name how))))"#;

#[test]
fn a_picker_opens_borderless_panes_over_a_frame_of_its_own() {
    let (ctx, env) = spyglass();
    let origin = run("(current-buffer)", &env, &ctx);
    run(COLOURS, &env, &ctx);
    run("(spyglass-pick 'colours)", &env, &ctx);

    let views = panes(&ctx, &env);
    let names: Vec<_> = views.iter().map(|view| view.buffer_name.as_str()).collect();
    assert_eq!(
        names,
        [
            " *spyglass-frame*",
            " *spyglass-results*",
            " *spyglass-preview*",
            "*Minibuffer*"
        ],
        "the frames below, the prompt on top"
    );
    assert!(
        views.iter().all(|view| !view.has_border),
        "the plugin draws the frames"
    );
    assert_eq!(
        run("(current-buffer)", &env, &ctx),
        LispExp::string("*Minibuffer*".to_string()),
        "typing goes to the prompt"
    );

    let frame = &views[0].lines;
    assert!(
        frame
            .iter()
            .any(|row| row.contains("╭") && row.contains("Colours"))
    );
    assert!(
        frame.iter().any(|row| row.contains("3/3")),
        "the prompt counts the matches"
    );
    assert!(
        views[1].lines[0].contains("crimson"),
        "the best candidate first"
    );
    assert!(
        views[2]
            .lines
            .iter()
            .any(|row| row.contains("A shade of crimson"))
    );

    run("(spyglass-quit)", &env, &ctx);
    assert!(
        panes(&ctx, &env).is_empty(),
        "closing takes every pane away"
    );
    assert_eq!(
        run("(current-buffer)", &env, &ctx),
        origin,
        "and goes back where it was"
    );
    assert_eq!(run("chosen", &env, &ctx), LispExp::nil());
}

#[test]
fn what_is_typed_narrows_the_list_and_return_acts_on_the_selection() {
    let (ctx, env) = spyglass();
    run(COLOURS, &env, &ctx);
    run("(spyglass-pick 'colours \"cy\")", &env, &ctx);
    assert_eq!(run("spyglass--count", &env, &ctx), LispExp::number(1.0));
    assert_eq!(
        run("(spyglass-selected)", &env, &ctx),
        LispExp::string("cyan".to_string())
    );
    run("(spyglass-select-right)", &env, &ctx);
    assert!(panes(&ctx, &env).is_empty());
    assert_eq!(
        run("chosen", &env, &ctx),
        LispExp::proper_list(vec![
            LispExp::string("cyan".to_string()),
            LispExp::symbol("right".to_string())
        ])
    );
}

#[test]
fn words_typed_apart_must_all_match() {
    let (ctx, env) = spyglass();
    assert_eq!(
        run(
            r#"(spyglass--filter "core lisp" '("a/core.rs" "b/core.lisp" "c/main.lisp"))"#,
            &env,
            &ctx
        ),
        LispExp::proper_list(vec![LispExp::string("b/core.lisp".to_string())])
    );
}

#[test]
fn a_move_redraws_the_list_at_once_and_the_preview_once_the_keys_stop() {
    let (ctx, env) = spyglass();
    run(COLOURS, &env, &ctx);
    run("(spyglass-pick 'colours)", &env, &ctx);
    run("(spyglass-next) (spyglass-next) (spyglass-previous)", &env, &ctx);

    let views = panes(&ctx, &env);
    let caret = |lines: &[String]| {
        lines
            .iter()
            .position(|row| row.contains("▌"))
            .expect("a row is selected")
    };
    assert_eq!(caret(&views[1].lines), 1, "the list follows every move");
    assert!(
        views[2]
            .lines
            .iter()
            .any(|row| row.contains("A shade of crimson")),
        "the preview waits for the keys to stop"
    );

    let moved = views[1].lines.clone();
    run("(spyglass--draw-results)", &env, &ctx);
    assert_eq!(
        panes(&ctx, &env)[1].lines,
        moved,
        "the rows drawn again on their own are those of the whole list"
    );

    run("(spyglass--settle-if spyglass--generation)", &env, &ctx);
    let selected = run("(spyglass-selected)", &env, &ctx);
    let LispExp::String(name) = selected else {
        panic!("a candidate is selected: {selected:?}")
    };
    assert!(
        panes(&ctx, &env)[2]
            .lines
            .iter()
            .any(|row| row.contains(&format!("A shade of {name}"))),
        "and then shows the selection"
    );
    run("(spyglass-quit)", &env, &ctx);
}

#[test]
fn a_mark_put_on_the_last_candidate_is_drawn() {
    let (ctx, env) = spyglass();
    run(COLOURS, &env, &ctx);
    run("(spyglass-pick 'colours)", &env, &ctx);
    run("(spyglass-last) (spyglass-toggle-mark)", &env, &ctx);
    let rows = &panes(&ctx, &env)[1].lines;
    assert!(rows[2].contains("●"), "the mark shows: {rows:?}");
    run("(spyglass-quit)", &env, &ctx);
}

/// What KEY runs in the global keymap, as spyglass reads it: a command's
/// name, or the form it is bound to.
fn bound(key: &str, env: &Arc<Env<Ctx>>, ctx: &Ctx) -> LispExp<Ctx> {
    run(&format!("(spyglass--global-binding \"{key}\")"), env, ctx)
}

#[test]
fn the_mode_gives_the_keys_of_the_editors_commands_to_the_pickers_and_back() {
    let (ctx, env) = spyglass();
    run("(define-key nil \"C-c z\" 'switch-to-buffer-prompt)", &env, &ctx);
    let keys = ["C-x b", "C-c z", "M-x", "C-h f", "C-h v", "C-x p f", "C-x C-f"];
    let before: Vec<_> = keys.iter().map(|key| bound(key, &env, &ctx)).collect();
    assert_eq!(before[0], LispExp::symbol("switch-to-buffer-prompt".to_string()));
    assert_eq!(before[2], LispExp::symbol("command-execute-prompt".to_string()));

    run("(spyglass-mode 1)", &env, &ctx);
    let pickers = [
        "spyglass-buffers",
        "spyglass-buffers",
        "spyglass-commands",
        "spyglass-describe-function",
        "spyglass-describe-variable",
        "spyglass-find-files",
    ];
    for (key, picker) in keys.iter().zip(pickers) {
        assert_eq!(
            bound(key, &env, &ctx),
            LispExp::symbol(picker.to_string()),
            "{key} runs the picker"
        );
    }
    assert_eq!(
        bound("C-x C-f", &env, &ctx),
        before[6],
        "a command no picker stands for keeps its key"
    );

    run("(spyglass-mode -1)", &env, &ctx);
    let after: Vec<_> = keys.iter().map(|key| bound(key, &env, &ctx)).collect();
    assert_eq!(after, before, "every key runs again what it ran");
}

#[test]
fn a_key_bound_while_the_mode_is_on_stays_bound() {
    let (ctx, env) = spyglass();
    run("(spyglass-mode 1)", &env, &ctx);
    run("(define-key nil \"C-x b\" 'buffer-list)", &env, &ctx);
    run("(spyglass-mode -1)", &env, &ctx);
    assert_eq!(
        bound("C-x b", &env, &ctx),
        LispExp::symbol("buffer-list".to_string())
    );
}

/// A folder of its own for a test, NAME in it, with FILES, (name, text), and
/// the editor visiting the first of them.
fn a_folder_of(
    name: &str,
    files: &[(&str, &str)],
    env: &Arc<Env<Ctx>>,
    ctx: &Ctx,
) -> std::path::PathBuf {
    let dir = std::env::temp_dir().join(format!("spyglass-{name}-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    for (file, text) in files {
        std::fs::write(dir.join(file), text).unwrap();
    }
    let first = dir.join(files[0].0);
    run(
        &format!("(find-file {:?})", first.display().to_string()),
        env,
        ctx,
    );
    dir
}

/// Type TEXT at the open picker's prompt, as keys would.
fn type_in(text: &str, env: &Arc<Env<Ctx>>, ctx: &Ctx) {
    run(&format!("(insert {text:?}) (spyglass--watch)"), env, ctx);
}

/// Let the editor wait for input, as its host does, until WHAT is true.
fn wait_until(what: &str, env: &Arc<Env<Ctx>>, ctx: &Ctx) {
    for _ in 0..200 {
        if !run(what, env, ctx).is_nil() {
            return;
        }
        let frame = ctx.snapshot(env, common::W, common::H);
        ctx.next_redraw_in(env, &frame);
        std::thread::sleep(std::time::Duration::from_millis(20));
        ctx.tick(env);
    }
    panic!("never {what}");
}

#[test]
fn the_files_are_searched_as_you_type_and_the_list_is_left_to_walk() {
    let (ctx, env) = spyglass();
    let dir = a_folder_of(
        "grep",
        &[
            ("a.rs", "fn alpha() {}\nlet x = alpha;\n"),
            ("b.txt", "nothing here\n"),
        ],
        &env,
        &ctx,
    );
    run("(spyglass-grep)", &env, &ctx);
    type_in("alpha", &env, &ctx);
    assert!(
        run("(spyglass--grep-empty)", &env, &ctx) == LispExp::string("Searching…".to_string()),
        "the search waits for the keys to stop"
    );
    wait_until(
        "(and (= spyglass--count 2) (not (spyglass--filling-p spyglass--grep-buffer)))",
        &env,
        &ctx,
    );

    let rows = &panes(&ctx, &env)[1].lines;
    assert!(rows[0].contains("a.rs:1: fn alpha() {}"), "{rows:?}");
    assert!(rows[1].contains("a.rs:2: let x = alpha;"), "{rows:?}");
    assert_eq!(
        run(
            "(spyglass--matched (spyglass-selected) (car (spyglass-selected)))",
            &env,
            &ctx
        ),
        run("'(15 14 13 12 11)", &env, &ctx),
        "the match is lit up, after the path and the line"
    );
    assert!(
        panes(&ctx, &env)[2]
            .lines
            .iter()
            .any(|row| row.contains("fn alpha")),
        "the preview shows the file"
    );

    let list = run("spyglass--grep-buffer", &env, &ctx);
    run("(spyglass-next) (spyglass-select)", &env, &ctx);
    assert_eq!(
        run("(results-buffer)", &env, &ctx),
        list,
        "the list is the one to walk"
    );
    assert_eq!(
        run("(list (current-buffer) (line-number-at-point))", &env, &ctx),
        run("'(\"a.rs\" 2)", &env, &ctx)
    );
    run("(previous-error)", &env, &ctx);
    assert_eq!(
        run("(list (current-buffer) (line-number-at-point))", &env, &ctx),
        run("'(\"a.rs\" 1)", &env, &ctx),
        "M-g p goes on from the place chosen"
    );
    let _ = std::fs::remove_dir_all(dir);
}

#[test]
fn a_search_closed_unanswered_leaves_no_list_behind() {
    let (ctx, env) = spyglass();
    let dir = a_folder_of("cancel", &[("a.txt", "one\ntwo\n")], &env, &ctx);
    run("(spyglass-grep)", &env, &ctx);
    type_in("one", &env, &ctx);
    wait_until("(= spyglass--count 1)", &env, &ctx);
    run("(spyglass-quit)", &env, &ctx);
    assert!(run("(results-buffer)", &env, &ctx).is_nil());
    assert!(
        run("(results-state \"*Grep*\")", &env, &ctx).is_nil(),
        "the list made is closed"
    );
    let _ = std::fs::remove_dir_all(dir);
}

#[test]
fn a_line_that_matches_twice_is_listed_once() {
    let (ctx, env) = spyglass();
    let dir = a_folder_of("twice", &[("a.txt", "ab ab\ncd\n")], &env, &ctx);
    run("(spyglass-occur)", &env, &ctx);
    type_in("ab", &env, &ctx);
    assert_eq!(run("spyglass--count", &env, &ctx), LispExp::number(1.0));
    assert_eq!(
        run(
            "(spyglass--result-highlight (spyglass-selected))",
            &env,
            &ctx
        ),
        run("'((3 . 5) (6 . 8))", &env, &ctx)
    );
    run("(spyglass-quit)", &env, &ctx);
    let _ = std::fs::remove_dir_all(dir);
}

#[test]
fn occur_lists_the_lines_of_the_buffer_as_you_type() {
    let (ctx, env) = spyglass();
    let dir = a_folder_of(
        "occur",
        &[("a.txt", "red apple\ngreen pear\nred cherry\n")],
        &env,
        &ctx,
    );
    run("(spyglass-occur)", &env, &ctx);
    type_in("red", &env, &ctx);
    assert_eq!(run("spyglass--count", &env, &ctx), LispExp::number(2.0));
    let rows = &panes(&ctx, &env)[1].lines;
    assert!(rows[0].contains("1: red apple"), "{rows:?}");
    assert!(rows[1].contains("3: red cherry"), "{rows:?}");
    type_in(" c", &env, &ctx);
    assert_eq!(run("spyglass--count", &env, &ctx), LispExp::number(1.0));
    let list = run("spyglass--occur-buffer", &env, &ctx);
    run("(spyglass-select)", &env, &ctx);
    assert_eq!(
        run("(list (current-buffer) (line-number-at-point))", &env, &ctx),
        run("'(\"a.txt\" 3)", &env, &ctx)
    );
    assert_eq!(run("(results-buffer)", &env, &ctx), list);
    assert_eq!(
        run("(length (spyglass--result-lists))", &env, &ctx),
        LispExp::number(1.0),
        "the lists made for what was typed before are closed"
    );
    let _ = std::fs::remove_dir_all(dir);
}

#[test]
fn the_places_of_a_list_there_is_are_picked_by_their_text() {
    let (ctx, env) = spyglass();
    let dir = a_folder_of(
        "results",
        &[("a.txt", "TODO first\nfine\nTODO second\n")],
        &env,
        &ctx,
    );
    run(
        &format!(
            "(setq made (grep--scan \"TODO\" {:?}))",
            dir.display().to_string()
        ),
        &env,
        &ctx,
    );
    wait_until("(nth 3 (results-state made))", &env, &ctx);
    run("(spyglass-results)", &env, &ctx);
    assert_eq!(run("spyglass--count", &env, &ctx), LispExp::number(2.0));
    assert_eq!(
        run("(spyglass--opt :title)", &env, &ctx),
        LispExp::string("Results: TODO".to_string())
    );
    type_in("sec", &env, &ctx);
    assert_eq!(run("spyglass--count", &env, &ctx), LispExp::number(1.0));
    run("(spyglass-select)", &env, &ctx);
    assert_eq!(
        run("(list (current-buffer) (line-number-at-point))", &env, &ctx),
        run("'(\"a.txt\" 3)", &env, &ctx)
    );

    run("(spyglass-results 4)", &env, &ctx);
    assert_eq!(
        run("spyglass--items", &env, &ctx),
        run("(list made)", &env, &ctx),
        "with a prefix, the lists to choose from"
    );
    run("(spyglass-quit)", &env, &ctx);
    let _ = std::fs::remove_dir_all(dir);
}

#[test]
fn the_mode_gives_the_keys_of_the_searches_to_their_pickers() {
    let (ctx, env) = spyglass();
    run("(spyglass-mode 1)", &env, &ctx);
    for (key, picker) in [
        ("M-s o", "spyglass-occur"),
        ("M-s g", "spyglass-grep"),
        ("C-x p g", "spyglass-grep"),
        ("C-c f g", "spyglass-grep"),
        ("C-c f e", "spyglass-results"),
    ] {
        let found = run(&format!("(nth 1 (key-binding {key:?}))"), &env, &ctx);
        assert_eq!(
            found,
            run(&format!("'({picker})"), &env, &ctx),
            "{key} runs {picker}"
        );
    }
    run("(spyglass-mode -1)", &env, &ctx);
}
