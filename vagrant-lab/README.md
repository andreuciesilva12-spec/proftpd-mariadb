# Práctica de examen: ProFTPD + MariaDB con Vagrant

Laboratorio reproducible con dos máquinas Ubuntu en VirtualBox: una ejecuta ProFTPD y otra MariaDB. El anfitrión se utiliza como cliente FTP/FTPS.

## Requisitos

- Vagrant.
- VirtualBox y su proveedor de Vagrant.
- Conexión a Internet durante el primer `vagrant up` para descargar Ubuntu e instalar paquetes.
- FileZilla en el anfitrión para probar FTP explícito sobre TLS.

## Arranque

Desde esta carpeta:

```bash
vagrant up
```

Vagrant crea primero MariaDB y después ProFTPD. Las direcciones privadas quedan fijadas:

| Máquina | IP | Servicio |
|---|---|---|
| `db` | `192.168.56.20` | MariaDB, TCP 3306 |
| `ftp` | `192.168.56.10` | ProFTPD, TCP 21 y modo pasivo TCP 49152-49200 |

## Requisitos de la práctica

- Acceso anónimo (`anonymous`), de solo lectura.
- Modo pasivo con puertos TCP `49152-49200`.
- UFW activo en ambas máquinas con reglas limitadas a la red privada.
- Mensaje de bienvenida en `/etc/proftpd/welcome.msg`.
- Usuarios virtuales `ana` y `luis` guardados en `ftpdb.ftpusers`.
- `DefaultRoot ~` para enjaular los usuarios virtuales.
- FTPS explícito obligatorio con `TLSRequired on`.

## Credenciales de laboratorio

| Acceso | Usuario | Contraseña |
|---|---|---|
| Usuario virtual | `ana` | `AnaFTP2026!` |
| Usuario virtual | `luis` | `LuisFTP2026!` |
| Usuario SQL | `proftpd` | `VagrantDB2026!` |
| Anónimo | `anonymous` | cualquier correo como contraseña |

Son credenciales de laboratorio local; no reutilizarlas fuera de este entorno. Las contraseñas de Ana y Luis se almacenan en MariaDB como hash MD5-crypt, siguiendo la práctica base.

## Prueba desde el anfitrión

En FileZilla:

- Protocolo: FTP.
- Servidor: `192.168.56.10`.
- Puerto: `21`.
- Cifrado: **Requerir FTP explícito sobre TLS**.
- Usuario: `ana` o `luis`; o `anonymous` para acceso público.

Al ser un certificado autofirmado, FileZilla mostrará una advertencia que se debe aceptar en este laboratorio. Para usuario `ana` o `luis`, la primera conexión crea su directorio personal si todavía no existe. El acceso anónimo es de solo lectura.

## Comprobaciones

```bash
vagrant ssh ftp -c 'sudo proftpd -t && sudo systemctl is-active proftpd'
vagrant ssh ftp -c 'sudo ufw status'
vagrant ssh db -c 'sudo mariadb -e "SELECT userid, enabled, login_count, last_login FROM ftpdb.ftpusers;"'
vagrant ssh ftp -c 'getent passwd ana; getent passwd luis'
```

Para probar que el FTP sin cifrar no se admite, conectar con un cliente FTP normal: el servidor debe exigir TLS. En FileZilla, elegir expresamente FTP explícito sobre TLS.

## Comandos Vagrant

```bash
vagrant status       # estado de las maquinas
vagrant ssh ftp      # entrar en FTP
vagrant ssh db       # entrar en MariaDB
vagrant provision    # repetir la provision
vagrant halt         # apagar las maquinas
vagrant destroy -f   # eliminar las maquinas del laboratorio
```

## Estructura

```text
.
├── Vagrantfile
├── README.md
├── config/
│   ├── proftpd.conf
│   ├── sql.conf.example
│   └── welcome.msg
├── database/
│   └── ftpdb.sql
├── manual/
│   └── manual-examen.md
└── provision/
    ├── db.sh
    └── ftp.sh
```

El detalle de instalación, configuración, pruebas y diagnóstico está en `manual/manual-examen.md`.
