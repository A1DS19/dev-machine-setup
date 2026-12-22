#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if (( EUID == 0 )); then
    echo 'Run as your desktop user. Ansible elevates only system tasks.' >&2
    exit 1
fi
if ! command -v ansible-playbook >/dev/null; then
    echo 'Install prerequisites with sudo dnf install ansible git python3-libdnf5' >&2
    exit 1
fi
case " $* " in
    *" --list-"*|*" --syntax-check "*|*" --help "*|*" --version "*) exec ansible-playbook playbook.yml "$@" ;;
esac
exec ansible-playbook playbook.yml --ask-become-pass "$@"
