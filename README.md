# Fedora development workstation

Run as the desktop user on Fedora 44 x86_64. The playbook uses Ansible Core 2.20, community.general and DNF5. Start with a dry run. Review third-party repositories, Docker group membership and downloads before applying.

```bash
sudo dnf install ansible git python3-libdnf5
cd ~/projects/dev-machine-setup
ansible-galaxy collection install -r requirements.yml
./bootstrap.sh --list-tags
./bootstrap.sh --check
./bootstrap.sh
```

The wrapper asks for sudo credentials. Only system tasks elevate privileges. For an existing machine, apply one role at a time. The default includes all roles except NVIDIA. A dry run skips downloads and actions that depend on files or repositories that would only be created during provisioning.

## Roles

| Tag | Coverage |
|---|---|
| base | GCC, Clang, Make, Ninja, CMake, static analysis, coverage, docs, Git, ShellCheck and rsync |
| repositories | Disable obsolete eza COPR and configure signed Ghostty and Zellij COPRs. Fedora supplies eza and lazygit. |
| terminal | Ghostty, Zsh, Starship, Yazi, Zellij, Nerd Font, mise, shell plugins, Git delta and aliases |
| languages | Node, pnpm, NVM, Rustup, uv, Bun, .NET and jscpd |
| neovim | Neovim and build dependencies. Preserve a direct checkout or link ~/.config/nvim to ~/projects/lzvim-config. |
| embedded | ARM and AVR cross-compilers, ST-Link, OpenOCD, Arduino, ESP-IDF, serial access and project generators |
| electronics | KiCad with documentation and 3D packages |
| ai | ChatGPT desktop through signed DNF updates and missing Codex, Claude and Gemini CLI commands in the user prefix |
| docker | Docker CE, Compose, service and Docker group membership. This group grants administrative access. |
| desktop | Chrome, VS Code, user Flatpaks for Postman and Android Studio |
| maintenance | Seed ~/projects/daily_update.sh if missing and expose daily_update on PATH. Keep local edits. |
| nvidia | Explicit opt-in for the RPM Fusion NVIDIA repository and driver packages |

```bash
./bootstrap.sh --tags base,languages,neovim,maintenance
./bootstrap.sh --tags embedded,electronics
./bootstrap.sh --tags ai
./bootstrap.sh --tags terminal -e change_login_shell=true
./bootstrap.sh --tags nvidia
```

## Choices and prerequisites

Review `group_vars/all.yml`. Add local overrides with `-e @/path/to/local.yml`. The defaults keep Zellij auto-attachment, login shell changes, DataGrip, VirtualBox and Anaconda optional. Existing Zellij blocks are left alone when auto-attachment is disabled. NVIDIA requires Fedora Workstation's third-party NVIDIA repository. VirtualBox requires an enabled RPM Fusion source. Check driver compatibility and Secure Boot requirements before using either.

ESP-IDF defaults to v5.5.3 to match this workstation. Existing checkouts keep their current revision. Set esp_targets before installing. Use `get_idf` in a new shell. Arduino defaults to arduino:avr. The optional cubeclt_rpm and cubeclt_sha256 must identify a local ST installer RPM and its expected digest. The embedded role supplies a generic cross-compiler. STM32 debugging additionally requires arm-none-eabi-gdb on PATH, for example from a licensed CubeCLT installation.

Use a fresh login after group changes. Make sure ~/.local/bin precedes system commands. Run `daily_update` as your user. Use `daily_update --tools` for user toolchains. Standalone archives are pinned in group_vars. Review a new release and change the URL, extraction directory name and SHA-256 together. Credentials and AI logins stay local.

## Moving to another machine

Keep an independent backup. Use an empty destination account or an empty ~/projects directory with SSH and rsync installed. Review the dry run. Git directories and history can contain private data even with working-tree exclusions. Linked worktrees and submodules with external Git directories need separate migration.

```bash
./scripts/sync.sh --dry-run user@hostname
./scripts/sync.sh user@hostname
```

The transfer preserves ordinary Git history and local edits and never deletes destination-only files. Matching paths can be overwritten. It excludes dependency and build directories, .env files and common private key paths. It can still copy secrets stored elsewhere. The root sync.sh is a compatibility launcher.

Migrate the repositories before provisioning if you want local feature branches. A new clone uses the remote default branch. Re-running setup preserves local branches. Run `:Lazy restore` in Neovim for the locked plugins. Run `./.githooks/setup.sh` in each cloned generated project.

## Verification

`tests/run.sh` tests syntax and tags, simulates an rsync error, and runs the editor and updater tasks in a temporary home without system packages. It verifies both checkout layouts, repeated runs and edited files. Run `tests/fedora.sh` for a disposable rootless Podman test of base, Neovim and maintenance. It downloads Fedora packages and runs twice, requiring zero changes on the second run. Test GPU, USB, desktop, login and Docker service behavior on a compatible workstation or VM.
