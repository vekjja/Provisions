## 🧩 Vars reference (`inventory/group_vars/` + `inventory/host_vars/`)

This doc is the **single source of truth** for variables used by the playbooks/roles in this repo.

### 🧠 Where to put vars (and what wins)

- **`inventory/group_vars/all.yml`**: defaults for *every* host
- **`inventory/group_vars/<group>.yml`**: defaults for one group (`local`, `remote`, `k3s`)
- **`inventory/host_vars/<host>.yml`** (or `<host>/` with several files): per-host settings, including how to connect (`ansible_host`, `ansible_user`, `ansible_ssh_private_key_file`)

Host vars win over group vars. Never commit a secret in plain text: this repo is public. Encrypt the value in place with `ansible-vault encrypt_string --stdin-name <var>` and paste the result into the host's vars (see `smb_user_password` in `inventory/host_vars/mini-cloud.yml`). The password lives in `./vault_password`, which is gitignored; only tasks that use a vaulted value need it.

> ✅ File names must match inventory names in `inventory/hosts.yml`.

### 🏷️ Inventory groups

- **`local`**: workstations provisioned in place (`ansible_connection: local`)
- **`remote`**: machines provisioned over SSH
- **`k3s`**: single-node K3s servers (also members of `remote`). The `k3s` role runs on exactly these hosts.

---

## 🧑‍💻 Workstation + general vars

### 📦 `unix_packages` (baseline packages)

Used by: `roles/packages`  
Applies to: macOS + Linux (installed via the OS package manager)

```yaml
# inventory/group_vars/all.yml
unix_packages:
  - git
  - curl
  - zsh
```

Notes:
- On macOS, packages are installed via Homebrew (through Ansible’s package abstraction).
- On Linux, packages are installed via the distro package manager.

### 📦 `packages` (host-specific packages)

Used by: `roles/packages`  
Applies to: macOS + Linux

```yaml
# inventory/host_vars/macbook
packages:
  - kubectl
  - k9s
```

### 🐍 `openrazer` (Razer device drivers)

Used by: `roles/packages/tasks/openrazer.yml` (via `roles/packages/tasks/redhat.yml`)  
Applies to: Fedora/RedHat only (when `openrazer: true`)

Installs `kernel-devel` (required on Fedora to avoid `kernel-debug-devel` issues), adds the OpenRazer repository, and installs `openrazer-meta`. Repository setup varies by Fedora version:

- **Fedora 41+** (and Nobara 41+): `dnf config-manager addrepo --from-repofile=...`
- **Fedora Rawhide**: OpenSUSE build service repository
- **Fedora 40 and earlier**: `dnf config-manager --add-repo ...`

```yaml
# inventory/host_vars/GameBox.yml
openrazer: true
```

### 📡 `wakeonlan` (Wake-on-LAN)

Used by: `roles/wakeonlan`  
Applies to: Fedora/RedHat when `wakeonlan: true`. Debian and macOS task files are stubs.

Enables magic-packet Wake-on-LAN on the host's default network interface and persists it across interface up events with a NetworkManager dispatcher script. Also requires WoL enabled in BIOS/UEFI.

```yaml
# inventory/host_vars/GameBox.yml
wakeonlan: true
```

### 🖥️ `appimages` (AppImage desktop shortcuts)

Used by: `roles/packages/tasks/appimages.yml` (via `roles/packages/tasks/redhat.yml`)  
Applies to: Fedora/RedHat only (when `appimages` is defined)

Scans the directory for `*.appimage` / `*.AppImage` files and creates `.desktop` entries in `~/.local/share/applications`, extracts icons into `~/.local/share/icons/appimages`, and ensures AppImages are executable. Requires FUSE (`fuse`, `fuse-libs`, `fuse3`, `fuse3-libs`).

```yaml
# inventory/host_vars/GameBox.yml
appimages: /mnt/ssd/X/Applications
```

Notes:
- Omit `appimages` entirely on hosts that should not get desktop shortcuts.
- Name, icon, and categories are read from each AppImage's embedded `.desktop` file when present; otherwise the filename is used for the display name.
- Re-run the playbook after updating an AppImage to refresh shortcuts (delete `~/.local/share/icons/appimages/<slug>.stamp` to force a refresh).

