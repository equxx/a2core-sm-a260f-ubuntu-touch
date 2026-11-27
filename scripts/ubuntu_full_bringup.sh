#!/sbin/sh
set -x

# 1. Acquire kernel wakelock IMMEDIATELY and remove /dev/mtp_usb so mtp-server can NEVER wedge USB/ADB
echo "ubuntu_touch_lock" > /sys/power/wake_lock 2>/dev/null || true
echo "off" > /sys/power/autosleep 2>/dev/null || true
rm -f /dev/mtp_usb

# 1b. Disable LowMemoryKiller completely so it NEVER kills Ubuntu Touch processes
echo 0 > /sys/module/lowmemorykiller/parameters/minfree 2>/dev/null || true

# 2. Pause TWRP recovery and blank/unblank fb0 cleanly
for pid in $(pidof recovery); do
    kill -STOP $pid 2>/dev/null
done
dd if=/dev/zero of=/dev/graphics/fb0 bs=4096 count=1013 2>/dev/null || true
echo 0 > /sys/class/graphics/fb0/blank 2>/dev/null || true
echo 180 > /sys/class/backlight/panel/brightness 2>/dev/null || true

# 3. Mount /data and /ubuntu rootfs
mount /dev/block/platform/13540000.dwmmc0/by-name/userdata /data 2>/dev/null || true
mkdir -p /ubuntu
mount -o loop,rw /data/rootfs.img /ubuntu 2>/dev/null || true

# 3b. Enable 1GB Swap memory from /data
touch /ubuntu/swapfile 2>/dev/null || true
mount --bind /data/swapfile /ubuntu/swapfile 2>/dev/null || true
swapon /data/swapfile 2>/dev/null || true

# 4. Permanently disable mtp-server and android-usb-state inside /ubuntu so USB never locks up
rm -f /ubuntu/usr/share/upstart/sessions/mtp-server.conf /ubuntu/usr/share/upstart/sessions/mtp-state.conf /ubuntu/usr/share/upstart/sessions/android-usb-state.conf /ubuntu/usr/bin/mtp-server

# 5. Mount Android system & vendor inside /ubuntu + create /vendor symlinks for Wi-Fi firmware
mount -o loop,ro /data/system.img /ubuntu/var/lib/lxc/android/rootfs 2>/dev/null || true
mkdir -p /ubuntu/android/system /ubuntu/android/vendor
mount --bind /ubuntu/var/lib/lxc/android/rootfs/system /ubuntu/android/system 2>/dev/null || true
mount -o ro /dev/block/platform/13540000.dwmmc0/by-name/vendor /ubuntu/android/vendor 2>/dev/null || true
mount --bind /ubuntu/android/vendor /ubuntu/var/lib/lxc/android/rootfs/vendor 2>/dev/null || true
ln -sfn /ubuntu/android/vendor /vendor
mkdir -p /vendor/etc
ln -sfn /ubuntu/android/vendor/etc/wifi /vendor/etc/wifi
ln -sfn /android/vendor /ubuntu/vendor
mkdir -p /ubuntu/custom
ln -sfn /usr/share /ubuntu/custom/share

# 5b. Fix Sensor HAL and GPS HAL library links and bind-mount matching VNDK-26 symbols
ln -sfn sensors.universal7870_go.so /ubuntu/android/vendor/lib/hw/sensors.samsungexynos7870.so 2>/dev/null || true
ln -sfn sensors.universal7870_go.so /ubuntu/android/vendor/lib/hw/sensors.default.so 2>/dev/null || true
ln -sfn gps.default.so /ubuntu/android/vendor/lib/hw/gps.samsungexynos7870.so 2>/dev/null || true
cp -f /ubuntu/android/system/lib/vndk-26/android.hardware.sensors@1.0.so /ubuntu/android/vendor/lib/android.hardware.sensors@1.0.so 2>/dev/null || true
mount --bind /ubuntu/android/system/lib/vndk-26/android.hardware.sensors@1.0.so /ubuntu/android/system/lib/android.hardware.sensors@1.0.so 2>/dev/null || true

# 6. Prevent LXC android from touching USB/adbd
mkdir -p /ubuntu/tmp
chmod 1777 /ubuntu/tmp /ubuntu/var/tmp
echo "" > /ubuntu/tmp/empty.rc
mount --bind /ubuntu/tmp/empty.rc /ubuntu/var/lib/lxc/android/rootfs/init.usb.rc 2>/dev/null || true
mount --bind /ubuntu/tmp/empty.rc /ubuntu/var/lib/lxc/android/rootfs/init.usb.configfs.rc 2>/dev/null || true

# 7. Mount virtual filesystems into /ubuntu (including /dev/shm and /sys/fs/cgroup)
mount --bind /proc /ubuntu/proc 2>/dev/null || true
mount --bind /sys /ubuntu/sys 2>/dev/null || true
mount --bind /dev /ubuntu/dev 2>/dev/null || true
mount --bind /dev/pts /ubuntu/dev/pts 2>/dev/null || true
mkdir -p /ubuntu/dev/shm
mount -t tmpfs tmpfs /ubuntu/dev/shm 2>/dev/null || true
chmod 1777 /ubuntu/dev/shm
chmod 666 /ubuntu/dev/ptmx /ubuntu/dev/pts/ptmx 2>/dev/null || true

mount -t tmpfs tmpfs /ubuntu/run 2>/dev/null || true
mkdir -p /ubuntu/run/lock /ubuntu/run/shm /ubuntu/run/dbus /ubuntu/run/user/32011/upstart/sessions
chmod 1777 /ubuntu/run/shm

mkdir -p /ubuntu/sys/fs/cgroup
mount -t tmpfs tmpfs /ubuntu/sys/fs/cgroup 2>/dev/null || true
mkdir -p /ubuntu/sys/fs/cgroup/cgmanager

# 8. Enable touchscreen, sensors, GNSS, modem IPC and device node permissions
echo 1 > /sys/class/input/input9/enabled 2>/dev/null || true
echo 1 > /sys/class/sec/tsp/input/enabled 2>/dev/null || true
chmod 666 /dev/ion /dev/mali0 /dev/graphics/fb0 /dev/input/event* /dev/binder /dev/hwbinder /dev/vndbinder /dev/ashmem 2>/dev/null || true
chmod 666 /dev/gnss_ipc /dev/umts* /dev/ttySAC* 2>/dev/null || true
mkdir -p /ubuntu/data/system/gps /data/system/gps
chmod 777 /ubuntu/data/system/gps /data/system/gps

sync
echo "MOUNT_STAGE_DONE"
