-- Esquema de MariaDB para la autenticacion SQL de ProFTPD.
-- Cambiar la contraseña de ejemplo antes de ejecutar en un entorno real.

CREATE DATABASE IF NOT EXISTS ftpdb CHARACTER SET utf8mb4;
USE ftpdb;

CREATE TABLE IF NOT EXISTS ftpusers (
    id INT AUTO_INCREMENT PRIMARY KEY,
    userid VARCHAR(32) NOT NULL UNIQUE,
    passwd VARCHAR(128) NOT NULL,
    uid INT NOT NULL DEFAULT 2001,
    gid INT NOT NULL DEFAULT 2001,
    homedir VARCHAR(255) NOT NULL,
    shell VARCHAR(32) NOT NULL DEFAULT '/bin/false',
    enabled TINYINT(1) NOT NULL DEFAULT 1,
    login_count INT NOT NULL DEFAULT 0,
    last_login DATETIME NULL
);

-- La cuenta queda limitada a la IP privada del servidor FTP.
CREATE USER IF NOT EXISTS 'proftpd'@'172.16.8.20'
IDENTIFIED BY 'CAMBIAR_POR_UNA_CLAVE_LARGA';

GRANT SELECT, UPDATE ON ftpdb.ftpusers
TO 'proftpd'@'172.16.8.20';

FLUSH PRIVILEGES;
