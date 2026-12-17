# Container deployment

**Status: deferred.** The project owner decided to postpone container
(Docker/Kubernetes) deployment. No Veesta Desk container image exists, none
was built or tested, and nothing in this document has been run. Deploy the
server on a Linux host as described in
[SERVER_INSTALLATION.md](SERVER_INSTALLATION.md).

## What is in the server repository

`veestadesk-server/` still contains the container files of upstream RustDesk
Server 1.1.16, **unmodified** (the rebranding tool skips them on purpose
until this work is picked up):

| Path | What it is |
| --- | --- |
| `docker/Dockerfile`, `docker/rootfs/` | busybox + s6-overlay image. The s6 services run `/usr/bin/hbbs -r $RELAY $PARAMS` and `/usr/bin/hbbr $PARAMS`; the `key-secret` service validates keys with `/usr/bin/rustdesk-utils`; `healthcheck.sh` checks the s6 services `hbbs` and `hbbr`. The Dockerfile itself copies no binaries: upstream CI drops them into `docker/rootfs/usr/bin` before building. |
| `docker-classic/Dockerfile` | `FROM scratch` image that copies `hbbs` and `hbbr` to `/usr/bin/`. |
| `docker-compose.yml` | two services `hbbs` and `hbbr` using the image `rustdesk/rustdesk-server:latest`, `command: hbbs -r rustdesk.example.com:21117` and `command: hbbr`, data in `./data`. |
| `kubernetes/example.yaml` | example deployment using `rustdesk/rustdesk-server:latest`. |

These files refer to the **upstream image names and binary names**
(`hbbs`, `hbbr`, `rustdesk-utils`, `rustdesk/rustdesk-server`). The Veesta
Desk binaries are called `veestadesk-hbbs`, `veestadesk-hbbr` and
`veestadesk-utils`, so the files do not work with them as they are. Using
them unchanged would pull and run the upstream RustDesk Server image, not
Veesta Desk Server.

The server's CI workflow (`.github/workflows/build.yaml`) also still has
Docker jobs and, in its artifact lists, still names `hbbs`/`hbbr` in places;
it was not run.

## What would have to be done

1. **Rename the binaries** in every file that refers to them:
   `docker/rootfs/etc/s6-overlay/s6-rc.d/hbbs/run`, `…/hbbr/run`,
   `…/key-secret/up.real` (`rustdesk-utils` → `veestadesk-utils`),
   `docker-classic/Dockerfile`, the `command:` lines of
   `docker-compose.yml` and the Kubernetes example. Decide whether the s6
   service directory names (`hbbs`, `hbbr`) and `healthcheck.sh` change too
   and keep them consistent.
2. **Choose an image name and registry** (e.g. under the company's own
   registry account) and replace `rustdesk/rustdesk-server` in
   `docker-compose.yml`, `kubernetes/example.yaml` and the CI workflow
   (`DOCKER_IMAGE`, `DOCKER_IMAGE_CLASSIC`).
3. **Decide which binaries go in.** The static musl build
   ([BUILD_SERVER.md](BUILD_SERVER.md)) suits a `scratch` or busybox image.
   Keep the upstream behaviour of a `/data` (or `/root`) working directory
   volume that holds `id_ed25519`, `id_ed25519.pub` and `db_v2.sqlite3`, and
   make sure the private key is created with a restrictive umask (the
   systemd units use `UMask=0077`; upstream 1.1.16 otherwise writes it 0644).
4. **Replace placeholder values** such as `rustdesk.example.com` and the
   upstream `RELAY`/`ENCRYPTED_ONLY` environment conventions with documented
   Veesta Desk equivalents, and make `-k _` (key enforcement) the default.
5. **Build and test**: build the images, run them with ports TCP
   21115-21119 and UDP 21116 published, run the server smoke test and the
   client↔server integration test against the container (both scripts accept
   other binaries/addresses with small changes; the relay must be reached on
   a non-loopback address), and check the image contents with
   `scripts/test/branding-audit.py`.
6. Then remove these paths from the list of files the rebranding tool
   deliberately leaves alone (the `docker/*`, `docker-classic/*`,
   `docker-compose.yml` and `kubernetes/*` entries of the server project in
   `scripts/branding/rebrand.py`) so the tool and the audit cover them, and
   update this document and the server README.

Until then, treat the container files in the server repository as upstream
reference material only.
