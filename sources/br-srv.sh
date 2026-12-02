# настройка имени устройства
hostnamectl set-hostname BR-SRV
exec $SHELL

# данные строки можно добавить в файл, используя любой удобный редактор
cat > /etc/sysconfig/network << EOF
NETWORK=yes
CONFMETHOD=etcnet
HOSTNAME=br-srv
RESOLV_MODS=yes
EOF

# настройка порта на роутер
cat > /etc/net/ifaces/ens18/options << EOF
BOOTPROTO=static
TYPE=eth
DISABLED=no
SYSTEMD_CONTROLLED=no
EOF

echo "192.168.0.2/28" > /etc/net/ifaces/ens18/ipv4address
echo "default via 192.168.0.1" > /etc/net/ifaces/ens18/ipv4route
echo "nameserver 8.8.8.8" > /etc/net/ifaces/ens18/resolv.conf

systemctl restart network

# создание локальной учетной записи
useradd sshuser -u 2026
passwd sshuser
usermod -aG wheel sshuser
echo "sshuser ALL(ALL:ALL) NOPASSWD: ALL" >> /etc/sudoers

# настройка ssh
cat >> /etc/openssh/sshd_config << EOF
Port 2026
AllowUsers sshuser
MaxAuthTries 2
Banner /etc/openssh/banner
EOF

echo "Authorized Access Only!" > /etc/openssh/banner
systemctl restart sshd

# настройка часового пояса
apt-get update
apt-get install -y tzdata
timedatectl set-timezone Europe/Moscow
