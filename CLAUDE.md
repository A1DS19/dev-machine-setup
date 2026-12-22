# dev-machine-setup

This repository provisions a Fedora development workstation with Ansible. It also migrates project directories between machines. Running the playbook can install software, edit shell files and grant group membership.

## Stack

- `bootstrap.sh` invokes `playbook.yml` with the local inventory. The desktop account owns user files. Individual tasks elevate for system changes.
- `group_vars/all.yml` holds options, tool versions and release digests. `requirements.yml` declares collection dependencies.
- `roles/` groups installation tasks by purpose. `scripts/sync.sh` implements migration and `sync.sh` keeps the original command working.

## Run & test

Run these commands from the repository root as a normal Fedora user.

```bash
./bootstrap.sh --syntax-check
./bootstrap.sh --list-tags
./tests/run.sh
```

The local suite uses a temporary home, a Git fixture and a simulated rsync command. For a fresh package installation test, `./tests/fedora.sh` runs selected roles twice in a disposable rootless Podman container. It requires network access. Consult [the role list](README.md#roles) before applying a role to a real machine.

## Conventions

- Use fully qualified Ansible modules and `ansible_facts`. Keep user tasks unprivileged and preserve existing checkouts, local edits and updater customizations.
- Check both the first installation and an unchanged repeat run. Use `--check` to preview changes and identify skipped dependencies.
- Update release URLs, versioned directories and verified SHA-256 digests together. Keep credentials outside the repository.
- Test migration with a stub or disposable destination. Review exclusions and use `./scripts/sync.sh --dry-run user@hostname` before a real transfer.
- Present a plan and wait for approval before making changes. Work on a feature branch and run the relevant tests before reporting completion.
- Git: never add AI attribution to commits or PRs — no `Co-Authored-By: Claude …` trailers, no
  "Generated with Claude Code" footers. The user is the sole author in the contributor history.

## Project notes

Use the [glossary](agents/CONTEXT.md) for project terms, the [decision log](agents/decisions.md) for trade-offs and the [roadmap](agents/roadmap.md) for progress. Update them as terms, decisions and milestones are settled.

## Session handoff

Read `agents/handoff.md` first if it exists. When the user ends a session with “let’s continue tomorrow” or a similar request, overwrite that file with the date, what changed, current branch and outstanding work, then the first concrete step for next time. Keep it under 25 lines.
