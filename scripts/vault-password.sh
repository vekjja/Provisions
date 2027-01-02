#!/bin/bash
# Ansible's vault password source (ansible.cfg: vault_password_file). Ansible
# runs an executable password file and reads the password from its output.
#
# Prints ./vault_password (gitignored) when it exists. Without it, prints a
# placeholder, so playbooks still run: vaulted values are only decrypted when a
# task uses one, and only that task then fails with "Decryption failed".
set -euo pipefail

password_file="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/vault_password"
if [[ -s "$password_file" ]]; then
  cat "$password_file"
else
  echo "no-vault-password"
fi
