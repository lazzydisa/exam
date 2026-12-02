# Инфо
в этом файле представлена общая настройка всех устройств для стенда,
также в репозитории есть скрипты для настройки каждого устройства отдельно
(полезно, чтобы сделать все быстро, нужно уметь использовать `git` ~~+ ssh~~)

### TODO:
  1.  ~~разобраться, как использовать git и ssh на ecorouter (или что-то типа такого)~~
  2.  придумать, как реализовать скрипты для hq-cli
  3.  дописать скрипты для использования с командной строкой
  
### NOTES:
  1.  Информация конкретно в этом файле нужна для референса или тренировки!
      И также я сам в душе не чаю, кто такие ваши au.team.irpo, но название символичное
  2.  Не забудьте расставить тэги vlan'ов в настройках proxmox!
  3.  Не забудьте настроить DHCP на HQ-CLI!

#
#
#
  
# Настройка

### настройка ISP:
```sh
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
```

### настройка HQ-RTR:
```cisco
enable
  conf t
    !
    !   настройка имени устройства
    !
    hostname hq-rtr
    ip domain-name au.team.irpo
    !
    !   настройка интерфейсов
    !
    interface vl100
      ip address 192.168.100.1/27
      exit
    interface vl200
      ip address 192.168.200.1/24
      exit
    interface vl999
      ip address 192.168.99.1/29
      exit
    !
    !   настройка портов (ge0, ge1)
    !
    port ge1
      service-instance ge1/vl100
        encapsulation dot1q 100 exact
        rewrite pop 1
        connect ip interface vl100
        exit
      service-instance ge1/vl200
        encapsulation dot1q 200 exact
        rewrite pop 1
        connect ip interface vl200
        exit
      service-instance ge1/vl999
        encapsulation dot1q 999 exact
        rewrite pop 1
        connect ip interface vl999
        exit
      exit
    !
    !   настройка доступа в интернет
    !
    interface isp
      ip address 172.16.1.2/28
      exit
    ip route 0.0.0.0/0 172.16.1.1
    port ge0
      service-instance ge0/isp
      encapsulation untagged
      connect ip interface isp
      exit
    !
    !   создание локальной учетной записи
    !
    username net_admin
      password P@ssw0rd
      role admin
      exit
    !
    !   создание ip туннеля
    !
    interface tunnel0
      ip address 10.10.10.1/30
      ip tunnel 172.16.1.2 172.16.2.2 mode gre
      exit
    !
    !   динамическая маршрутизация
    !
    router ospf 1
      ospf router-id 10.10.10.1
      passive-interface default
      no passive-interface tunnel0
      network 10.10.10.0/30 area 0
      network 192.168.100.0/27 area 0
      network 192.168.200.0/24 area 0
      network 192.168.99.0/29 area 0
      exit
    interface tunnel0
      ip ospf authentication message-digest
      ip ospf message-digest-key 1 md5 P@ssw0rd
      exit
    !
    !   динамическая трансляция адресов
    !
    interface isp
      ip nat outside
      exit
    interface vl100
      ip nat inside
      exit
    interface vl200
      ip nat inside
      exit
    interface vl999
      ip nat inside
      exit
    ip nat pool VLAN100 192.168.100.1-192.168.100.30
    ip nat pool VLAN200 192.168.200.1-192.168.200.254
    ip nat pool VLAN999 192.168.99.1-192.168.99.6
    ip nat source dynamic inside-to-outside pool VLAN100 overload interface isp
    ip nat source dynamic inside-to-outside pool VLAN200 overload interface isp
    ip nat source dynamic inside-to-outside pool VLAN999 overload interface isp
    !
    !   настройка DHCP для hq-cli
    !
    ip pool VLAN200 192.168.200.2-192.168.200.254
    dhcp-server 1
      pool VLAN200
        mask 24
        gateway 192.168.200.1
        dns 192.168.100.2
        domain-name au-team.irpo
        exit
      exit
    interface vl200
      dhcp-server 1
      exit
    !
    !   настройка часового пояса
    !
    ntp timezone utc+3
    exit
  wr mem
```

### настройка BR-RTR:
```cisco
enable
  conf t
    ! настройка имени устройства
    hostname br-rtr
    ip domain-name au.team.irpo
    ! настройка интерфейса
    interface int1
      ip address 192.168.0.1/28
      exit
    ! настройка портов (ge0, ge1)
    port ge1
      service-instance ge1/vl999
        encapsulation dot1q 999 exact
        rewrite pop 1
        connect ip interface vl999
        exit
      exit
    ! настройка доступа в интернет
    interface isp
      ip address 172.16.2.2/28
      exit
    ip route 0.0.0.0/0 172.16.2.1
    port ge0
      service-instance ge0/isp
      exit
    ! создание локальной учетной записи
    username net_admin
      password P@ssw0rd
      role admin
      exit
    interface tunnel0
      ip address 10.10.10.2/30
      ip tunnel 172.16.1.2 172.16.2.2 mode gre
      exit
    ! динамическая маршрутизация
    router ospf 1
      ospf router-id 10.10.10.2
      passive-interface default
      no passive-interface tunnel0
      network 10.10.10.0/30 area 0
      network 192.168.0.0/28 area 0
      exit
    interface tunnel0
      ip ospf authentication message-digest
      ip ospf message-digest-key 1 md5 P@ssw0rd
      exit
    ! динамическая трансляция адресов
    interface isp
      ip nat outside
      exit
    interface int1
      ip nat inside
      exit
    ip nat pool BR-Net 192.168.0.1-192.168.0.14
    ip nat source dynamic inside-to-outside pool BR-Net overload interface isp
    ! настройка часового пояса
    ntp timezone utc+3
    exit
  wr mem
```

### настройка HQ-SRV:
```sh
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
```

### настройка BR-SRV:
```sh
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
```

Настройка HQ-CLI:
```sh
# пока нечего сказать :/
# просто включите dhcp с использованием NetworkManager (native):
# 1. settings > alt configurator(?) > network > ethernet (wired connections)
# 2. ens18 > advanced > NetworkManager (native) > apply
```
