#!/usr/bin/env bash
# stereo-split.sh  -  works on any Linux distro that runs PipeWire
#                     (Arch, Fedora, Ubuntu, Debian, openSUSE, Manjaro, ...)
#
# Creates (or removes) a "Stereo Split" output: LEFT channel on one speaker,
# RIGHT channel on another. Works with Bluetooth, USB, or wired outputs.
#
# Only ONE user-level file is ever touched:
#   $XDG_CONFIG_HOME/pipewire/pipewire.conf.d/stereo-split.conf
#   (usually ~/.config/pipewire/pipewire.conf.d/stereo-split.conf)
# Nothing system-wide is modified and no root access is needed.
#
# Usage:  ./stereo-split.sh            interactive menu
#         ./stereo-split.sh install | swap | remove | status | help

set -u

if (( BASH_VERSINFO[0] < 4 )); then
    echo "This script needs bash 4 or newer." >&2
    exit 1
fi

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
CONF_DIR="$CONFIG_HOME/pipewire/pipewire.conf.d"
CONF_FILE="$CONF_DIR/stereo-split.conf"
SINK_NAME="stereo_split"
SINK_DESC="Stereo Split"
PREV_DEFAULT_FILE="$CACHE_HOME/stereo-split.prev-default"
MIN_PW_VERSION="0.3.50"

# ---------- output helpers ----------
info() { printf '\033[1;34m[i]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[✓]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }
err()  { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; }

confirm() {
    local reply
    read -rp "$1 [y/N]: " reply
    [[ $reply =~ ^[Yy]$ ]]
}

# ---------- environment checks ----------
pactl_install_hint() {
    local ids=""
    [[ -r /etc/os-release ]] && ids=$( . /etc/os-release; echo "${ID:-} ${ID_LIKE:-}" )
    case " $ids " in
        *arch*|*manjaro*|*endeavouros*)      echo "sudo pacman -S libpulse" ;;
        *debian*|*ubuntu*|*mint*|*pop*)      echo "sudo apt install pulseaudio-utils" ;;
        *fedora*|*rhel*|*centos*|*nobara*)   echo "sudo dnf install pulseaudio-utils" ;;
        *suse*)                              echo "sudo zypper install pulseaudio-utils" ;;
        *alpine*)                            echo "sudo apk add pulseaudio-utils" ;;
        *void*)                              echo "sudo xbps-install pulseaudio-utils" ;;
        *)                                   echo "install your distro's 'pulseaudio-utils' / 'libpulse' package" ;;
    esac
}

check_environment() {
    if ! command -v pactl >/dev/null 2>&1; then
        err "'pactl' was not found (it ships with PipeWire's PulseAudio tools)."
        info "Try: $(pactl_install_hint)"
        exit 1
    fi

    local server
    server=$(pactl info 2>/dev/null | sed -n 's/^Server Name: //p')
    if [[ -z $server ]]; then
        err "Can't reach the audio server. Is PipeWire running in your session?"
        exit 1
    fi
    if ! grep -qi 'pipewire' <<<"$server"; then
        err "This script needs PipeWire, but your audio server is: $server"
        info "Most current distros use PipeWire by default (Fedora, Ubuntu 22.10+, Debian 12+, Arch...)."
        exit 1
    fi

    local ver
    ver=$(grep -o 'PipeWire [0-9][0-9.]*' <<<"$server" | awk '{print $2}')
    if [[ -n $ver ]] && [[ $(printf '%s\n%s\n' "$MIN_PW_VERSION" "$ver" | sort -V | head -n1) != "$MIN_PW_VERSION" ]]; then
        warn "Your PipeWire ($ver) is older than $MIN_PW_VERSION; the stereo split may not work."
    fi

    if ! command -v bluetoothctl >/dev/null 2>&1; then
        warn "'bluetoothctl' not found - automatic Bluetooth reconnect is disabled."
    fi
}

# ---------- audio helpers ----------
get_default_sink() {
    pactl info 2>/dev/null | sed -n 's/^Default Sink: //p'
}

sink_exists() {
    pactl list short sinks 2>/dev/null | awk '{print $2}' | grep -qx "$1"
}

is_bluetooth() {
    [[ $1 =~ ^bluez_(output|sink)\. ]]
}

# bluez_output.60_D8_8E_34_B8_D6.1  ->  60:D8:8E:34:B8:D6
sink_to_mac() {
    local m
    m=$(sed -nE 's/^bluez_(output|sink)\.(([0-9A-Fa-f]{2}_){5}[0-9A-Fa-f]{2}).*/\2/p' <<<"$1")
    [[ -n $m ]] && printf '%s' "${m//_/:}"
}

