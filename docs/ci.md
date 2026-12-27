# Using the shared CI

## The parts

| Part | Contents |
| --- | --- |
| `.github/workflows/app-ci.yml` | The CI of a program: the format and doc summary checks, the build and the tests on each platform, and the benchmarks |
| `actions/setup-build` | Installs the build tools, vcpkg and ccache, and restores the caches |
| `actions/save-build-caches` | Saves the caches at the end of a job, also after a failure |
| `actions/retry-lost-jobs` | Runs the jobs again that got no runner |

## A program

The CI workflow of a program keeps its triggers, its concurrency group and its own jobs, and calls the shared workflow for the rest:

```yaml
jobs:
  ci:
    uses: deckcast/.github/.github/workflows/app-ci.yml@main
    with:
      program: Dub
      bench-prefix: dub
      source-dirs: libs app cli
```

The inputs:

| Input | Use |
| --- | --- |
| `program` | The name of the program. |
| `bench-prefix` | The start of the names of the benchmark executables. `dub` runs `build/linux-bench/libs/*/dub_*_bench`. |
| `source-dirs` | The folders with C++ sources, for the format and doc summary checks. |
| `matrix` | The build jobs, as JSON. The default is `windows-msvc-ninja`, `linux-gcc`, `linux-clang`, `asan` and `macos-clang`. |
| `linux-packages` | The apt packages. Empty installs the build tools and the files of the window toolkit. |
| `display` | `true` runs the Linux tests and benchmarks on a virtual X display. Set `false` for a program without windows. |
| `vcpkg-tag` | The vcpkg release. |

Each entry of `matrix` has `os`, `preset`, `triplet`, `save_vcpkg`, and can have `msvc_arch` (the argument of `vcvarsall.bat`, default `x64`) and `configure_args`. Exactly one entry for each triplet has `save_vcpkg: true`.

## Core and the nightly builds

Core has more checks than a program, so it has its own workflow. Its build job, and the nightly workflow of Dub, use the two actions directly:

```yaml
      - name: Set up the build
        id: setup
        uses: deckcast/.github/actions/setup-build@main
        with:
          preset: ${{ matrix.preset }}
          triplet: ${{ matrix.triplet }}
      # ... configure, build and test ...
      - name: Save the caches
        if: always()
        uses: deckcast/.github/actions/save-build-caches@main
        with:
          preset: ${{ matrix.preset }}
          triplet: ${{ matrix.triplet }}
          save-vcpkg: ${{ matrix.save_vcpkg }}
          job-status: ${{ job.status }}
          vcpkg-cache-hit: ${{ steps.setup.outputs.vcpkg-cache-hit }}
          vcpkg-file-count: ${{ steps.setup.outputs.vcpkg-file-count }}
          deps-cache-hit: ${{ steps.setup.outputs.deps-cache-hit }}
```

The caller sets `VCPKG_TAG`, `VCPKG_ROOT`, `VCPKG_DOWNLOADS`, `VCPKG_BINARY_SOURCES`, `CCACHE_DIR` and `SAVE_CACHES` in `env`. The shared workflow sets them itself.

## Jobs that get no runner

GitHub does not always have a free macOS computer. It then cancels the job after 15 to 30 minutes, and the full run fails without a fault in the code. The annotation of the job is "The job was not acquired by Runner of type hosted even after multiple attempts".

The action `retry-lost-jobs` runs these jobs again. A repository calls it from `.github/workflows/retry-lost-jobs.yml`:

```yaml
name: Retry lost jobs

on:
  workflow_run:
    workflows: [CI]
    types: [completed]

permissions:
  actions: write

jobs:
  retry:
    if: github.event.workflow_run.conclusion == 'failure'
    runs-on: ubuntu-24.04
    steps:
      - uses: deckcast/.github/actions/retry-lost-jobs@main
        with:
          run-id: ${{ github.event.workflow_run.id }}
```

The action starts nothing in these conditions:

- A job of the run failed. A person must look at it.
- The run had 5 attempts (`max-attempts`).
- The branch has a newer run. Main keeps only the newest run that waits, so an old run could replace it.

GitHub reads a `workflow_run` workflow only from `main`, so a pull request cannot test it. To see the decision for a run, use the script with `DRY_RUN`:

```sh
DRY_RUN=true MAX_ATTEMPTS=5 GITHUB_REPOSITORY=deckcast/dub RUN_ID=<run> actions/retry-lost-jobs/retry_lost_jobs.sh
```

## Changes to this repository

The repositories use the `main` branch of this repository. Thus a change here changes the CI of all the repositories at once. Test a change on a branch first: point the `uses:` lines of one pull request of a program at the branch, and see that its CI passes.
