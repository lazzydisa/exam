# настраиваем имя устройства
hostnamectl set-hostname ISP
exec $SHELL

# данные строки можно добавить в файл, используя любой удобный редактор
cat > /etc/sysconfig/network << EOF
NETWORK=yes
CONFMETHOD=etcnet
HOSTNAME=isp
RESOLV_MODS=yes
EOF

# настройка доступа в интернет
#
# (не забудьте подставить имена интерфейсов из своего варианта!
#  для референса взяты имена из локального стенда СИХТ'а)
cat > /etc/net/ifaces/ens18/options << EOF
BOOTPROTO=dhcp
TYPE=eth
DISABLED=no
SYSTEMD_CONTROLLED=no
EOF

# настройка интерфейсов для HQ и BR
mkdir /etc/net/ifaces/ens19
cat > /etc/net/ifaces/ens19/options << EOF
BOOTPROTO=static
TYPE=eth
DISABLED=no
SYSTEMD_CONTROLLED=no
EOF
echo "172.16.1.1/28" > /etc/net/ifaces/ens19/ipv4address

mkdir /etc/net/ifaces/ens20
cat > /etc/net/ifaces/ens20/options << EOF
BOOTPROTO=static
TYPE=eth
DISABLED=no
SYSTEMD_CONTROLLED=no
EOF
echo "172.16.2.1/28" > /etc/net/ifaces/ens20/ipv4address

sed -i "s/net.ipv4.ip_forward = 0/net.ipv4.ip_forward = 1/g" /etc/net/sysctl.conf

systemctl restart network

# установка iptables и tzdata
apt-get update
apt-get install -y iptables tzdata

# настройка iptables
iptables -t nat -A POSTROUTING -s 172.16.1.0/28 -o ens19 -j MASQUERADE
iptables -t nat -A POSTROUTING -s 172.16.2.0/28 -o ens19 -j MASQUERADE

iptables-save >> /etc/sysconfig/iptables
systemctl enable --now iptables

# настройка часового пояса
timedatectl set-timezone Europe/Moscow
