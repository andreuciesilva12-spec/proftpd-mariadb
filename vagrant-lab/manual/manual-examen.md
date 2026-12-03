# Manual de examen: ProFTPD + MariaDB con Vagrant

## 1. Escenario

Se usan dos máquinas Ubuntu en VirtualBox y el anfitrión como cliente:

| VM | Hostname | IP privada | Servicio |
|---|---|---|---|
| `db` | `db-srv` | `192.168.56.20` | MariaDB, TCP 3306 |
| `ftp` | `ftp-srv` | `192.168.56.10` | ProFTPD, TCP 21 |

La red `private_network` permite que ambas VM se comuniquen y que el anfitrión acceda al FTP.

## 2. Arrancar

En la carpeta `vagrant-lab`:

```bash
vagrant up
vagrant status
```

La provision instala y configura primero MariaDB y después ProFTPD. Acceso a las máquinas:

```bash
vagrant ssh db
vagrant ssh ftp
```

## 3. MariaDB y usuarios virtuales

En `db-srv`, MariaDB escucha en `192.168.56.20`. Se crea la base `ftpdb` y la tabla `ftpusers` con nombre, hash, UID/GID, directorio personal, estado y contador de accesos.

El usuario SQL `proftpd` solo admite conexiones desde `192.168.56.10` y tiene permisos `SELECT` y `UPDATE` sobre `ftpdb.ftpusers`.

Los usuarios `ana` y `luis` se guardan en la tabla, con UID/GID 2001 y contraseñas almacenadas como hash MD5-crypt para `SQLAuthTypes Crypt`. No se crean cuentas Linux para ellos.

Comprobar:

```bash
vagrant ssh db
sudo ss -tlnp | grep 3306
sudo ufw status
sudo mariadb -e "SELECT userid, enabled, login_count, last_login FROM ftpdb.ftpusers;"
```

## 4. ProFTPD y enjaulamiento

En `ftp-srv` se instalan `proftpd-basic`, `proftpd-mod-mysql` y `proftpd-mod-crypto`. Se habilitan `mod_sql`, `mod_sql_mysql` y `mod_tls`.

Los usuarios virtuales utilizan el usuario/grupo común `ftpuser:ftpgroup` (UID/GID 2001). La configuración incluye:

```apache
AuthOrder mod_sql.c mod_auth_unix.c
DefaultRoot ~
CreateHome on 755 dirmode 755
```

`DefaultRoot ~` enjaula cada usuario en el `homedir` indicado en MariaDB. `CreateHome` crea su directorio personal en el primer acceso.

Comprobar que no son usuarios del sistema:

```bash
getent passwd ana
getent passwd luis
```

No debe aparecer ninguna salida. Al conectarse como `ana`, `pwd` muestra `/`; `cd ..` no permite salir de su jaula.

## 5. Acceso anónimo

El bloque `<Anonymous /srv/ftp/anonymous>` configura el alias `anonymous` para la cuenta local `ftp`. Se permite iniciar sesión sin una contraseña del sistema y se deniegan las operaciones de escritura. El directorio es propiedad de `root`, por lo que el acceso es de solo lectura.

En FileZilla, conectar a `192.168.56.10`, puerto `21`, con FTP explícito sobre TLS, usuario `anonymous` y una dirección de correo como contraseña. Debe poder listarse y descargarse `/pub/LEEME.txt`; no debe poder subirse ni borrarse.

## 6. Mensaje de bienvenida

La directiva `DisplayConnect /etc/proftpd/welcome.msg` muestra el contenido de `config/welcome.msg` al conectar. `ServerName` y `ServerIdent` personalizan también la identificación del servicio.

## 7. Modo pasivo y firewall

La configuración utiliza:

```apache
PassivePorts 49152 49200
MasqueradeAddress 192.168.56.10
```

UFW queda activo en las dos máquinas:

- FTP: TCP 21 y TCP 49152-49200 desde `192.168.56.0/24`; TCP 22 para Vagrant.
- MariaDB: TCP 3306 únicamente desde `192.168.56.10`; TCP 22 para Vagrant.

Comprobar:

```bash
vagrant ssh ftp -c 'sudo ufw status numbered'
vagrant ssh db -c 'sudo ufw status numbered'
```

## 8. Modo seguro obligatorio (FTPS)

Se crea un certificado autofirmado y se activa `mod_tls`. La directiva `TLSRequired on` obliga a usar TLS en el canal de control y en el de datos. El cliente debe elegir **Requerir FTP explícito sobre TLS**. FileZilla avisará de que el certificado es autofirmado; aceptar la excepción en este laboratorio.

`TLSOptions NoSessionReuseRequired` facilita la conexión de datos con clientes que no reutilizan la sesión TLS. Se mantiene la exigencia de cifrado, aunque se relaja ese requisito concreto.

## 9. Credenciales locales del laboratorio

| Usuario | Contraseña | Uso |
|---|---|---|
| `ana` | `AnaFTP2026!` | Usuario virtual |
| `luis` | `LuisFTP2026!` | Usuario virtual |
| `proftpd` | `VagrantDB2026!` | Acceso SQL desde FTP |
| `anonymous` | correo cualquiera | Acceso anónimo |

No reutilizar estas contraseñas fuera del laboratorio.

## 10. Pruebas y administración

En FileZilla:

- Protocolo FTP, servidor `192.168.56.10`, puerto `21`.
- Cifrado: requerir FTP explícito sobre TLS.
- Probar `ana`, `luis` y `anonymous`.
- Verificar el mensaje de bienvenida, el modo pasivo, el listado y el confinamiento.

En FTP:

```bash
sudo proftpd -t
sudo systemctl is-active proftpd
sudo tail -n 40 /var/log/proftpd/sql.log
sudo tail -n 40 /var/log/proftpd/tls.log
```

Contador de accesos:

```bash
vagrant ssh db -c 'sudo mariadb -e "SELECT userid, login_count, last_login FROM ftpdb.ftpusers;"'
```

Bloquear y habilitar a Luis:

```sql
UPDATE ftpusers SET enabled = 0 WHERE userid = 'luis';
UPDATE ftpusers SET enabled = 1 WHERE userid = 'luis';
```

Con `enabled = 0`, Luis no puede iniciar sesión; no hace falta reiniciar ProFTPD.

## 11. Diagnóstico rápido

| Problema | Comprobar |
|---|---|
| No conecta al puerto 21 | IP `192.168.56.10`, UFW y estado de ProFTPD |
| Login SQL falla | `/var/log/proftpd/sql.log`, IP/clave SQL, hash y `enabled` |
| No lista en pasivo | `PassivePorts`, reglas UFW y `MasqueradeAddress` |
| TLS falla | módulos, certificado y `/var/log/proftpd/tls.log` |
| No crea el directorio | permisos de `/srv/ftp`, UID/GID 2001 y `CreateHome` |

## 12. Comandos Vagrant

```bash
vagrant status
vagrant ssh ftp
vagrant ssh db
vagrant provision
vagrant halt
vagrant destroy -f
```

`vagrant destroy -f` elimina las VM; `vagrant up` las vuelve a crear desde cero.
