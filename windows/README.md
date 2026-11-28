# Windows-side configuration

Deliberately **not** managed by nix.

Nix cannot own files on the Windows side, and VS Code rewrites its own
`settings.json` at runtime — so pushing from `nixos-rebuild` meant every rebuild
fought the editor. Earlier attempts also broke Windows Terminal (overwriting
`settings.json` without a `profiles.list` left it with zero profiles, because
Terminal never re-emits a GUID recorded in `state.json`).

This runs only when you ask it to.

## Usage

From a WSL shell, at the repo root:

```sh
./windows/sync-vscode            # repo -> Windows
./windows/sync-vscode -Export    # Windows -> repo, ready to commit
./windows/sync-vscode -WhatIf    # dry run, changes nothing
```

The normal loop is: change settings in the VS Code UI, then `-Export` and
commit. That way the editor stays the source of truth while you work, and the
repo stays the source of truth across machines.

`-SkipExtensions` syncs only the JSON files, for when `code` is slow or offline.

## What is covered

| File | Purpose |
|---|---|
| `vscode/settings.json` | user settings |
| `vscode/keybindings.json` | keybindings |
| `vscode/mcp.json` | MCP servers — secrets are `${input:...}` prompts, never stored |
| `vscode/chatLanguageModels.json` | per-model chat settings |
| `vscode/extensions.txt` | one marketplace ID per line |

Target is `%APPDATA%\Code\User\`.

Applying backs up whatever VS Code last wrote to `<file>.bak`, so a push is
reversible. Extensions missing on Windows are installed; extensions present on
Windows but absent from `extensions.txt` are **reported, never removed** — run
`-Export` to adopt them.

## Remote-WSL

VS Code runs on Windows and is launched with `code .` from WSL. With the
Remote-WSL extension, config splits in two:

- **Windows (this repo):** UI settings, keybindings, themes, UI extensions
- **WSL (`~/.vscode-server`):** workspace extensions — Python, Pylance, bicep —
  and `data/Machine/settings.json`

Only the Windows half lives here. The WSL half is created on first connect and
is currently unmanaged.

## Notes

- `sync-vscode` addresses the repo over `\\wsl.localhost\<distro>\...` because
  PowerShell cannot read `/home/...`. It uses `WSL_DISTRO_NAME` (`nixos2`), not
  the hostname (`wsl`) — they differ, and only the distro name is valid there.
- `-ExecutionPolicy Bypass` is required: a script on a UNC path counts as
  remote, which this machine's `RemoteSigned` policy refuses.
- The extension steps run from `%TEMP%`: `code.cmd` is a batch file and cmd.exe
  refuses a UNC working directory.
