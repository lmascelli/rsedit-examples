# studio

A plugin for [rsedit](https://github.com/lmascelli/rsedit) that makes the
editor look and behave like the graphical workbench editors:

- **their keys**: `C-c`/`C-v` copy and paste (the whole line when nothing is
  selected), `C-s` save, `C-z`/`C-y` undo and redo, `C-f` find, `C-h`
  replace, `C-d` next occurrence as another cursor, `C-/` comment, `M-up`/
  `M-down` move a line, `F12` go to definition, `F2` rename, and more;
- **an explorer** on `C-b`: the folder's tree on the left, opened and closed
  in place, the file being edited lit up;
- **a terminal panel** on `` C-` `` or `C-j`, along the bottom;
- **a tab for each file**, named after it;
- **Quick Open** on `C-p`: the project's files, `>` for commands (the
  palette, also on `C-S-p` and `F1`), `@` for symbols, `:` for a line;
- **search across files** on `C-S-f`, as you type, the matching lines in a
  picker with a preview, then `F4`/`S-F4` to the next and previous one;
- **the theme `studio-dark`**, a blue status line with `Ln, Col` on the
  right, the menus Selection, View, Go and Terminal, and a Welcome page.

`studio-mode` turns all of it on and off; turned off, it gives back every
key and setting it took.

Quick Open and the search are pickers of [spyglass](../spyglass), which
studio needs.

## Installing

Link both plugins into the `plugins` folder of the editor's data directory:

```sh
ln -s "$PWD/spyglass" ~/.local/share/rsedit/plugins/spyglass
ln -s "$PWD/studio" ~/.local/share/rsedit/plugins/studio
```

and load studio from `init.lisp`:

```lisp
(require 'studio)
(spyglass-mode 1)
(studio-mode 1)
(studio-welcome-at-startup)
```

The manual is the `studio` page: Help → Studio Manual, or `M-x manpage`.

## Files

| File | What it holds |
| --- | --- |
| `studio.lisp` | the key tables, the look, the menus, `studio-mode` |
| `studio-edit.lisp` | the editing commands: clipboard, selection, lines, files |
| `studio-workbench.lisp` | the explorer, the terminal panel, a tab for each file |
| `studio-quick-open.lisp` | Quick Open and its prefixes |
| `studio-welcome.lisp` | the Welcome page |
| `themes/studio-dark.lisp` | the theme |
| `man/studio.txt` | the manual page |

## Terminals

A terminal that speaks only the old protocol cannot send every key: `C-S-p`
arrives as `C-p` and `` C-` `` as `C-<space>`. studio binds the keys those
terminals send where it can (`C-7` for `C-/`, `C-j` for the panel, `F1` for
the palette); the manual's section THE TERMINAL'S KEYS lists them. A
terminal of the kitty protocol, and the window front end, send every key.
