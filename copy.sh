#!/usr/bin/env bash

set -e

C_RED="\e[0;31;1m"
C_GREEN="\e[0;32;1m"
C_CYAN="\e[0;36;1m"
C_RESET="\e[0m"

# script path
GIT_HOME="$(realpath $(dirname $0))"

ENTRIES=(
  "${HOME}/.config/FreeCAD"
  "${HOME}/.config/fastfetch"
  "${HOME}/.config/yt-dlp"
  "${HOME}/.config/mpv"
  "${HOME}/.config/scripts"
  "${HOME}/.config/locale.conf"
  "${HOME}/.config/user-dirs.dirs"
  "${HOME}/.config/user-dirs.locale"
  "${HOME}/.config/fish/config.fish"
  "${HOME}/.local/share/applications/Heroes3HotA-launcher.desktop"
  "${HOME}/.local/share/applications/Heroes3HotA.desktop"
  "${HOME}/.local/share/applications/icons"
  "${HOME}/.local/scripts"
  "${HOME}/.config/nvim"
  "${HOME}/.config/vim/vimrc"
  "${HOME}/.config/tmux"
  "${HOME}/.config/swayimg"
  "${HOME}/.config/Thunar"
  "${HOME}/.config/foot"
  "${HOME}/.config/xdg-desktop-portal/mango-portals.conf"
  "${HOME}/.config/mango"
  "${HOME}/.config/noctalia"
  "${HOME}/.config/systemd/user/rclone-truenas.service"
  "${HOME}/.config/systemd/user/rclone-diskstation.service"
  "${HOME}/.config/.local/*-setup.sh"
  "/etc/iwd/main.conf"
  "/etc/sysctl.d/99_default_ttl.conf"
  "/etc/udev/rules.d/"
  "/etc/systemd/logind.conf"
  "/etc/systemd/resolved.conf"
)

# prefix_length -> length of $HOME + length of /
HOME_PREFIX_LENGTH=$(expr ${#HOME} + 1)

function starts_with() {
  [[ "$1" == "$2"* ]]
}

function remove_home_prefix() {
  local STR="$1"
  echo "${STR##${HOME}/}"
}

for ENTRY_SRC in ${ENTRIES[@]}; do
  ENTRY_SRC="${ENTRY_SRC/#\~/$HOME}"

  if starts_with "${ENTRY_SRC}" "${HOME}"; then
    ENTRY_DST="${GIT_HOME}/$(remove_home_prefix "${ENTRY_SRC}")"
  elif starts_with "${ENTRY_SRC}" "/"; then
    ENTRY_DST="${GIT_HOME}/system${ENTRY_SRC}"
  else
    printf " * skiping entry \"%s\": %b%s%b\n" "${ENTRY_SRC}" "${C_RED}" "relative path" "${C_RESET}"
    continue
  fi

  if [ ! -e "${ENTRY_SRC}" ]; then
    printf " * skiping entry \"%s\": %b%s%b\n" "${ENTRY_SRC}" "${C_RED}" "not found" "${C_RESET}"
    continue
  fi

  printf " * source: %b\"%s\"%b\n" "${C_GREEN}" "${ENTRY_SRC}" "${C_RESET}"
  printf "   dest:   %b\"%s\"%b\n" "${C_CYAN}" "${ENTRY_DST}" "${C_RESET}"

  if [[ -e "${ENTRY_DST}" ]]; then
    printf "     removing previous version from dst\n"
    rm -r "${ENTRY_DST}"
  fi

  # create dst dir if not exists
  ENTRY_DST_DIR="$(dirname "${ENTRY_DST}")"
  mkdir -p "${ENTRY_DST_DIR}"

  printf "     copying to dst\n"
  cp -r "${ENTRY_SRC}" "${ENTRY_DST}"
  git add "${ENTRY_DST_DIR}"
done

printf " * %bdumping noctalia shell config%b\n" "${C_CYAN}" "${C_RESET}"
noctalia config export > noctalia-config.toml

printf " * %bdumping installed packages list%b\n" "${C_CYAN}" "${C_RESET}"
mkdir -p "${GIT_HOME}/arch"
pacman -Qqen > "${GIT_HOME}/arch/pkglist.txt"
pacman -Qqem > "${GIT_HOME}/arch/aurlist.txt"

git add ${GIT_HOME}/{noctalia-config.toml,arch,.config,system}
