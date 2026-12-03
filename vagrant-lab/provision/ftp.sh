#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

FTP_IP="192.168.56.10"
DB_IP="192.168.56.20"
DB_NAME="ftpdb"
DB_USER="proftpd"
DB_PASSWORD="VagrantDB2026!"

apt-get update
echo 'proftpd-basic shared/proftpd/inetd_or_standalone select standalone' | debconf-set-selections
apt-get install -y proftpd-basic proftpd-mod-mysql proftpd-mod-crypto mariadb-client openssl ufw netcat-openbsd

# Usuario y grupo del sistema compartidos por los usuarios virtuales.
getent group ftpgroup >/dev/null || groupadd --gid 2001 ftpgroup
if ! id ftpuser >/dev/null 2>&1; then
  useradd --uid 2001 --gid ftpgroup --home-dir /srv/ftp --shell /usr/sbin/nologin --no-create-home ftpuser
fi
mkdir -p /srv/ftp
chown ftpuser:ftpgroup /srv/ftp
chmod 755 /srv/ftp

# Cuenta local para el acceso anónimo.
getent group ftp >/dev/null || groupadd --system ftp
if ! id ftp >/dev/null 2>&1; then
  useradd --system --gid ftp --home-dir /srv/ftp/anonymous --shell /usr/sbin/nologin ftp
fi
mkdir -p /srv/ftp/anonymous/pub
chown root:root /srv/ftp/anonymous /srv/ftp/anonymous/pub
chmod 755 /srv/ftp/anonymous /srv/ftp/anonymous/pub
printf 'Contenido publico de prueba\n' > /srv/ftp/anonymous/pub/LEEME.txt
chmod 644 /srv/ftp/anonymous/pub/LEEME.txt

# Activa los módulos necesarios.
MODULES_FILE="/etc/proftpd/modules.conf"
touch "${MODULES_FILE}"
ensure_module() {
  local module="$1"
  if grep -Eq "^[[:space:]]*LoadModule[[:space:]]+${module}([[:space:]]|$)" "${MODULES_FILE}"; then
    return
  fi
  if grep -Eq "^[[:space:]]*#[[:space:]]*LoadModule[[:space:]]+${module}([[:space:]]|$)" "${MODULES_FILE}"; then
    sed -i -E "s/^[[:space:]]*#[[:space:]]*(LoadModule[[:space:]]+${module})/\\1/" "${MODULES_FILE}"
  else
    printf 'LoadModule %s\n' "${module}" >> "${MODULES_FILE}"
  fi
}
ensure_module mod_sql.c
ensure_module mod_sql_mysql.c
ensure_module mod_tls.c

# Espera a que MariaDB esté accesible en la red privada.
for attempt in $(seq 1 60); do
  if nc -z -w 2 "${DB_IP}" 3306; then
    break
  fi
  if [ "${attempt}" -eq 60 ]; then
    echo "No se pudo contactar con MariaDB en ${DB_IP}:3306" >&2
    exit 1
  fi
  sleep 2
done

for attempt in $(seq 1 30); do
  if MYSQL_PWD="${DB_PASSWORD}" mariadb --connect-timeout=2 -h "${DB_IP}" -u "${DB_USER}" "${DB_NAME}" -e 'SELECT 1' >/dev/null 2>&1; then
    break
  fi
  if [ "${attempt}" -eq 30 ]; then
    echo "ProFTPD no puede autenticarse contra MariaDB." >&2
    exit 1
  fi
  sleep 2
done

# El fichero real contiene la contraseña y solo root puede leerlo.
cat > /etc/proftpd/sql.conf <<EOF
<IfModule mod_sql.c>
    SQLEngine on
    SQLBackend mysql
    SQLAuthenticate users
    SQLAuthTypes Crypt
    SQLConnectInfo ${DB_NAME}@${DB_IP}:3306 ${DB_USER} ${DB_PASSWORD}
    SQLUserInfo ftpusers userid passwd uid gid homedir shell
    SQLUserWhereClause "enabled = 1"
    SQLMinID 1000
    SQLLogFile /var/log/proftpd/sql.log
    SQLNamedQuery updatecount UPDATE "login_count = login_count + 1, last_login = NOW() WHERE userid = '%u'" ftpusers
    SQLLog PASS updatecount
</IfModule>
EOF
chown root:root /etc/proftpd/sql.conf
chmod 600 /etc/proftpd/sql.conf

# Certificado autofirmado para FTPS explícito obligatorio.
install -d -o root -g ftpgroup -m 750 /etc/proftpd/tls
openssl req -x509 -nodes -days 3650 -newkey rsa:2048 \
  -keyout /etc/proftpd/tls/proftpd.key \
  -out /etc/proftpd/tls/proftpd.crt \
  -subj "/CN=ftp-srv"
chown root:ftpgroup /etc/proftpd/tls/proftpd.key
chmod 640 /etc/proftpd/tls/proftpd.key
chown root:root /etc/proftpd/tls/proftpd.crt
chmod 644 /etc/proftpd/tls/proftpd.crt

install -o root -g root -m 644 /vagrant/config/welcome.msg /etc/proftpd/welcome.msg
install -o root -g root -m 644 /vagrant/config/proftpd.conf /etc/proftpd/proftpd.conf

# Firewall: puerto de control y rango pasivo desde la red host-only.
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow from 192.168.56.0/24 to any port 21 proto tcp
ufw allow from 192.168.56.0/24 to any port 49152:49200 proto tcp
ufw --force enable

proftpd -t
systemctl enable --now proftpd
systemctl restart proftpd

printf '\nProFTPD preparado en %s.\n' "${FTP_IP}"
systemctl is-active proftpd
ufw status
