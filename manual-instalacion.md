# Manual de instalación y puesta en marcha

## 1. Objetivo

Desplegar dos servidores Ubuntu en AWS: uno ejecuta ProFTPD y el otro MariaDB. ProFTPD autentica usuarios virtuales consultando la tabla `ftpusers` de la base de datos remota `ftpdb`. Los usuarios virtuales no se crean en `/etc/passwd`; se asignan al mismo UID/GID del sistema (`2001`).

## 2. Topología y direccionamiento

| Servidor | Servicio | IP privada | IP pública observada |
|---|---|---:|---:|
| FTP-Server | ProFTPD | `172.16.8.20` | IP pública/Elastic IP asignada al desplegar |
| MariaDB-Server | MariaDB | `172.16.10.74` | No necesaria para el tráfico entre servidores |

Región AWS utilizada: `us-east-1`. Ambas instancias deben estar en la misma VPC. No se incluyen IDs de VPC ni direcciones públicas de las máquinas en este manual.

Las IP públicas de EC2 pueden cambiar al detenerlas e iniciarlas. Para un despliegue estable se recomienda asignar una Elastic IP al servidor FTP. Si se utiliza una IP dinámica, actualizar `MasqueradeAddress` y la dirección del cliente después de cada cambio.

## 3. Grupos de seguridad de AWS

### FTP-SG (instancia FTP)

- TCP 22: solo la IP pública de administración (My IP).
- TCP 21: clientes FTP/FTPS.
- TCP 49152-65534: rango pasivo desde los clientes.
- ICMP Echo Request desde MYSQL-SG: utilizado para las pruebas de conectividad entre servidores.

### MYSQL-SG (instancia MariaDB)

- TCP 22: solo la IP pública de administración (My IP).
- TCP 3306: origen `FTP-SG`, no abrir a todo Internet.

Ambas instancias deben estar en la misma VPC. Las reglas de salida se dejaron con los valores predeterminados.

## 4. Fase MariaDB (172.16.10.74)

### 4.1 Instalación

```bash
sudo apt update
sudo apt install -y mariadb-server mariadb-client
sudo systemctl enable --now mariadb
sudo systemctl status mariadb --no-pager
```

### 4.2 Escucha remota

Editar:

```bash
sudo nano /etc/mysql/mariadb.conf.d/50-server.cnf
```

En la sección `[mysqld]`, establecer la dirección privada de esta máquina:

```ini
bind-address = 172.16.10.74
```

Reiniciar y comprobar:

```bash
sudo systemctl restart mariadb
sudo ss -tlnp | grep 3306
```

Debe escuchar en `172.16.10.74:3306`, no solo en `127.0.0.1:3306`.

### 4.3 Base de datos, tabla y usuario remoto

Copiar `database/ftpdb.sql` al servidor o ejecutar sus instrucciones desde la consola `sudo mariadb`. Antes de ejecutarlo, sustituir `CAMBIAR_POR_UNA_CLAVE_LARGA` por una contraseña propia. La misma contraseña se configura después en `/etc/proftpd/sql.conf` del servidor FTP. No incluir la contraseña real en Git.

La cuenta queda definida como `'proftpd'@'172.16.8.20'` y recibe únicamente `SELECT` y `UPDATE` sobre `ftpdb.ftpusers`.

Comprobaciones:

```sql
SHOW TABLES FROM ftpdb;
SHOW GRANTS FOR 'proftpd'@'172.16.8.20';
```

### 4.4 Cortafuegos local de MariaDB

En el escenario implementado UFW está activo y se permitió SSH y el puerto MySQL solo desde FTP:

```bash
sudo ufw allow 22/tcp
sudo ufw allow from 172.16.8.20 to any port 3306 proto tcp
sudo ufw status
```

Además, `MYSQL-SG` debe permitir TCP 3306 desde `FTP-SG`. No abrir el puerto 3306 a `0.0.0.0/0`.

## 5. Fase FTP (172.16.8.20)

### 5.1 Comprobar conectividad y acceso a MariaDB

Desde FTP-Server:

```bash
ping -c 3 172.16.10.74
sudo apt update
sudo apt install -y mariadb-client
mysql --skip-ssl -h 172.16.10.74 -u proftpd -p ftpdb -e 'SHOW TABLES;'
```

