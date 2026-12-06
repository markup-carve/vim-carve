# carve.vim

[![CI](https://img.shields.io/github/actions/workflow/status/markup-carve/vim-carve/ci.yml?branch=main&label=CI)](https://github.com/markup-carve/vim-carve/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/markup-carve/vim-carve)](https://github.com/markup-carve/vim-carve/releases/latest)
[![License](https://img.shields.io/github/license/markup-carve/vim-carve)](LICENSE)

Vim and Neovim highlighting for Carve `.crv` files. The optional Neovim parser uses the Tree-sitter Carve revision pinned in the setup guide. The `main` branch follows Carve 0.2. See the [Carve documentation](https://markup-carve.github.io/carve/) for the markup language.

## Features

- File detection and regex highlighting in Vim or Neovim.
- Optional Tree-sitter queries, folds, and indentation in Neovim.
- Optional `carve-lsp` integration.

## Install

With vim-plug, add this line and run `:PlugInstall`:

```vim
Plug 'markup-carve/vim-carve'
```

## Usage

Open a `.crv` file. For optional Neovim setup, follow the [guide](docs/guide.md#tree-sitter-neovim).

## Documentation

- [Carve documentation](https://markup-carve.github.io/carve/)
- [Setup and full guide](docs/guide.md)
- [Documentation index](docs/README.md)
