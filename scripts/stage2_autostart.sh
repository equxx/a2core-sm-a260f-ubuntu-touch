#!/bin/sh
set -x
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# 0. Disable LMK completely inside chroot context as well
echo 0 > /sys/module/lowmemorykiller/parameters/minfree 2>/dev/null || true

# 1. Start Android HAL Services natively via HIDL binder
/android/vendor/bin/hw/android.hardware.configstore@1.0-service </dev/null >/dev/null 2>&1 &
/android/vendor/bin/hw/android.hardware.graphics.allocator@2.0-service </dev/null >/dev/null 2>&1 &
/android/vendor/bin/hw/android.hardware.vibrator@1.0-service </dev/null >/dev/null 2>&1 &
/android/vendor/bin/hw/android.hardware.light@2.0-service </dev/null >/dev/null 2>&1 &
/android/vendor/bin/hw/android.hardware.sensors@1.0-service </dev/null >/dev/null 2>&1 &
/android/vendor/bin/hw/vendor.samsung.hardware.gnss@1.0-service </dev/null >/dev/null 2>&1 &

# 2. Start udevd, system dbus, and cgmanager
/lib/systemd/systemd-udevd --daemon </dev/null >/dev/null 2>&1 || true
udevadm trigger --type=subsystems --action=add
udevadm trigger --type=devices --action=add

mkdir -p /var/run/dbus
rm -f /var/run/dbus/pid /var/run/dbus/system_bus_socket
dbus-daemon --system --fork </dev/null >/dev/null 2>&1 || true
/sbin/cgmanager -m name=systemd </dev/null >/tmp/cgmanager.log 2>&1 &

