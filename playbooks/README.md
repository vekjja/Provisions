# 📚 Playbooks

This directory contains the **entrypoint playbooks**. Their vars live with the inventory in `inventory/group_vars/` and `inventory/host_vars/`. They provision:
- **💻 Local workstations** (the `local` inventory group)
- **🛰️ Remote hosts** (the `remote` inventory group)

> Tip: You can run these playbooks directly with `ansible-playbook`, or use the bootstrap wrapper `./scripts/provision.sh` (recommended for fresh machines).

## 🗺️ What runs what

- **💻 Local**: `provision-local.yml` → targets `hosts: local`
- **🛰️ Remote**: `provision.yml` → base, storage and network plays on `remote`, then the `k3s` role on the `k3s` group

Inventory groups live in `inventory/hosts.yml`.

## 🚀 Running playbooks (direct)

Run from the repo root (so `ansible.cfg` and relative paths resolve correctly):

### 💻 Local workstation

Every `[local]` host connects locally, so always limit to this machine:

```bash
ansible-playbook playbooks/provision-local.yml --limit macbook
```

Run only one role via tags:

```bash
ansible-playbook playbooks/provision-local.yml --limit macbook --tags packages
ansible-playbook playbooks/provision-local.yml --limit macbook --tags files
```

### 🛰️ Remote host

Install the collections once. Roles that use a vaulted value (`smb` and `k3s-tools` on `mini-cloud`, `k3s-tools` on `dev-node-0`) need the vault password in `./vault_password` (gitignored). Everything else runs without it.

```bash
ansible-galaxy collection install -r requirements.yml
```

Always limit to one host:

```bash
ansible-playbook playbooks/provision.yml --limit mini-cloud
ansible-playbook playbooks/provision.yml --limit dev-node-0
```

Hosts with passwordless sudo (EC2) still get a `BECOME password` prompt; press Enter.

Run only one remote role via tags:

```bash
ansible-playbook playbooks/provision.yml --limit mini-cloud --tags k3s
ansible-playbook playbooks/provision.yml --limit mini-cloud --tags wireguard
ansible-playbook playbooks/provision.yml --limit mini-cloud --tags get-client-configs  # only download the WireGuard client configs to ~/.wireguard/
ansible-playbook playbooks/provision.yml --limit dev-node-0 --tags kubeconfig
```

### 🧪 Safe/preview modes

Dry-run with diffs:

```bash
ansible-playbook playbooks/provision.yml --limit mini-cloud --check --diff
```

List what would run:

```bash
ansible-playbook playbooks/provision.yml --list-tasks
ansible-playbook playbooks/provision.yml --list-tags
```

## 🎛️ Running playbooks (via `provision.sh`)

`./scripts/provision.sh` is the first-run path. It installs Git and Ansible when missing (Homebrew, `dnf`, or `apt`), and Homebrew itself on a Mac without it, then runs one playbook for one inventory host.

It defaults to **local** and limits to the host whose inventory name matches `hostname -s` (a Mac with any other name runs as `macbook`). `[local]` uses `ansible_connection=local` for every entry, so an unlimited local run would apply every workstation's config on this machine.

- `-n <host>`: inventory host to limit to
- `-t <tag>`: run only tagged tasks
- `-e <tag>`: skip tag
- `-r`: remote mode (`playbooks/provision.yml`); `-n` is required
- `-l`: local mode (the default)

It also installs the collections in `requirements.yml`. `./vault_password` is only needed by the roles that use a vaulted value (`smb`, `k3s-tools`).

Examples:

```bash
./scripts/provision.sh
./scripts/provision.sh -n GameBox -t packages
./scripts/provision.sh -r -n mini-cloud -t k3s
```

## 🧩 Vars (recommended reading)

All variable schemas + examples live in:

- 📄 **[`playbooks/VARS.md`](./VARS.md)**

## 🛠️ Troubleshooting (Loki/Alloy): `failed to create fsnotify watcher: too many open files`

If you see this in **Grafana Explore (Loki datasource)** but not in `kubectl logs`, the common reasons are:

- **You’re looking at historical data**: Loki stores log entries; `kubectl logs` only shows stdout/stderr since the container last started. Try `kubectl logs --previous ...` or widen/narrow your time range.
- **Wrong pod/container**: In Grafana, click a log line and inspect its **labels** (`namespace`, `pod`, `container`) to identify the exact source, then run `kubectl logs -n <ns> <pod> -c <container>`.

Fix wise, this is usually a **node limit** (inotify / open files) being too low for log tailing:

- This repo provides **`k3s_tuning`** (see `playbooks/VARS.md`) which sets higher `fs.inotify.*` sysctls and raises `LimitNOFILE` for `k3s` via a systemd drop-in.

## 📁 How `files:` works (important)

The `files` role expects `files:` entries like:

```yaml
files:
  user:
    - { src: dotfiles/.zshrc-common, dest: ~/.zshrc-common }
    - { src: configs/ssh.config, dest: ~/.ssh/config }
  root:   # remote hosts only
    - { src: dotfiles/.vimrc, dest: /root/.vimrc }
```

Where:
- **`src`** is **relative to `assets/`** (e.g. `assets/dotfiles/.zshrc-common`)
- **Local hosts** get **symlinks** into your working tree (easy to iterate)
- **Remote hosts** get the files **copied** over SSH (a host in both groups is treated as local)

## ✅ Linting

CI (`.github/workflows/lint.yml`) runs these on every pull request. Run them locally before pushing:

```bash
yamllint --strict .
ansible-lint            # production profile, configured in .ansible-lint
shellcheck scripts/*.sh roles/*/files/*.sh
```
