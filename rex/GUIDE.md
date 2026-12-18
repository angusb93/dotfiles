# Rex Guide

A personal cheatsheet for the Rex trial, running alongside Ghostty + tmux.
Facts come from the Rex docs (https://www.superlogical.com/rex/docs/) and the app's own action list (`rex -C <client> actions`).
Anything that is my own design rather than a documented recipe is marked **(custom)**.

## Status

| Piece | State |
| --- | --- |
| Rex app + CLI | Installed from the `rex-app` Homebrew cask (`nix/flake.nix`). One `rex` on PATH: `/opt/homebrew/bin/rex`. |
| `init.lua` | Stowed to `~/.config/rex/init.lua`. Holds only 3 starter binds today; the full keymap below is **planned, pending approval**. |
| Known bug | `ctrl+a ctrl+c` is bound to `window.new`, which does not exist. The right action is `client.tab.new`. |
| Look (font, option key, theme) | **Planned**: a settings script in this folder. Not written yet. |
| Morty server | Not set up yet. Lives in the homelab repo, not here. |
| tmux, sesh, Ghostty | Untouched. They stay as the fallback for the whole trial. |

## What Rex is

Rex is a terminal with a built-in multiplexer, built on the libghostty core.
A **server** holds your shells and their history; the **app** and the **CLI** are clients that attach to it.
Rex for Mac runs its own local server, and morty will run another.

| tmux word | Rex word |
| --- | --- |
| session | session (one per project) |
| window | tab |
| pane | pane (the docs and CLI call it a "block") |
| tmux server | Rex server |

Sessions survive quitting the app, with full history.
After a server restart, Rex restores the layout and restarts programs through Program Resume, a detect rule, or a shell in the last directory.
Claude Code resumes today once `rex skill setup` and a trust rule are in place; the other agent CLIs have rules shipped but do not report yet.

## Rex's default keys (worth learning)

These work out of the box and do not clash with AeroSpace, whose binds are all `alt-*` or `alt-shift-*`.

| Keys | Action |
| --- | --- |
| `cmd+k` | Change session |
| `cmd+n` | New session |
| `alt+cmd+n` | New session on a host (e.g. morty) |
| `cmd+t` | New tab |
| `shift+cmd+]` / `shift+cmd+[` | Next / previous tab |
| `cmd+1` .. `cmd+9` | Go to tab |
| `cmd+d` / `shift+cmd+d` | Split right / down |
| `alt+cmd+arrows` | Focus pane |
| `alt+shift+cmd+arrows` | Move pane |
| `shift+cmd+enter` | Zoom pane |
| `alt+cmd+enter` | Float pane |
| `alt+cmd+m` | Minimize floating window |
| `cmd+w` | Close pane (then tab, then window) |
| `shift+cmd+t` | Undo close |
| `shift+cmd+p` | Command palette |
| `cmd+p` | Go to anything |
| `shift+cmd+g` | Go to directory |
| `shift+cmd+c` | Copy mode (vi keys) |
| `cmd+f` | Find in scrollback |
| `cmd+up` / `cmd+down` | Previous / next prompt |
| `cmd+=` / `cmd+-` / `cmd+0` | Font bigger / smaller / reset |
| `cmd+/` | Toggle sidebar |

The docs list `cmd+w` and `shift+cmd+g` twice each with different actions; treat those two as unverified.

## The prefix (planned)

Your tmux prefix carries over: **`ctrl+a`**, then a key.
Rex calls these key sequences and writes them `ctrl+a>v`.
Once `ctrl+a` starts sequences it no longer reaches programs, so `ctrl+a ctrl+a` sends a real `ctrl+a` through (the docs' own fix).
Rex's `cmd` defaults keep working alongside the prefix.

### Panes

| Keys | Action | Rex action |
| --- | --- | --- |
| `prefix + v` | Split right | `pane.split.right` |
| `prefix + s` | Split down | `pane.split.down` |
| `prefix + h/j/k/l` | Focus left / down / up / right | `pane.focus.left` etc. |
| `prefix + z` | Zoom | `pane.zoom` |
| `prefix + c` | Close pane | `pane.close` |
| `prefix + ?` (key to be picked) | Enter resize mode | `client.mode.enter` |

### Tabs

| Keys | Action | Rex action |
| --- | --- | --- |
| `prefix + ctrl+c` | New tab | `client.tab.new` |
| `prefix + H` / `prefix + L` | Previous / next tab | `client.tab.previous` / `client.tab.next` |
| `prefix + r` | Rename tab | `client.tab.rename` |

`r` stays rename, as in tmux, so resize mode needs a different key; that is still to be picked.

### Sessions and app

| Keys | Action | Rex action |
| --- | --- | --- |
| `prefix + S` | Change session | `session.switch` |
| `prefix + :` | Command palette | `client.palette.toggle` |
| `prefix + R` | Reload `init.lua` | `client.config.reload` |
| `prefix + ctrl+a` | Send `ctrl+a` to the program | `pane.send_key` |

### Resize mode

Follows the docs' key-modes example.
Enter it from the prefix, then press keys repeatedly; `Escape` leaves.

| Key in mode | Action |
| --- | --- |
| `,` / `.` | Resize left / right |
| `-` / `=` | Resize down / up |
| `Escape` | Leave resize mode |

## What changed from tmux

| tmux | In Rex | Why |
| --- | --- | --- |
| `prefix + o` sesh picker | `cmd+k` sessions, `shift+cmd+g` directories | Simplest built-ins first. A zoxide picker is possible later as a custom Lua action, based on the docs' "Open project" example **(custom)**. |
| `prefix + p` floax | `alt+cmd+enter` float, `alt+cmd+m` minimize | Simplest Rex UI first. The docs name these actions but do not describe their behaviour. |
| `prefix + x` swap pane | `alt+shift+cmd+arrows` move pane | Rex has no one-key swap. |
| `prefix + \|` | Dropped | Duplicate of `s`. |
| `prefix + K` clear | `ctrl+l` in zsh | Same effect (blank screen, scrollback kept) with no binding. |
| `prefix + ^A` last window | Now passes `ctrl+a` through | Rex has no "last tab" action. |
| `^D` detach, `^X` lock, `*` clients and sync, `^L` refresh, window lists, `P` borders, tpm | Dropped | No Rex equivalent, or not needed (the app keeps sessions alive). |
| tmux-resurrect / continuum | Built in | Session restore is part of Rex. |

## Floating panes

| Keys | Action |
| --- | --- |
| `alt+cmd+enter` | Float the current pane |
| `alt+cmd+m` | Minimize the floating window |
| `alt+shift+cmd+enter` | Minimize all floating windows |

Minimized floats keep running.

## Copy mode and search

`shift+cmd+c` enters copy mode with vi keys: `v` / `shift+v` / `ctrl+v` select, `y` or `enter` yank, `/` search, `n` / `shift+n` repeat, `esc` or `q` exit.
`cmd+f` searches scrollback without entering copy mode.

## Remote: morty (planned)

Morty runs a Rex server; the Mac app attaches to it, so remote sessions get native tabs and panes with no tmux in between.
Add it once, either in the app (**Add Remote Host…**, address `ssh://<user>@morty`) or from the CLI:

```sh
rex hosts add morty ssh://<user>@morty
```

`rex hosts` is CLI-only and does not sync to the app or across machines.
Then open sessions on it with `alt+cmd+n`.
Only use SSH or Tailscale; never `--allow-anonymous`.

## Look and feel (planned)

Rex has no settings file today.
The docs say `rex.set` in `init.lua` covers only resume rules for now, and general settings will move there in a future version.
Until then, settings are app actions that take a value, run with `rex -C <client> do`.
The app only accepts those from the CLI with **Remote Control** turned on (Settings > General > Client Info).

| Ghostty | Rex | How |
| --- | --- | --- |
| `font-size = 19` | `client.setting.terminal.typography.size` | Settings script |
| `macos-option-as-alt = true` | `client.setting.terminal.keyboard.option`, value `sends_alt` | Settings script |
| Colors from `theme/apply.sh` | `client.theme.import` with a generated Ghostty theme file | Settings script, theme file generated by `theme/apply.sh` **(custom)** |
| `background-blur-radius = 20` | Settings > Interface > Override Window Appearance | By hand; no action exists |
| `macos-auto-secure-input = false` | Not found in the docs | |
| `shift+enter` sends `\x1b\r` | Not documented | |

## Day-to-day workflow

1. One Rex session per project: `cmd+n` to make one, `cmd+k` to switch.
2. Tabs and splits with the prefix (`prefix + ctrl+c`, `v`, `s`) or the `cmd` defaults.
3. Work on morty in a session on that host; it keeps running when the laptop sleeps.
4. Close the app freely; sessions and history are still there next time.
5. If Rex gets in the way, open Ghostty and tmux as before.

## Config reference

- Config file: `~/.config/rex/init.lua` (this folder, via stow).
- Apply changes: `rex config reload` on the machine that runs the server, or `prefix + R` once bound.
- Check without applying: `rex config check`.
- List the app's actions: `rex -C <client> actions` (find the client with `rex client ls`).
- Docs index: https://www.superlogical.com/rex/docs/llms.txt
- Community: Discord (invites in waves, request on the docs' Discord page).
