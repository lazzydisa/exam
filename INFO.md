# краткое описание настройки стенда

### ISP:
1. меняем хостнейм
2. в файле `/etc/sysconfig/network` тоже меняем хостнейм (через редактор)
3. настройка интерфейсов (просто редачим уже существующий и копируем в другие)
4. включаем форвардинг в файле `/etc/net/sysctl.conf`
5. скачаиваем `iptables` и `tzdata`
6. настройка для iptables:
```sh
iptables -t nat -A POSTROUTING -s <ip для порта на роутеры (2 команды)> -o <порт в интернет> -j MASQUERADE
# сохраняем и включаем
iptables-save >> /etc/sysconfig/iptables
systemctl enable --now iptables
```
7. настройка времени: 
```sh
timedatectl set-timezone Europe/Moscow
```

### HQ-RTR и BR-RTR:
1.  настройка имени устройства (hostname <name>; ip domain-name <domain>)
2.  настройка интерфейсов (interface <name> -> ip address <ip/mask>)
3.  настройка порта (interface <name> -> )
4.  настройка интернета (настройка интерфейса на ISP:
      interface <name> -> ip address <ip/mask>;
      ip route 0.0.0.0/0 <ip/mask>;
      port <name>)
5.  создание локальной учетной записи (username <name> -> password, role)
6.  создание ip туннеля (interface <tunnel name> -> ip address, ip tunnel)
