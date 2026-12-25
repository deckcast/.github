# Cache rules

GitHub keeps at most 10 GB of caches for each repository, and removes the least recently used entries first. A pull request can restore the entries of `main` and of its own branch, but not the entries of other pull requests. Thus the caches follow these rules.

| Cache | Key | Saved by |
| --- | --- | --- |
| vcpkg tool | the vcpkg release, the OS and the CPU | each job that does not have it, before it builds packages |
| vcpkg packages and downloads | the vcpkg release, the triplet, and the manifest and overlay ports of the repository and of `external/core` | the one job of each triplet with `save_vcpkg`, when it added files |
| ccache | the preset (or `ccache-key`) and the commit | a push to `main` |
| FetchContent sources | the preset and the CMake files of the repository and of `external/core` | a push to `main` |

- Only a push to `main` saves the large caches that change on each commit (ccache) or that are the same on each commit (FetchContent sources). A pull request only restores them. Before this rule, each pull request run saved about 5 GB, which removed the vcpkg packages of `main`.
- After a push to `main` saves a ccache entry, it removes the ccache entries of older commits for the same preset. This needs `permissions: actions: write` in the job. Without the permission, the job gives a warning and continues.
- Keep the entries small, because all of them together must stay below 10 GB. Core has about 10 presets, so 400 MB more in the FetchContent sources of each preset is 4 GB. Use archives and not git clones for large projects, because a clone has the full history.
- The key of the vcpkg packages has no run number, so a job saves only when the entry does not exist: on `main`, or on a pull request that changes `vcpkg.json`.
- When a job fails or is cancelled, it saves a "partial" vcpkg entry, so that a long first build (for example FFmpeg on Windows) is not lost. The next job restores the partial entry, builds the remaining packages and saves the full entry. Before it saves or uses a partial entry, the job removes the tools that vcpkg extracted, because they can be incomplete. The archives stay.
- The Windows jobs use the `-ninja` presets, because the Visual Studio generator cannot use a compiler launcher, and embed debug data in the object files (`/Z7`), which ccache can cache.
- Only the `-src` and `-subbuild` folders of FetchContent are kept. The `-build` folders are not, because ccache makes them again quickly. The downloaded archives in `-subbuild` are removed before the save, because the files are already in `-src`.