En este escenario se utilizó `--skip-ssl` porque el cliente MariaDB intentaba exigir TLS y el servidor no tenía TLS para el enlace SQL configurado. La comunicación SQL entre ambas máquinas queda sin cifrar; se mantiene en la red privada de la VPC y se restringe por grupos de seguridad/UFW. Como mejora, puede configurarse TLS para el enlace MariaDB.

### 5.2 Instalar ProFTPD y módulos

```bash
sudo apt update
sudo apt install -y proftpd-basic proftpd-mod-mysql proftpd-mod-crypto openssl
```

Durante la instalación, seleccionar modo `standalone` si se solicita.

En `/etc/proftpd/modules.conf`, comprobar que estén activas (sin `#`) las líneas:

```apache
LoadModule mod_sql.c
LoadModule mod_sql_mysql.c
LoadModule mod_tls.c
```

Comprobar:

```bash
sudo proftpd -vv | grep -E 'mod_sql|mod_tls'
```

### 5.3 Usuario y grupo del sistema

```bash
sudo groupadd -g 2001 ftpgroup
sudo useradd -u 2001 -g 2001 -d /srv/ftp -s /usr/sbin/nologin -M ftpuser
sudo mkdir -p /srv/ftp
sudo chown ftpuser:ftpgroup /srv/ftp
```

Si los objetos ya existen, no repetir `groupadd`/`useradd`; comprobar con `id ftpuser` y `ls -ld /srv/ftp`.

### 5.4 Configuración principal

Guardar una copia del original:

```bash
sudo cp /etc/proftpd/proftpd.conf /etc/proftpd/proftpd.conf.orig
```

Copiar `config/proftpd.conf` a `/etc/proftpd/proftpd.conf`. Revisar especialmente:

- `MasqueradeAddress`: debe contener la IP pública actual del servidor FTP.
- `PassivePorts`: debe coincidir con las reglas de `FTP-SG`.
- El bloque TLS usa las rutas de certificado generadas en el paso 5.6.

La directiva `CreateHome on 755 dirmode 755 NoRootPrivs` se utilizó para que la creación del directorio de cada usuario virtual funcione con el usuario de servicio `ftpuser`.

### 5.5 Configuración SQL

Copiar `config/sql.conf.example` a `/etc/proftpd/sql.conf`:

```bash
sudo cp config/sql.conf.example /etc/proftpd/sql.conf
sudo nano /etc/proftpd/sql.conf
```

Sustituir `CAMBIAR_POR_LA_CLAVE_DE_BD`/el marcador por la contraseña real del usuario MariaDB `proftpd`. Proteger el archivo:

```bash
sudo chown root:root /etc/proftpd/sql.conf
sudo chmod 600 /etc/proftpd/sql.conf
```

La configuración utiliza `SQLAuthTypes Crypt`, `SQLUserInfo` para mapear la tabla y `SQLUserWhereClause "enabled = 1"` para permitir bloquear usuarios sin eliminarlos.

### 5.6 Certificado autofirmado y permisos para FTPS

Generar una clave y un certificado directamente en el servidor FTP:

```bash
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout /etc/ssl/private/proftpd.key \
  -out /etc/ssl/certs/proftpd.crt \
  -subj "/CN=FTP-Server"
```

En esta instalación, ProFTPD se ejecuta como `ftpuser`; por eso se instaló una copia de la clave con lectura para el grupo `ftpgroup`, sin hacerla pública:

```bash
sudo install -d -o root -g ftpgroup -m 750 /etc/proftpd/tls
sudo install -o root -g ftpgroup -m 640 /etc/ssl/private/proftpd.key /etc/proftpd/tls/proftpd.key
sudo install -o root -g root -m 644 /etc/ssl/certs/proftpd.crt /etc/proftpd/tls/proftpd.crt
```

El bloque `<IfModule mod_tls.c>` de `config/proftpd.conf` activa FTPS explícito, TLS 1.2/1.3 y `TLSRequired on`. `TLSOptions NoSessionReuseRequired` se añadió para que FileZilla pudiera abrir el canal de datos; esta opción relaja el requisito de reutilización de sesión TLS.

El certificado es autofirmado, así que el cliente debe validar/aceptar la excepción de certificado según la política del aula.

### 5.7 Puertos locales y reinicio

En esta instalación, UFW de FTP estaba inactivo; las reglas de entrada se gestionan mediante `FTP-SG` en AWS. `FTP-SG` debe permitir TCP 21 y TCP 49152-65534 desde los clientes. Si se activa UFW, primero permitir SSH y esos puertos y después habilitarlo.

Comprobar y reiniciar:

