# Sipe Sipe Gestión

Plataforma administrativa modular del Gobierno Autónomo Municipal de Sipe Sipe.

La V1 administra configuración pública, alcalde, información institucional, valores y Gaceta Municipal. Es independiente del sistema de Correspondencia y utiliza la base de datos `gestion_sipe`.

## Estructura

- `backend/`: FastAPI, SQLAlchemy, Alembic, autenticación, RBAC y storage.
- `flutter_app/`: panel administrativo Flutter Web.
- `database/`: documentación y scripts auxiliares de PostgreSQL.
- `deploy/`: archivos de despliegue.

## Backend local

### Docker Compose reproducible

Esta configuración crea su propia red, base PostgreSQL y volúmenes locales.
No usa Cloudflare ni la configuración de producción. Las migraciones y el seed
de permisos se aplican automáticamente antes de que el backend quede listo.

```powershell
Copy-Item .env.local.example .env.local
docker compose --env-file .env.local -f docker-compose.yml -f docker-compose.local.yml up -d
```

El backend queda disponible en `http://localhost:8001`. PostgreSQL queda
dentro de Docker y solo es accesible desde los servicios de Compose.
El archivo `.env.local` no contiene secretos. En el primer inicio, el
contenedor genera un JWT local y lo guarda en su volumen privado de runtime.
Después de cambiar dependencias o el `Dockerfile.local`, agregue `--build` al
comando de arranque.

Comprobaciones de desarrollo local:

```powershell
docker compose --env-file .env.local -f docker-compose.yml -f docker-compose.local.yml ps
Invoke-WebRequest http://localhost:8001/health
Invoke-WebRequest http://localhost:8001/health/database
Invoke-WebRequest http://localhost:8001/api/public/site-settings
docker compose --env-file .env.local -f docker-compose.yml -f docker-compose.local.yml exec backend sh -ec '. /run/sipe-gestion/runtime.env; alembic current'
docker compose --env-file .env.local -f docker-compose.yml -f docker-compose.local.yml exec backend env -u JWT_ACCESS_SECRET pytest -q
```

`postgres` y `backend` deben mostrar estado `healthy`. La prueba `pytest -q`
incluye los casos de almacenamiento y media sin tocar los volúmenes locales.
Para detener el entorno sin borrar datos:

```powershell
docker compose --env-file .env.local -f docker-compose.yml -f docker-compose.local.yml down
```

Para eliminar también la base y los archivos locales:

```powershell
docker compose --env-file .env.local -f docker-compose.yml -f docker-compose.local.yml down -v
```

### Flujo heredado

1. Copiar `.env.example` a `.env` y definir `JWT_ACCESS_SECRET`.
2. Levantar PostgreSQL y backend:

```bash
docker compose up --build
```

3. Aplicar migraciones:

```bash
docker compose exec backend alembic upgrade head
```

4. Crear permisos y roles iniciales:

```bash
docker compose exec backend python -m app.scripts.seed
```

5. Crear el primer administrador sin guardar credenciales en el repositorio:

```bash
docker compose exec backend python -m app.scripts.create_admin --username admin --email admin@gamsipesipe.gob.bo
```

El comando solicita la contraseña de forma interactiva. API: `http://localhost:8001/docs`.

## Flutter

```bash
cd flutter_app
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8001
```

Build:

```bash
flutter build web --release --dart-define=API_BASE_URL=/gestion-api
```

## Validación de formularios

Los formularios usan el mismo patrón de validación que Correspondencia:

- `lib/core/util/form/validator_field/`: reglas (`RequiredValid`, `MaxLengthValid`,
  `MinLengthValid`, `EmailValid`, `UrlValid`, `IsoDateValid`, `NumericValid`,
  `PasswordValid`) y el encadenador `Validator`.
- `lib/core/util/form/controllers/`: `ControllerFieldPro` con clave de validación y foco.
- `lib/shared/widgets/form/app_text_field.dart`: campo con reglas, contador de
  longitud y mensajes en línea.

Las reglas se aplican en Configuración del sitio, Alcalde, Institucional, Valores,
Categorías de Gaceta y Documentos de Gaceta.

## Tests

```bash
cd backend
pytest -q

cd ../flutter_app
flutter analyze
flutter test
```

La suite del backend usa una base SQLite en memoria propia: nunca toca la base
real `gestion_sipe` ni el volumen de storage.

## Variables y backup

La configuración está en `.env.example`. Respaldar siempre la base `gestion_sipe` **y** el volumen/directorio configurado en `STORAGE_ROOT`; PostgreSQL no contiene el binario de los PDFs e imágenes.

### `PUBLIC_BASE_URL` (backend)

URL pública por la que se sirve la API. Es la base de las URLs de media que el
sitio público incrusta (`/api/public/media/{id}`).

- En desarrollo: `http://localhost:8001`.
- En producción: **obligatoria**, con `https://` y **sin** `localhost`,
  `127.0.0.1` ni `0.0.0.0`. El backend **falla al arrancar** si no se cumple,
  para no publicar URLs que apunten a la máquina local.

```bash
APP_ENV=production
PUBLIC_BASE_URL=https://api.gamsipesipe.gob.bo
```

### `PUBLIC_GESTION_API_URL` (web pública)

Variable `PUBLIC_*` de Vite/Astro: la URL del backend que consume el sitio
público. Sin ella, la web se construye con los datos de respaldo.

