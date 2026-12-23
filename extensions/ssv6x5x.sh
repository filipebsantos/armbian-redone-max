# @description Build and install the SSV6X5X Wi-Fi driver.

# SPDX-License-Identifier: GPL-2.0
# Copyright (c) 2026 Filipe Bezerra
#
# Original driver: iComm Semiconductor
# Linux 6.x port: cdhigh
# https://github.com/cdhigh/armbian_sv6256p
#
# Armbian integration: @filipebsantos <filipebezerrasantos@gmail.com>
#
# This extension integrates the existing driver into the
# Armbian build framework using DKMS or prebuilt modules.

declare -g SSV6X5X_MODE="${SSV6X5X_MODE:-dkms}"
declare -g SSV6X5X_VERSION="6.0.0"
declare -g SSV6X5X_REPOSITORY="https://github.com/cdhigh/armbian_sv6256p"
declare -g SSV6X5X_COMMIT="d0c7c5a966e520ece255e5b4d68d1c744e957c3e"

function extension_finish_config__prepare_ssv6x5x() {
    case "${SSV6X5X_MODE}" in
        dkms | prebuilt)
            ;;
        *)
            exit_with_error "Invalid SSV6X5X_MODE" "${SSV6X5X_MODE}"
            ;;
    esac

    if [[ "${KERNEL_HAS_WORKING_HEADERS:-no}" != "yes" ]]; then
        exit_with_error "SSV6X5X requires working kernel headers"
    fi

    if [[ "${SSV6X5X_MODE}" == "dkms" ]]; then
        declare -g INSTALL_HEADERS="yes"
    fi

    display_alert "SSV6X5X driver" \
        "Installation mode: ${SSV6X5X_MODE}" "info"
}

function ssv6x5x_fetch_source() {
    local cache_dir="${SRC}/cache/ssv6x5x"
    local archive="${cache_dir}/${SSV6X5X_COMMIT}.tar.gz"
    local url="${SSV6X5X_REPOSITORY}/archive/${SSV6X5X_COMMIT}.tar.gz"

    run_host_command_logged mkdir -p "${cache_dir}"

    if [[ ! -s "${archive}" ]]; then
        display_alert "SSV6X5X" "Downloading driver source" "info"

        run_host_command_logged curl \
            --fail \
            --silent \
            --show-error \
            --location \
            --retry 3 \
            --output "${archive}.tmp" \
            "${url}"

        run_host_command_logged tar -tzf "${archive}.tmp" > /dev/null

        run_host_command_logged mv "${archive}.tmp" "${archive}"
    else
        display_alert "SSV6X5X" "Using cached driver source" "info"
    fi

    declare -g SSV6X5X_SOURCE_ARCHIVE="${archive}"
}

function ssv6x5x_install_dkms() {
    local kernel_version="${1}"
    local source_dir="/usr/src/ssv6x5x-${SSV6X5X_VERSION}"

    display_alert "SSV6X5X" "Installing DKMS driver" "info"

    use_clean_environment="yes" chroot_sdcard_apt_get_install \
        "dkms" "build-essential"

    run_host_command_logged mkdir -p "${SDCARD}${source_dir}"

    run_host_command_logged tar \
        -xzf "${SSV6X5X_SOURCE_ARCHIVE}" \
        --strip-components=1 \
        -C "${SDCARD}${source_dir}"

    # Replace deprecated strncpy calls for newer kernels.
    run_host_command_logged patch \
        --batch --forward -p1 \
        -d "${SDCARD}${source_dir}" \
        -i "${SRC}/extensions/ssv6x5x/patches/0001-replace-strncpy.patch"

    declare -ag if_error_find_files_sdcard+=(
        "/var/lib/dkms/ssv6x5x/*/build/*.log"
    )

    use_clean_environment="yes" chroot_sdcard \
        "dkms add -m ssv6x5x -v ${SSV6X5X_VERSION}"

    use_clean_environment="yes" chroot_sdcard \
        "dkms build -m ssv6x5x -v ${SSV6X5X_VERSION} -k ${kernel_version} || { rc=\$?; cat /var/lib/dkms/ssv6x5x/${SSV6X5X_VERSION}/build/make.log >&2; exit \$rc; }"

    use_clean_environment="yes" chroot_sdcard \
        "dkms install -m ssv6x5x -v ${SSV6X5X_VERSION} -k ${kernel_version}"

    display_alert "SSV6X5X" "DKMS driver installed" "info"
}

