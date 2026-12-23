# edgejs.nvim

Neovim 0.11+ support for [EdgeJS](https://edgejs.dev/), a template engine for Node.js.

- Highlight HTML, JavaScript and Edge syntax in `*.edge` files.
- Complete directives, helpers, components and view paths with Neovim’s built-in LSP client. AdonisJS projects get additional suggestions.
- Jump to views with `gf` from templates and JavaScript or TypeScript controllers.

> **Development transparency**
>
> I designed this plugin and made all the decisions. Since this is my first Neovim plugin, Codex assisted me with implementation, debugging, testing and documentation.

## Installation

Choose one plugin manager. No `setup()` call or external language server is required.

### [vim.pack](https://neovim.io/doc/user/pack/) · Neovim 0.12+

```lua
vim.pack.add({ "https://github.com/gquittet/edgejs.nvim" })
```

### [lazy.nvim](https://lazy.folke.io/spec)

```lua
{
  "gquittet/edgejs.nvim",
  ft = { "edge", "javascript", "typescript" },
},
```

For LazyVim, copy [examples/lazyvim.lua](examples/lazyvim.lua) to `~/.config/nvim/lua/plugins/edgejs.lua`.

<details>
<summary>packer.nvim and vim-plug</summary>

**[packer.nvim](https://github.com/wbthomason/packer.nvim)** — Add this inside `packer.startup` and run `:PackerSync`.

```lua
use "gquittet/edgejs.nvim"
```

**[vim-plug](https://github.com/junegunn/vim-plug)** — Add this between `plug#begin()` and `plug#end()` and run `:PlugInstall`.

```vim
Plug 'gquittet/edgejs.nvim'
```

</details>

## Quick start

Open a `*.edge` file and try these commands.

| Action                                      | Keys                                    |
| ------------------------------------------- | --------------------------------------- |
| Complete `@debugger` in Insert mode         | Type `@deb`, then press `Ctrl-X Ctrl-O` |
| Open `resources/views/partials/header.edge` | `gf` on `@include('partials/header')`   |
| Toggle a block fold                         | `za`                                    |
| Toggle a line comment                       | `gcc`                                   |
| Reindent the file                           | `gg=G`                                  |

See [the documentation](doc/edgejs.txt) or run `:help edgejs` for configuration, custom view directories and troubleshooting.

Optional LazyVim examples include [a purple Edge icon for lualine](examples/mini-icons.lua), [Emmet support](examples/emmet.lua) and [filtering duplicate `@debugger` suggestions in blink.cmp](examples/blink-edge.lua).

## Contributing

This is the first version of the plugin. I built it for my own needs, so there's probably stuff I missed.

Found a bug? Missing a feature? [Open an issue](https://github.com/gquittet/edgejs.nvim/issues/new) or just send me a [pull request](https://github.com/gquittet/edgejs.nvim/pulls).

## Tests

```sh
nvim --clean -n --headless -l tests/run.lua
```

## License and credits

[MIT](LICENSE). Snippets, directive completions, view resolution and regression cases are adapted from [edge-js/edge-vscode 1.6.0](https://github.com/edge-js/edge-vscode/tree/54b68b9) under its [MIT license](LICENSE.edge-vscode.md).
