# Newt release checklist

1. Review the upstream release notes and license using the watcher PR links.
2. Verify the proposed version and checksum changes in both package Makefiles
   and `versions.env`. For a manual bump, use
   `bash scripts/bump-newt.sh <upstream-version>` to download the exact tag
   archive and update those files.
3. Check the CI run for the PR's branch and commit. The watcher explicitly
   dispatches CI because GitHub may hold the default checks on bot-created
   pull requests for approval. CI uploads unsigned candidate APKs.
4. Confirm the upstream `go` directive is supported by the pinned OpenWrt
   packages feed.
5. Rebase and review downstream patches.
6. Run `./scripts/validate.sh`.
7. Let CI complete the pinned SDK build and APK smoke test.
8. Test installation, connection, reboot and package upgrade on the target
   router.
9. Verify that `/var/run/newt/healthy` tracks Pangolin connectivity and that
   no credential appears in `ps`, `ubus call service list`, LuCI status or
   `logread`.
10. Confirm `APK_SIGNING_KEY_B64` is configured and GitHub Pages uses GitHub
    Actions as its source.
11. Merge the reviewed PR and tag `v<upstream>-r<release>` on the tested
    revision. The release workflow requires a tag and signs and verifies the
    index, deploys Pages and creates a GitHub release.
12. On a clean router, import the published public key and prove
    `apk add pangolin-newt luci-app-pangolin-newt` succeeds without
    `--allow-untrusted`.
13. On a router with a manual install, prove `install.sh --migrate` moves the
    legacy init script out of `/etc/init.d`, retains the JSON and backup, starts
    exactly one process, and creates `/var/run/newt/healthy`.
14. In LuCI, refresh package indexes and verify that the asynchronous procd
    worker completes outside the rpcd sandbox and that only the two Newt
    packages are offered to the fixed-name upgrade action.

If only packaging changes, increment `PKG_RELEASE`. When Newt changes,
replace `PKG_VERSION` and normally reset `PKG_RELEASE` to 1.

## luci-app-zt release checklist

1. Update `LUCI_ZT_VERSION`, `LUCI_ZT_RELEASE` and the package Makefile.
2. Review the OpenWrt 25.12 `zerotier` UCI schema and JSON CLI output for
   compatibility changes.
3. Run static validation and the full pinned-SDK build.
4. Confirm the APK declares `zerotier` as a dependency and
   `luci-app-zerotier` as a conflict.
   The build currently applies `patches/openwrt-25.12-apk-conflicts.patch`
   because the 25.12 SDK drops `CONFLICTS` when invoking `apk mkpkg`; review
   whether the pinned SDK still needs this workaround whenever it is bumped.
5. On a router with an existing identity, install the package and verify the
   identity secret is unchanged and absent from all RPC responses.
6. Test configuration save/apply, multiple network sections, service controls,
   runtime JSON tables and log redaction.
7. Run the asynchronous update check and test the two fixed-name upgrade
   actions independently.
8. Tag `luci-app-zt-v<version>-r<release>`. The repository release contains all
   current packages, but package versions remain independent.
