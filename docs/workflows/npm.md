# npm

[← README](../../README.md) · [Documentation index](../README.md)

**Workflow:** `publish-npm.yml` · **Publishes to:** npmjs.com (default), and optionally GitHub Packages as well · **Auth:** `NPM_TOKEN` (+ `PAT_TOKEN_PACKAGE` for GitHub Packages)

## Secrets

| Secret              | Required                                                    | Notes                                                                                                                                       |
| ------------------- | ----------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------- |
| `NPM_TOKEN`         | yes, unless `publish_to_npmjs: false` (never for `dry_run`) | See the [secrets reference](../conventions.md#secrets-reference)                                                                            |
| `PAT_TOKEN_PACKAGE` | only with `publish_to_github: true`                         | Personal access token (classic) with `write:packages`. If it is not passed, the workflow falls back to `github.token` (see the notes below) |

## Caller workflow

```yaml
name: Publish to npm
on:
  push:
    tags: ["v*.*.*"]

jobs:
  publish:
    permissions:
      contents: read
      id-token: write # required by GitHub when provenance is enabled
    uses: KMM-ZONE/open-flows/.github/workflows/publish-npm.yml@v1
    with:
      node_version: "24"
      package_manager: pnpm # npm | yarn | pnpm
      provenance: true # public repositories only
    secrets:
      NPM_TOKEN: ${{ secrets.NPM_TOKEN }}
```

### Publish to npmjs.com **and** GitHub Packages

```yaml
jobs:
  publish:
    permissions:
      contents: read
      id-token: write
    uses: KMM-ZONE/open-flows/.github/workflows/publish-npm.yml@v1
    with:
      publish_to_github: true
    secrets:
      NPM_TOKEN: ${{ secrets.NPM_TOKEN }}
      PAT_TOKEN_PACKAGE: ${{ secrets.PAT_TOKEN_PACKAGE }}
```

### Publish to GitHub Packages **only**

```yaml
with:
  publish_to_npmjs: false
  publish_to_github: true
secrets:
  PAT_TOKEN_PACKAGE: ${{ secrets.PAT_TOKEN_PACKAGE }}
```

## Inputs

Plus the [common inputs](../conventions.md#common-inputs).

| Input                 | Type    | Default                      | Description                                                                                                                   |
| --------------------- | ------- | ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------- |
| `node_version`        | string  | `24`                         | Node.js version                                                                                                               |
| `package_manager`     | string  | `npm`                        | Package manager used for installing dependencies: npm \| yarn \| pnpm                                                         |
| `install_directory`   | string  | `.`                          | Directory where dependencies are installed (workspace root for monorepos)                                                     |
| `registry_url`        | string  | `https://registry.npmjs.org` | Registry URL of the primary registry                                                                                          |
| `publish_to_npmjs`    | boolean | `true`                       | Publish to `registry_url`. Set `false` for a GitHub-Packages-only run                                                         |
| `publish_to_github`   | boolean | `false`                      | Also publish to GitHub Packages (the package name must be scoped, e.g. `@owner/pkg`)                                          |
| `github_registry_url` | string  | `https://npm.pkg.github.com` | GitHub Packages registry URL                                                                                                  |
| `access`              | string  | `public`                     | Package access on npmjs.com: public \| restricted                                                                             |
| `dist_tag`            | string  | _(empty)_                    | npm dist-tag. Empty = latest, or the pre-release id (1.0.0-beta.1 -> beta, otherwise next). Used for both registries          |
| `provenance`          | boolean | `false`                      | Publish to npmjs.com with provenance (public repos only; needs id-token: write in the caller)                                 |
| `cache`               | boolean | `true`                       | Cache the package manager store (needs a lock file)                                                                           |
| `run_tests`           | boolean | `true`                       | Run `npm run test` (skipped when the script does not exist)                                                                   |
| `run_build`           | boolean | `true`                       | Run `npm run build` (skipped when the script does not exist)                                                                  |
| `publish_command`     | string  | _(empty)_                    | Custom publish command for npmjs.com (e.g. 'pnpm publish --no-git-checks'). Empty = npm publish. Not used for GitHub Packages |
| `dry_run`             | boolean | `false`                      | Run everything except the final upload (uses `npm publish --dry-run`, for each enabled registry)                              |

## Notes

- `npm run test` and `npm run build` run only if those scripts exist (`--if-present`).
- Pre-release versions get a matching dist-tag automatically (`1.0.0-beta.2` → `beta`, `2.0.0-0` → `next`), because npm refuses to publish a pre-release as `latest`.
- **Monorepo:** install at the workspace root and publish one package:
  `install_directory: "."`, `working_directory: packages/ui`, `tag_prefix: "ui-v"`.
- pnpm workspaces that use the `workspace:` protocol should set `publish_command: "pnpm publish --no-git-checks"` (npmjs.com only).

### GitHub Packages

- With `publish_to_github: true` the package is uploaded to npmjs.com first, then to GitHub Packages. Each registry gets its own "already published" check, so a re-run only uploads where the version is still missing (`skip_if_published`).
- GitHub Packages only supports **scoped** package names (`@owner/name`, where `owner` is the user or organisation that owns the package). The workflow fails early with a clear message otherwise.
- GitHub Packages only accepts a **personal access token (classic)**. Create one with the `write:packages` scope (see the [secrets reference](../conventions.md#secrets-reference)) and store it as `PAT_TOKEN_PACKAGE`.
- Without `PAT_TOKEN_PACKAGE` the workflow uses `github.token`. That only works when the package belongs to the calling repository **and** the calling job has `packages: write`:

  ```yaml
  permissions:
    contents: read
    id-token: write
    packages: write
  ```

  The permissions of this workflow itself are not widened, so existing callers keep working without `packages: write`.

- The GitHub token is written to a temporary npm config file that is removed at the end of the job; it never touches the npmjs.com setup.
- If your `package.json` has `publishConfig.registry`, npm lets it override the registry chosen by the workflow. Remove it, or the GitHub Packages upload may go to the wrong registry.
- `provenance` and `publish_command` apply to npmjs.com only; GitHub Packages always uses a plain `npm publish`.
- The `published` output is `'true'` when the run uploaded to at least one registry.
