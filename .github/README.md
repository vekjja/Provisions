# 🛠️ Provisions

Your personal “push-button” setup for **workstations** (local) and **servers** (remote) using **Ansible** — plus Helm values/scripts for a small homelab stack.

## 🚀 Quickstart

### 🍎 macOS / 🐧 Linux (one-liner)

This bootstrap will:
- Install **Git** and **Ansible** when they are missing (Homebrew on macOS, `dnf` on Fedora/RHEL, `apt` on Debian/Ubuntu), and **Homebrew** itself on a Mac without it
- Use the checkout you launched it from. The one-liner clones to `~/git/Provisions` on a new machine
- Run the **local** playbook limited to the inventory host that matches this machine

```bash
curl -fsSL https://raw.githubusercontent.com/vekjja/provisions/main/scripts/provision.sh | bash
```

On a machine that is already cloned, run it from the repo:

```bash
./scripts/provision.sh
```

The local inventory group uses `ansible_connection=local` for every host, so the script always passes `--limit`. It matches `hostname -s` to `inventory/hosts.yml` (for example `GameBox`); a Mac with any other name runs as `macbook`.

### 🎛️ Custom arguments

```bash
./scripts/provision.sh -n GameBox -t packages
./scripts/provision.sh -e nerd-fonts
./scripts/provision.sh -r -n mini-cloud -t k3s
```

The same flags work with the one-liner (`bash -s -- -n GameBox -t packages`).

## 🧩 Tags (what you can run)

- **💻 Workstation**: `packages`, `casks`, `wakeonlan`, `nerd-fonts`, `shell`, `files`, `claude`, `fstab`, `hostname`, `go`
- **🧪 Homelab/remote**: `config`, `filesystem`, `network`, `ufw`, `static-ip`, `wireguard`, `get-client-configs`, `k3s`, `kubeconfig`, `k3s-tools`, `smb`, `nfs`

## 🛰️ Remote host provisioning

Remote mode runs `playbooks/provision.yml` against one host in the `remote` group. Connection details (`ansible_host`, `ansible_user`, SSH key) are in `inventory/host_vars/<host>.yml`. Only the roles that use a vaulted value (`smb`, `k3s-tools`) need the gitignored password in `./vault_password`.

```bash
./scripts/provision.sh -r -n mini-cloud
./scripts/provision.sh -r -n dev-node-0
```

Hosts in the `k3s` group also get a K3s server, and their kubeconfig is written to `~/.kube/<context>` on your machine. Cluster tools (Helm charts) and your own Kubernetes YAML are listed per host in `k3s_tools` and `k3s_manifests` (see `playbooks/VARS.md`); the scripts in `k3s/scripts/` are the older way, kept for mini-cloud until it moves over. Secrets come from `k3s_secrets` / a tool's `secrets`: AWS Secrets Manager on dev-node-0, Ansible Vault on mini-cloud.

## 🗺️ Inventory + playbooks (quick map)

- **📒 Inventory**: `inventory/hosts.yml`, vars in `inventory/group_vars/` and `inventory/host_vars/`
  - `local` (uses `ansible_connection: local`)
  - `remote` (SSH)
  - `k3s` (K3s servers, also in `remote`)
- **💻 Local playbook**: `playbooks/provision-local.yml` (targets `hosts: local`)
- **🛰️ Remote playbook**: `playbooks/provision.yml` (targets `hosts: remote`)

## 🗂️ Repo layout

- **`inventory/`**: hosts, `group_vars/`, `host_vars/`
- **`playbooks/`**: entrypoints and docs
- **`requirements.yml`**: Ansible collections
- **`roles/`**: Ansible roles
- **`assets/`**: dotfiles/configs/themes/docs
- **`k3s/helm/`**: Helm charts and values used by `k3s_tools`
- **`k3s/manifests/`**: Kubernetes YAML applied by `k3s_tools`
- **`k3s/scripts/`**: older install scripts (mini-cloud)
- **`scripts/`**: bootstrap (`provision.sh`)

## 📚 Docs (deeper dives)

- **Playbooks usage**: **[`playbooks/README.md`](../playbooks/README.md)**
- **Vars reference**: **[`playbooks/VARS.md`](../playbooks/VARS.md)**
- **Releasing**: **[`RELEASING.md`](RELEASING.md)**: a release is a pull request from `dev` into `main` titled "Release vX.Y.Z"

<!-- ## 🪟 Windows (bootstrap)

This sets up WSL + WinRM prerequisites; after it completes, open WSL (Debian) and run the Linux one-liner above.

```powershell
iex ((Invoke-WebRequest -Uri "https://raw.githubusercontent.com/vekjja/provisions/main/scripts/setup.ps1" -UseBasicParsing).Content)
``` -->