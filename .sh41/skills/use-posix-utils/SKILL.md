---
name: use-posix-utils
description: |
  Runs the commands of @asd14/posix-utils, one per desktop or shell job:
  open a terminal window, take a screenshot, record the screen, capture a
  script as it runs in a terminal, send a desktop notification, ask the User
  for a text or a color, print a log line from a shell or CI job, print a
  YouTube transcript, install OS packages, run checks on cron, read zettels,
  a Trading 212 account or the fundamentals of stocks. Use before running
  swaymsg, grim, slurp, wf-recorder, notify-send or rofi for one of these
  jobs, or when the project's package.json has @asd14/posix-utils.
metadata:
  version: "0.1.0"
---

posix-utils is a set of commands, like moreutils, each a composable, portable
POSIX shell script. Its desktop commands, the `sway` group, run only in a Sway
session, on Wayland. No command runs through `npx`: the package has no `bin`
field.

## Features

<!-- sh41: copied from README.md, its features, Scripts and Exit codes, and from
the groups of `tools/install --help`. Update them together -->

- No bashisms, no GNU-only flags
- CI lints and tests every command under the `/bin/sh` of BusyBox `ash`, `dash`
  and `bash`
- `bin/` groups the commands by the environment they need:
  - `cli`: terminal and CI, no display server
  - `sway`: Sway session, needs Wayland and a notifier
- Every command prints its man page with `--help`
- Exit codes `0` to `3` mean the same in every command

## TL;DR

<!-- sh41: one entry per command at least, copied from the NAME line and the
EXAMPLE of its man page, `<command> --help` -->

- Add the package to a project, so its pipelines call the commands by path:\
  `npm install @asd14/posix-utils`
- Call a command by its path, eg. in a CI job:\
  `node_modules/@asd14/posix-utils/bin/cli/fancy-log info "Build finished"`

**`sway`**, in a Sway session:

- Open a terminal window that runs a command, on the workspace of the terminal
  that runs `open-terminal`, or on the one `--workspace` names:\
  `open-terminal claude -n "m :: deep walk"`
- Capture every screen to a PNG file, and print its path. When `wl-copy` is
  installed, it also copies the image to the clipboard:\
  `screenshot all`
- Capture the window the User clicks, or the rectangle the User draws:\
  `screenshot window` or `screenshot region`
- Capture an area with no picker, and skip the beep and the notification:\
  `NO_NOTIFY=1 screenshot region --geometry "0,0 800x600" -o top-left.png`
- Record an area in the background. Pick the format with the file extension:
  `.mp4`, `.mkv`, `.webm` or `.gif`:\
  `screenrecord start region --geometry "0,0 800x600" -o top-left.gif`
- End the recording, wait for its file, and print its path:\
  `screenrecord stop`
- Capture a scene, a shell script, as it runs in an Alacritty window: to a
  `.png` after it ends, or to a recording, eg. a `.gif`:\
  `capture-terminal docs/media/start/scene.sh docs/media/start/shot.png`
- Copy three files into a folder: a default `scene.sh`, a `lib.sh` for scenes,
  and a `refresh` script that captures each use case of `README.md`:\
  `capture-terminal eject docs/.capture-terminal`
- Send a desktop notification, of type `info`, `success` or `error`:\
  `doomst -t success "Build passed" "42 tests, 3.1s"`
- Let the User write a text in Neovim, in a new terminal window, and read it
  from stdout. Pipe a text in to have the User edit it:\
  `cat fn.js | jot`
- Let the User pick a terminal color in rofi, and read it as `#rrggbb`:\
  `find-terminal-colors | pick-color`
- Let the User pick a command of posix-utils in a rofi menu, and run it:\
  `bindsym $mod+grave exec open-os-menu`
- Let the User pick symbols the keyboard lacks in a rofi grid, and copy them:\
  `bindsym $mod+c exec yank-symbol`
- Let the User show or hide the title bar of the focused window, or color its
  title:\
  `bindsym $mod+t exec window-title toggle`
- Print the count of checks per state, or of zettels, as one JSON line for a
  waybar module:\
  `recheck-bar` or `zettel-bar`

**`cli`**, in a terminal or CI:

- Print a log line with its time, type and namespace, to stderr:\
  `LOG_NAMESPACE=build fancy-log error -v param "bad" "Invalid parameter"`
- Print the transcript of a YouTube video, one caption per line, or with
  `--format clipped-jsonl`, one JSON line per caption with its start and end:\
  `get-youtube-transcript 'https://www.youtube.com/watch?v=jNQXAC9IVRw'`
- Install OS packages through yum, apt-get, pacman or apk, eg. in a CI image. It
  needs root or sudo:\
  `omnipack --refresh jq curl`
- Run the enabled checks, then print every check, one line each. A check is a
  script in `~/.config/recheck/checks`, and cron runs it:\
  `recheck run && recheck ls`
- Print the id and the file name of every zettel, in Folgezettel order:\
  `zettel ls`
- Print the lineage of a zettel as a tree, then its text:\
  `zettel show 1b3`
- Print the open positions of the Trading 212 demo account as JSON, or of the
  live account with `--live`:\
  `t212 positions`
- Print the price trend, dividend yield and fundamentals of stocks, as JSON:\
  `get-trading-signals KO JPM`
- Print the terminal colors, one `<name> #rrggbb` per line:\
  `find-terminal-colors`
- Start Claude Code as one agent, with the agent's skills and tools, in a new
  terminal window:\
  `open-terminal start-claude --yes <agent>`

## Index

If you are unsure about a topic, read the docs below that cover it, instead of
answering on a guess.

Paths are relative to the package root: the posix-utils repo, or
`node_modules/@asd14/posix-utils/` in a project. The npm package leaves out
`DECISIONS.md`.

- `README.md`
- `DECISIONS.md`
