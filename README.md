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

## Optional Tree-sitter highlighting

The plugin starts Tree-sitter automatically when the `edge` parser is on Neovim’s runtime path. Without it, Vim syntax highlighting continues to work.

**`:EdgeInstall` requires `curl` on your `PATH`** to download the pinned parser from [tree-sitter-edge releases](https://github.com/gquittet/tree-sitter-edge/releases) for Linux, macOS or Windows on x64 or ARM64.

Before loading the binary, the plugin checks its SHA-256 against the digest pinned for your platform. This requires `sha256sum` on Linux, `shasum` on macOS or PowerShell with `Get-FileHash` on Windows. If verification fails, the existing parser stays in place.

Run `:EdgeInstall` after loading the plugin, then restart Neovim and check `:InspectTree` in a template.

With lazy.nvim, add the build hook to install the parser on plugin installation and updates:

```lua
{
  "gquittet/edgejs.nvim",
  ft = { "edge", "javascript", "typescript" },
  build = ":EdgeInstall",
}
```

For embedded highlighting, install the HTML and JavaScript parsers and their highlight queries. See `:help edgejs-treesitter`.

### Block text objects

**The commands below require the Edge Tree-sitter parser to select Edge blocks.** Run `:EdgeInstall` and restart Neovim if the parser is missing.

edgejs.nvim maps `ao` and `io` in Edge buffers without any additional plugin. Existing explicit mappings take priority. Both objects select complete lines of the innermost Edge block, component or slot under the cursor.

| Selection | Delete | Change | Select | Yank |
| --- | --- | --- | --- | --- |
| Whole block (`@block.outer`) | `dao` | `cao` | `vao` | `yao` |
| Block contents (`@block.inner`) | `dio` | `cio` | `vio` | `yio` |

Inside an `@if`, `dio` removes all branches, including `@elseif` and `@else`, and keeps the opening `@if` and closing `@end`.

## Optional diagnostics

To check templates, the plugin starts a small Node.js process per project. It uses the official EdgeJS parser and compiler from the project’s `edge.js` package. Loading this package executes code from `node_modules`, so **diagnostics are off by default**.

Only enable this global option if you trust the projects you open. Set `opts = { diagnostics = { enabled = true } }` in lazy.nvim or call:

```lua
require("edgejs").setup({ diagnostics = { enabled = true } })
```

The plugin checks templates on open, on save and after 400 ms without edits. See `:help edgejs-diagnostics` for limitations.

## Contributing

This is the first version of the plugin. I built it for my own needs, so there's probably stuff I missed.

Found a bug? Missing a feature? [Open an issue](https://github.com/gquittet/edgejs.nvim/issues/new) or just send me a [pull request](https://github.com/gquittet/edgejs.nvim/pulls).

### Updating the parser

After publishing an immutable release of `gquittet/tree-sitter-edge`, run the following command with the new tag (requires `sh`, `curl` and `jq`).

```sh
./scripts/update-parser.sh v0.2.2
```

Review the version and six SHA-256 digests in `lua/edgejs/parser.lua`. The script rejects mutable releases, including the original `v0.2.1`.

## Tests

```sh
nvim --clean -n --headless -l tests/run.lua
sh tests/update-parser.sh
```

To test Tree-sitter with parsers installed in the default Neovim data directory, add `--cmd 'set runtimepath+=~/.local/share/nvim/site'` before `-l`.

To include the compiler tests, set `EDGEJS_TEST_MODULE` to the absolute path of a trusted `node_modules/edge.js` directory. CI uses EdgeJS 6.5.1 and Node.js 22.

## License and credits

[MIT](LICENSE). Snippets, directive completions, view resolution and regression cases are adapted from [edge-js/edge-vscode 1.6.0](https://github.com/edge-js/edge-vscode/tree/54b68b9) under its [MIT license](LICENSE.edge-vscode.md).