function ssv6x5x_install_prebuilt() {
    local kernel_version="${1}"
    local headers_deb="${DEB_STORAGE}/${image_artifacts_debs_reversioned["linux-headers"]}"
    local work_dir
    local kernel_dir
    local driver_dir
    local module_dir

    display_alert "SSV6X5X" "Building prebuilt driver" "info"

    if [[ ! -f "${headers_deb}" ]]; then
        exit_with_error "Kernel headers package not found" "${headers_deb}"
    fi

    if [[ -z "${KERNEL_COMPILER}" || "${KERNEL_COMPILER}" == "clang" ]]; then
        exit_with_error "SSV6X5X prebuilt requires a GCC toolchain"
    fi

    if ! command -v "${KERNEL_COMPILER}gcc" > /dev/null ||
       ! command -v "${KERNEL_COMPILER}strip" > /dev/null; then
        exit_with_error "Missing kernel toolchain" "${KERNEL_COMPILER}"
    fi

    work_dir="$(mktemp -d "${SRC}/cache/ssv6x5x/build.XXXXXXXX")"

    kernel_dir="${work_dir}/headers/usr/src/linux-headers-${kernel_version}"
    driver_dir="${work_dir}/driver"
    module_dir="${SDCARD}/lib/modules/${kernel_version}/kernel/drivers/net/wireless/ssv6256p"

    run_host_command_logged mkdir -p \
        "${work_dir}/headers" \
        "${driver_dir}" \
        "${module_dir}"

    # Extract the matching kernel headers.
    run_host_command_logged dpkg-deb -x \
        "${headers_deb}" "${work_dir}/headers"

    if [[ ! -f "${kernel_dir}/Module.symvers" ]]; then
        exit_with_error "Invalid kernel headers" "${kernel_dir}"
    fi

    # Extract the driver source.
    run_host_command_logged tar \
        -xzf "${SSV6X5X_SOURCE_ARCHIVE}" \
        --strip-components=1 \
        -C "${driver_dir}"

    # Replace deprecated strncpy calls for newer kernels.
    run_host_command_logged patch \
        --batch --forward -p1 \
        -d "${driver_dir}" \
        -i "${SRC}/extensions/ssv6x5x/patches/0001-replace-strncpy.patch"

    # Prepare kernel headers for cross-compilation.
    local -a make_args=(
        ARCH="${ARCHITECTURE}"
        CROSS_COMPILE="${KERNEL_COMPILER}"
        HOSTCC=gcc
    )

    run_host_command_logged make -C "${kernel_dir}" \
        "${make_args[@]}" olddefconfig

    run_host_command_logged make -C "${kernel_dir}" \
        "${make_args[@]}" -j"$(nproc)" scripts

    run_host_command_logged make -C "${kernel_dir}" \
        "${make_args[@]}" -j"$(nproc)" M=scripts/mod

    run_host_command_logged make -C "${kernel_dir}" \
        "${make_args[@]}" -j"$(nproc)" tools/bpf/resolve_btfids

    # Restore the original kernel build configuration.
    if [[ -f "${kernel_dir}/include/generated/.armbian-build.tar.gz" ]]; then
        run_host_command_logged tar \
            -C "${kernel_dir}" \
            -xzf "${kernel_dir}/include/generated/.armbian-build.tar.gz"

        run_host_command_logged rm -f \
            "${kernel_dir}/include/generated/.armbian-build.tar.gz"
    fi

    # Cross-compile the driver.
    (
        cd "${driver_dir}" || exit 1

        run_host_command_logged make \
            "${make_args[@]}" \
            -j"$(nproc)" \
            KSRC="${kernel_dir}" \
            CONFIG_SSV6X5X=m
    )

    # Remove debugging information.
    run_host_command_logged "${KERNEL_COMPILER}strip" \
        --strip-debug "${driver_dir}/ssv6x5x.ko"

    # Install the kernel module.
    run_host_command_logged install -m 0644 \
        "${driver_dir}/ssv6x5x.ko" \
        "${module_dir}/ssv6x5x.ko"

    use_clean_environment="yes" chroot_sdcard \
        "depmod -a ${kernel_version}"

    # Remove temporary build files.
    run_host_command_logged rm -rf "${work_dir}"

    display_alert "SSV6X5X" "Prebuilt driver installed" "info"
}

function post_install_kernel_debs__install_ssv6x5x() {
    local kernel_version="${IMAGE_INSTALLED_KERNEL_VERSION}-${BRANCH}-${LINUXFAMILY}"

    display_alert "SSV6X5X" "Target kernel: ${kernel_version}" "info"

    if [[ ! -d "${SDCARD}/lib/modules/${kernel_version}" ]]; then
        exit_with_error "Kernel modules directory not found" "${kernel_version}"
    fi

    ssv6x5x_fetch_source

    case "${SSV6X5X_MODE}" in
        dkms)
            ssv6x5x_install_dkms "${kernel_version}"
            ;;
        prebuilt)
            ssv6x5x_install_prebuilt "${kernel_version}"
            ;;
    esac

    display_alert "SSV6X5X" "Driver installation completed" "info"
}