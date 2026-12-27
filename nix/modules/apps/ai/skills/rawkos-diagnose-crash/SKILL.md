---

name: rawkos-diagnose-crash
description: Diagnose application and service crashes on rawkOS NixOS hosts using coredumpctl, journalctl, and /nix/store binary mapping.
---

# Diagnose Crashes on rawkOS

Use this workflow when investigating a segfault, abort, unexpected exit, or core dump on a NixOS host.

## 1. List Recent Core Dumps

```sh
coredumpctl list --no-pager -r -n 20
coredumpctl list --no-pager -r -S today
```

Note the PID, signal, executable path, and whether the core file is `present` or `missing`/`truncated`.

## 2. Inspect Crash Details and Logs

```sh
coredumpctl info --no-pager <PID|MATCH>
# Or most recent dump:
coredumpctl info --no-pager -1
```

Correlate with systemd journal entries around the crash timestamp:

```sh
journalctl --no-pager -n 100 _PID=<PID>
journalctl --user --no-pager -n 100 _SYSTEMD_USER_UNIT=<UNIT>
journalctl --no-pager -n 100 -u <UNIT>
```

## 3. Map `/nix/store` Binaries to Nix Derivations and Modules

NixOS binaries live in `/nix/store` and are often wrapped shell scripts calling a `.foo-wrapped` binary:

```sh
readlink -f <PATH_FROM_COREDUMP>
nix path-info --derivation /nix/store/<HASH-NAME>
nix-store -q --referrers /nix/store/<HASH-NAME>
nix-store -q --references /nix/store/<HASH-NAME>
ldd <UNWRAPPED_BINARY>
```

Cross-check host context and owning flake configuration:

- Read `/etc/rawkos/host.json` for compositor, shell, GPU/ROCm drivers, capabilities, and traits.
- Check `nix/flake.lock` for the pinned input or nixpkgs revision.
- Search `nix/modules/` for the package or service name to locate the owning module.

## 4. Inspect the Core File (When Present)

When `coredumpctl info` reports the core file as `present`, capture a backtrace non-interactively:

```sh
coredumpctl debug <PID> -A '-batch -ex "thread apply all bt"'
```

For interactive debugging, run `coredumpctl debug <PID>`.

## 5. Report Findings

Summarize:

1. Failing binary/unit, signal, timestamp, and owning Nix derivation/module.
2. Relevant frames from the backtrace or log lines preceding the crash.
3. Whether the issue stems from local rawkOS config, missing runtime deps/wrappers, GPU/Wayland environment variables, or upstream software.
4. Recommended fix or minimal reproduction step.