# 3. Configure Wi-Fi firmware paths, clean MAC binding, bring up wlan0, and start NetworkManager + wpa_supplicant
mkdir -p /etc/wifi
cp -a /android/vendor/etc/wifi/* /etc/wifi/ 2>/dev/null || true
sed -i 's/ccode=ALL/ccode=TR/g' /etc/wifi/nvram.txt_36 2>/dev/null || true
echo -n "/etc/wifi/bcmdhd_sta.bin" > /sys/module/dhd/parameters/firmware_path 2>/dev/null || true
echo -n "/etc/wifi/nvram.txt" > /sys/module/dhd/parameters/nvram_path 2>/dev/null || true
echo -n "/etc/wifi/bcmdhd_clm.blob" > /sys/module/dhd/parameters/clm_path 2>/dev/null || true
ifconfig wlan0 up 2>/dev/null || ip link set wlan0 up 2>/dev/null || true

# Remove hardcoded mac-address binding in NetworkManager connection profiles
sed -i '/mac-address=/d' /etc/NetworkManager/system-connections/* 2>/dev/null || true
chmod 600 /etc/NetworkManager/system-connections/* 2>/dev/null || true

mkdir -p /run/wpa_supplicant /run/network
killall -9 urfkilld wpa_supplicant NetworkManager 2>/dev/null || true
/usr/lib/aarch64-linux-gnu/urfkill/urfkilld </dev/null >/dev/null 2>&1 &
/sbin/wpa_supplicant -u -s -B -O /run/wpa_supplicant 2>/dev/null || true
/usr/sbin/NetworkManager </dev/null >/tmp/nm.log 2>&1 &
nmcli dev set p2p0 managed no 2>/dev/null || true

# 3b. Configure solid public DNS for instant domain resolution
rm -f /etc/resolv.conf
echo 'nameserver 1.1.1.1' > /etc/resolv.conf
echo 'nameserver 8.8.8.8' >> /etc/resolv.conf
chmod 644 /etc/resolv.conf
mkdir -p /run/resolvconf
cp -f /etc/resolv.conf /run/resolvconf/resolv.conf

# 4. Start Ubuntu Location Service with Remote, GeoClue, and GPS providers
mkdir -p /var/lib/ubuntu-location-service
killall -9 ubuntu-location-serviced 2>/dev/null || true
/usr/bin/ubuntu-location-serviced --bus system --provider remote::Provider --provider geoclue::Provider --provider gps::Provider </dev/null >/tmp/location.log 2>&1 &

# 5. Set root password to phablet and update socket-demangler + maliit-server.conf
echo root:phablet | chpasswd -c SHA512 2>/dev/null || true

cat << 'EOF' > /usr/lib/aarch64-linux-gnu/ubuntu-app-launch/socket-demangler
#!/bin/sh
export SHELL=/bin/bash
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export MIR_SOCKET=/run/user/32011/mir_socket
export XDG_RUNTIME_DIR=/run/user/32011
export QT_QPA_PLATFORM=ubuntumirclient
export QT_IM_MODULE=maliitphablet
export GRID_UNIT_PX=13
export QTWEBKIT_DPR=1.6
exec "$@"
EOF
chmod 755 /usr/lib/aarch64-linux-gnu/ubuntu-app-launch/socket-demangler

cat << 'EOF' > /usr/share/upstart/sessions/maliit-server.conf
description "Maliit OSK Server"
start on started unity8
stop on stopping unity8
env QML_BAD_GUI_RENDER_LOOP=1
env PULSE_PROP='media.role=feedbacksound'
respawn
exec /usr/bin/env MIR_SOCKET=/run/user/32011/mir_socket XDG_RUNTIME_DIR=/run/user/32011 QT_QPA_PLATFORM=ubuntumirclient GRID_UNIT_PX=13 DBUS_SESSION_BUS_ADDRESS=unix:abstract=/tmp/dbus-ut-session maliit-server
EOF

# 6. Prepare /run/user/32011 and start Session DBus + Upstart
mkdir -p /run/user/32011/upstart/sessions /home/phablet/.cache/upstart
rm -rf /run/user/32011/mir_socket* /run/user/32011/wayland* /run/user/32011/upstart/sessions/* /home/phablet/.cache/upstart/*
chown -R 0:0 /run/user/32011 /home/phablet
chmod 700 /run/user/32011

SESSION_BUS="unix:abstract=/tmp/dbus-ut-session"
dbus-daemon --fork --session --address="$SESSION_BUS"
echo "DBUS_SESSION_BUS_ADDRESS=$SESSION_BUS" > /run/user/32011/dbus-session

export HOME=/home/phablet
export USER=root
export LOGNAME=root
export XDG_RUNTIME_DIR=/run/user/32011
export DESKTOP_SESSION=ubuntu-touch
export XDG_SESSION_DESKTOP=ubuntu-touch
export XDG_CURRENT_DESKTOP=Unity
export ANDROID_ROOT=/android/system
export GRID_UNIT_PX=13
export QTWEBKIT_DPR=1.6
export FORM_FACTOR=handset
export NATIVE_ORIENTATION=portrait
export QT_IM_MODULE=maliitphablet
export DBUS_SESSION_BUS_ADDRESS="$SESSION_BUS"
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=/var/run/dbus/system_bus_socket"

nohup upstart --user </dev/null >/tmp/ut_session.log 2>&1 &
sleep 2
for p in $(pidof upstart); do
    UPSTART_SESSION="unix:abstract=/com/ubuntu/upstart-session/0/$p"
    echo "UPSTART_SESSION=$UPSTART_SESSION" > /run/user/32011/upstart/sessions/$p.session
done
export UPSTART_SESSION

initctl notify-cgroup-manager-address "unix:path=/sys/fs/cgroup/cgmanager/sock" 2>/dev/null || true
initctl notify-dbus-address  unix:abstract=/tmp/dbus-ut-session 2>/dev/null || true
initctl set-env --global DBUS_SESSION_BUS_ADDRESS=unix:abstract=/tmp/dbus-ut-session
initctl set-env --global DBUS_SYSTEM_BUS_ADDRESS=unix:path=/var/run/dbus/system_bus_socket
initctl set-env --global XDG_RUNTIME_DIR=/run/user/32011
initctl set-env --global HOME=/home/phablet
initctl set-env --global GRID_UNIT_PX=13
initctl set-env --global QTWEBKIT_DPR=1.6
initctl set-env --global FORM_FACTOR=handset
initctl set-env --global NATIVE_ORIENTATION=portrait
initctl set-env --global QT_QPA_PLATFORM=ubuntumirclient
initctl set-env --global QT_IM_MODULE=maliitphablet
initctl set-env --global MIR_SOCKET=/run/user/32011/mir_socket

# Enable Turkish & English OSK plugins in gsettings with correct plugin-paths
gsettings set com.canonical.keyboard.maliit plugin-paths "['/usr/share/maliit/plugins/com/ubuntu/lib/']" 2>/dev/null || true
gsettings set com.canonical.keyboard.maliit enabled-languages "['tr', 'en', 'emoji']" 2>/dev/null || true
gsettings set com.canonical.keyboard.maliit active-language "'tr'" 2>/dev/null || true
gsettings set com.canonical.keyboard.maliit stay-hidden false 2>/dev/null || true
gsettings set com.canonical.Unity8 always-show-osk true 2>/dev/null || true

# Emit xsession start
initctl start dbus 2>/dev/null || true
initctl start unity8 2>/dev/null || true
initctl emit --no-wait xsession SESSION=ubuntu-touch
echo "STAGE2_SERVICES_DONE"

# Power button / display management + ALSA Speaker Audio
killall -9 repowerd 2>/dev/null || true
/usr/sbin/repowerd >/tmp/repowerd.log 2>&1 </dev/null &
/bin/sh /usr/local/bin/enable_speaker.sh >/tmp/speaker_init.log 2>&1 </dev/null &