### 🍺 `casks` (macOS apps)

Used by: `roles/packages/tasks/darwin.yml`  
Applies to: macOS only

```yaml
# inventory/host_vars/macbook
casks:
  - iterm2
  - google-chrome
```

### 🪟 `windows.packages` (Chocolatey packages)

Used by: `roles/packages/tasks/windows.yml`  
Applies to: Windows only

```yaml
# inventory/group_vars/all.yml (or inventory/host_vars/<winhost>.yml)
windows:
  packages:
    - git
    - 7zip
```

### 🔤 `nerd_fonts` (Nerd Fonts to install)

Used by:
- `roles/nerd_fonts` (Linux, macOS, Windows). The release is `nerd_fonts_version` (default `v3.3.0`); each font downloads once per release.

```yaml
# inventory/group_vars/all.yml
nerd_fonts:
  - FiraMono
  - JetBrainsMono
```

Notes:
- Values must match Nerd Fonts release zip names (e.g. `JetBrainsMono.zip`).

### 📁 `unix_directories` (directories to ensure exist)

Used by: `roles/shell`  
Applies to: macOS + Linux

```yaml
# inventory/group_vars/all.yml
unix_directories:
  - ~/.history
  - ~/.config
```

### 📄 `files` (dotfiles/configs to link or copy)

Used by: `roles/files/tasks/main.yml`  
Applies to: macOS + Linux + Windows

```yaml
# inventory/host_vars/macbook
files:
  - { src: "dotfiles/.zshrc-mac", dest: "~/.zshrc" }
  - { src: "dotfiles/.zshrc-common", dest: "~/.zshrc-common" }
  - { src: "configs/ssh.config", dest: "~/.ssh/config" }
```

How it behaves:
- **`src` is relative to `assets/`** (example above maps to `assets/dotfiles/.zshrc-mac`).
- **Local group** (`local`): creates **symlinks** into your working tree (fast iteration).
- **Remote group** (`remote`): **copies** files to the host.

### 🤖 `claude_statusline` (Claude Code status line)

Used by: `roles/claude`  
Applies to: local hosts (macOS + Linux; set on `macbook` and the Fedora `GameBox`)

```yaml
# inventory/host_vars/macbook.yml, inventory/host_vars/GameBox.yml
claude_statusline: true
```

How it behaves:
- Links the theme (`assets/themes/oh-my-posh/claude.omp.json`), the wrapper and reset scripts (`assets/claude/statusline/`) and the `/statusline-reset` command (`assets/claude/commands/`) into `~/.config/ohmyposh` and `~/.claude`.
- Runs `reset.sh`, which sets `statusLine` in `~/.claude/settings.json` to the wrapper. It changes nothing when the setting is already right, and backs the file up first when it is not.
- Needs `jq` (in `unix_packages`) and Oh My Posh: on `PATH`, in `~/.local/bin` (where the `shell` role installs it) or in Homebrew. `gh` is optional: with it, a merged or closed pull request is hidden.
- Checks that Oh My Posh can render the theme. A copy too old for it is upgraded: the one in `~/.local/bin` with the Oh My Posh install script (Linux and macOS), a Homebrew one with `brew` (macOS). The run fails if the theme still does not render.
- The per-model weekly limit (the "Fable" row in `/usage`) is read from Claude Code's own config file, `~/.claude.json`, where it keeps the figures of its last usage request under `cachedUsageUtilization`. That key is internal and undocumented. Claude Code rewrites it only when `/usage` runs, so the wrapper runs `claude -p /usage --safe-mode --no-session-persistence` in the background every 5 minutes, for subscribers only. That makes no model request and costs nothing. If the refresh stops working, the last figure is shown until that week's reset, marked with its age once it is an hour old ("16% (5h ago)"). When there is no figure for the week, a Fable session shows the all-models weekly limit as "7d" instead.

---

## 🛰️ Remote / homelab vars (Debian-focused)

### 🌐 `static_ip` (Debian netplan + /etc/hosts)

Used by: `roles/static_ip`  
Applies to: Debian/Ubuntu hosts (netplan)

