# Dotfiles

Portable configuration for the tmux-based AI development environment.

## Included

- `tmux/tmux.conf` — tmux behavior, colors, navigation, and help bindings
- `bin/tmux-fixed-setup` — creates the fixed project sessions and windows
- `bin/tmux-session-picker` — interactive SSH login picker
- `bin/tmux-shortcuts` — curated shortcuts popup
- `zsh/zshrc` — Oh My Zsh setup, mise activation, and the tmux login hook
- `zsh/tmux-login.zsh` — interactive SSH integration
- `mise/config.toml` — global toolchain versions
- `bootstrap.sh` — installs the software a new machine needs
- `install.sh` — safely links the configuration into the home directory

## Install

On a new machine, run the bootstrap script:

```bash
./bootstrap.sh
```

It installs the base packages, Docker, Tailscale, Google Chrome, Zsh with Oh
My Zsh, and mise, sets the Git identity, then links this repository and
installs the toolchain. Every step checks before acting, so re-running it is safe. It needs
network access and `sudo`, and asks for the sudo password once.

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

## Fixed workspace

The current session layout is:

| Session | Windows | Directory |
| --- | ---: | --- |
| `milkstraw-web-app` | 6 | `~/repositories/milkstraw/web-app` |
| `faqieh` | 4 | `~/repositories/faqieh-web-app` |
| `personal` | 2 | `~` |
| `repositories` | 2 | `~/repositories` |

Edit `bin/tmux-fixed-setup` to change the sessions, directories, or window
counts on another computer.

## Primary shortcuts

The tmux prefix is `Ctrl-a`.

- `Ctrl-a ?` — curated shortcuts panel
- `Ctrl-a K` — all tmux bindings
- `Ctrl-a s` — session chooser
- `Ctrl-a w` — window chooser
- `Ctrl-a c` — new window in the current directory
- `Ctrl-a [` — scroll/copy mode
- `Ctrl-a d` — detach
