# Armbian for RedOne Max

This fork builds unofficial Armbian images with **SV6256P Wi-Fi** for the RedOne Max RO02 (HiBOX 1644_V1.0). Only this hardware revision has been tested.

## About this branch

The [Armbian Build Framework](https://github.com/armbian/build) includes RedOne Max board support through [PR #12031](https://github.com/armbian/build/pull/12031). The upstream configuration provides the Linux device trees, U-Boot configuration, DRAM voltage fix and infrared keymap.

The `release/redone-max` branch adds the `ssv6x5x` build extension and enables it for this board. Use this fork to include the external Wi-Fi driver in your image.

### Tested configurations

The following combinations were tested before the switch to upstream board support. Both booted on the RO02 with Armbian `27.02.0-trunk`. The build framework selects U-Boot through the `sunxi64_common.inc` defaults. Versions may change as the framework evolves.

| Build option | Linux | U-Boot |
| --- | --- | --- |
| `BRANCH=current` | 6.18.71 | 2026.10 |
| `BRANCH=edge` | 7.3.11 | 2026.10 |

### Release history

- **Unreleased** — Uses the upstream RedOne Max board support and retains this fork’s Wi-Fi integration.
- [v27.02-uboot2026.10-r1](https://github.com/filipebsantos/armbian-redone-max/tree/v27.02-uboot2026.10-r1) — Adds edge support, USB OTG host mode on edge, the infrared keymap and Linux 7.3 support from the upstream Wi-Fi driver.
- [v27.02-redone-max.1](https://github.com/filipebsantos/armbian-redone-max/tree/v27.02-redone-max.1) — Initial current release with integrated Wi-Fi.

## Hardware

| Component | Specification |
| --- | --- |
| Product | RedOne Max (RedOnemax-RO02) |
| PCB | HiBOX 1644_V1.0 (2021-02-01) |
| SoC | Allwinner IK316 (H313), using the H616 platform support |
| CPU | Quad-core ARM Cortex-A53 |
| GPU | Mali-G31 |
| RAM | 2 GB DDR3 |
| PMIC | AXP313A |
| Internal storage | Toshiba TC58TEG6DDLBA0W raw NAND (unsupported by this port) |
| Boot storage | microSD |
| Wi-Fi | SV6256P, SDIO, 2.4 GHz and 5 GHz |
| Ethernet | Integrated Ethernet PHY |
| USB | Two external USB ports |
| Video output | HDMI Type A |
| Analog output | AV jack |
| Remote control | Infrared receiver |
| Power | 5 V DC barrel jack |

The board has no eMMC, Bluetooth or front-panel display on the tested hardware revision.

## DRAM stability fix

Early builds on the RedOne Max RO02 intermittently failed to boot from a cold start. Some boots stopped at `Starting kernel...`.

Testing identified insufficient DRAM supply voltage as the cause. The board was unstable at the original 1.1 V setting and became stable after increasing the supply to 1.2 V.

The board-specific U-Boot configuration applies the following settings during SPL initialization:

```text
CONFIG_AXP313_POWER=y
CONFIG_AXP_DCDC3_VOLT=1200
CONFIG_DRAM_CLK=648
```

The Linux device tree also configures the DRAM regulator for 1.2 V. The validated configuration is **1200 mV at 648 MHz**.

Repeated cold boots, warm reboots and five passes of a 1024 MiB memory test succeeded during development. These results apply to the tested board, not necessarily to other hardware revisions.

## Hardware support status

These results combine tests across development builds. Individual features were not necessarily tested on both kernel branches.

| Feature | Status | Notes |
| --- | --- | --- |
| microSD boot | Tested | Cold boot and warm reboot |
| DRAM | Tested | 1.2 V, 648 MHz |
| Ethernet | Tested | Network connectivity |
| Wi-Fi 2.4 GHz / 5 GHz | Tested | Scanning, association and traffic |
| Wi-Fi DKMS | Tested | Build, installation and connectivity |
| Wi-Fi prebuilt | Tested | Build, automatic loading and connectivity |
| USB | Tested | Both external ports enumerated devices simultaneously |
| HDMI video | Tested | XFCE desktop |
| HDMI audio | Tested | Stereo ALSA playback |
| GPU | Tested | Mali-G31 using Panfrost |
| H.264 hardware decoding | Tested | 1080p30 using Cedrus and GStreamer |
| Infrared | Tested on current | All 28 remote controller buttons mapped |
| Analog AV | Not validated | Requires a compatible AV cable |
| SPDIF | Not validated | ALSA device detected; physical output not tested |
| Other video codecs / encoding | Not validated | Driver capabilities alone do not establish functionality |
| Raw NAND | Unsupported | Not included in this port |
| DKMS rebuild after kernel upgrade | Not validated | Initial DKMS installation tested successfully |

The minimal and XFCE desktop images were boot-tested on physical hardware. Long-term reliability of the final images has not yet been established.

## Building images

Follow the upstream [Armbian build documentation](https://docs.armbian.com/Developer-Guide_Build-Preparation/) for host requirements and build environment setup.

Clone this fork and select the distribution branch:

```bash
git clone --branch release/redone-max \
    https://github.com/filipebsantos/armbian-redone-max.git
cd armbian-redone-max
```

The examples use Debian Trixie. Select either kernel branch with `BRANCH`. The same choice applies to the prebuilt and XFCE examples.

### Minimal image with DKMS (default)

**Current**

```bash
./compile.sh build BOARD=redone-max BRANCH=current \
    RELEASE=trixie BUILD_MINIMAL=yes BUILD_DESKTOP=no \
    KERNEL_CONFIGURE=no
```

**Edge**

```bash
./compile.sh build BOARD=redone-max BRANCH=edge \
    RELEASE=trixie BUILD_MINIMAL=yes BUILD_DESKTOP=no \
    KERNEL_CONFIGURE=no
```

### Minimal image with prebuilt Wi-Fi module

```bash
./compile.sh build BOARD=redone-max BRANCH=current \
    RELEASE=trixie BUILD_MINIMAL=yes BUILD_DESKTOP=no \
    KERNEL_CONFIGURE=no SSV6X5X_MODE=prebuilt
```

### XFCE desktop image

```bash
./compile.sh build BOARD=redone-max BRANCH=current \
    RELEASE=trixie BUILD_MINIMAL=no BUILD_DESKTOP=yes \
    DESKTOP_ENVIRONMENT=xfce DESKTOP_TIER=minimal \
    KERNEL_CONFIGURE=no
```

Generated images are available under `output/images/`. Write the image to a microSD card using an appropriate disk imaging tool. Verify the destination device carefully: imaging erases its existing contents.

Boot the TV box with the prepared card and complete the standard Armbian first-run setup. No internal NAND installation is required or supported by this port.

## Infrared remote

The build installs `ir-keytable` and the board keymap at `/etc/rc_keymaps/redone_max.toml`. The matching entry in `/etc/rc_maps.cfg` is `sunxi-ir rc-empty redone_max.toml`.

Run `sudo ir-keytable -t` and press a navigation key to check the mapping. Avoid the power key during testing because it can shut down the board.

## SV6256P Wi-Fi driver

In this fork, the board configuration automatically enables the `ssv6x5x` build extension, which
downloads and builds the external [armbian_sv6256p](https://github.com/cdhigh/armbian_sv6256p)
driver.

The driver is pinned to the following upstream commit:

```text
9e5a74da56b2d72abddde2977bd4d1e5c51e319d
```

Linux 7.3 compatibility is provided directly by the upstream driver
through [PR #10](https://github.com/cdhigh/armbian_sv6256p/pull/10),
which was developed and validated using the RedOne Max RO02.

Wi-Fi connectivity was verified on both Linux 6.18.71 and 7.3.11,
including 2.4 GHz and 5 GHz operation.

Both modes use the same driver revision and were validated on physical hardware. The SDIO device ID is `3030:3030`; the module loads automatically through its device alias.

### Installation modes

Published release images include the prebuilt Wi-Fi module.
Both DKMS and prebuilt installation modes remain available when
building custom images.

| | DKMS (default) | Prebuilt |
| --- | --- | --- |
| Build option | `SSV6X5X_MODE=dkms` | `SSV6X5X_MODE=prebuilt` |
| Compilation | During image build, in target environment | Cross-compiled during image build |
| Kernel headers and build tools | Installed in image | Not required by the extension in final image |
| Ready on first boot | Yes | Yes |
| Automatic rebuild on kernel update | Intended through DKMS; not upgrade-tested | No |
| Recommended use | General-purpose installation | Fixed-kernel or resource-constrained deployment |

### Verify Wi-Fi

```bash
modinfo ssv6x5x
lsmod | grep ssv6x5x
iw dev
sudo iw dev wlan0 scan
```

For DKMS images, additionally run:

```bash
dkms status
```

Use the network configuration tools provided by the installed Armbian image to connect to an access point.

## Kernel and bootloader updates

Before upgrading, check that the target kernel, DTB and U-Boot packages include RedOne Max support. Older packages may predate the upstream integration.

- **Prebuilt** — The module is built for the kernel shipped in the image. Prepare a matching module or rebuild the image before changing kernels if you rely on Wi-Fi.
- **DKMS** — DKMS is configured to rebuild the module on kernel upgrades. This upgrade path has not been validated on the RO02. Check driver compatibility and ensure matching kernel headers are available.

For fixed-purpose deployments, consider adding `BSPFREEZE=yes` to the image build command to hold the Armbian BSP/kernel-related packages. Verify the resulting holds with `apt-mark showhold`. Continue maintaining Debian userspace and application security updates. Freezing kernel packages also delays kernel security fixes; periodically review and rebuild against updated sources.

Keep a known-good bootable image before attempting upgrades.

## Desktop and hardware video decoding

XFCE was tested with Panfrost graphics acceleration. The Cedrus stateless decoder successfully processed a 1080p30 H.264 video at approximately 117 frames per second using a GStreamer pipeline with a fake video sink. This measures decoding throughput, not on-screen playback performance.

The default 64 MiB CMA reservation proved insufficient for the decoding test while Firefox was open. Closing Firefox allowed the test to complete. The default CMA configuration is unchanged.

Increasing CMA (for example, adding `cma=128M` to the existing `extraargs` in `/boot/armbianEnv.txt`) is a possible workaround, but has not been validated on this board. Preserve existing boot arguments and keep a recovery image before changing boot configuration.

## Repository organization

| Branch | Purpose |
| --- | --- |
| `main` | Upstream tracking baseline |
| `release/redone-max` | Upstream board support with SV6256P Wi-Fi integration and fork documentation |

### Upstream board files

The paths below correspond to the tested kernel and U-Boot versions. This fork adds `enable_extension "ssv6x5x"` to the board configuration.

```text
config/boards/redone-max.tvb
patch/kernel/archive/sunxi-6.18/dt_64/sun50i-h616-redone-max.dts
patch/kernel/archive/sunxi-7.3/dt_64/sun50i-h616-redone-max.dts
patch/u-boot/v2026.10-sunxi64/board_redone-max/0001-add-redone-max-dt-and-defconfig.patch
packages/bsp/redone-max/redone_max.toml
```

### Fork-specific files

- `extensions/ssv6x5x.sh` builds and installs the Wi-Fi driver.
- `README.md` documents the fork and hardware tests.

## Reporting issues

Use the fork's [issue tracker](https://github.com/filipebsantos/armbian-redone-max/issues), if enabled. Include the PCB revision, image/build version, Wi-Fi installation mode (if relevant), and steps to reproduce the problem. Useful diagnostic information includes:

```bash
uname -a
tr -d '\000' < /proc/device-tree/model
cat /etc/armbian-release
sudo dmesg
```

For boot failures, a serial console log is particularly useful. Remove credentials and other sensitive information before sharing logs.

## Credits and licensing

- [Armbian](https://github.com/armbian/build): build framework and platform support.
- Piotr Oniszczuk (`piotr.oniszczuk@gmail.com`): original device tree used as a starting point for the RedOne Max adaptation.
- iComm Semiconductor: original SSV6X5X Wi-Fi driver.
- [cdhigh](https://github.com/cdhigh/armbian_sv6256p): Linux 6.x driver port.
- [Filipe Bezerra](https://github.com/filipebsantos): RedOne Max board adaptation, DRAM stability fix, Armbian Wi-Fi integration and hardware validation.

The Armbian build framework is distributed under GPL v2; see the upstream `LICENSE` file. The board device trees retain their original `(GPL-2.0+ or MIT)` license identifiers. The Wi-Fi integration script declares GPL-2.0.

The external driver repository contains a GPL v3 license file and its source files carry their own license notices. This fork does not relicense the external driver. Redistribution of compiled images must comply with the applicable component licenses, including corresponding-source obligations where required.