get_sinks() {
    mapfile -t SINKS < <(pactl list short sinks | awk '{print $2}' | grep -vx "$SINK_NAME")
}

wait_for_server() {
    local i
    for i in $(seq 1 15); do
        pactl info >/dev/null 2>&1 && return 0
        sleep 1
    done
    return 1
}

wait_for_sink() {
    local i
    for i in $(seq 1 20); do
        sink_exists "$1" && return 0
        sleep 1
    done
    return 1
}

restart_audio() {
    local units=() u have_systemd=0
    if command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1; then
        have_systemd=1
        for u in pipewire pipewire-pulse wireplumber; do
            systemctl --user cat "$u.service" >/dev/null 2>&1 && units+=("$u")
        done
        # Older setups use pipewire-media-session instead of wireplumber
        if ! printf '%s\n' "${units[@]}" | grep -qx wireplumber \
            && systemctl --user cat pipewire-media-session.service >/dev/null 2>&1; then
            units+=("pipewire-media-session")
        fi
    fi

    if (( have_systemd && ${#units[@]} > 0 )); then
        info "Restarting audio services: ${units[*]} (speakers may disconnect briefly)..."
        systemctl --user restart "${units[@]}"
        sleep 2
        wait_for_server || warn "Audio server is slow to come back; continuing anyway."
    else
        warn "Couldn't find systemd user services for PipeWire on this system."
        warn "Please restart PipeWire yourself (or log out and back in), then come back here."
        read -rp "Press Enter once PipeWire has restarted... " _
        wait_for_server || warn "Audio server not reachable yet; continuing anyway."
    fi
}

reconnect_bluetooth() {
    command -v bluetoothctl >/dev/null 2>&1 || return 0
    local sink mac
    for sink in "$@"; do
        is_bluetooth "$sink" || continue
        mac=$(sink_to_mac "$sink")
        [[ -n $mac ]] || continue
        info "Making sure $mac is connected..."
        bluetoothctl connect "$mac" >/dev/null 2>&1 || true
    done
}

# ---------- config ----------
write_conf() {
    local left=$1 right=$2
    mkdir -p "$CONF_DIR"
    cat > "$CONF_FILE" <<EOF
# Managed by stereo-split.sh - safe to delete (or use the script's "remove").
# left=$left
# right=$right
context.modules = [
  {
    name = libpipewire-module-combine-stream
    args = {
      combine.mode = sink
      node.name = "$SINK_NAME"
      node.description = "$SINK_DESC"
      combine.props = {
        audio.position = [ FL FR ]
      }
      stream.rules = [
        {
          matches = [ { media.class = "Audio/Sink", node.name = "$left" } ]
          actions = { create-stream = { combine.audio.position = [ FL ], audio.position = [ FL ] } }
        }
        {
          matches = [ { media.class = "Audio/Sink", node.name = "$right" } ]
          actions = { create-stream = { combine.audio.position = [ FR ], audio.position = [ FR ] } }
        }
      ]
    }
  }
]
EOF
}

read_conf_value() {
    # $1 = left | right
    sed -n "s/^# $1=//p" "$CONF_FILE" 2>/dev/null | head -n1
}

warn_old_config() {
    if [[ -f "$CONF_DIR/combine.conf" ]]; then
        warn "Found $CONF_DIR/combine.conf (an older combined-sink config)."
        warn "It may compete with this setup. Consider renaming it to combine.conf.bak"
    fi
}

apply_and_activate() {
    local left=$1 right=$2
    restart_audio
    reconnect_bluetooth "$left" "$right"
    info "Waiting for the '$SINK_NAME' output to appear..."
    if wait_for_sink "$SINK_NAME"; then
        ok "'$SINK_NAME' is ready."
        if confirm "Set it as your default output now?"; then
            pactl set-default-sink "$SINK_NAME" && ok "Default output is now '$SINK_NAME'."
        fi
    else
        err "'$SINK_NAME' did not appear. Make sure both outputs are connected, then check:"
        err "  journalctl --user -u pipewire -n 30 --no-pager"
    fi
}

# ---------- actions ----------
do_install() {
    get_sinks
    if (( ${#SINKS[@]} < 2 )); then
        err "Need at least 2 audio outputs, found ${#SINKS[@]}."
        info "Connect both speakers first (e.g. 'bluetoothctl connect <MAC>'), then run this again."
        return 1
    fi

    echo
    info "Available outputs:"
    local i tag
    for i in "${!SINKS[@]}"; do
        tag=""
        is_bluetooth "${SINKS[$i]}" && tag="  (Bluetooth)"
        printf '  %d) %s%s\n' "$((i + 1))" "${SINKS[$i]}" "$tag"
    done
    echo

    local l r
    read -rp "Number for the LEFT speaker: " l
    read -rp "Number for the RIGHT speaker: " r

    if ! [[ $l =~ ^[0-9]+$ && $r =~ ^[0-9]+$ ]] \
        || (( l < 1 || l > ${#SINKS[@]} || r < 1 || r > ${#SINKS[@]} )); then
        err "Invalid choice."
        return 1
    fi
    if (( l == r )); then
        err "Left and right must be different speakers."
        return 1
    fi

    local left=${SINKS[$((l - 1))]} right=${SINKS[$((r - 1))]}

    if [[ -f $CONF_FILE ]]; then
        confirm "A stereo-split config already exists. Overwrite it?" || { info "Cancelled."; return 0; }
    fi

    mkdir -p "$CACHE_HOME"
    local current
    current=$(get_default_sink)
    if [[ -n $current && $current != "$SINK_NAME" ]]; then
        printf '%s\n' "$current" > "$PREV_DEFAULT_FILE"
    fi

    warn_old_config
    write_conf "$left" "$right"
    ok "Wrote $CONF_FILE"
    apply_and_activate "$left" "$right"
}

do_swap() {
    if [[ ! -f $CONF_FILE ]]; then
        err "No stereo-split config found. Run install first."
        return 1
    fi
    local left right
    left=$(read_conf_value left)
    right=$(read_conf_value right)
    if [[ -z $left || -z $right ]]; then
        err "Couldn't read the current speakers from the config. Run install again."
        return 1
    fi
    write_conf "$right" "$left"
    ok "Swapped: LEFT is now $right, RIGHT is now $left"
    apply_and_activate "$right" "$left"
}

do_remove() {
    if [[ ! -f $CONF_FILE ]]; then
        warn "Nothing to remove - $CONF_FILE does not exist."
        return 0
    fi
    confirm "Remove the stereo split setup?" || { info "Cancelled."; return 0; }

    rm -f "$CONF_FILE"
    ok "Deleted $CONF_FILE"
    restart_audio

    if [[ -f $PREV_DEFAULT_FILE ]]; then
        local prev
        prev=$(<"$PREV_DEFAULT_FILE")
        if [[ -n $prev ]] && sink_exists "$prev"; then
            pactl set-default-sink "$prev" && ok "Default output restored to '$prev'."
        else
            info "Your previous default output ('$prev') isn't available right now; leaving the system default."
        fi
        rm -f "$PREV_DEFAULT_FILE"
    fi
    ok "Done. Your audio is back to how it was."
}

do_status() {
    echo
    if [[ -f $CONF_FILE ]]; then
        ok "Config:  $CONF_FILE"
        info "Left:    $(read_conf_value left)"
        info "Right:   $(read_conf_value right)"
    else
        info "Config:  not installed"
    fi
    if sink_exists "$SINK_NAME"; then
        ok "Sink:    '$SINK_NAME' is active"
    else
        info "Sink:    '$SINK_NAME' is not active"
    fi
    info "Default: $(get_default_sink)"
    echo
}

show_help() {
    sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'
}

menu() {
    while true; do
        echo
        echo "=== Stereo Split (PipeWire) ==="
        echo "  1) Install / update"
        echo "  2) Swap left and right"
        echo "  3) Remove"
        echo "  4) Status"
        echo "  5) Quit"
        local choice
        read -rp "Choose [1-5]: " choice
        case $choice in
            1) do_install ;;
            2) do_swap ;;
            3) do_remove ;;
            4) do_status ;;
            5|q|Q) exit 0 ;;
            *) warn "Please enter a number from 1 to 5." ;;
        esac
    done
}

# ---------- main ----------
case "${1:-}" in
    help|-h|--help) show_help; exit 0 ;;
esac

check_environment

case "${1:-}" in
    install) do_install ;;
    swap)    do_swap ;;
    remove)  do_remove ;;
    status)  do_status ;;
    "")      menu ;;
    *)       echo "Usage: $0 [install|swap|remove|status|help]"; exit 1 ;;
esac
