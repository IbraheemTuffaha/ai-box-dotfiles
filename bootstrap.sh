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

# Headless rendering for Ferrum (OG card screenshots, transcript PDF printing).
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

git config --global user.name "Ali Hamdi Ali Fadel"
git config --global user.email "aliosm1997@gmail.com"

step 'Dotfiles'

"$repo_dir/install.sh"

step 'Toolchain'

# Installs everything pinned in the linked mise/config.toml.
"$HOME/.local/bin/mise" install -y

printf '\nBootstrap complete. Start a new login shell to pick up zsh and mise.\n'