```yaml
# inventory/host_vars/mini-cloud.yml
static_ip:
  interface: enp4s0
  address: 10.0.0.10
  gateway: 10.0.0.1
  netmask: 16          # optional (default: 24)
  nameservers:         # optional (default: [8.8.8.8, 8.8.4.4])
    - 10.0.0.1
    - 1.1.1.1
  search:              # optional
    - home.arpa
  hostname: mini-cloud # optional (defaults to current hostname)
```

What it does:
- Installs netplan, writes `/etc/netplan/99-static-ip-config.yaml` (mode `0600`), and runs `netplan apply` only when that file changes
- Ensures a line for the address exists in `/etc/hosts`
- The hostname itself is set by the `hostname` role from `hostname:`

### 🔥 `firewall_rules` (UFW)

Used by: `roles/ufw`  
Applies to: Debian/Ubuntu with UFW

```yaml
firewall_rules:
  - { port: "22", proto: "tcp", comment: "SSH" }
  - { port: "6443", proto: "tcp", comment: "Kubernetes API" }
  # Optional fields: rule, from
  - { rule: "allow", from: "10.0.0.0/16", port: "2049", proto: "tcp", comment: "NFS" }
```

Notes:
- Defaults: deny incoming, allow outgoing. `proto` defaults to `tcp`; use `proto: any` with `from:` to allow a whole network.
- Rules run in list order. To delete one, give it `delete: true` (put the rules that replace it first). To drop everything that is not listed, run once with `-e ufw_reset=true` (UFW is briefly off while it resets).

### 💾 `fs_mounts` (fstab entries)

Used by: `roles/fstab`  
Applies to: primarily remote Linux

Each item is one `/etc/fstab` entry, matched by its mount point (`path`): an entry that already exists is updated in place. `mount -a` runs when something changes. Taking an item out of the list leaves its entry alone; to remove it, set `state: absent_from_fstab` on it and re-run the `fstab` tag.

```yaml
fs_mounts:
  - path: /mnt/ssd/movies
    src: "UUID=0CB81103B810ED48"
    fstype: ntfs
    opts: "defaults,nobootwait,nofail,x-systemd.device-timeout=5"
```

