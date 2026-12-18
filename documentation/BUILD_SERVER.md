# Building the server

Veesta Desk Server is upstream RustDesk Server 1.1.16 (commit
`73523b31cfd25d77dee862e6fc9f5e1fb5e485ef`) plus the Veesta Desk commits on
branch `veestadesk` of `veestadesk-server/`. It is a single Cargo package,
`veestadesk-server` 1.1.16, that produces three programs:

| Binary | Source | Upstream name | Purpose |
| --- | --- | --- | --- |
| `veestadesk-hbbs` | `src/main.rs` | `hbbs` | ID/rendezvous server (default binary) |
| `veestadesk-hbbr` | `src/hbbr.rs` | `hbbr` | relay server |
| `veestadesk-utils` | `src/utils.rs` | `rustdesk-utils` | key pair tool and connection check |

Both a normal (glibc) and a fully static (musl) Linux x86-64 build were made
successfully in this workspace on Ubuntu 24.04.

## Prerequisites

- Rust **1.90.0** (pinned as `SERVER_RUST_VERSION` in `scripts/env.sh`, taken
  from upstream's `build.yaml`). `scripts/setup/install-rust.sh` installs it.
- A C toolchain and `pkg-config` (from `scripts/setup/install-system-deps.sh`
  or simply `build-essential pkg-config`).
- The `libs/hbb_common` submodule, which points at the sibling fork
  `../hbb_common` (branch `veestadesk-server`). `scripts/setup/fetch-sources.sh`
  sets it up; for an existing checkout use
  `scripts/setup/init-submodules.sh veestadesk-server`.

## glibc build (script)

```bash
scripts/build/build-server.sh
```

What it does, in `veestadesk-server/`:

1. Initialises the submodule only if `libs/hbb_common/Cargo.toml` is
   missing (it never moves an existing submodule checkout).
2. `cargo +1.90.0 build --release --locked` (extra arguments are passed on to
   cargo; `--baseline` only changes the log label).
3. `git checkout -- db_v2.sqlite3`: compiling `sqlx` touches the tracked
   sample database, so the script restores it to keep the tree clean.
4. Lists the executables in `target/release/`.

The equivalent by hand:

```bash
cd veestadesk-server
git -c protocol.file.allow=always submodule update --init --recursive
cargo +1.90.0 build --release --locked
git checkout -- db_v2.sqlite3
ls -l target/release/veestadesk-hbbs target/release/veestadesk-hbbr target/release/veestadesk-utils
```

The upstream baseline build took about 6 minutes here (PROJECT_STATUS).

The glibc binaries are dynamically linked against `libc`, `libm` and
`libgcc_s`; `objdump -T` shows symbol versions up to `GLIBC_2.34`, so the
target system needs glibc 2.34 or newer. If that is a problem, use the musl
build.

## Static musl build

```bash
sudo apt install musl-tools
rustup target add x86_64-unknown-linux-musl --toolchain 1.90.0
cd veestadesk-server
cargo +1.90.0 build --release --locked --target x86_64-unknown-linux-musl
git checkout -- db_v2.sqlite3
```

Output: `target/x86_64-unknown-linux-musl/release/veestadesk-hbbs`,
`veestadesk-hbbr`, `veestadesk-utils`. `file` reports them as
`static-pie linked`; they have no glibc dependency. In this build they were
about 6.0 MB (`veestadesk-hbbs`), 3.4 MB (`veestadesk-hbbr`) and 0.6 MB
(`veestadesk-utils`).

`scripts/build/build-server.sh --target x86_64-unknown-linux-musl` should do
the same, because the script passes its arguments to cargo, but the musl build
here was made with the cargo command above.

## Checking the binaries

```bash
B=veestadesk-server/target/release        # or target/x86_64-unknown-linux-musl/release
$B/veestadesk-hbbs --version     # veestadesk-hbbs 1.1.16
$B/veestadesk-hbbr --version     # veestadesk-hbbr 1.1.16
$B/veestadesk-utils version      # veestadesk-utils 1.1.16
$B/veestadesk-hbbs --help
$B/veestadesk-hbbr --help
$B/veestadesk-utils              # prints its command list
```

`--help` output of the ID server (from this build):

```
veestadesk-hbbs 1.1.16
Veesta Desk Server, a modified version of RustDesk Server by Purslane Ltd. (AGPL-3.0)
Veesta Desk ID/Rendezvous Server

USAGE:
    veestadesk-hbbs [OPTIONS]

FLAGS:
    -h, --help       Prints help information
    -V, --version    Prints version information

OPTIONS:
    -c, --config <FILE>                   Sets a custom config file
    -k, --key <KEY>                       Only allow the client with the same key
        --mask <MASK>                     Determine if the connection comes from LAN, e.g. 192.168.0.0/16
    -p, --port <NUMBER(default=21116)>    Sets the listening port
    -r, --relay-servers <HOST>            Sets the default relay servers, separated by comma
    -R, --rendezvous-servers <HOSTS>      Sets rendezvous servers, separated by comma
    -M, --rmem <NUMBER(default=0)>        Sets UDP recv buffer size, ...
    -s, --serial <NUMBER(default=0)>      Sets configure update serial number
    -u, --software-url <URL>              Sets download url of Veesta Desk software of newest version
```

and of the relay server:

```
veestadesk-hbbr 1.1.16
...
OPTIONS:
    -k, --key <KEY>                       Only allow the client with the same key
    -p, --port <NUMBER(default=21117)>    Sets the listening port
```

The options are explained in [SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md).

## Tests

```bash
scripts/test/run-server-tests.sh            # cargo test + smoke test
scripts/test/run-server-tests.sh --no-cargo # smoke test only
VEESTA_SERVER_BIN=/path/to/bin scripts/test/run-server-tests.sh --no-cargo   # test other binaries
```

Without `VEESTA_SERVER_BIN` the script uses the first directory that holds
`veestadesk-hbbs` among `veestadesk-server/target/release`,
`artifacts/server/linux/bin` and `/opt/veestadesk-server/bin`.

It runs:

1. `cargo +1.90.0 test --release --locked` in the server tree (log in
   `/tmp/veesta-server-cargo-test.log`), then restores `db_v2.sqlite3`.
2. Command-line checks: `--version` of all three programs, the product names
   in `--help`, the upstream attribution line in `--help`, and no other
   upstream branding in the help text.
3. Key tools: `genkeypair` produces a pair, `validatekeypair` accepts it and
   rejects a mismatched pair.
4. A start-up test in a temporary directory with `umask 077`:
   `veestadesk-hbbs -r 127.0.0.1 -k _` and `veestadesk-hbbr -k _`; checks
   that the key pair is generated, TCP ports 21115-21119 listen, UDP 21116 is
   bound, `id_ed25519` has mode 600, the pair validates, `hbbs` logs the key
   it enforces and the relay setting, `veestadesk-utils doctor 127.0.0.1`
   reports port 21116 OK, the logs carry no upstream branding, both servers
   stay up, and the peer database is created.

The smoke test uses the default ports, so nothing else may be listening on
21115-21119 while it runs. Its server logs are copied to `reports/logs/`.
Result in this workspace: **27/27 pass**.

The client↔server integration test (`sudo scripts/test/integration-test.sh`)
also exercises the server; see [BUILD_LINUX.md](BUILD_LINUX.md#testing-the-result).

## Packaging

- A server release tarball and copies in `artifacts/server/linux/` are not
  made yet (PROJECT_STATUS, next steps).
- `veestadesk-server/debian/` contains the upstream Debian packaging, renamed
  to the packages `veestadesk-server-hbbs`, `veestadesk-server-hbbr` and
  `veestadesk-server-utils` (installing to `/opt/veestadesk-server/bin`).
  These packages were **not built or tested** here. The supported
  installation path is `deploy/linux/install.sh`
  ([SERVER_INSTALLATION.md](SERVER_INSTALLATION.md)).
- Windows server builds are not covered.

## Build-time settings

The server reads the same `VEESTADESK_*` compile-time variables through its
`hbb_common` fork, but only one matters for the server:
`VEESTADESK_UPDATE_URL`. When it is set, `veestadesk-hbbs` posts a daily
version check to that URL and logs when a newer version exists. When it is
not set (the default and the build made here) the server makes no such
request at all. The client update variables (`VEESTADESK_UPDATE_BASE_URL`,
`VEESTADESK_UPDATE_PUBLIC_KEY`, …) do not affect the server: it serves
whatever is in its `--updates-dir` on TCP 21114 regardless
([SELF_UPDATE.md](SELF_UPDATE.md)).

## Notes

- If you rename the Cargo package again, `cargo build --locked` fails until
  the lock file is refreshed with `cargo update --workspace --offline`. That
  only changes the workspace package entries in `Cargo.lock`.
- `target/release/` of this checkout also contains `hbbs`, `hbbr` and
  `rustdesk-utils` left over from the baseline (unmodified upstream) build.
  They are not Veesta Desk binaries; do not ship them.
