# Manifest Coding Style

## YAML and file layout

- **Don't** use tabs, mixed-case resource names, or generic filenames such as `app.yaml`.
- **Do** use two-space indentation, lowercase resource names with hyphens where needed, and filenames such as `deployment.yaml`, `service.yaml`, and `ingress.yaml`. Keep tightly related resources together, as in `dns/external-dns/role.yaml`.

## Kubernetes defaults

- **Don't** repeat Kubernetes defaults in manifests.
- **Do** omit fields when the default gives the intended behavior. For example, omit `spec.type` for a standard `ClusterIP` Service and set `type: LoadBalancer` when external access is required.

## Kustomize labels and namespaces

- **Don't** repeat the same namespace and `app` selector across base manifests or rename a live Deployment selector in place.
- **Do** set the namespace in the deployable root and define each component's `app` label once with `includeSelectors: true`. Follow `anki/` and `calibre/`, where Kustomize fills the empty selectors in the base files. In `dns/`, the root supplies the namespace and the component directories supply distinct app labels.

## Named ports

- **Don't** repeat a container's numeric port in a Service `targetPort` when the port has a name.
- **Do** connect Ingress backends to named Service ports and Service targets to named container ports. Keep TCP and UDP names distinct, as Pi-hole does with `dns` and `dns-udp`.

## Versions and settings

- **Don't** leave application upgrades to an implicit `:latest` image or an unversioned install command.
- **Do** pin the version at the layer that delivers the app. Calibre and ExternalDNS use explicit image tags. Anki pins `anki==25.9.2` in its init container and uses `python:3.13-slim` for both containers. Keep behavior that matters explicit, such as ExternalDNS's `--policy=sync`.

## Node storage and rollouts

- **Don't** use a rolling update for a single replica that writes to a shared node directory. Avoid `DirectoryOrCreate` for a mount that must contain existing data.
- **Do** follow Anki and Calibre by using `strategy.type: Recreate` and explicit `hostPath` entries with `type: Directory` under `/home/jo/data/`.

## Controller permissions

- **Don't** grant wildcard resources or verbs when a controller only reads a few resource kinds.
- **Do** grant the required API groups, resources, and verbs explicitly. For example, ExternalDNS reads `discovery.k8s.io/endpointslices` with `get`, `list`, and `watch`.
