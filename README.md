# Armbian for RedOne Max

Community-maintained Armbian adaptation for the RedOne Max TV box (HiBOX 1644_V1.0).

This fork extends the [Armbian Build Framework](https://github.com/armbian/build) with board-specific U-Boot and Linux device trees, a DRAM voltage correction, and an external Wi-Fi driver integration.

This is an unofficial, experimental TV box port. It is not an official Armbian release. Hardware revisions other than the one described below have not been validated.

## About this branch

The `release/redone-max` branch includes the SV6256P Wi-Fi driver. [Armbian PR #12031](https://github.com/armbian/build/pull/12031) covers board support only.

### Tested configurations

The following combinations booted on the RO02 with Armbian `27.02.0-trunk`. The build framework selects U-Boot through the `sunxi64_common.inc` defaults. Versions may change as the framework evolves.

| Build option | Linux | U-Boot |
| --- | --- | --- |
| `BRANCH=current` | 6.18.71 | 2026.10 |
| `BRANCH=edge` | 7.3.11 | 2026.10 |

### Release history

- **Unreleased** — Adds edge support, sets the edge USB OTG controller to host mode, installs an infrared keymap and patches the Wi-Fi driver for Linux 7.3.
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

The original Tanix TX6s AXP313-based configuration exhibited intermittent cold-boot failures on this board, sometimes stopping at `Starting kernel...`.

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
| Infrared | Tested on current | The supplied remote’s power key triggered shutdown |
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

The board automatically enables the `ssv6x5x` build extension. The extension downloads and builds the external [armbian_sv6256p](https://github.com/cdhigh/armbian_sv6256p) driver, pinned to commit:

```text
d0c7c5a966e520ece255e5b4d68d1c744e957c3e
```

Both build modes apply [the local compatibility patch](extensions/ssv6x5x/patches/0001-replace-strncpy.patch) after extracting the pinned source. It replaces selected `strncpy` calls with `strscpy_pad` for Linux 7.3. Wi-Fi connectivity was tested on Linux 7.3.x and regression-tested on 6.18.x.

Once the [upstream driver fix](https://github.com/cdhigh/armbian_sv6256p/pulls?q=is%3Apr+author%3Afilipebsantos) is merged, pin a revision containing the fix and remove the local patch and both application steps in the same change.

Driver version: `6.0.0`. Firmware and configuration files are supplied by the Armbian firmware package. The extension does not maintain a separate copy of the driver source in this repository.

| | DKMS (default) | Prebuilt |
| --- | --- | --- |
| Build option | `SSV6X5X_MODE=dkms` | `SSV6X5X_MODE=prebuilt` |
| Compilation | During image build, in target environment | Cross-compiled during image build |
| Kernel headers and build tools | Installed in image | Not required by the extension in final image |
| Ready on first boot | Yes | Yes |
| Automatic rebuild on kernel update | Intended through DKMS; not upgrade-tested | No |
| Recommended use | General-purpose installation | Fixed-kernel or resource-constrained deployment |

Both modes use the same driver revision and were validated on physical hardware. The SDIO device ID is `3030:3030`; the module loads automatically through its device alias.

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

### Development performance results

Local TCP throughput measured with iperf3, using the manually cross-compiled driver before integration into the image:

| Band | TX | RX |
| --- | ---: | ---: |
| 2.4 GHz | 62.9 Mbps | 68.8 Mbps |
| 5 GHz | 90.2 Mbps | 86.2 Mbps |

An additional 5 GHz test ran for ten minutes in each direction, achieving 90.1 Mbps TX and 96.1 Mbps RX, with zero and one TCP retransmissions respectively. These are local network measurements, not guaranteed wireless or Internet speeds. Both integrated installation modes were subsequently connectivity-tested.

## Kernel and bootloader updates

Until the board support is accepted upstream, generic Armbian kernel, DTB or U-Boot package updates may replace the custom board support or DRAM initialization settings.

DKMS can rebuild the Wi-Fi module for a compatible kernel, but it cannot restore missing board device trees or U-Boot changes. Driver compatibility with future kernels is not guaranteed.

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
| `pr/redone-max` | Board support submitted to Armbian |

| `release/redone-max` | Complete board support, Wi-Fi integration and fork documentation |

Key files:

```text
config/boards/redone-max.tvb
patch/kernel/archive/sunxi-6.18/dt_64/sun50i-h616-redone-max.dts
patch/kernel/archive/sunxi-7.3/dt_64/sun50i-h616-redone-max.dts
patch/u-boot/v2026.10-sunxi64/board_redone-max/0001-add-redone-max-dt-and-defconfig.patch
packages/bsp/redone-max/redone_max.toml
extensions/ssv6x5x.sh
extensions/ssv6x5x/patches/0001-replace-strncpy.patch
```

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
- Piotr Oniszczuk (`piotr.oniszczuk@gmail.com`): original Tanix TX6s AXP313 device tree used as the basis for this adaptation.
- iComm Semiconductor: original SSV6X5X Wi-Fi driver.
- [cdhigh](https://github.com/cdhigh/armbian_sv6256p): Linux 6.x driver port.
- [Filipe Bezerra](https://github.com/filipebsantos): RedOne Max board adaptation, DRAM stability fix, Armbian Wi-Fi integration and hardware validation.

The Armbian build framework is distributed under GPL v2; see the upstream `LICENSE` file. The board device trees retain their original `(GPL-2.0+ or MIT)` license identifiers. The Wi-Fi integration script declares GPL-2.0.

The external driver repository contains a GPL v3 license file and its source files carry their own license notices. This fork does not relicense the external driver. Redistribution of compiled images must comply with the applicable component licenses, including corresponding-source obligations where required.