```bash
sudo proftpd -t
sudo systemctl restart proftpd
sudo systemctl is-active proftpd
```

El estado esperado es `active`.

## 6. Alta de usuarios virtuales

En FTP-Server, generar un hash compatible con `Crypt` para cada contraseña:

```bash
openssl passwd -1 'CONTRASEÑA_DE_ANA'
openssl passwd -1 'CONTRASEÑA_DE_LUIS'
```

Copiar cada hash completo en la tabla MariaDB:

```sql
USE ftpdb;
INSERT INTO ftpusers (userid, passwd, homedir) VALUES
('ana', 'HASH_MD5_CRYPT_DE_ANA', '/srv/ftp/ana'),
('luis', 'HASH_MD5_CRYPT_DE_LUIS', '/srv/ftp/luis');
```

Comprobar:

```sql
SELECT id, userid, homedir, enabled FROM ftpusers;
```

Los hashes y contraseñas reales no deben incorporarse al repositorio.

## 7. Pruebas realizadas

- `mysql --skip-ssl ... -e 'SHOW TABLES;'` devolvió la tabla `ftpusers`.
- Ana pudo iniciar sesión y Luis se creó como segundo usuario virtual.
- `pwd` devolvió `/`; `cd ..` mantuvo `/`; `cd /etc` no permitió acceder al `/etc` real: se verificó el confinamiento.
- Se subió `prueba.txt` mediante FTP sin TLS durante las pruebas iniciales; el fichero quedó en `/srv/ftp/ana` con UID/GID 2001 (`ftpuser:ftpgroup`).
- La consulta `SELECT userid, login_count, last_login FROM ftpusers;` mostró contadores para Ana y Luis.
- Se deshabilitó Luis con `UPDATE ftpusers SET enabled = 0 WHERE userid = 'luis';` y posteriormente se volvió a habilitar (`enabled = 1`).
- `sudo proftpd -t` terminó con `Syntax check complete` y código 0; `systemctl is-active proftpd` devolvió `active`.
- FileZilla estableció FTPS explícito, negoció TLS 1.3 y listó correctamente el directorio `/`. El log TLS confirmó una conexión de datos TLS 1.3 reanudada. La subida/descarga de un archivo mediante FTPS no se verificó en la sesión documentada.
- `tcpdump` capturó 48 paquetes del tráfico TCP/3306 entre FTP y MariaDB en `/tmp/ftp_bd.pcap`. No se hizo el análisis gráfico de la captura con Wireshark.

## 8. Comprobaciones y resolución de problemas

```bash
# MariaDB: escucha en IP privada
sudo ss -tlnp | grep 3306

# MariaDB: reglas locales
sudo ufw status

# FTP: módulos
sudo proftpd -vv | grep -E 'mod_sql|mod_tls'

# FTP: configuración y servicio
sudo proftpd -t
sudo systemctl status proftpd --no-pager

# Logs
sudo tail -n 40 /var/log/proftpd/proftpd.log
sudo tail -n 40 /var/log/proftpd/sql.log
sudo tail -n 40 /var/log/proftpd/tls.log
```

Durante la práctica apareció un aviso de `mod_ctrls` sobre el socket local `/run/proftpd.sock`; no impidió que `proftpd -t` terminara con código 0 ni que el servicio quedara `active`.

## 9. Captura de tráfico

En MariaDB-Server:

```bash
sudo tcpdump -i any -n -w /tmp/ftp_bd.pcap 'port 3306 and host 172.16.8.20'
```

Se capturaron 48 paquetes y 0 descartados. El fichero `.pcap` no se incluye en el repositorio para evitar publicar tráfico potencialmente sensible. El análisis gráfico con Wireshark no se realizó.

## 10. Consideraciones de seguridad

- No exponer TCP 3306 a Internet. Limitarlo al grupo `FTP-SG` y a la IP privada FTP en UFW.
- Sustituir inmediatamente todas las contraseñas de ejemplo.
- No subir claves privadas, `.pem`, contraseñas, hashes reales ni capturas de tráfico.
- Las IP públicas EC2 son dinámicas si no se asigna Elastic IP. Actualizar `MasqueradeAddress` si cambia la IP pública de FTP.
- FTPS usa un certificado autofirmado. Para producción, utilizar un certificado de confianza y revisar la política de reutilización de sesión TLS.
- La conexión entre ProFTPD y MariaDB no se configuró con TLS en esta práctica; para producción, proteger también el enlace SQL mediante TLS o una VPN/red privada de confianza.
