# rsedit-examples
A collection of examples of plugins for rsedit

| Plugin | What it does |
| --- | --- |
| [`studio`](studio) | The look and the keys of the graphical workbench editors: an explorer, a terminal panel, a tab for each file, Quick Open, a dark theme |

`spyglass`, the fuzzy pickers that were here, comes with the editor now: see
`C-h m spyglass`. If you had it as a plugin, take it out of the `plugins`
folder, or it is loaded in place of the editor's own.

## Installing a plugin

Each folder at the top of this repository is a plugin: link it into the
`plugins` folder of the editor's data directory and require it from
`init.lisp`, as its own README says.

```sh
mkdir -p ~/.local/share/rsedit/plugins
ln -s "$PWD/studio" ~/.local/share/rsedit/plugins/studio
```

## Tests

The tests in `tests/` load each plugin into the editor's core, taken as a
library from the `main` branch of rsedit, and check what it draws:

```sh
cargo test
```

To try them against a checkout of rsedit of your own:

```sh
cargo test --config 'patch."https://github.com/lmascelli/rsedit".rsedit_core.path="../rsedit/core"'
```
