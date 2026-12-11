# Arranque Docker TecNM

## Contrato

- Un Compose con `backend` y `nginx` (sin servicio de BD); proyecto predeterminado `tecnm-library`.
- Frontend Vue compilado con Node dentro de Docker y servido con Nginx HTTPS. `/api` se reenvía al backend.
- Backend .NET 10 compilado en Docker, runtime separado y HTTPS.
- PostgreSQL es **nativo en el host** (local del desarrollador o Debian 13 del servidor), nunca un contenedor: el backend se conecta por `host.docker.internal:${POSTGRES_PORT:-5432}` con `extra_hosts: host-gateway` en Linux.
- BD, usuario y contraseña se definen en `.env` del servidor (`POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`); en producción TecNM: BD `tecnm_library`.
- Puerto frontend 6050 publicado en el host; backend 6060 solo expuesto en la red de Compose. Configurables por `.env`.
- Certificado autofirmado y contraseña PostgreSQL generados fuera de Git.
- Instalación en servidor Debian 13 con PostgreSQL 19 nativo: `scripts/install-debian13-native.sh` (menú: completo, solo BD, verificar, salir). Libera los puertos 6050/6060 detenidos procesos ajenos antes de levantar la aplicación.

## Inicialización SQL

- Requerir archivo regular `database.sql` en raíz antes de construir o arrancar servicios.
- Los instaladores lo cargan con `psql` nativo contra la BD del host **solo si la BD está vacía** (sin tablas en `public`).
- Archivo con solo comentarios es válido; no crea tablas de aplicación.
- No usar `EnsureCreated` ni migraciones automáticas de EF Core.
- BD existente: conservar datos y esquema; aplicar solo los scripts idempotentes (`seed-required.sql`, auditoría, editorial/edición). Editar el archivo no migra una base existente.
- El equipo de cada microservicio rellena el SQL o adapta el mecanismo. Ver [guía de setup](../docs/setup.md).

## Script

`bash scripts/setup-dev.sh [--frontend-port N] [--backend-port N] [--project-name tecnm-nombre] [--check-ports]`.

- Requiere Docker Compose, Python 3 y OpenSSL; valida herramientas, daemon, nombre y puertos distintos entre 1 y 65535.
- Verifica puertos IPv4/IPv6; permite reutilizar los de sus propios contenedores.
- Puerto ocupado: avisa y propone alternativa. En terminal permite elegir; sin terminal termina con código 2. No mata procesos ni cambia puertos silenciosamente.
- `--check-ports`: solo comprueba puertos, sin escribir configuración ni cambiar contenedores.
- Preserva contraseña existente y ajustes ajenos en `.env`.
- Construye, repite comprobación de puertos e inicia servicios por healthchecks.
- Error Docker: muestra aviso y comando de logs; conserva volumen. No reintenta SQL ni repara inicializaciones parciales.

## Aceptación

1. Arranque con SQL de comentarios: tres servicios saludables, página pública y health check disponible.
2. SQL de un microservicio se carga en un volumen nuevo sin exigir tablas institucionales.
3. Reiniciar conserva datos; cambiar SQL no lo ejecuta de nuevo.
4. SQL ausente o directorio: fallo claro antes de crear configuración o contenedores.
5. Conservar comprobaciones de puertos y aislamiento de PostgreSQL.
