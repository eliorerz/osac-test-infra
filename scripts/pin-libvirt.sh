#!/usr/bin/env bash
# pin-libvirt.sh -- hold libvirt at a version whose dnsmasq files the cluster-tool VMs can use.
#
# libvirt 12.9 and later write the per-network dnsmasq files (<net>.hostsfile, <net>.addnhosts) with mode 0600
# root:root. dnsmasq drops to the "dnsmasq" user and logs "cannot read ...hostsfile: Permission denied", so the DHCP
# reservation of a cluster clone is ignored: the VM gets a pool address instead of the reserved .10, cluster-tool waits
# for SSH on .10 and every E2E job fails at "Boot cluster clone" ("SSH not available after 5 minutes"). 12.8 and earlier
# write 0644 files. Verified on CentOS Stream 10 with libvirt 12.8 (works) and 12.10 (fails).
#
# Downgrades all libvirt packages to LIBVIRT_VERSION (when newer is installed), restarts libvirtd and version-locks the
# packages so a later "dnf update" cannot bring the problem back. Remove the pin once a fixed libvirt is available.
set -euo pipefail
LIBVIRT_VERSION="${LIBVIRT_VERSION:-12.8.0-1.el10}"

command -v rpm &>/dev/null && rpm -q libvirt-daemon-driver-network &>/dev/null || { echo "libvirt not installed; nothing to pin"; exit 0; }
cur=$(rpm -q --qf '%{VERSION}-%{RELEASE}' libvirt-daemon-driver-network)
if [[ "${cur}" != "${LIBVIRT_VERSION}" ]]; then
    echo "==> libvirt ${cur} -> ${LIBVIRT_VERSION}"
    # shellcheck disable=SC2046
    dnf -y downgrade $(rpm -qa 'libvirt*' --qf '%{NAME}\n' | sort -u | sed "s/\$/-${LIBVIRT_VERSION}/")
    systemctl restart libvirtd
fi
dnf -y install python3-dnf-plugin-versionlock
dnf -q versionlock delete 'libvirt*' &>/dev/null || true
# shellcheck disable=SC2046
dnf -q versionlock add $(rpm -qa 'libvirt*')
echo "libvirt pinned at $(rpm -q --qf '%{VERSION}-%{RELEASE}' libvirt-daemon-driver-network)"
