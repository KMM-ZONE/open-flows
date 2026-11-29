# Update notices

[← README](../README.md) · [Documentation index](README.md)

Every publishing workflow ends with a short note in the **job summary** when a newer release of Open Flows exists than the one the workflow runs. Nobody has to watch this repository: the note shows up in their own runs.

It is only a note. It never creates an annotation or a warning, never fails a run, and never changes the result of a job.

## What it looks like

> ### ℹ️ Update available: KMM-ZONE/open-flows
>
> This workflow runs **v1.0.0**.
>
> | Update                    | Version | Kind                                 |
> | ------------------------- | ------- | ------------------------------------ |
> | Newest in your major (v1) | v1.1.1  | minor                                |
> | New major version         | v2.1.0  | major – may contain breaking changes |

Below the table the note explains how to update (follow the `@v1` alias, or move to `@v2` after reading the release notes) and how to switch the note off.

## Choosing what you are told: `inform_new_version`

Every publishing workflow has the input `inform_new_version`. The default is `all`.

| Value              | You are told about                              |
| ------------------ | ----------------------------------------------- |
| `all` (default)    | patch, minor and major releases                 |
| `major-minor-only` | minor and major releases                        |
| `major-only`       | new major releases only                         |
| `none`             | nothing – the step does not even contact GitHub |

An unknown value behaves like `all`.

```yaml
jobs:
  publish:
    uses: KMM-ZONE/open-flows/.github/workflows/publish-npm.yml@v1
    with:
      inform_new_version: major-only
```

## Alias or pinned: who is told what

How you write the `uses:` line decides what is worth telling you:

| You reference                            | You are told about                                                                                                                                                               |
| ---------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `@v1` (the moving alias)                 | only a **new major version**, with the exact change to make (`@v1` → `@v2`). Patch and minor releases reach you automatically on your next fresh run, so they are never reported |
| `@v1.1.0` (an exact tag) or a commit SHA | patch, minor and major releases, as selected by `inform_new_version`                                                                                                             |

> ### ℹ️ New major version of KMM-ZONE/open-flows
>
> This workflow runs **v1.2.0**. Your `uses:` line references `@v1`.
>
> | Update            | Version | Kind                                 |
> | ----------------- | ------- | ------------------------------------ |
> | New major version | v2.2.0  | major – may contain breaking changes |
>
> Read the release notes first, then change `@v1` to `@v2` in your `uses:` line (it follows every 2.x release).

How the notice knows which case you are in: it reads your own workflow file (the one that contains the `uses:` line) through the GitHub API, using the job's token, and looks at how Open Flows is referenced there. That needs the `contents: read` permission, which every sample in this documentation already grants. Comments are ignored, and if the file mixes an alias with an exact version it treats you as pinned.

If your workflow file cannot be read (for example `permissions: {}`), the notice cannot tell and plays safe: it reports newer releases of your major and adds a sentence saying that nothing needs to be done if your line already ends in `@v1`.

> **Re-runs.** GitHub re-runs _failed jobs_ with the same commit of the reusable workflow that the first attempt used. A re-run of an old run can therefore still execute an older release, even though `@v1` now points at a newer one. For `@v1` callers this is never reported; start a fresh run (or _Re-run all jobs_) to pick up the newer release.

## How it works

- **The running version** is the exact tag the workflow's actions were called with (`github.action_ref`). The release process keeps those references equal to `VERSION`, so there is nothing extra to configure, and it works the same whether you call the workflow by alias, by tag or by commit SHA. If you call the _action_ directly by commit SHA, branch or alias, the version is unknown: pass `current-version` yourself.
- **Newer** means a newer _stable_ release. Pre-release tags are ignored.
- You can be shown two lines at once: the newest release inside your major (a minor or patch update) and the newest major version. A hotfix on an older major never hides a new major.
- The check is a single `git ls-remote --tags` against `github.com/KMM-ZONE/open-flows`, plus one API call for your own workflow file when there is something to report. If nothing newer exists, or `inform_new_version` is `none`, no API call is made. No data about you or your repository leaves GitHub, and if GitHub cannot be reached the step ends silently.

## In your own workflows

The same check is available as the action [`new-version-notice`](actions.md#new-version-notice).
