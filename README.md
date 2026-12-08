# openwrt-newt

Native OpenWrt packages for [Fossorial Newt](https://github.com/fosrl/newt),
the Pangolin tunnel client, plus a ZeroTier management application:

- `pangolin-newt`: a source-built Newt binary, UCI configuration, procd service and
  migration helper;
- `luci-app-pangolin-newt`: a modern JavaScript LuCI page under **Services → Newt**;
- `luci-app-zt`: an independent modern JavaScript LuCI page for the official
  OpenWrt `zerotier` package under **Services → ZeroTier**;
- a signed APK v3 repository published by GitHub Actions and GitHub Pages.

The supported build targets are OpenWrt 25.12.5 and 25.12.6 on `mediatek/filogic`
(`aarch64_cortex-a53`). The same build supports both the GL.iNet Brume 2 and
Huasifei WH3000 Pro; no device-specific package is required. The CI matrix is
ready for additional SDK targets. Release APKs retain the 25.12.5 SDK baseline;
CI also builds against the checksum-pinned 25.12.6 SDK. A successful SDK build
is not a substitute for a full tunnel/GUI test on a router running 25.12.6.

## Current versions

| Component | Version |
|---|---|
| Release SDK | 25.12.5, mediatek/filogic |
| Compatibility SDK | 25.12.6, mediatek/filogic |
| Package architecture | aarch64_cortex-a53 |
| Newt | 1.22.1-r1 |
| Go compiler / embedded standard library | 1.26.10 (security backport) |
| luci-app-zt | 0.1.0-r1 |
| Official OpenWrt ZeroTier on 25.12.5 | 1.16.0-r1 |
| Package manager | OpenWrt APK v3 |

Exact SDK, feed commits and checksums are recorded in
[`versions.env`](versions.env). Newt is built from the exact upstream tag
using the OpenWrt Go build system. Both pinned feeds provide Go 1.26, matching
Newt's Go 1.26 requirement. Small audited recipe patches update their
compiler to checksum-pinned **Go 1.26.10**, so Newt's embedded standard library
includes the current certificate-validation security fixes. The additional SDK and
feed pins are in [`sdk/25.12.6.env`](sdk/25.12.6.env).

[Pangolin recommends its CLI for new sites and continues to distribute Newt](https://docs.pangolin.net/manage/sites/install-newt)
as a standalone site connector. This repository packages standalone Newt for
OpenWrt with native UCI, procd and LuCI integration.

Newt 1.22.1 uses the updated upstream userspace network stack and retains the
environment variables used by the UCI launcher, including the health-file
setting. Kubernetes discovery and blueprint options are upstream features
intended for Kubernetes deployments.
Starting with 1.18.1-r1, package upgrades explicitly restart a running Newt
instance so it loads the replacement binary; OpenWrt's default post-install
`start` action alone can leave the previous executable running under procd.

## One-line install

On a supported OpenWrt router, run as `root`:

```sh
uclient-fetch -qO /tmp/install-openwrt-newt.sh https://DarthAnwalt.github.io/openwrt-newt/install.sh && sh /tmp/install-openwrt-newt.sh
```

The installer checks OpenWrt 25.12 and `/etc/apk/arch` for
`aarch64_cortex-a53`, downloads the
repository public key, verifies its pinned SHA-256 fingerprint, adds the feed
only if it is absent, and installs both packages without
`--allow-untrusted`. It is safe to run again when updating or repairing the
installation. Normal installation never handles the Newt ID or secret;
migration mode reads the legacy credentials locally and never prints them.

For an existing manual installation, use the explicit migration mode:

```sh
uclient-fetch -qO /tmp/install-openwrt-newt.sh https://DarthAnwalt.github.io/openwrt-newt/install.sh && sh /tmp/install-openwrt-newt.sh --migrate
```

Migration mode validates the legacy JSON, stores the old binary, init script
and configuration in a mode-`0700` directory under `/root`, stops the legacy
service, and moves its init script out of `/etc/init.d` before APK writes the
packaged one. If valid UCI credentials already exist, they are retained.

For additional assurance, download and inspect
[`scripts/install.sh`](scripts/install.sh) before running it. The initial HTTPS
download of the installer remains a trust-on-first-use step; the embedded key
fingerprint protects against an accidental or substituted repository key after
the script itself has been obtained.

## Manual install from the signed repository

Confirm the router reports the supported package feed architecture first:

```sh
cat /etc/apk/arch
```

The expected result for both Brume 2 and WH3000 Pro is
`aarch64_cortex-a53`. If an OEM hardware revision reports anything else, do
not use this repository until that architecture has its own CI build.
Do not use `apk --print-arch` for this check: on OpenWrt 25.12.5 it can report
the more generic architecture of the `apk-tools` executable (`aarch64`).

1. Import the repository public key:

   ```sh
   uclient-fetch -O /etc/apk/keys/openwrt-newt.pem \
     https://DarthAnwalt.github.io/openwrt-newt/repository/openwrt-newt.pem
   chmod 0644 /etc/apk/keys/openwrt-newt.pem
   ```

2. Add the architecture-specific repository:

   ```sh
   repo='https://DarthAnwalt.github.io/openwrt-newt/repository/25.12/aarch64_cortex-a53/packages.adb'
   grep -Fqx "$repo" /etc/apk/repositories.d/customfeeds.list 2>/dev/null || \
     echo "$repo" >> /etc/apk/repositories.d/customfeeds.list
   ```

3. Install normally, without `--allow-untrusted`:

   ```sh
   apk update
   apk add pangolin-newt luci-app-pangolin-newt
   ```

The HTTPS download of the public key is the trust-on-first-use step. For a
stronger bootstrap, compare the downloaded key with the copy attached to the
same GitHub release through a second trusted channel.

## Configure

In LuCI, open **Services → Newt**, enable the service, enter the Pangolin
endpoint, Newt ID and secret, select a log level, then choose **Save & Apply**.
Newt 1.17 also supports an optional comma-separated **Local endpoint
interfaces** allowlist, useful on routers where only selected LAN/WWAN
addresses should be advertised to Pangolin.
The status panel reports:

- procd process state;
- tunnel connectivity using Newt's own health file;
- Newt version, PID and uptime;
- installed and available APK versions, with explicit check and install
  controls that operate only on the two project packages;
- the latest 50 `logread` lines;
- Start, Stop and Restart controls.

The upstream server version is intentionally not shown: Newt does not
expose a stable local API for it, and parsing log messages would be brittle.

Equivalent UCI setup:

```sh
uci set newt.main.enabled='1'
uci set newt.main.endpoint='https://pangolin.example.com'
uci set newt.main.id='YOUR_NEWT_ID'
uci set newt.main.secret='YOUR_NEWT_SECRET'
uci set newt.main.log_level='INFO'
uci commit newt
chmod 0600 /etc/config/newt
/etc/init.d/newt enable
/etc/init.d/newt restart
```

Optional launcher settings already supported for future UI expansion are
`dns`, `mtu`, `ping_interval`, `ping_timeout` and `wait_for_network`.
The Newt 1.17 `local_endpoint_interfaces` setting is exposed in LuCI and maps
to upstream's `LOCAL_ENDPOINT_INTERFACES` environment variable.

## Migrate a manual installation

The helper reads
`/root/.config/newt-client/config.json`, never prints credentials, and never
modifies or removes the source file:

```sh
/usr/libexec/newt-migrate --check
/usr/libexec/newt-migrate --apply
```

It refuses to overwrite an already configured UCI section. Review the result,
verify that the site is online, and only then remove the legacy JSON:

```sh
uci show newt | sed 's/\.secret=.*/.secret=[redacted]/'
/etc/init.d/newt status
test -e /var/run/newt/healthy && echo connected
```

The recommended `install.sh --migrate` path performs the backup and removes
the legacy init-script collision before installing. APK otherwise protects the
existing `/etc/init.d/newt` and writes the package copy as `newt.apk-new`.
Starting with `1.16.0-r2`, package post-install also promotes that `.apk-new`
automatically when the active launcher is recognisably legacy and all three
required UCI values are already present. It first retains both launchers in a
mode-`0700` backup directory under `/root`; custom package launchers and
incomplete configurations are not overwritten.

The legacy JSON is deliberately retained as rollback material, but the package
launcher exports `CONFIG_FILE=/dev/null`, so it is never loaded. There is only
one `/etc/init.d/newt` service name and one procd instance; the backed-up init
script under `/root` is not executable during boot and cannot start a second
Newt process.

## Updates

Upgrade only these packages:

```sh
apk update
apk upgrade pangolin-newt luci-app-pangolin-newt
```

The same operation is available in LuCI under **Services → Newt → Package
update**. **Check for updates** refreshes signed APK indexes. **Install update**
upgrades only `pangolin-newt` and `luci-app-pangolin-newt`, after an explicit
confirmation; it never runs an unqualified system-wide upgrade. Networked APK
operations run asynchronously in a dedicated one-shot procd service, outside
the restricted LuCI RPC process. Progress and the last failure are shown in the
page and the service logs under the `pangolin-newt-update` tag.

Do not use an unqualified `apk upgrade` on OpenWrt. Firmware packages are a
coherent set and should normally be updated with sysupgrade.

Newt's built-in binary self-update is disabled by a small downstream patch.
This prevents an upstream update from replacing a file owned by APK.

## Sysupgrade behavior

`/etc/config/newt` is declared as a conffile and installed mode `0600`.
Normal package upgrades preserve local changes. A regular sysupgrade preserves
configuration under `/etc` according to OpenWrt backup rules.

Attended Sysupgrade can restore user-installed packages only when its build
service can reach a compatible repository and trust its key. Rebuild and
publish these packages for each new OpenWrt release series before upgrading;
do not assume a 25.12 repository is ABI-compatible with a later series. Keep an
independent backup of `/etc/config/newt` and the repository key.

## Uninstall

```sh
/etc/init.d/newt stop
apk del luci-app-pangolin-newt pangolin-newt
```

Back up `/etc/config/newt` first if credentials may be needed again. Confirm
whether the local APK version retained or removed the modified conffile after
uninstall.

## Troubleshooting

```sh
logread -e newt
/etc/init.d/newt status
pgrep -af newt
/usr/bin/newt --version
test -e /var/run/newt/healthy && echo connected || echo disconnected
```

If Newt remains in “waiting for a default network route”, check
`ip route show default` and `ip -6 route show default`. Set
`newt.main.wait_for_network='0'` only for a local endpoint reachable without
a default route.

## Build locally

The supported build host is x86_64 Linux:

```sh
./scripts/validate.sh
./scripts/build.sh
```

The build script downloads the exact 25.12.5 SDK, verifies its SHA256, pins the
packages and LuCI feed commits, builds all three APKs and checks their metadata
and contents with the SDK's APK tool. It also checks the ELF architecture,
static linking and private UCI file permissions. With `qemu-aarch64` installed,
it executes the packaged ARM64 binary and checks its version.
The SDK feed stays at its recorded commit; the only compiler recipe changes
are the Go point-release number and its official source archive checksum.

To run the separate 25.12.6 compatibility build without replacing release
build outputs, use:

```sh
SDK_PROFILE=25.12.6 BUILD_ROOT="$PWD/work/25.12.6" OUTPUT_DIR="$PWD/dist/25.12.6/aarch64_cortex-a53" ./scripts/build.sh
```

CI performs both SDK builds, requires the QEMU execution check, and runs all
upstream Go tests against the patched source using each SDK's Go compiler.
The Linux routing regression runs in a fresh network namespace, not the
host's routing table. Firmware installation, reboot, tunnel authentication
and browser interaction on 25.12.6 still require a hardware test; the CI
checks do not claim to cover them. The signed repository URL remains under
`repository/25.12/aarch64_cortex-a53`, with no key or feed migration required.

macOS can run static validation, but the official SDK archive contains Linux
x86_64 host tools. Use a Linux VM or GitHub Actions for the full build.

## Signing and publishing

Generate the APK v3 P-256 signing key once on a trusted workstation:

```sh
./scripts/generate-signing-key.sh /secure/offline/openwrt-newt
```

Keep `private-key.pem` offline and never commit it. Store its base64 encoding
in the repository secret `APK_SIGNING_KEY_B64`. The release workflow derives
the public key, creates and verifies a signed `packages.adb`, publishes the
repository through GitHub Pages, and attaches the repository files to tagged
GitHub releases. It also publishes the exact upstream Newt source archive and
a source snapshot of this packaging repository under `repository/source/`.

Enable GitHub Pages with **Source: GitHub Actions**, add the secret, then push a
tag:

```sh
git tag v1.22.1-r1
git push origin v1.22.1-r1

# An independent luci-app-zt release uses its own versioned tag:
git tag luci-app-zt-v0.1.0-r1
git push origin luci-app-zt-v0.1.0-r1
```

The daily **Watch upstream Newt** workflow prepares a draft PR for the latest
stable Newt release, updates both APK versions and the source SHA-256, and
dispatches unsigned CI for both SDKs on the update branch. Enable **Allow GitHub
Actions to create and approve pull requests** in the repository's Actions
settings so the built-in repository token can open draft PRs. Publication
requires an explicit release tag after review and testing.

See [RELEASING.md](docs/RELEASING.md) for the complete release checklist.

## ZeroTier LuCI application

If this signed repository is already configured, install the GUI without
replacing the official ZeroTier daemon:

```sh
apk update
apk add luci-app-zt
```

The deliberately distinct `luci-app-zt` name avoids claiming the likely
canonical name of a future official package. It conflicts with the existing
third-party name `luci-app-zerotier`, since running two interfaces against the
same configuration would be ambiguous.

The page manages the current OpenWrt 25.12 UCI schema, displays JSON runtime
status and joined networks, provides service controls, and independently checks
and installs updates for:

- `zerotier`, from the configured official OpenWrt feed;
- `luci-app-zt`, from this signed repository.

The identity secret is never returned to the browser. The GUI uses a sanitizing
RPC instead of direct browser access to `/etc/config/zerotier`; saving settings
preserves the existing secret. See [the detailed design and usage guide](docs/LUCI-ZT.md).

## Security design

- Credentials are stored in root-readable UCI configuration.
- The launcher passes credentials through the process environment, not argv or
  procd's public command array.
- The legacy upstream JSON path is disabled for package-managed runs.
- LuCI RPC methods never return the secret; log output is additionally
  redacted before it reaches the browser.
- Service actions use a strict allowlist.
- Package actions use a strict allowlist and fixed package names; no browser
  value is interpolated into an APK command.
- LuCI only queues package actions; a dedicated procd worker performs network
  access so it does not inherit rpcd's sandbox restrictions.
- `luci-app-zt` does not grant direct UCI read access to the browser, keeping
  the ZeroTier identity secret server-side.
- UI status and logs are rendered as text nodes, not HTML.
- Newt waits for a default route and is supervised by procd with respawn.

Administrators with root shell access can still inspect the process
environment and the UCI file; that is inherent to running a credentialed
system service as root.

## Licensing

The original OpenWrt integration and LuCI code in this repository is MIT
licensed. The downstream patch under `package/pangolin-newt/patches/` modifies Newt
and is distributed under AGPL-3.0-only.

Newt itself is upstream software dual-licensed under AGPL-3.0 and the
Fossorial commercial license. This package redistributes the AGPL build. The
exact upstream source tag, downstream patch and complete build recipe are
published alongside each release, and the upstream AGPL license is installed
at `/usr/share/licenses/newt/LICENSE`.

Before distributing modified Newt builds, review the AGPL network-source and
corresponding-source requirements. This section documents the project design;
it is not legal advice.

## Primary references

- [OpenWrt APK package manager](https://openwrt.org/docs/guide-user/additional-software/apk)
- [OpenWrt package build documentation](https://openwrt.org/docs/guide-developer/packages)
- [OpenWrt 25.12 LuCI example application](https://github.com/openwrt/luci/tree/openwrt-25.12/applications/luci-app-example)
- [OpenWrt APK index implementation](https://github.com/openwrt/openwrt/blob/openwrt-25.12/package/Makefile)
- [OpenWrt 25.12 ZeroTier package](https://github.com/openwrt/packages/tree/openwrt-25.12/net/zerotier)
- [OpenWrt ZeroTier guide](https://openwrt.org/docs/guide-user/services/vpn/zerotier)
- [Newt source and license](https://github.com/fosrl/newt)
