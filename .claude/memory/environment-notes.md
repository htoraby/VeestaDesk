# Environment notes (cloud build container)

Facts that cost time to discover and would otherwise have to be rediscovered.

- GitHub source-archive downloads (`github.com/<o>/<r>/archive/...`,
  `codeload.github.com`) are refused by the session proxy (HTTP 403); `git
  clone` and GitHub *release assets* work. vcpkg is taught to rebuild the
  archives from git: `scripts/setup/vcpkg-asset-fetch.sh`.
- GitHub API access (`gh api`) is scoped to `htoraby/VeestaDesk` only; the
  upstream repositories can be cloned but not queried through the API.
- Pushes are allowed only to the session's designated branch of
  `htoraby/VeestaDesk`. The client, server and hbb_common repositories have no
  remote of their own yet; they are persisted as bundles in `sources/`.
- No systemd in the container: service units can be checked with
  `systemd-analyze verify` but not started.
- The container has 4 cores / 15 GB RAM. A full client build is about 15
  minutes of cargo plus 3 minutes of Flutter; the server builds in 3-6 minutes.
- One cargo target directory is shared by all client checkouts
  (`toolchains/cargo-target-client`), so do not run two client builds at once.
- Headless client runs need `Xvfb`, `LIBGL_ALWAYS_SOFTWARE=1` and
  `dbus-run-session`.
- The relay server treats 127.0.0.1 as its admin console: test relayed
  sessions over the machine's real address (`scripts/test/integration-test.sh`
  does this).
