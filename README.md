<div align="center">
	<img
		src="assets/universe.svg"
		width="128"
		alt="Universe logo"
	/>
	<br />
	<h1 align="center">xbps-universe</h1>
	<p align="center">Pre-built XBPS binary repository for Void Linux</p>
	<p align="center">
		<a href="https://github.com/Ruintar/xbps-universe/actions/workflows/build.yaml"
			><img
				src="https://github.com/Ruintar/xbps-universe/actions/workflows/build.yaml/badge.svg"
				alt="Build Packages"
		/></a>
	</p>
	<p align="center">
		<a href="#installation"><b>Installation</b></a>
		·
		<a href="PACKAGES.md"><b>Package List</b></a>
		·
		<a href="#how-it-works"><b>How It Works</b></a>
		·
		<a href="#templates--credits"><b>Templates &amp; Credits</b></a>
		·
		<a href="#repository-public-key"><b>Public Key</b></a>
	</p>
</div>

> [!NOTE]
> This is an unofficial project, not affiliated with Void Linux or any browser vendor. Packages are repackaged directly from official upstream binaries (see [PACKAGES.md](PACKAGES.md)), except for **LibreWolf**, which is mirrored from [index-0/librewolf-void](https://github.com/index-0/librewolf-void).

## Installation

Add the repository URL to your `xbps.d` configuration:

```bash
echo "repository=https://github.com/Ruintar/xbps-universe/releases/latest/download" | sudo tee /etc/xbps.d/universe-xbps-repo.conf
```

Sync the repository and install the packages you want:

```bash
sudo xbps-install -Su
sudo xbps-install librewolf brave-browser vivaldi thorium-browser
```

On the first install, `xbps` will ask you to accept the repository public key. Compare its fingerprint with the one shown under [Repository Public Key](#repository-public-key).

## Available Packages

See [PACKAGES.md](PACKAGES.md) for the full catalog of available packages and per-architecture status (`x86_64` and `aarch64`). The table is regenerated automatically after every pipeline run.

## How It Works

This repository is the build-and-publish half of a two-repository pipeline:

- **[browsers-templates](https://codefloe.com/Ruintar/browsers-templates) (Template Hub):** Stores every XBPS template, per-package `update-template*.sh` automation, and the suspension list (`suspended-packages.txt`). It serves as the single source of truth for what gets built.
- **xbps-universe (This Repository):** Clones the template hub via GitHub Actions ([`.github/workflows/build.yaml`](.github/workflows/build.yaml)), compares templates with the packages in the `latest` release, rebuilds only what changed for `x86_64` and `aarch64`, signs the repository index and every package, and publishes them as release assets.

### Schedule & Synchronization

- **Fixed Build Times:** Scheduled runs execute at **06:00, 14:00, and 22:00 UTC** (an 8-hour cadence pinned to fixed hours to avoid GitHub Actions queue delays). Manual dispatches are also supported for full rebuilds or source-only release updates.
- **Automatic Cleanup:** Suspended packages listed in the hub are automatically removed, keeping the `latest` release strictly aligned with the template hub on every run.
- **LibreWolf Mirroring:** LibreWolf packages are not compiled here. They are mirrored directly from [index-0/librewolf-void](https://github.com/index-0/librewolf-void) and verified against upstream SHA-256 digests. Full credit for LibreWolf on Void Linux belongs to the [index-0/librewolf-void](https://github.com/index-0/librewolf-void) maintainers and contributors.

## Templates & Credits

This repository ships no package templates of its own. Templates, update automation, suspension policies, upstream licensing notes, and credits for all original template authors, Void Linux contributors, third-party repositories, and upstream projects are documented in the **browsers-templates** hub:

- [browsers-templates → README](https://codefloe.com/Ruintar/browsers-templates/src/branch/main/README.md): package catalog, upstream credits, and licensing notes.
- [browsers-templates → TEMPLATE-CONTRACT.md](https://codefloe.com/Ruintar/browsers-templates/src/branch/main/TEMPLATE-CONTRACT.md): package scope, revision, and suspension rules.

## Repository Public Key

All release assets are signed with this key (also available in the repository at [`common/repo-keys/d1:f4:f0:b3:d2:96:58:20:a9:44:ee:50:e1:63:79:c5.plist`](common/repo-keys/d1:f4:f0:b3:d2:96:58:20:a9:44:ee:50:e1:63:79:c5.plist)).

<details>
	<summary>d1:f4:f0:b3:d2:96:58:20:a9:44:ee:50:e1:63:79:c5.plist</summary>

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple Computer//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>public-key</key>
	<data>LS0tLS1CRUdJTiBQVUJMSUMgS0VZLS0tLS0KTUlJQ0lqQU5CZ2txaGtpRzl3MEJBUUVGQUFPQ0FnOEFNSUlDQ2dLQ0FnRUF1ZTdNMVRBdmhJTkNkNk9HaWNsbgpCa2J0aFdtd1dwRzlMRXlUS0lIbU1jampmdkI5Y1oydkpYSzRwTmdDaUlTQWo2VUJKcnlSS0d2UkdyaEtobSthCmtYVi9hQ2ZkQVlldE5tT3RNY2dsWWNGV2oyMWVsTW5mTGVKYnUzRmdrRFZ5RmV1RDdHRHVqMmVzcUtOaU12WUQKNE1uWjY5THU4V1E3RkZZbnhiNll2UWlqL1h0UzN1Y3dpaWhZZENMQ0oxOXg2a0FuWHJiYU5RcXpmZEtCeXFiUwptN1lQdVM2VlltOFNsZlhsbW5aeVpPS3p2aTVhTWNUUzE1cFlPM05DRmdvanRQT2pyMW4vZWtCRnVLVGhBTFlzCittNXhSR085aUhXMFJsQWF6dWpoamE0dFQ4RnI1YmhlK3RqQ3JKZ0srbElzMWZJS2JFaFZHeHZjWW1RdHFLMHYKYzdvclJXaDZkME9jb0ZuYm4wbnZEcFhVTG1zSHJobVlNS2t5bU9GaVRuUkMyMkRFYlJHUmg2RVZYL0RmNVJLTwpJRVNSYXJ2MWZweFoxQU4zbHZFZlVra0RFOVJYVDBITHM0UWJZVFA1SUtrQ1RKampiSXNkOXgrelUxZmxUQU8rCmNOa0txRENIRVY3V2t4bnV5ZHUwSHBVTnNlcVZuazk1eTFuYnd5aWVDb2YycjBBbGg3di9nYUpYYUFQVHpZUmMKM0hzSVVlZWNDTmpZb2djelI2NTR0QXVOdElGN0x0YnVia081ancvRmh5YzBuclROcXZMOVJuKy9ZOXFLSWdqegpCeklNald1emhoS0V5Ujk0OGZtTHpEbDNVSERmRENZYjBISVRZbENrNE9BME4zSFlyQStNL0VFOTIzanpsaEhhCnRER2Fwd0xRWDJROURhakVDVkNBTXZrQ0F3RUFBUT09Ci0tLS0tRU5EIFBVQkxJQyBLRVktLS0tLQo=</data>
	<key>public-key-size</key>
	<integer>4096</integer>
	<key>signature-by</key>
	<string>Ruintar (xbps-universe CI)</string>
</dict>
</plist>
```

</details>

## License

This project is released under the MIT License. See the [LICENSE](LICENSE) file for details.