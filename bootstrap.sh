#!/usr/bin/env bash

# Install the software this development environment depends on.
#
# Run once on a new machine. Every step checks before acting, so re-running is
# safe. Requires network access and sudo. Hardware drivers and Playwright
# browsers are deliberately excluded: they belong to a specific machine or are
# installed by a project's own tooling.
#
# Finishes by linking the dotfiles and materialising the mise toolchain.

set -euo pipefail

repo_dir=$(
  CDPATH= cd -- "$(dirname -- "$0")" &&
    pwd
)

step() {
  printf '\n==> %s\n' "$1"
}

# Fill a variable that has no value yet by asking for one. What bootstrap asks
# is saved under config/, so a second run reads the answer instead of repeating
# the question.
ask() {
  local variable_name=$1
  local question=$2
  local answer=${!variable_name:-}

  while [[ -z "$answer" ]]; do
    if [[ ! -t 0 ]]; then
      printf 'No terminal to ask on. Set %s in the environment or in %s.\n' \
        "$variable_name" \
        "config/user.conf.local" >&2

      exit 1
    fi

    read -r -p "$question: " answer
  done

  printf -v "$variable_name" '%s' "$answer"
}

# Collect the tmux sessions this machine should open. Finishing without naming
# one falls back to the tracked layout, so an impatient answer still leaves a
# file that works.
ask_sessions() {
  local target=$1
  local session_name
  local start_directory
  local window_count
  local -a session_lines=()

  printf 'Name the tmux sessions for this machine. Empty name when done.\n\n'

  while true; do
    read -r -p 'Session name (empty to finish): ' session_name
    [[ -n "$session_name" ]] || break

    read -r -p '  Directory [~]: ' start_directory
    start_directory=${start_directory:-'~'}

    if [[ ! -d "${start_directory/#\~/$HOME}" ]]; then
      printf '  Note: %s does not exist yet, so this session waits for it.\n' \
        "$start_directory"
    fi

    window_count=''

    while [[ ! "$window_count" =~ ^[0-9]+$ ]]; do
      read -r -p '  Windows [2]: ' window_count
      window_count=${window_count:-2}
    done

    session_lines+=( "$(printf '%s\t%s\t%s' \
      "$session_name" \
      "$start_directory" \
      "$window_count")" )
  done

  if (( ${#session_lines[@]} == 0 )); then
    cp -- "$repo_dir/config/sessions.conf" "$target"
    printf '\nNo sessions named. Copied the tracked layout to %s\n' "$target"

    return
  fi

  {
    printf '# Fixed tmux sessions for this machine: name, directory, windows.\n'
    printf '%s\n' "${session_lines[@]}"
  } > "$target"

  printf '\nWrote %s sessions to %s\n' "${#session_lines[@]}" "$target"
}

step 'Base packages'

sudo apt-get update
sudo apt-get install -y \
  build-essential \
  ca-certificates \
  curl \
  git \
  libvips \
  openssh-server \
  tmux \
  unzip \
  whiptail \
  zsh

# tmux, git, and whiptail ship with Ubuntu Server but are named explicitly so
# this also works on a minimal Debian or a container image.
#
# libvips is the native image-processing library behind ruby-vips and Rails
# ActiveStorage; project tooling (bundler, mise) cannot install it.

step 'Docker'

if ! command -v docker >/dev/null 2>&1; then
  sudo install -m 0755 -d /etc/apt/keyrings
  sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
    -o /etc/apt/keyrings/docker.asc
  sudo chmod a+r /etc/apt/keyrings/docker.asc

  printf 'deb [arch=%s signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu %s stable\n' \
    "$(dpkg --print-architecture)" \
    "$(. /etc/os-release && printf '%s' "${UBUNTU_CODENAME:-$VERSION_CODENAME}")" |
    sudo tee /etc/apt/sources.list.d/docker.list >/dev/null

  sudo apt-get update
  sudo apt-get install -y \
    containerd.io \
    docker-buildx-plugin \
    docker-ce \
    docker-ce-cli \
    docker-compose-plugin
fi

if ! id -nG "$USER" | grep -qw docker; then
  sudo usermod -aG docker "$USER"
  printf 'Added %s to the docker group. Log out and back in to use docker without sudo.\n' "$USER"
fi

step 'Tailscale'

if ! command -v tailscale >/dev/null 2>&1; then
  curl -fsSL https://tailscale.com/install.sh | sh
  printf 'Run "sudo tailscale up" to join the tailnet.\n'
fi

step 'Google Chrome'

# Headless rendering for the tools that drive Chrome, such as Ferrum.
# Ferrum probes PATH for google-chrome-stable on Linux, so nothing in a project
# needs to point at it.
#
# Installed as a package rather than unpacked into $HOME because Ubuntu 23.10+
# denies unprivileged user namespaces to binaries outside the packaged paths:
# /etc/apparmor.d/chrome grants them to /opt/google/chrome/chrome specifically.
# A Chrome living anywhere else cannot start its sandbox and aborts on launch,
# leaving only the --no-sandbox workaround.
#
# No keyring or apt source is configured here on purpose. The package registers
# its own /etc/apt/sources.list.d/google-chrome.sources on install, so ordinary
# apt upgrades keep it current; a hand-written entry would only duplicate it
# under a different URI.
if ! command -v google-chrome-stable >/dev/null 2>&1; then
  if [[ "$(dpkg --print-architecture)" == 'amd64' ]]; then
    chrome_deb=$(mktemp --suffix=.deb)
    curl -fsSL -o "$chrome_deb" \
      https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
    sudo apt-get install -y "$chrome_deb"
    rm -f "$chrome_deb"
  else
    printf 'Skipping Google Chrome: no %s build is published.\n' \
      "$(dpkg --print-architecture)"
  fi
fi

step 'Zsh and Oh My Zsh'

if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
  # --keep-zshrc protects the .zshrc that install.sh links from this repository.
  RUNZSH=no CHSH=no sh -c \
    "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" \
    "" --unattended --keep-zshrc
fi

zsh_custom="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"

clone_plugin() {
  local plugin_name=$1
  local repository_url=$2
  local plugin_dir="$zsh_custom/plugins/$plugin_name"

  if [[ ! -d "$plugin_dir" ]]; then
    git clone --depth 1 -- "$repository_url" "$plugin_dir"
  fi
}

clone_plugin \
  "zsh-autosuggestions" \
  "https://github.com/zsh-users/zsh-autosuggestions.git"

clone_plugin \
  "fast-syntax-highlighting" \
  "https://github.com/zdharma-continuum/fast-syntax-highlighting.git"

if [[ "$(getent passwd "$USER" | cut -d: -f7)" != "$(command -v zsh)" ]]; then
  chsh -s "$(command -v zsh)" "$USER"
  printf 'Default shell set to zsh. It applies on the next login.\n'
fi

step 'mise'

if [[ ! -x "$HOME/.local/bin/mise" ]]; then
  # The installer always fetches the latest release.
  curl https://mise.run | sh
fi

step 'Git identity'

user_config="$repo_dir/config/user.conf.local"

# The answers live outside the repository, so the person a machine belongs to is
# never something this repository has to carry.
if [[ -f "$user_config" ]]; then
  # shellcheck source=/dev/null
  . "$user_config"
fi

ask GIT_USER_NAME 'Git user name'
ask GIT_USER_EMAIL 'Git email address'

git config --global user.name "$GIT_USER_NAME"
git config --global user.email "$GIT_USER_EMAIL"

if [[ ! -f "$user_config" ]]; then
  cat > "$user_config" <<CONFIG
# Answers given during bootstrap. Ignored by git.
GIT_USER_NAME="$GIT_USER_NAME"
GIT_USER_EMAIL="$GIT_USER_EMAIL"
CONFIG

  printf 'Saved the Git identity to %s\n' "$user_config"
fi

step 'Session layout'

sessions_config="$repo_dir/config/sessions.conf.local"

# Where a machine's own projects go. tmux-fixed-setup prefers this file over the
# tracked one, and git ignores it, so the layout never leaves the machine.
if [[ -f "$sessions_config" ]]; then
  printf 'Keeping the session layout already in %s\n' "$sessions_config"
elif [[ -t 0 ]]; then
  ask_sessions "$sessions_config"
else
  cp -- "$repo_dir/config/sessions.conf" "$sessions_config"
  printf 'Copied the tracked session layout to %s\n' "$sessions_config"
fi

step 'Dotfiles'

"$repo_dir/install.sh"

step 'Toolchain'

# Installs everything pinned in the linked mise/config.toml.
"$HOME/.local/bin/mise" install -y

step 'Sign in'

# Every tool this box needs can be authenticated from a terminal. Only codex
# expects a browser on the same host, so the way around that is spelled out.
cat <<'SIGN_IN'
Bootstrap complete. Start a new login shell to pick up zsh and mise, then:

  sudo tailscale up   Prints a URL; open it on any device to join the tailnet.
  gh auth login       Choose GitHub.com, then enter the one-time code shown.
  claude auth login   Prints a URL and waits for the code it gives you back.
  codex login         Waits for a browser callback on port 1455 of this host,
                      so reach the box with:
                        ssh -L 1455:localhost:1455 <this-host>
                      or skip the browser entirely with:
                        printenv OPENAI_API_KEY | codex login --with-api-key

The next SSH login builds the tmux workspace and offers the sessions. To change
it later, edit config/sessions.conf.local and run tmux-fixed-setup.
SIGN_IN
