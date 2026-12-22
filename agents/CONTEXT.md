# dev-machine-setup — Context

The playbook separates the desktop account's working environment from system-wide packages.

**Desktop account**

The non-root user whose home, project checkouts and shell configuration are being configured.

**Role tag**

A selectable part of workstation setup. For example, `neovim` covers the editor and its dependencies.

**Repeat run**

A second application with the same inputs and no intervening changes. A successful repeat run reports zero changed tasks.

**Updater seed**

The initial copy of `daily_update.sh` supplied to a fresh workstation. The desktop user owns subsequent edits.

**Migration**

A transfer of project working trees and ordinary Git histories to another machine, subject to the transfer exclusions.
