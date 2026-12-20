# spyglass

A plugin that makes rsedit pleasant to look at: fuzzy pickers drawn in
framed floating windows, a start page and a theme to go with them. The idea
comes from the pickers of Neovim and Emacs (Telescope, Vertico and Consult,
the dashboards); the code is the editor's own Lisp.

- **Pickers.** A prompt, the candidates that match what is typed, best first,
  and a live preview of the one selected, coloured as its mode colours it,
  its lines numbered. Each pane has a rounded frame and a coloured title;
  the prompt's frame counts the matches. Files of the project, recent files,
  buffers, lines, definitions, commands, help, manual pages, and themes, the
  whole editor redrawn as you move through them.
- **Search.** The files of the project searched as you type, the lines of
  this buffer that match, and any list of places -- a search's, a
  compilation's -- each match lit up and shown in its file; the list is the
  editor's own, so `M-g n` walks it once the picker has closed.
- **A start page.** The editor's name in a gradient of the theme's colours,
  the pickers one letter away and the last files one digit away.
- **Colours from the theme.** The frames, titles and selection take their
  colours from whatever theme is applied; `spyglass-dusk`, shipped here,
  styles every face itself.

## Installing

```sh
mkdir -p ~/.local/share/rsedit/plugins
ln -s "$PWD/spyglass" ~/.local/share/rsedit/plugins/spyglass
```

Then, in `init.lisp`:

```lisp
(require 'spyglass)
(spyglass-mode 1)                 ; C-c f f, C-c f b, ... and C-x b, M-x, C-h f, ...
(spyglass-dashboard-at-startup)
(select-theme 'spyglass-dusk)
```

`spyglass-mode` also gives the keys of the editor's own commands to the
pickers that stand for them -- C-x b, M-x, C-h f, C-x p f, M-s g and the others
`spyglass-replace-commands` lists -- and gives them back when turned off.

Everything else -- the keys, the layouts, the faces and how to write a
picker of your own -- is in the manual page, `C-h m spyglass`, which is
[`man/spyglass.txt`](man/spyglass.txt).
