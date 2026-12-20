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
