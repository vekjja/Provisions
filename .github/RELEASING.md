# Releasing Provisions

**A release is a pull request.** Its title is the version and its description
is the release notes. Merging it tags the merge commit and publishes the
release. `main` is what the one-line bootstrap installs, so a release is live
for new machines as soon as it is merged.

- [Branches](#branches)
- [Cut a release](#cut-a-release)
- [Write the release notes](#write-the-release-notes)
- [Choose the version](#choose-the-version)
- [When something goes wrong](#when-something-goes-wrong)

## Branches

| Branch | What it is | How it changes |
| --- | --- | --- |
| `main` | The latest release. The default branch, and what `curl …/main/scripts/provision.sh \| bash` runs. | Only through pull requests (ruleset "Protect main"). A merge from `dev` titled "Release vX.Y.Z" is a release. |
| `dev` | The next release. | Direct commits for small changes, pull requests from `feature/...` branches for bigger ones. Cannot be deleted (ruleset "Keep dev"). |
| `feature/...` | One piece of work, branched from `dev`. | Deleted automatically after its pull request into `dev` is merged. |

```mermaid
flowchart LR
    work["feature branches<br/>and small commits"]
    dev["dev<br/>the next release"]
    main["main<br/>the latest release"]
    release["GitHub release<br/>tag · notes"]

    work -->|"pull request or push"| dev
    dev -->|"pull request titled<br/>Release v0.2.0"| main
    main -->|"on merge"| release
    main -. "dev catches up" .-> dev
```

[`lint.yml`](workflows/lint.yml) checks the Ansible code and the shell scripts
for every pull request and for every push to `dev` and `main`.

## Cut a release

1. **Check that `dev` is ready.** Its latest Lint run is green. Changes to
   hosts were tried with `--check` (and deployed where they should be).

2. **Open the release pull request** from `dev` into `main`. The title is the
   word "Release" and the version tag, nothing else:

   ```sh
   gh pr create --base main --head dev --title "Release v0.2.0"
   ```

3. **Write the release notes** as the description. See
   [Write the release notes](#write-the-release-notes).

4. **Wait for the checks.** "Plan" reads the title and fails when the version
   is malformed, already released, or not newer than the latest release. Its
   summary says what merging will do.

5. **Merge with a merge commit**, not a squash:

   ```sh
   gh pr merge --merge
   ```

Merging runs [`release.yml`](workflows/release.yml), which:

- tags the merge commit `v0.2.0` and publishes the GitHub release with the
  notes,
- brings `dev` up to date with `main`.

Nobody creates the tag by hand. **The git tag is the version.**

## Write the release notes

The description of the release pull request becomes the notes on the GitHub
release.

```markdown
## New

- dev-node-0: K3s with cert-manager, external-dns and kgateway from host vars.

## Fixed

- static_ip no longer fails on its first task.

---

Dry-run on dev-node-0 and mini-cloud. Needs `ansible-galaxy collection install -r requirements.yml`.
```

- Everything from the first `---` line down stays in the pull request and out
  of the release. Put testing notes and anything for reviewers there.
- With an empty description, GitHub writes the notes from the merged pull
  requests.

## Choose the version

Versions follow [semantic versioning](https://semver.org).

| Version | When |
| --- | --- |
| `v0.2.1` | A fix. |
| `v0.3.0` | A new role, host, or variable. |
| `v1.0.0` | A change that breaks existing host vars or inventory, so hosts need their vars rewritten. |

## When something goes wrong

**The release is bad.** Fix it on `dev` and release the next version. A
version is never reused. To provision a machine from the previous release in
the meantime, check out its tag:

```sh
git checkout v0.1.0 && ./scripts/provision.sh
```

**Publish failed after the merge.** Re-run the failed Release run from the
Actions tab. It only creates what is missing.
