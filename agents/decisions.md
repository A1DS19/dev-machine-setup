# Decisions

## 2026-12-21 — Preserve working checkouts on repeat runs

The previous setup moved existing Neovim directories on subsequent runs. The role now supports a direct checkout or a link into the projects directory and leaves existing branches alone. Updating a checkout is a separate action.

## 2026-12-21 — Include Git history in migrations

Excluding `.git` stranded local commits and branches. Transfer ordinary repository metadata with the working tree, propagate rsync failures and review the destination first because history may contain private material.

## 2026-12-21 — Separate user tooling from system packages

DNF manages Fedora packages and signed repositories. User-scoped tools and editable checkouts belong to the desktop account so routine tooling changes do not require a privileged shell.
