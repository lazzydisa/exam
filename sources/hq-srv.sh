# настройка имени устройства
hostnamectl set-hostname HQ-SRV
exec $SHELL

# данные строки можно добавить в файл, используя любой удобный редактор
cat > /etc/sysconfig/network << EOF
NETWORK=yes
CONFMETHOD=etcnet
HOSTNAME=hq-srv
RESOLV_MODS=yes
EOF

# настройка порта на роутер
cat > /etc/net/ifaces/ens18/options << EOF
BOOTPROTO=static
TYPE=eth
DISABLED=no
SYSTEMD_CONTROLLED=no
EOF

echo "192.168.100.2/27" > /etc/net/ifaces/ens18/ipv4address
echo "default via 192.168.100.1" > /etc/net/ifaces/ens18/ipv4route
echo "nameserver 8.8.8.8" > /etc/net/ifaces/ens18/resolv.conf

systemctl restart network

# создание локальной учетной записи
useradd sshuser -u 2026
passwd sshuser      # требует ручного ввода пароля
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

# настройка DNS (через dnsmasq)
apt-get update
apt-get install -y dnsmasq
cat > /etc/dnsmasq.conf << EOF
no-hosts
server=77.88.8.8
cache-size=1000
all-servers
no-negcache
interface=*

host-record=hq-rtr,192.168.100.1
host-record=hq-rtr,192.168.200.1
host-record=hq-rtr,192.168.99.1
host-record=hq-srv,192.168.100.2
host-record=hq-cli,192.168.200.2

address=/br-rtr/192.168.0.1
address=/br-srv/192.168.0.2
EOF

systemctl enable --now dnsmasq

# настройка часового пояса
apt-get update
apt-get install -y tzdata
timedatectl set-timezone Europe/Moscow
