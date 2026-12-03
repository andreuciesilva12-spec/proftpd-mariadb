# ProFTPD + MariaDB

Repositorio de la práctica de Servicios en Red: servidor FTP ProFTPD con autenticación de usuarios virtuales almacenados en MariaDB en una segunda máquina.

## Laboratorio local con Vagrant (preparación de examen)

Para reproducir la práctica sin AWS se incluye [`vagrant-lab/`](vagrant-lab/), con un `Vagrantfile` de dos máquinas Ubuntu, scripts de provision, configuración de ProFTPD, esquema MariaDB y manual de pruebas.

Desde la carpeta `vagrant-lab`:

```bash
vagrant up
```

- FTP-Server: `192.168.56.10`.
- MariaDB-Server: `192.168.56.20`.
- FTP/FTPS: TCP 21; modo pasivo TCP 49152-49200.
- El laboratorio incorpora acceso anónimo de solo lectura, usuarios virtuales en MariaDB, enjaulamiento, firewall UFW, mensaje de bienvenida y FTPS explícito obligatorio.

Consulta [`vagrant-lab/README.md`](vagrant-lab/README.md) y [`vagrant-lab/manual/manual-examen.md`](vagrant-lab/manual/manual-examen.md) para arrancar y probar el escenario.

## Escenario AWS de la práctica anterior

El repositorio también conserva el manual original del despliegue con dos instancias Ubuntu en AWS: `FTP-Server` con IP privada `172.16.8.20` y `MariaDB-Server` con IP privada `172.16.10.74`. Ambas máquinas deben pertenecer a la misma VPC. Las IP públicas de EC2 pueden cambiar al detener e iniciar las instancias.

Documentación y plantillas de esa versión:

- [`manual-instalacion.md`](manual-instalacion.md)
- [`proftpd.conf`](proftpd.conf)
- [`sql.conf.example`](sql.conf.example)
- [`modules.conf.fragment`](modules.conf.fragment)
- [`ftpdb.sql`](ftpdb.sql)

## Seguridad

En los despliegues reales no subas archivos `.pem`, claves privadas, certificados privados, contraseñas reales, hashes reales ni capturas `.pcap`. En `vagrant-lab` se publican credenciales de laboratorio explícitamente para que la práctica local se pueda reproducir; no deben reutilizarse fuera de Vagrant.
