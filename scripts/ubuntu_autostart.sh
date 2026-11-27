#!/sbin/sh
# Ubuntu Touch autostart (called by /sbin/ubuntu_boot.sh from the BOOT ramdisk)
# Kill switch: touch /data/ubuntu_noautostart
LOG=/data/ubuntu_autostart.log
exec >>$LOG 2>&1
echo "===== autostart $(date) ====="

# Stage 1: mounts, devices, TWRP pause (recovery-side)
/sbin/sh /data/ubuntu_full_bringup.sh

# Stage 2: services + upstart session inside the chroot
env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin /sbin/chroot /ubuntu /bin/sh /stage2_autostart.sh

# Healthcheck: poll up to 120s for unity8, reset failure counter as soon as it's alive
i=0
while [ $i -lt 24 ]; do
    if pidof unity8 >/dev/null 2>&1; then
        echo 0 > /data/ubuntu_boot_fail
        echo "unity8 OK after $((i*5))s, fail counter reset"
        break
    fi
    sleep 5
    i=$((i+1))
done
if ! pidof unity8 >/dev/null 2>&1; then
    echo "unity8 NOT running after 120s"
fi
echo "===== autostart done $(date) ====="