**GitHub Actions** (workflow `Deploy to GitHub Pages`):
*Settings → Secrets and variables → Actions → Variables* → añadir
`PUBLIC_GESTION_API_URL`. También se acepta como *Secret*
(el workflow usa `vars.PUBLIC_GESTION_API_URL || secrets.PUBLIC_GESTION_API_URL`).

**Cloudflare Pages**: *Settings → Environment variables* (producción y
previsualización) → `PUBLIC_GESTION_API_URL`.

El valor no se escribe en el código: siempre llega por variable de entorno.

## Integración con la web pública

| Contenido | Mecanismo | ¿Requiere rebuild del sitio? |
|---|---|---|
| Gaceta | Runtime en el navegador → `/api/public/gaceta` | **No** |
| Alcalde | Runtime → `/api/public/mayor` | **No** |
| Institucional (misión, visión, valores) | Runtime → `/api/public/institutional` | **No** |
| Autoridades / gabinete | Runtime → `/api/public/authorities` | **No** |
| Configuración (meta parcial), contacto | Build-time en el sitio + `site-settings` | Sí |
| Noticias, eventos, trámites, turismo, avisos, galería | Estático en `src/data/*.ts` del website | Sí |

La Gaceta tiene **una sola fuente de verdad**: el bloque del inicio y la
página `/gaceta/` consultan la misma API pública. No existen documentos de
respaldo en el sitio.

## Estrategia de archivos (Media)

- Todo archivo subido vive en el volumen persistente `gestion_storage`
  (`STORAGE_ROOT`), en claves `gaceta/<año>/<id>/<id>.pdf` y
  `media/<año>/<id>/<id>.<ext>`.
- **No se borra ningún binario automáticamente.** Los archivos se dan de baja
  lógicamente (`media.is_active = false`) para conservar la auditoría.
- Al **reemplazar** el PDF de un documento o la foto del alcalde, el archivo
  anterior queda con `is_active = false` y `superseded_at` informado: deja de
  servirse públicamente pero se conserva en disco.
- La baja desde el panel (`DELETE /api/admin/media/{id}`) marca `deleted_at` y
  **rechaza** la operación si el archivo está en uso por un documento de
  Gaceta vigente o por el alcalde vigente (`409`).

## Autoridades / Gabinete

Panel: navegación **Autoridades** (tras Valores). API admin bajo `/api/admin/authorities` y público `GET /api/public/authorities` (activas y publicadas).

Migración: `gestion_0003` (tabla `authorities`).

## Permisos

19 permisos con el patrón `gestion.<recurso>.<acción>`. Todos están en uso por
al menos un endpoint; el test `backend/tests/test_permissions_are_used.py`
falla si algún permiso del seed queda sin uso o si un endpoint usa un permiso
no declarado.

| Permiso | Uso |
|---|---|
| `gestion.settings.read` / `.manage` | Configuración del sitio |
| `gestion.mayor.read` / `.manage` | Alcalde |
| `gestion.institutional.read` / `.manage` | Misión, visión y valores |
| `gestion.authorities.read` / `.manage` | Gabinete / autoridades |
| `gestion.gaceta.read` / `.manage` / `.publish` | Gaceta y categorías |
| `gestion.media.read` / `.upload` / `.manage` | Biblioteca de medios |
| `gestion.users.read` / `.manage` | Usuarios |
| `gestion.roles.read` / `.manage` | Roles y permisos |
| `gestion.roles.assign` | Asignar roles a un usuario |

`ADMIN` tiene los 19. `EDITOR` puede leer y gestionar autoridades y Gaceta
(incluido publicar) y subir media; **no** modifica usuarios ni roles.

## Ajustes públicos, estructura y emisor de Gaceta

El portal consulta los ajustes, las unidades activas y la Gaceta al abrir la página. La API pública conserva `Cache-Control: public, max-age=30`. Una caché intermedia puede tardar hasta 30 segundos en reflejar una edición. Los valores públicos para el nombre oficial y el lema siguen usando las claves `name` y `motto` de Gestión.

La migración `gestion_0004` agrega el catálogo y los campos opcionales de emisor. No importa contenido automáticamente. En instalaciones existentes, la migración concede los permisos de lectura y gestión a ADMIN y EDITOR conservando las asignaciones previas. En instalaciones nuevas, el seed habitual asigna estos permisos al crear los roles.

Para la carga inicial, valide con el municipio los nueve nombres del fixture anterior. Dé de alta en Gestión solo las unidades confirmadas y registre el nombre, el orden y, si existe, la descripción oficial. Busque cada unidad por nombre antes de crearla y edite el registro existente si ya fue cargado. La restricción de nombre único protege contra duplicados en reintentos. Active cada unidad cuando deba aparecer en el portal. Los candidatos del fixture anterior, en su orden original, eran Alcaldía, Concejo Municipal, Secretaría de Gobierno, Secretaría de Hacienda, Secretaría de Obras Públicas, Secretaría de Desarrollo Humano, Secretaría de Desarrollo Económico, Unidad de Comunicación y Unidad de Sistemas e Informática.

Los documentos anteriores conservan el emisor vacío. En ediciones de Gaceta, omitir ambos campos conserva el emisor existente. Envíe `clear_emitter=true` para quitarlo, o un único campo `emitter_unit_id` / `emitter_label` para cambiarlo.
