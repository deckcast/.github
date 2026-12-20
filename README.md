# .github

The shared GitHub Actions parts of the DeckCast repositories. Core and the programs (Air, Dub, Keep and Label) use them, so that each repository builds, caches and tests in the same way.

- `.github/workflows/app-ci.yml`: the CI of a program. It runs the format and doc summary checks, the build and the tests on each platform, and the benchmarks.
- `actions/setup-build`: installs the build tools, vcpkg and ccache, and restores the caches.
- `actions/save-build-caches`: saves the caches at the end of a job, also after a failure.

See [docs/ci.md](docs/ci.md) for how to use them, and [docs/ci-caches.md](docs/ci-caches.md) for the cache rules.
