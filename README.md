> [!NOTE]
> The `main` branch is the v3 version of Arcane See the [`release/2.x.x`](https://github.com/getarcaneapp/arcane/tree/release/2.x.x) branch for the last 2.x release.

> [!IMPORTANT]
> Feature requests have moved to [Discussions](https://github.com/getarcaneapp/arcane/discussions/categories/feature-requests). Open new requests and upvote existing ones there; issues are only used for Bug reports now to help maintain priority on those issues.

<div align="center">

  <picture>
    <source media="(max-width: 540px)" srcset=".github/assets/img/arcane-trace-fill.svg" width="128" />
    <img src=".github/assets/img/arcane-full-trace-fill.svg" alt="Arcane" width="500" />
  </picture>
  <p>Modern Docker Management, Designed for Everyone.</p>

<a title="Crowdin" target="_blank" href="https://crowdin.com/project/arcane-docker-management"><img src="https://badges.crowdin.net/arcane-docker-management/localized.svg"></a>
<a href="https://pkg.go.dev/getarcane.dev/arcane/v3"><img src="https://pkg.go.dev/badge/getarcane.dev/arcane/v3.svg" alt="Go Reference"></a>
<a href="https://github.com/getarcaneapp/arcane/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-BSD--3--Clause-blue.svg" alt="License"></a>
<a href="https://snyk.io/test/github/getarcaneapp/arcane"><img src="https://snyk.io/test/github/getarcaneapp/arcane/badge.svg" alt="Known Vulnerabilities"></a>
[![Greptile: The War on Bugs](https://www.greptile.com/badge.svg)](https://www.greptile.com/?utm_source=oss_badge&utm_medium=readme&utm_campaign=greptile_for_open_source)

<br />

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/arcane-dash-v3-dark.jpg" />
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/arcane-dash-v3-light.jpg" />
  <img width="1685" alt="Arcane v3 dashboard" src=".github/assets/arcane-dash-v3-dark.jpg" />
</picture>

## Documentation

For setup instructions, configuration details, and development guides, visit the **[official documentation site](https://getarcane.app)**.

Learn how to [install and build plugins](https://getarcane.app/docs/plugins) or browse the [community plugins](https://github.com/getarcaneapp/plugins).

## Build images from a fork

With the [build workflow](.github/workflows/build-images.yml) on your fork's default branch, open **Actions → Build Arcane Images → Run workflow** and select the branch you want to build. Enable Actions on the fork if GitHub prompts you.

The workflow builds manager and agent images for `linux/amd64`, `linux/arm64`, and `linux/arm/v7`. Select **publish** to push both images to GitHub Container Registry. The run summary shows the exact image tags, which look like `ghcr.io/owner/repo/manager:sha-<commit>` and `ghcr.io/owner/repo/agent:sha-<commit>`. Published packages are private by default. Authenticate to GHCR before pulling them, or change their visibility in the package settings.

Publishing a GitHub release or prerelease also builds both images from the tagged commit. To push those builds to GHCR automatically, set the repository variable `ARCANE_PUBLISH_RELEASE_IMAGES` to `true` under **Settings → Secrets and variables → Actions → Variables**. Release builds use the GitHub release tag as the image tag when Docker accepts it and fall back to `sha-<commit>` otherwise. Make sure the release tag includes the build workflow.

To check for updates from your fork, set `ARCANE_RELEASE_REPOSITORY=owner/repo` in the deployment's `.env`. With Docker Compose, pass it to the Arcane service using `env_file: .env` or an `environment` entry such as `ARCANE_RELEASE_REPOSITORY: ${ARCANE_RELEASE_REPOSITORY:-}`. Set it on each manager or agent that should use the fork. Leave it unset to use `getarcaneapp/arcane`. Set the service's `image` separately to pull from your fork's registry.

## Sponsors

This project is supported by the following amazing people:

<p align="center">
  <a href="https://github.com/sponsors/kmendell">
    <img src='https://github.com/kmendell/static/blob/main/sponsors.svg?raw=true' alt="Logos" />
  </a>
</p>

## Security & Transparency

View the Software Bill of Materials (SBOM) for Arcane at **[getarcane.app/sbom](https://getarcane.app/sbom)**.

## Translating

Help translate Arcane on Crowdin: https://crowdin.com/project/arcane-docker-management

Thank you for checking out Arcane! Your feedback and contributions are always welcome.

</div>