**Recommended mount options for boot performance:**
- `nobootwait`: Don't wait for mount to complete before continuing boot (Ubuntu/Debian)
- `nofail`: Don't halt boot if mount fails
- `x-systemd.device-timeout=5`: Limit device discovery wait time to 5 seconds (prevents long boot delays when drives aren't available)

### 📤 `nfs_shares` (NFS server exports)

Used by: `roles/nfs/tasks/debian.yml`  
Applies to: Debian/Ubuntu NFS server

```yaml
nfs_shares:
  - "/mnt/ssd/movies *(rw,no_root_squash,insecure,async,no_subtree_check,anonuid=1000,anongid=1000)"
  - "/mnt/hdd/tera *(rw,no_root_squash,insecure,async,no_subtree_check,anonuid=1000,anongid=1000)"
```

### ☸️ K3s (`k3s_*`)

Used by: `roles/k3s` (validated by `roles/k3s/meta/argument_specs.yml`)  
Applies to: hosts in the **`k3s`** inventory group (Linux with systemd)

```yaml
# inventory/host_vars/dev-node-0.yml
ansible_host: dev-node-0.livingroom.cloud
k3s_version: v1.37.3+k3s1          # pin; empty = newest on k3s_channel, installed once
k3s_kubeconfig_merge: true         # also merge into ~/.kube/config and switch to it
k3s_config:                        # becomes /etc/rancher/k3s/config.yaml
  node-name: dev-node-0
  tls-san: ["{{ ansible_host }}"]
  disable: [traefik, servicelb]
  prefer-bundled-bin: true
```

How it behaves:
- `k3s_config` keys are `k3s server` flags without the dashes ([docs](https://docs.k3s.io/installation/configuration#configuration-file)). Changing it restarts K3s.
- The installer runs only when K3s is missing, differs from `k3s_version`, or the node was set up with command-line flags (older versions of this role). Without a pin, a reinstall keeps the installed release. Upgrade one minor version at a time by changing `k3s_version`.
- On EC2 (`k3s_detect_public_ip`, default `true`) the role reads the instance's public IP from instance metadata and adds it as `node-external-ip` and a `tls-san`. Nothing to hardcode; a `node-external-ip` you set yourself wins.
- `ansible_user` gets the admin kubeconfig on the node at `~/.kube/config` (`k3s_user_kubeconfig`, empty to skip).
- On your machine, the kubeconfig lands at `~/.kube/<context>` (`k3s_kubeconfig_dest`). Run only that step with `--tags kubeconfig`.

| Var | Default |
| --- | --- |
| `k3s_version` | `""` |
| `k3s_channel` | `stable` |
| `k3s_config` | `{}` |
| `k3s_detect_public_ip` | `true` (EC2 only) |
| `k3s_user_kubeconfig` | `.kube/config` |
| `k3s_kubeconfig_fetch` | `true` |
| `k3s_kubeconfig_context` | short inventory hostname |
| `k3s_kubeconfig_server` | `ansible_host`, else the inventory hostname (port 6443 unless given) |
| `k3s_kubeconfig_dest` | `~/.kube/<context>` |
| `k3s_kubeconfig_merge` | `false` |

### 🧩 `k3s_tuning` (inotify + NOFILE tuning for Kubernetes log tailing)

Used by: `roles/k3s/tasks/tuning.yml`  
Applies to: hosts in the `k3s` group

This is primarily to prevent log agents (like **Grafana Alloy**) from spamming:
`failed to create fsnotify watcher: too many open files`

Set only the keys you want to change; the role merges them onto `k3s_tuning_defaults`.

```yaml
k3s_tuning:
  enabled: true
  nofile_limit: 1048576
  inotify_max_user_watches: 1048576
  inotify_max_user_instances: 32768
  inotify_max_queued_events: 32768
  shutdown_timeout_sec: 18
  extra_sysctls:                     # skipped if this kernel lacks them
    net.ipv4.ip_unprivileged_port_start: "0"
```

### 🧰 `k3s_tools`, `k3s_secrets`, `k3s_manifests` (Helm charts, Secrets, Kubernetes YAML)

Used by: `roles/k3s_tools` (validated by `roles/k3s_tools/meta/argument_specs.yml`)  
Applies to: hosts in the `k3s` group. Tag: `k3s-tools`.

Runs **on the node** as root against `/etc/rancher/k3s/k3s.yaml`. It installs Helm and the Python Kubernetes client there, so your machine needs nothing extra. Tools install **in list order**, each one fully explicit:

```yaml
k3s_tools:
  - name: cert-manager                 # Helm release name
    namespace: cert-manager            # created if missing; default for its manifests
    repo: https://charts.jetstack.io   # omit for oci:// charts
    chart: cert-manager                # or oci://..., or chart_path: k3s/helm/charts/plex
    version: v1.21.3                   # pin it, or runs may upgrade
    values_files:                      # repo-relative, merged in order
      - k3s/helm/values/cert-manager.yaml
    values:                            # merged over values_files (Jinja allowed)
      crds: {enabled: true}
    secrets:                           # created before the chart (see Secrets below)
      - name: cloudflare-api-token
        external: {key: cloudflare-api-token, properties: {api-token: api-token}}
    pre_manifests:                     # applied before the chart
      - src: k3s/manifests/...
    manifests:                         # applied after the chart (resources of its CRDs)
      - src: k3s/manifests/cert-manager/cloudflare-cluster-issuer.yaml
    # wait: true   timeout: 10m   state: present|absent

k3s_secrets: []                        # app Secrets, created after the tools

k3s_manifests:                         # your own YAML, applied last
  - src: k3s/manifests/dev-node-0/app.yaml.j2   # .j2 files are rendered with Jinja
  - url: https://example.com/crds.yaml
  - definition: {apiVersion: v1, kind: Namespace, metadata: {name: apps}}
    # namespace, state: present|absent, wait, no_log

k3s_tools_required_vars:               # vault values, checked before anything is installed
  - vault_eso_aws_access_key_id
```

#### 🔑 Secrets

Each entry of a tool's `secrets` or of `k3s_secrets` names a Kubernetes Secret and exactly one source:

```yaml
# Cloud clusters: from a secret store through External Secrets (an ExternalSecret
# is created, and the run waits until ESO has synced it)
- name: grafana-admin-credentials
  namespace: observability           # tool secrets default to the tool's namespace
  external:
    key: grafana-env                 # secret name in the store
    properties:                      # Secret key: JSON property. Omit to copy every property.
      admin-user: admin-user
      admin-password: admin-password
    # store: aws-secrets-manager     # default k3s_tools_secret_store
    # refresh: 1h

# Local clusters (and ESO's own store login): Ansible Vault values
- name: oauth2-hmac-secret
  namespace: kgateway-system
  data:
    hmac-secret: "{{ vault_oauth2_hmac_secret }}"

# Image pull secrets, written as .dockerconfigjson (same JSON kubectl writes)
- name: ghcr-secret
  namespaces: [default, torch-cloud]   # same Secret in several namespaces
  registry: {server: ghcr.io, username: vekjja, password: "{{ vault_ghcr_token }}"}
```

The policy in this repo:
- **dev-node-0 (AWS)**: everything from **AWS Secrets Manager** (`k3s_tools_secret_store: aws-secrets-manager`). The only vault values are the IAM key ESO uses to read Secrets Manager, which must exist before ESO can read anything.
- **mini-cloud and other local clusters**: **Ansible Vault** values (`data:` / `registry:`), encrypted with `./vault_password`.

Add a vault value with `ansible-vault encrypt_string --stdin-name vault_<name> >> inventory/host_vars/<host>.yml` and list it in `k3s_tools_required_vars`. Values never appear in Ansible's output, even when a task fails.

How it behaves:
- Manifests use server-side apply, so large CRDs work and re-runs only report real changes.
- Templates can use `k3s_node_external_ip`, which the `k3s` role reads from EC2 metadata (or the default route elsewhere).
- Use `secrets:` / `k3s_secrets` for Secrets rather than manifests. An inline `Secret` manifest is still hidden from output; set `no_log: true` on other manifests that carry secret values.
- A manifest can wait for a condition: `wait_condition: {type: Ready, status: "True"}`.
- The role does nothing on a host that defines none of `k3s_tools`, `k3s_secrets` or `k3s_manifests`.
- K3s ships the Gateway API CRDs itself (`kube-system/gateway-api-crd`). Don't apply another copy over them.
- Run only the tools: `ansible-playbook playbooks/provision.yml --limit dev-node-0 --tags k3s-tools`.

| Var | Default |
| --- | --- |
| `k3s_tools` | `[]` |
| `k3s_manifests` | `[]` |
| `k3s_secrets` | `[]` |
| `k3s_tools_secret_store` | `""` |
| `k3s_tools_required_vars` | `[]` |
| `k3s_tools_helm_version` | `v4.3.3` |

### 🔐 `wireguard` (WireGuard server + client configs)

Used by: `roles/wireguard/tasks/debian.yml` + templates  
Applies to: Debian/Ubuntu (WireGuard)

```yaml
wireguard:
  server_endpoint: home.livingroom.cloud  # required for client configs
  interfaces:
    - name: wg0
      address: 10.0.10.1/24
      # Optional: private_key (if omitted, generated on host)
      peers:
        - name: workMac
          allowed_ips: 10.0.10.2/32  # required
          # Optional: preshared_key
```

Exact behavior:
- Generates server keys at `/etc/wireguard/<iface>_{private,public}.key` (unless you supply `private_key`)
- Generates per-peer keys under `/etc/wireguard/clients/`
- Renders `/etc/wireguard/<iface>.conf` and `wg-quick@<iface>` services
- Writes client configs to `/etc/wireguard/clients/<iface>_<peer>.conf`
- Archives those client configs into one tar and fetches it to `~/.wireguard/<inventory_hostname>-clients.tar` (mode `0600`). Override the directory with `wireguard.client_config_dir`. The `get-client-configs` tag runs the fetch.

Dependencies/interaction:
- For NAT, WireGuard uses **`static_ip.interface`** if present; otherwise it auto-detects the default route interface.

---

## 🧰 Misc / special cases

### 🟦 `golang`

Used by: `roles/golang`

- Linux: installs the latest release from go.dev into `/usr/local/go`, only when it differs from the installed one.
- macOS: installs `go` with Homebrew.

Enable it per host:

```yaml
golang: true
```
