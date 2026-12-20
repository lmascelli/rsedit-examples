//! An editor for the tests of the plugins: `rsedit_core` with the default
//! modules loaded and the plugin's folder on `lisp-path`, as the editor puts
//! a plugin it finds in the `plugins` folder of its data directory.
#![allow(dead_code)]

use risp::{EvalError, LispExp};
use rsedit_core::{
    DATA_DIR, EditorState, Env, GapBuffer, Parser, RenderableWindowView, create_global_env, eval,
    isolate_config_for_tests,
};
use std::path::{Path, PathBuf};
use std::sync::Arc;

pub type Ctx = EditorState<GapBuffer>;

pub const W: usize = 120;
pub const H: usize = 36;

/// The kinds of module the editor writes out under `lisp/` of its data
/// directory, in the order it searches them.
const MODULE_KINDS: [&str; 3] = ["base", "features", "languages"];

pub fn eval_str(
    src: &str,
    env: &Arc<Env<Ctx>>,
    ctx: &Ctx,
) -> Result<LispExp<Ctx>, EvalError<Ctx>> {
    let ast = Parser::new(&format!("(progn {src})"))
        .next()
        .expect("test source must parse");
    eval(&ast, env.clone(), ctx)
}

pub fn run(src: &str, env: &Arc<Env<Ctx>>, ctx: &Ctx) -> LispExp<Ctx> {
    eval_str(src, env, ctx).unwrap_or_else(|why| panic!("evaluating {src}: {why:?}"))
}

/// The folder of the plugin called NAME in this repository.
pub fn plugin_dir(name: &str) -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join(name)
}

/// An editor with the default modules loaded, PLUGIN's folder first on
/// `lisp-path` and its `themes` first on `theme-path`, a frame of W by H.
///
/// The configuration is the suite's own, in the temporary folder
/// (`isolate_config_for_tests`): the editor writes its modules out into that
/// data directory and its default `init.lisp` into that configuration
/// directory, which is then loaded, as at a first start.
pub fn editor(plugin: &str) -> (Ctx, Arc<Env<Ctx>>) {
    editor_with(&[plugin])
}

/// An editor as [`editor`] makes it, with the folders of each of PLUGINS on
/// `lisp-path` and `theme-path`, in that order: for a plugin that needs
/// another.
pub fn editor_with(plugins: &[&str]) -> (Ctx, Arc<Env<Ctx>>) {
    isolate_config_for_tests();
    let (ctx, env) = create_global_env::<GapBuffer>().expect("global env");
    env.set_variable("frame-width".into(), LispExp::number(W as f64));
    env.set_variable("frame-height".into(), LispExp::number(H as f64));
    let data = PathBuf::from(std::env::var(DATA_DIR).expect("the suite's data directory"));
    let dirs: Vec<PathBuf> = plugins.iter().map(|plugin| plugin_dir(plugin)).collect();
    let mut lisp_path: Vec<LispExp<Ctx>> = dirs
        .iter()
        .map(|dir| LispExp::string(dir.display().to_string()))
        .collect();
    for kind in MODULE_KINDS {
        lisp_path.push(LispExp::string(
            data.join("lisp").join(kind).display().to_string(),
        ));
    }
    env.set_variable("lisp-path".into(), LispExp::proper_list(lisp_path));
    let mut theme_path: Vec<LispExp<Ctx>> = dirs
        .iter()
        .map(|dir| LispExp::string(dir.join("themes").display().to_string()))
        .collect();
    theme_path.push(LispExp::string(data.join("themes").display().to_string()));
    env.set_variable("theme-path".into(), LispExp::proper_list(theme_path));
    let init = default_init();
    eval_str(&init, &env, &ctx).unwrap_or_else(|why| panic!("loading init.lisp: {why:?}"));
    (ctx, env)
}

/// The `init.lisp` the editor wrote, which requires the default modules.
fn default_init() -> String {
    let config = PathBuf::from(
        std::env::var(rsedit_core::CONFIG_DIR).expect("the suite's configuration directory"),
    );
    let path = config.join("init.lisp");
    std::fs::read_to_string(&path).unwrap_or_else(|why| panic!("{}: {why}", path.display()))
}

/// The floating windows on screen whose buffers NAMED says are wanted, from
/// the bottom one to the top one.
pub fn floats(
    ctx: &Ctx,
    env: &Arc<Env<Ctx>>,
    named: impl Fn(&str) -> bool,
) -> Vec<RenderableWindowView> {
    ctx.snapshot(env, W, H)
        .views
        .into_iter()
        .filter(|view| named(&view.buffer_name))
        .collect()
}
