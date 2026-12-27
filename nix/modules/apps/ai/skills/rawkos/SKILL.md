---

name: rawkos
description: Inspect rawkOS host metadata, query or control the Umbriel compositor and Noctalia shell, verify AT-SPI2 desktop accessibility, and validate or rebuild this Nix flake configuration.
---

# rawkOS Host Operations

Use this skill when inspecting the running rawkOS desktop, checking host capabilities/hardware metadata, validating Nix changes, or preparing a rebuild.

## Host Metadata

On NixOS hosts, read `/etc/rawkos/host.json` first to learn the machine's hostname, capabilities, traits, compositor, shell, launcher, GPU/ROCm configuration, and installed OS CLI tools:

```sh
jq . /etc/rawkos/host.json
```

## Umbriel Compositor

Inspect live windows, outputs, workspaces, and layers as JSON:

```sh
umbriel windows --json
umbriel focused-window --json
umbriel outputs --json
umbriel workspaces --json
umbriel layers --json
```

Validate configuration without mutating state:

```sh
umbriel config validate
```

Send actions to the running compositor via `umbriel msg <action> [args...]`. Run `umbriel msg --help` to list available actions.

## Noctalia Shell

Inspect shell status and discover available commands:

```sh
noctalia msg status
noctalia msg --help
```

Common commands:

- Screenshots: `noctalia msg screenshot-region`, `noctalia msg screenshot-window`, `noctalia msg screenshot-fullscreen`
- Theme mode: `noctalia msg theme-mode-get`, `noctalia msg theme-mode-set <mode>`, `noctalia msg theme-mode-toggle`
- Power profile: `noctalia msg power-set <profile>`, `noctalia msg power-cycle [direction]`

## Accessibility & Desktop Inspection

Check whether the AT-SPI2 accessibility bus is active and reachable:

```sh
busctl --user get-property org.a11y.Bus /org/a11y/bus org.a11y.Status IsEnabled
computer-use-linux doctor
computer-use-linux apps
computer-use-linux windows
```

## Validation and Rebuilding

Run these commands from `nix/`:

```sh
nix fmt               # Format Nix, shell, TOML, and JS/TS/JSON/Markdown files
cuenv task check      # Evaluate all flake outputs and run repository checks
cuenv task check-host # Run checks and build this host without activating it
```

Stage new files with `git add` (or `jj` when present) before running flake commands so Nix includes them in evaluation.

Rebuilding activates system changes:

```sh
nh os test .      # NixOS: temporary activation without changing boot default
nh os switch .    # NixOS: switch and set boot default
nh darwin switch . # macOS: switch nix-darwin configuration
```

Never run `nh os switch`, `nh os test`, `nh darwin switch`, or `nixos-rebuild switch` without explicit user approval.
