# NuGet Lock File Adoption

## Problem

.NET projects using NuGet Central Package Management
(`Directory.Packages.props`) pin _direct_ dependency versions, but do not pin
_transitive_ dependency versions — the packages that your packages depend on. As
a result:

* Two restores at different times may resolve different transitive versions even
  if no `.csproj` or `Directory.Packages.props` changed.
* CI may silently pick up a newly published transitive package between the time
  a developer restores locally and the time CI runs.
* Supply-chain attacks targeting transitive dependencies (typosquatting,
  dependency confusion, compromised patch releases) are harder to detect because
  there is no committed record of what versions were previously resolved.

The goal is to lock the full dependency graph — direct and transitive — at exact
versions, enforce that lock in CI, and keep it automatically up to date when
Dependabot bumps a direct dependency.

## Solution

### 1. Enable NuGet lock files

NuGet can generate a `packages.lock.json` file alongside each project's
`.csproj`. This file records the resolved version of every package in the full
dependency graph. When committed to source control, it becomes an auditable,
diffable record of exactly what is being restored.

Enable this globally via `Directory.Build.props` so every project in the
solution generates a lock file without per-project changes:

```xml
<PropertyGroup>
    <RestorePackagesWithLockFile>true</RestorePackagesWithLockFile>
</PropertyGroup>
```

After adding this property, run `dotnet restore` once to generate the initial
lock files, then commit them to source control.

### 2. Enforce locked mode in CI

Add a `dotnet restore --locked-mode` step before each build job in CI. This
fails fast if the committed lock file does not match the current `.csproj` and
`Directory.Packages.props` state — for example, if someone adds a package
reference without updating the lock file.

Also add `**/packages.lock.json` to the CI path filter so that a PR that only
updates lock files (e.g., a Dependabot follow-up commit) still triggers CI.

### 3. Add a Dependabot cooldown period

Dependabot can be configured with a `cooldown` block that delays version-update
PRs for newly published packages by a configurable number of days. This reduces
supply-chain risk from packages that were published very recently — giving
security vendors time to flag poisoned or compromised releases before Dependabot
proposes them.

Typical values: 5 days for patch updates, 7 for minor, 14 for major.

### 4. Auto-regenerate lock files on Dependabot PRs

Dependabot bumps `Application/Directory.Packages.props`. It does not update
`packages.lock.json` for projects affected only _transitively_ through a
`<ProjectReference>` (dependabot-core
[#13950](https://github.com/dependabot/dependabot-core/issues/13950)). Without
help, those projects fail the `--locked-mode` check with `NU1004`.

[`.github/workflows/dependabot-lock-file.yml`](../.github/workflows/dependabot-lock-file.yml)
covers the gap. On a Dependabot PR that touches
`Application/Directory.Packages.props` it:

1. Checks out the PR branch without keeping credentials in `.git/config`.
2. Runs `dotnet restore Application/Ed-Fi-ODS-AdminApi.sln --force-evaluate` to
   regenerate the lock files from scratch.
3. Commits and pushes the updated lock files to the Dependabot branch, or does
   nothing when no lock file changed.

The push uses the built-in `GITHUB_TOKEN` (job permission `contents: write`),
**not** a Personal Access Token. No Dependabot secret needs to be provisioned.

The `--force-evaluate` flag bypasses any cached resolution and re-derives the
full graph from `Directory.Packages.props`, which is the authoritative version
source in a Central Package Management project.

### Expected flow for a Dependabot PR

1. Dependabot opens the PR (modifies `Directory.Packages.props`).
2. The first CI run usually fails the locked-mode check with `NU1004`.
3. The lock-file workflow regenerates the lock files and pushes a follow-up
   commit.
4. Because that push used `GITHUB_TOKEN`, GitHub creates the new CI runs in an
   **approval-required** state (`action_required`, no jobs) instead of starting
   them ([GitHub Docs:
   GITHUB_TOKEN](https://docs.github.com/en/actions/concepts/security/github_token)).
   Starting them without approval would need a PAT or GitHub App token, which
   this repository deliberately avoids.
5. After a maintainer starts the checks (see below), the `--locked-mode` check
   passes.

**Treat this as a routine step on Dependabot PRs, not a rare exception.**

### Recovery: getting the checks to run

Use these, most reliable first:

1. **Approve the pending runs.** A maintainer with write access opens the PR's
   checks and clicks **"Approve workflows to run"**. The held runs then execute
   against the lock-file commit.
2. **Push a no-op commit from a maintainer's account** to the PR branch, for
   example `git commit --allow-empty -m "Run the checks"`. A push not made with
   `GITHUB_TOKEN` starts CI without the approval step. Use this if no pending
   run appears.

> [!WARNING]
> Two actions that look like fixes but do **not** work here:
>
> * **`@dependabot recreate`** rebuilds the PR from scratch. The new commit still
>   lacks the transitive lock updates, the workflow pushes again with
>   `GITHUB_TOKEN`, and you are back at the approval step.
> * **"Re-run jobs"** on the failed run re-runs against the original Dependabot
>   commit, not the lock-file commit, so it fails again.

## Key implementation notes

* **No PAT:** The Dependabot lock-file workflow pushes with `GITHUB_TOKEN`. The
  cost is the approval step above; the benefit is no long-lived secret.
* **`find` over glob:** Shell `**` glob expansion is not enabled by default on
  Ubuntu Actions runners. Use `find . -name "packages.lock.json"` when staging
  or listing lock files in shell scripts.
* **Idempotent commit step:** Check `git diff --staged --quiet` first and skip
  the commit and push when no lock files changed (no-op), while still
  propagating a real commit or push failure as an error.
* **One lock file per project:** NuGet writes `packages.lock.json` next to each
  `.csproj`. Orphaned `.csproj` files not included in the solution will not get
  a lock file — this is expected.
