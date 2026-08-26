# Dotfiles

Portable configuration for the tmux-based AI development environment.

## Included

- `tmux/tmux.conf` — tmux behavior, colors, navigation, and help bindings
- `bin/tmux-fixed-setup` — creates the fixed project sessions and windows
- `bin/tmux-session-picker` — interactive SSH login picker
- `bin/tmux-shortcuts` — curated shortcuts popup
- `zsh/zshenv` — PATH for every shell, including non-interactive ones
- `zsh/zshrc` — Oh My Zsh setup, mise activation, and the tmux login hook
- `zsh/tmux-login.zsh` — interactive SSH integration
- `mise/config.toml` — global toolchain versions
- `config/sessions.conf` — the fixed tmux session layout
- `bootstrap.sh` — installs the software a new machine needs
- `install.sh` — safely links the configuration into the home directory

## Install

Clone this repository somewhere permanent — `install.sh` links files into the
home directory that point back at it — and run the bootstrap script:

```bash
./bootstrap.sh
```

It installs the base packages, Docker, Tailscale, Google Chrome, Zsh with Oh
My Zsh, and mise, asks what belongs to this machine, then links this repository
and installs the toolchain. Every step checks before acting, so re-running it is
safe. It needs network access and `sudo`, and asks for the sudo password once.

There are two questions, both answered in the terminal:

- the Git name and email, saved to `config/user.conf.local`
- the tmux sessions to open, saved to `config/sessions.conf.local`

Git ignores both files, so the answers stay on the machine that gave them and a
second run reads them instead of asking again. `GIT_USER_NAME` and
`GIT_USER_EMAIL` in the environment answer the first question ahead of time,
and a run with no terminal falls back to the tracked session layout, which is
what makes an unattended bootstrap possible.

To only refresh the symlinks on a machine that is already set up:

```bash
./install.sh
```

Existing target files are moved to timestamped backup files before symlinks
are created.

## What bootstrap installs

| Layer | Contents |
| --- | --- |
| apt | `build-essential`, `ca-certificates`, `curl`, `git`, `libvips`, `openssh-server`, `tmux`, `unzip`, `whiptail`, `zsh` |
| Docker | `docker-ce` and plugins from Docker's repository, plus `docker` group membership |
| Tailscale | official install script |
| Google Chrome | official `google-chrome-stable` package, for Ferrum's headless rendering; it registers Google's apt repository itself |
| Zsh | Oh My Zsh, `zsh-autosuggestions`, `fast-syntax-highlighting` |
| mise | `claude`, `codex`, `ffmpeg`, `gh`, `node`, `npm`, `python`, `ruby`, `yarn` |

Hardware drivers and Playwright browsers are deliberately excluded. Drivers
are specific to one machine, and Playwright browsers are installed by the
project that needs them.

Per-project runtime versions are not defined here. Each repository pins its
own in a `mise.toml`, and those pins override the global versions on `cd`.

## Requirements

- Ubuntu or Debian with `sudo` access
- A terminal with true-color and OSC 52 clipboard support

## Signing in

Bootstrap prints these when it finishes. All of them complete over a plain SSH
session, with no desktop on the box:

| Tool | Command | What it does |
| --- | --- | --- |
| Tailscale | `sudo tailscale up` | Prints a URL to open on any other device |
| GitHub | `gh auth login` | Prints a one-time code to enter in a browser |
| Claude | `claude auth login` | Prints a URL and takes the code it returns |
| Codex | `codex login` | Waits for a browser callback on port 1455 |

Only Codex expects the browser to reach this host. Either forward the port from
the machine that has one:

```bash
ssh -L 1455:localhost:1455 <this-host>
```

or skip the browser entirely:

```bash
printenv OPENAI_API_KEY | codex login --with-api-key
```

## Fixed workspace

`bin/tmux-fixed-setup` rebuilds the same sessions after every reboot, reading
them from `config/sessions.conf`:

```
# name          directory       windows
personal        ~               2
repositories    ~/repositories  2
```

One session per line: name, directory, window count. A leading `~` expands to
the home directory, blank lines and `#` comments are ignored, and a session
whose directory does not exist on this machine is skipped with a warning.

The tracked file is only the fallback. Bootstrap writes the answers it collects
to `config/sessions.conf.local`, and `tmux-fixed-setup` prefers that file
whenever it exists, so a machine's own projects stay on that machine: `*.local`
is ignored by git. Editing it by hand later works just as well as answering the
questions again.

Sessions and windows are only ever added. Removing a line leaves a session that
is already running untouched.

## Primary shortcuts

The tmux prefix is `Ctrl-a`.

- `Ctrl-a ?` — curated shortcuts panel
- `Ctrl-a K` — all tmux bindings
- `Ctrl-a s` — session chooser
- `Ctrl-a w` — window chooser
- `Ctrl-a c` — new window in the current directory
- `Ctrl-a [` — scroll/copy mode
- `Ctrl-a d` — detach
