#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export ANSIBLE_LOCAL_TEMP="$work/ansible" ANSIBLE_REMOTE_TEMP="$work/remote"
export HOME="$work/home"
mkdir -p "$HOME" "$work/bin" "$work/seed"
export PATH="$work/bin:$PATH"
./bootstrap.sh --syntax-check
./bootstrap.sh --list-tags
for script in bootstrap.sh sync.sh scripts/*.sh roles/maintenance/files/*.sh; do bash -n "$script"; done
if command -v shellcheck >/dev/null; then shellcheck bootstrap.sh sync.sh scripts/*.sh roles/maintenance/files/*.sh; fi

cat > "$work/bin/rsync" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$HOME/args"
exit "${RSYNC_RESULT:-0}"
STUB
chmod +x "$work/bin/rsync"
./sync.sh --dry-run tester@localhost
grep -qx -- '--dry-run' "$HOME/args"
grep -qx -- 'tester@localhost:projects/' "$HOME/args"
if grep -q 'exclude=.git' "$HOME/args"; then exit 1; fi
status=0
RSYNC_RESULT=23 ./scripts/sync.sh tester@localhost || status=$?
test "$status" -eq 23
if ./sync.sh '-bad@localhost'; then exit 1; fi

git -C "$work/seed" init -q
echo 'return {}' > "$work/seed/init.lua"
git -C "$work/seed" add init.lua
git -C "$work/seed" -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm fixture
fixture() {
    ansible-playbook playbook.yml --tags neovim,maintenance --skip-tags packages \
        -e "user_home=$HOME" -e "lazyvim_config_repo=file://$work/seed"
}
fixture > "$work/first.log" || { cat "$work/first.log"; exit 1; }
test "$(readlink "$HOME/.config/nvim")" = "$HOME/projects/lzvim-config"
echo '-- local edit' >> "$HOME/projects/lzvim-config/init.lua"
echo '# local edit' >> "$HOME/projects/daily_update.sh"
fixture | tee "$work/second.log"
grep -q 'changed=0 ' "$work/second.log"
grep -q 'local edit' "$HOME/.config/nvim/init.lua"
grep -q 'local edit' "$HOME/projects/daily_update.sh"
unlink "$HOME/.config/nvim"
mv "$HOME/projects/lzvim-config" "$HOME/.config/nvim"
fixture > "$work/direct.log" || { cat "$work/direct.log"; exit 1; }
test ! -L "$HOME/.config/nvim"
grep -q 'local edit' "$HOME/.config/nvim/init.lua"
echo 'Migration and provisioning checks passed'
