# ProFTPD + MariaDB en AWS

Práctica de Servicios en Red: servidor FTP ProFTPD con autenticación de usuarios virtuales almacenados en MariaDB en una segunda instancia Ubuntu.

## Escenario utilizado

| Equipo | Función | IP privada | IP pública observada durante la práctica |
|---|---|---:|---:|
| FTP-Server | ProFTPD + mod_sql + mod_tls | `172.16.8.20` | IP pública/Elastic IP asignada al desplegar |
| MariaDB-Server | MariaDB | `172.16.10.74` | No necesaria para las conexiones entre servidores |

Ambas instancias deben pertenecer a la misma VPC. Las IP públicas de EC2 pueden cambiar al detener e iniciar las instancias. La directiva `MasqueradeAddress` debe configurarse con la IP pública actual o, preferiblemente, con una Elastic IP del servidor FTP. Por seguridad, no se publica aquí el ID de la VPC ni la IP pública de MariaDB.

## Qué incluye

- `manual/manual-instalacion.md`: instalación, configuración, pruebas y resolución de problemas.
- `config/proftpd.conf`: configuración principal utilizada, con usuarios virtuales SQL, jaula por directorio, modo pasivo y FTPS explícito obligatorio.
- `config/sql.conf.example`: plantilla de conexión a MariaDB. Hay que sustituir el marcador de contraseña antes de instalarla.
- `config/modules.conf.fragment`: directivas `LoadModule` que deben estar activas en `/etc/proftpd/modules.conf`.
- `database/ftpdb.sql`: creación de la base de datos, tabla y usuario remoto de MariaDB.

## Características verificadas

- Autenticación de los usuarios virtuales `ana` y `luis` consultando MariaDB.
- Creación del directorio personal y confinamiento con `DefaultRoot ~`.
- Subida de un fichero mediante FTP sin TLS durante la fase de pruebas inicial.
- Actualización de `login_count` y `last_login` en MariaDB.
- Deshabilitación y habilitación de un usuario mediante el campo `enabled`.
- Captura del tráfico MySQL con `tcpdump`.
- FTPS explícito: negociación TLS 1.3 y listado del directorio desde FileZilla.

La transferencia de archivos (subida/descarga) mediante FTPS no se documenta como verificada. El análisis gráfico de la captura con Wireshark se omitió; sí se generó una captura `.pcap` con `tcpdump`.

## Seguridad antes de publicar

Este repositorio contiene plantillas, no secretos. **No subas**:

- archivos de claves privadas (`.pem`, `.key`), certificados privados o credenciales reales;
- contraseñas de MariaDB, contraseñas personales ni hashes de usuarios;
- capturas `.pcap` reales: el tráfico SQL puede revelar consultas y datos sensibles.

Usa los marcadores de `sql.conf.example` y `ftpdb.sql` y sustituye los valores únicamente en las máquinas. La clave privada FTPS se genera directamente en el servidor.

## Puesta en marcha

Sigue el documento [`manual/manual-instalacion.md`](manual/manual-instalacion.md). Los comandos están adaptados al direccionamiento usado en esta práctica; si se recrea en otra VPC, cambia las IP privadas y reglas de red en todos los lugares indicados.
