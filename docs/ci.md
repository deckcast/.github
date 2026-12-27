# Using the shared CI

## The parts

| Part | Contents |
| --- | --- |
| `.github/workflows/app-ci.yml` | The CI of a program: the format and doc summary checks, the build and the tests on each platform, and the benchmarks |
| `actions/setup-build` | Installs the build tools, vcpkg and ccache, and restores the caches |
| `actions/save-build-caches` | Saves the caches at the end of a job, also after a failure |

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

## Changes to this repository

The repositories use the `main` branch of this repository. Thus a change here changes the CI of all the repositories at once. Test a change on a branch first: point the `uses:` lines of one pull request of a program at the branch, and see that its CI passes.
