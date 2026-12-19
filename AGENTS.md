# Repository Guidelines

This repository contains NixOS, nix-darwin and Home Manager configurations, plus the K3s manifests for `jonuc` in [k3s/](k3s/).

## Coding Style

Follow the [general coding style](docs/coding-style/general.md) for all code changes. When editing Kubernetes manifests, also follow the [K3s coding style](docs/coding-style/k3s.md).

## K3s

- Follow the [K3s operations guide](docs/k3s/readme.md) for DNS changes, storage locations and cluster recovery. Run the commands from `k3s/`.
- Before applying changes, confirm that `kubectl config current-context` returns `tailscale-operator.tail2c2b4.ts.net`.

## Commits and Pull Requests

Keep commits focused and use short, imperative subjects such as `Upgrade ExternalDNS to v0.24.0`. In pull requests, name the affected components, summarize validation and call out any downtime, data migration or rollback steps.
