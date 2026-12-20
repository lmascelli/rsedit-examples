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
