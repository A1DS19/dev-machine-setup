#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
container=$(podman run --detach registry.fedoraproject.org/fedora:44 sleep 3600)
trap 'podman rm --force "$container" >/dev/null' EXIT
tar --exclude=.git -cf - . | podman exec -i "$container" bash -ec 'mkdir /opt/setup && tar -C /opt/setup -xf -'
podman exec "$container" bash -ec '
dnf -y install ansible git sudo python3-libdnf5 rsync
useradd -m tester
echo "tester ALL=(ALL) NOPASSWD: ALL" >/etc/sudoers.d/tester
'
podman exec --user tester -e HOME=/home/tester -w /opt/setup "$container" bash -ec '
mkdir ~/seed
echo "return {}" > ~/seed/init.lua
git -C ~/seed init -q
git -C ~/seed add init.lua
git -C ~/seed -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm fixture
set -o pipefail
for pass in 1 2; do
    ansible-playbook playbook.yml --tags base,neovim,maintenance -e lazyvim_config_repo=file:///home/tester/seed | tee "/tmp/ansible-$pass"
done
grep -q "changed=0 " /tmp/ansible-2
test -x ~/.local/bin/daily_update
test -L ~/.config/nvim
'
