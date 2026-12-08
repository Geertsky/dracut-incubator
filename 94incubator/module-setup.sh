#!/bin/bash

# 2023, Geert Geurts <geert@verweggistan.eu>
# SPDX-License-Identifier: EUPL-1.2

# called by dracut
check() {
  require_binaries dirname date|| return 1
  # 0 enables by default, 255 only on request
  return 255
}

# called by dracut
depends() {
  echo "sshd network mdraid crypt"
}

# called by dracut
install() {

  if [ ! -f "${moddir}/python-nest.squashfs" ]; then
    dfatal "Missing ${moddir}/python-nest.squashfs. See https://github.com/Geertsky/python-nest"
    return 1
  fi
  inst /usr/bin/dirname
  inst chmod
  inst date
  inst chroot # the dracut of fedora does not install it, the role needs it
  inst ldconfig # required for library resolution python ctypes.util

  # glibc installation
  #   glibc core
  inst_libdir_file \
    'ld-linux*.so.*' \
    'ld-*.so.*' \
    'libc.so.*' \
    'libm.so.*' \
    'libresolv.so.*'
  # glibc compatible
  inst_libdir_file \
    'libdl.so.*' \
    'libpthread.so.*' \
    'librt.so.*' \
    'libutil.so.*' \
    'libanl.so.*' \
    'libBrokenLocale.so.*' \
    'libthread_db.so.*'
  # glibc runtime
  inst_libdir_file \
    'libnss_*.so.*' \
    'gconv/*.so' \
    'gconv/gconv-modules' \
    'gconv/gconv-modules.cache'

  # add root entry to shadow when not there (f44)
  if ! grep -qs '^root:' "$initdir/etc/shadow"; then
    dinfo "Add shadow entry for root"
    echo "root:*:::::::" >> "$initdir/etc/shadow"
  fi
  # Add mount hook and install python-nest.squashfs
  mkdir -p "${initdir}/local/conda/images"
  mkdir -p "${initdir}/local/conda/envs/python-nest"
  inst /etc/nsswitch.conf

  inst "${moddir}/python-nest.squashfs" "/local/conda/images/python-nest.squashfs"
  inst_hook initqueue 50 "$moddir/mount-conda-squashfs.sh"

  # wait for ansible in the initqueue, so that the initqueue keeps running the udev settled hooks (lvm_scan, crypt-run-generator)
  inst_hook initqueue/finished 95 "$moddir/wait-for-ansible-initqueue.sh"

  # umount python-nest.squashfs
  inst_hook cleanup 05 "$moddir/umount-python-nest.sh"

  # check if internal-sftp is enabled otherwise enable it here
  if ! grep -q internal-sftp "${initdir}"/etc/ssh/sshd_config; then
    mv "${initdir}/etc/ssh/sshd_config" "${initdir}/etc/ssh/sshd_config.bak"
    awk '!found && /^AcceptEnv/ { print "Subsystem sftp                  internal-sftp"; found=1 } 1' "${initdir}/etc/ssh/sshd_config.bak" >"${initdir}/etc/ssh/sshd_config"
  fi

}
