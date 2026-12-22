#!/bin/bash

set -eo pipefail

usage() {
    echo "Usage: daily_update [--tools]"
    echo "Update Fedora, Flatpaks and firmware. Review unused packages before removal."
    echo "  --tools  Also update supported developer tools for the current user."
}

case "${1:-}" in
    -h|--help) usage; exit 0 ;;
    ""|--tools) ;;
    *) usage >&2; exit 2 ;;
esac
if (( $# > 1 )); then usage >&2; exit 2; fi

# Under sudo, Flatpak would see root's home and skip your per-user apps.
if (( EUID == 0 )); then
    echo "Run this as your normal user, not with sudo." >&2
    exit 1
fi

log_dir=${XDG_STATE_HOME:-"$HOME/.local/state"}/daily_update
(umask 077 && mkdir -p "$log_dir")
exec 9>"$log_dir/run.lock"
if ! flock -n 9; then
    echo "Another daily_update is running." >&2
    exit 1
fi
log=$(mktemp "$log_dir/$(date +%F_%H-%M-%S).XXXXXX.log")

blue='' green='' red='' reset=''
if [[ -t 1 && -z ${NO_COLOR:-} && ${TERM:-} != dumb ]]; then
    blue=$'\e[1;34m' green=$'\e[1;32m' red=$'\e[1;31m' reset=$'\e[0m'
fi

completed=()
current="Startup"
cleanup="Skipped"
reboot="Not checked"
counts=""

summary() {
    local status=$?
    printf '\n=== Update summary (%dm %ds) ===\n' "$((SECONDS / 60))" "$((SECONDS % 60))"
    local item
    for item in "${completed[@]}"; do
        printf '%sOK%s  %s\n' "$green" "$reset" "$item"
    done
    if (( status != 0 )); then
        printf '%sStopped during %s (exit %d).%s\n' "$red" "$current" "$status" "$reset"
    fi
    if [[ -n $counts ]]; then echo "$counts"; fi
    printf 'Cleanup: %s\nReboot: %s\nLog: %s\n' "$cleanup" "$reboot" "$log"
}

step() {
    current=$1
    shift
    printf '\n%s=== %s ===%s\n' "$blue" "$current" "$reset"
    "$@"
    completed+=("$current")
}

# Count new versions, including new packages and runtimes, without parsing progress text.
inventory() {
    rpm -qa --qf 'RPM %{NEVRA}\n' || return
    flatpak list --columns=installation,ref,active | sed 's/^/Flatpak /'
}

review_cleanup() {
    local candidates answer
    candidates=$(dnf -q --disable-repo='*' repoquery --installed --unneeded)
    if [[ -z $candidates ]]; then
        cleanup="Nothing to remove"
        return
    fi
    printf '%s\n' "$candidates"
    if [[ -t 0 ]] && read -r -p "Run DNF autoremove for unused packages? [y/N] " answer &&
        [[ $answer =~ ^[Yy]([Ee][Ss])?$ ]]; then
        cleanup="Removal started"
        sudo dnf autoremove -y
        cleanup="Unused packages removed"
    else
        echo "Skipping removal."
    fi
}

run_fwupd() {
    # fwupdmgr returns 2 when there is nothing to do.
    local status=0
    fwupdmgr "$@" || status=$?
    if (( status != 2 )); then return "$status"; fi
}

firmware() {
    run_fwupd refresh
    run_fwupd update -y --no-reboot-check
}

update_tools() {
    # Keep package managers outside project directories and never run them as root.
    cd "$HOME"
    local tool prefix
    for tool in uv pipx pnpm npm rustup cargo-install-update; do
        command -v "$tool" >/dev/null || continue
        case $tool in
            uv) step "uv tools" uv tool upgrade --all ;;
            pipx) step "pipx tools" pipx upgrade-all ;;
            pnpm) step "pnpm globals" pnpm update --global ;;
            npm)
                current="npm prefix check"
                prefix=$(npm prefix --global)
                if [[ -w $prefix/lib/node_modules ]]; then
                    step "npm globals" npm update --global
                else
                    echo "Skipping npm globals outside your writable prefix."
                fi ;;
            rustup) step "Rust toolchains" rustup update ;;
            cargo-install-update) step "Cargo binaries" cargo install-update --all ;;
        esac
    done
    if command -v cargo >/dev/null && ! command -v cargo-install-update >/dev/null; then
        echo "Skipping Cargo binaries. The cargo-update plugin is not installed."
    fi
}

wait_for_akmods() {
    local deadline=$((SECONDS + 600))
    while pgrep -x akmods >/dev/null; do
        if (( SECONDS >= deadline )); then
            echo "akmods is still running after 10 minutes. Check it before rebooting." >&2
            return 1
        fi
        echo "Waiting for akmods to finish building kernel modules..."
        sleep 10
    done
}

check_reboot() {
    local result hint status=0
    reboot="Check failed"
    # DNF uses exit 1 for a reboot hint. Require valid JSON to distinguish errors.
    # A sandbox's PID 1 can be much newer than the running kernel.
    result=$(dnf -q needs-restarting --disable-repo='*' --boottimesource=kernel --json) || status=$?
    if (( status > 1 )); then return "$status"; fi
    hint=$(jq -er '.[0] | if .reboot_required == true then
        "Recommended (" + (.packages | join(", ")) + ")"
        elif .reboot_required == false then "No reboot requested" else error("Invalid reboot hint") end' <<< "$result")
    reboot=$hint
    if grep -qsx fwupd /run/reboot-required.pkgs; then
        reboot="Required to finish a firmware update"
    elif [[ -e /run/reboot-required && $reboot == "No reboot requested" ]]; then
        reboot="Requested by the system"
    fi
}

main() {
    SECONDS=0
    trap summary EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    echo "=== Fedora daily update $(date -Is) ==="

    # Warn early even if a later update fails.
    # shellcheck source=/dev/null
    . /etc/os-release
    if [[ -n $SUPPORT_END && $SUPPORT_END < $(date -d '+60 days' +%F) ]]; then
        echo "WARNING: $PRETTY_NAME receives no updates from $SUPPORT_END on."
        echo "Upgrade guide: https://docs.fedoraproject.org/en-US/quick-docs/upgrading-fedora-offline/"
    fi

    local before after
    before=$(inventory | LC_ALL=C sort)
    step "Fedora packages" sudo dnf upgrade --refresh -y
    step "Unused package review" review_cleanup
    step "Flatpaks" flatpak update -y
    current="Package counts"
    after=$(inventory | LC_ALL=C sort)
    counts=$(LC_ALL=C comm -13 <(printf '%s\n' "$before") <(printf '%s\n' "$after") |
        awk '/^RPM / {rpm++} /^Flatpak / {flatpak++}
             END {printf "New or updated: RPMs %d, Flatpaks %d (including runtimes)\n", rpm, flatpak}')
    step "Firmware" firmware
    if [[ $1 == --tools ]]; then update_tools; fi
    step "Kernel module check" wait_for_akmods
    step "Reboot check" check_reboot
}

main "${1:-}" 2>&1 | tee "$log"
