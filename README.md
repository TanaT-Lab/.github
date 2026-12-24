# TanaT-Lab/.github

This repository holds the shared defaults of the TanaT Lab organization:

- `profile/README.md`: the public profile of the organization.
- `.github/ISSUE_TEMPLATE/`: the default issue templates.
- `.github/workflows/`: the reusable workflows that every TanaT-Lab Python
  package calls for its CI: `lint.yml`, `test.yml`, `publish.yml`,
  `release.yml` and `docs.yml`.
- `ruff.toml`: the shared ruff configuration, used by `lint.yml` when a
  package has no ruff config of its own.
- `scripts/extract_changelog.sh`: extracts the notes of one version from a
  `CHANGELOG.md`; used by `release.yml`.
- `tests/` and `.github/workflows/selftest.yml`: the self-test of the
  reusable workflows, on the fixture package `tests/fixture-package/`.

A package repo calls the workflows with
`uses: TanaT-Lab/.github/.github/workflows/<name>.yml@v1`. Every workflow
starts with a comment block that gives its inputs and a caller snippet.

## Reusable workflows

Every workflow is triggered by `workflow_call` only. Each has a
`working-directory` input (default `.`): the package root in the caller
repository. Every path input is relative to it.

### `lint.yml`: ruff

Runs `ruff format --check` and then `ruff check`. Both always run and are
shown; the job fails if either fails. If the caller has a `ruff.toml`,
`.ruff.toml` or a `pyproject.toml` with a `[tool.ruff` table, that config is
used; otherwise the shared `ruff.toml` is used.

- Inputs: `working-directory` (default `.`), `ci-ref` (default `v1`: the
  ref of this repository that provides `ruff.toml`), `ruff-version` (default
  `0.17.8`), `python-version` (default `3.13`).
- Secrets: none.
- Permissions: `contents: read`.

### `test.yml`: pytest

Runs pytest over a Python version matrix, with pytest-xdist and coverage.
Optionally uploads `coverage.xml` to Codecov from one matrix entry.

- Inputs: `working-directory` (default `.`), `python-versions` (JSON list as
  a string, default `'["3.10", "3.13"]'`), `extras` (default `test`, installed
  as `.[test]`; empty installs no extra), `test-path` (default `tests`),
  `pytest-args` (default `-n auto --import-mode=importlib`), `cov-source`
  (default `.`), `codecov` (boolean, default `false`), `codecov-python`
  (default `3.13`: the matrix entry that uploads).
- Secrets: `CODECOV_TOKEN` (optional; without it the upload is tokenless,
  for public repositories only).
- Permissions: `contents: read`.

### `publish.yml`: build and upload to PyPI

Job `build` runs `python -m build`, `twine check --strict dist/*`, lists the
files in the step summary and uploads `dist/` as an artifact. Job `upload`
downloads it and runs `twine upload dist/*`; it runs in a GitHub environment,
which can hold an approval gate. Versions come from git tags, so the checkout
uses `fetch-depth: 0`.

- Inputs: `working-directory` (default `.`), `python-version` (default
  `3.13`), `dry-run` (boolean, default `false`: build and check, skip the
  upload), `environment` (default `pypi`).
- Secrets: `PYPI_API_TOKEN`, required unless `dry-run` is `true`.
- Permissions: `contents: read`.

### `release.yml`: GitHub release

Extracts the `CHANGELOG.md` section of the version and creates the GitHub
release of the tag with those notes. If the section is missing, the notes are
`Release <version>`.

- Inputs: `working-directory` (default `.`), `changelog` (default
  `CHANGELOG.md`), `version` (default empty: the caller's `github.ref_name`),
  `ci-ref` (default `v1`: the ref of this repository that provides the
  script), `dry-run` (boolean, default `false`: show the notes in the step
  summary and create no release).
- Secrets: none.
- Permissions: the job needs `contents: write`. The caller must grant it, even
  for a dry run.

### `docs.yml`: documentation and GitHub Pages

Installs the package with the `extras` input, runs the caller's
`build-command` with `bash -c` in `working-directory`, checks that
`<output-dir>/index.html` exists and uploads the site as a Pages artifact.
With `deploy: true`, a second job publishes it to GitHub Pages.

- Inputs: `working-directory` (default `.`), `python-version` (default
  `3.13`), `extras` (default `doc`; empty installs nothing), `build-command`
  (required; must write the site to `output-dir`), `output-dir` (default
  `public`), `deploy` (boolean, default `false`: dry run, nothing is
  published).
- Secrets: none.
- Permissions: the caller must grant `contents: read`, `pages: write` and
  `id-token: write`, even when `deploy` is `false`.

## Example caller: `.github/workflows/ci.yml` of a package repo

Tests and lint run on pull requests and on version tags. On a `v*` tag, the
package is published after its tests, released, and its documentation is
deployed.

```yaml
name: CI

on:
  pull_request:
  push:
    tags: ["v*"]

permissions:
  contents: read

jobs:
  lint:
    uses: TanaT-Lab/.github/.github/workflows/lint.yml@v1

  test:
    uses: TanaT-Lab/.github/.github/workflows/test.yml@v1

  publish:
    if: startsWith(github.ref, 'refs/tags/v')
    needs: [lint, test]
    uses: TanaT-Lab/.github/.github/workflows/publish.yml@v1
    secrets:
      PYPI_API_TOKEN: ${{ secrets.PYPI_API_TOKEN }}

  release:
    if: startsWith(github.ref, 'refs/tags/v')
    needs: [publish]
    permissions:
      contents: write
    uses: TanaT-Lab/.github/.github/workflows/release.yml@v1

  docs:
    if: startsWith(github.ref, 'refs/tags/v')
    needs: [test]
    permissions:
      contents: read
      pages: write
      id-token: write
    uses: TanaT-Lab/.github/.github/workflows/docs.yml@v1
    with:
      extras: doc
      build-command: sphinx-build -b html docs public
      deploy: true
```

The `docs` job needs GitHub Pages enabled for the repository, with the
GitHub Actions source. The `publish` job needs the `PYPI_API_TOKEN` secret.

## Self-test

`.github/workflows/selftest.yml` runs on every pull request, on each push to
`main` and by hand. It calls each reusable workflow on the fixture package
`tests/fixture-package/`, from the same commit, so a pull request tests its
own changes. It runs `lint`, `test`, `publish` (dry run), `release` (dry run,
version `v0.1.0`), `docs` (no deploy), and the shell test of
`scripts/extract_changelog.sh` (`tests/extract_changelog/run.sh`).

Nothing is published: there is no PyPI upload, no GitHub release and no Pages
deployment, and no secret is passed. The fixture is never published either.

## Versions

Callers pin `@v1`. The rule, from the organization's spec:

- Each release has an immutable tag `v1.x.y`, and the moving tag `v1`, which
  always points to the latest `v1.x.y`.
- Tags are set by a human only.
- A breaking change (an input, a secret or a behaviour) starts `v2`: a new
  major tag, so that no caller is broken by surprise.

Release commands, for `v1.0.1`:

```bash
git tag v1.0.1 && git tag -f v1 v1.0.1 && git push origin v1.0.1 && git push -f origin v1
```
