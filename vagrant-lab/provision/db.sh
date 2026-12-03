#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
DB_IP="192.168.56.20"
FTP_IP="192.168.56.10"
DB_NAME="ftpdb"
DB_USER="proftpd"
DB_PASSWORD="VagrantDB2026!"
apt-get update
apt-get install -y mariadb-server mariadb-client openssl ufw
cat > /etc/mysql/mariadb.conf.d/99-vagrant.cnf <<EOF
[mysqld]
bind-address = ${DB_IP}
EOF
systemctl enable --now mariadb
systemctl restart mariadb
mariadb < /vagrant/database/ftpdb.sql
ANA_HASH="$(openssl passwd -1 'AnaFTP2026!')"
LUIS_HASH="$(openssl passwd -1 'LuisFTP2026!')"
mariadb <<SQL
CREATE USER IF NOT EXISTS '${DB_USER}'@'${FTP_IP}' IDENTIFIED BY '${DB_PASSWORD}';
ALTER USER '${DB_USER}'@'${FTP_IP}' IDENTIFIED BY '${DB_PASSWORD}';
GRANT SELECT, UPDATE ON ${DB_NAME}.ftpusers TO '${DB_USER}'@'${FTP_IP}';
INSERT INTO ${DB_NAME}.ftpusers (userid, passwd, uid, gid, homedir, shell, enabled)
VALUES ('ana', '${ANA_HASH}', 2001, 2001, '/srv/ftp/ana', '/bin/false', 1), ('luis', '${LUIS_HASH}', 2001, 2001, '/srv/ftp/luis', '/bin/false', 1)
ON DUPLICATE KEY UPDATE passwd=VALUES(passwd), uid=VALUES(uid), gid=VALUES(gid), homedir=VALUES(homedir), shell=VALUES(shell), enabled=1;
FLUSH PRIVILEGES;
SQL
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow from "${FTP_IP}" to any port 3306 proto tcp
ufw --force enable
systemctl restart mariadb
mariadb -e "SELECT userid, enabled FROM ${DB_NAME}.ftpusers;"
ufw status
