# Notas UdeC

Consulta las **notas en sesión** del portal SMAIX de la Universidad de Cartagena
(`sma.unicartagena.edu.co`), desde una app Android hecha con Flutter o desde la
línea de comandos.

> Uso personal. Consulta únicamente tu propia información y evita automatizar a
> intervalos agresivos: el portal es un sistema institucional.

## Estructura

```text
script_notas/
├── core/                 # Paquete Dart puro: cliente, parser, CLI y sus tests
│   ├── lib/src/          # cliente, parser, modelos, config, presentación, salida
│   ├── bin/notas.dart    # Línea de comandos
│   └── test/fixtures/    # HTML sintético y resultados de referencia
├── app/                  # App Flutter
│   ├── lib/              # controlador, almacén, tema, pantallas y componentes
│   └── test/             # Lógica e interfaz
└── dist/                 # APK de release listo para instalar
```

## App Android

La app muestra la cabecera del estudiante y una tarjeta por materia y grupo con
los cortes 1P–4P, la nota requerida en el cuarto corte para aprobar y la
definitiva acumulada. Los tres primeros cortes pesan 20 % cada uno y el cuarto
pesa 40 %. Inglés muestra su definitiva como única nota en el cuarto corte.
Cuando se publican todos los cortes, la nota requerida se muestra como un guion.
Desliza la lista hacia abajo para actualizar. Desde el engranaje
puedes abrir Configuración y elegir entre Académico, Brutalista, Minimalista y
Neomorfismo. Académico es el estilo inicial. Allí también puedes cambiar la
apariencia, activar las barras de progreso y cerrar sesión.
La apariencia adaptativa sigue el tema del sistema.

La barra inferior da acceso a las notas del periodo, el horario, el histórico,
los comprobantes y el perfil. El perfil incluye el pénsum por semestre con
materias, créditos y estados. La app muestra el PDF del horario del periodo
actual y los PDF de los comprobantes generados. En ambos casos puedes guardar
el PDF original. Cuando el SMA habilita PSE para un comprobante, la app abre el
pago en el navegador. En Histórico puedes elegir un semestre para consultar sus
notas.

La campana muestra cuántos avisos quedan por leer. El historial registra nuevos
cortes y recibos de matrícula con la fecha y hora de detección. Puedes deslizar
cada aviso para borrarlo, vaciar el historial o activar los avisos de Android.

### Requisitos

Flutter estable y el SDK de Android. Comprueba tu instalación con `flutter doctor`.

### Ejecutar con recarga en caliente

```bash
cd app
flutter run
```

Esto ejecuta la versión de depuración, mucho más lenta y pesada que la final: úsala
solo para desarrollar. Con la app abierta, guarda un cambio y pulsa `r` para verlo en menos de un
segundo; `R` reinicia la app y `q` sale. Desde VS Code, con la extensión de
Flutter, la recarga ocurre sola al guardar.

### Compilar e instalar el APK

```bash
cd app
flutter build apk --release --target-platform android-arm64
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

El APK de producción requiere `android/key.properties` con `storeFile`
(ruta relativa a `android/`), `storePassword`, `keyAlias` y `keyPassword`.
Guarda una copia privada del almacén de claves y su contraseña para poder
publicar actualizaciones con la misma firma. Para compartir, compila sin
`--target-platform` y obtendrás un APK para más dispositivos.

Descarga el APK de Android en
[GitHub Releases](https://github.com/luisq-dev/notas_udec/releases).

El workflow **Compilar APK** genera un APK de depuración para pruebas.

### Actualizar desde la app

Al abrir la app de producción, se consulta la última Release pública de GitHub.
Si hay una versión compatible más reciente, aparece el aviso
**Actualización disponible** dentro de la app.

Para publicar una actualización, incrementa la versión y el número de
compilación en `app/pubspec.yaml`. Firma el APK con la misma clave que usaste
para la versión anterior, adjúntalo a la Release como
`Notas-UdeC-X.Y.Z.apk` y publica la etiqueta `vX.Y.Z` como la última versión
estable. La app verifica el SHA-256 que GitHub incluye en los metadatos del
archivo antes de abrir el instalador de Android. Android puede pedir
autorización para instalar.

**Migración desde 2.3.0 o anterior.** A partir de 2.3.1 se usa una firma de
producción nueva. Si ya tienes la 2.3.1 oficial de GitHub, puedes actualizar
encima y conservar tus datos.
Para migrar desde una versión con la firma anterior, descarga el APK de la
Release antes de desinstalar la app anterior. Después instala el APK e inicia sesión
de nuevo. Al desinstalar se eliminan los datos guardados en la app.

### Qué guarda

- Con **Recordar código y contraseña** marcado (por defecto), los guarda tras un
  acceso correcto y la app entra sola al abrirse, sin mostrar el formulario.
- El botón atrás cierra la app sin perder la sesión guardada. **Cerrar sesión**,
  en Configuración, vuelve al
  formulario; para cambiar de cuenta, desmarca además la casilla.
- **La contraseña queda cifrada** en el almacén seguro de Android
  (`flutter_secure_storage`). El código y el tema van en las preferencias.
- El formulario admite el autorrelleno de Android: tu gestor de contraseñas puede
  rellenarlo y, tras un acceso correcto, ofrece guardar lo que escribiste.
- La contraseña guardada por la app nunca aparece en el campo, así que no se puede leer con
  **Mostrar lo que escribo**.
- Desmarcar la casilla borra el código y la contraseña de inmediato. Si el portal
  rechaza la contraseña, se borra para no reintentarla y evitar un bloqueo.
- Las copias de seguridad de Android están desactivadas para esta app.

## Línea de comandos

```bash
cd core
dart pub get

# Con la sesión del navegador (.env con SMAIX_COOKIE; ver .env.example)
dart run bin/notas.dart --env-file ../.env

# Iniciando sesión: pide la contraseña sin mostrarla
dart run bin/notas.dart --login --usuario TU_CODIGO

# Exportar a JSON (permisos 0600)
dart run bin/notas.dart --login --json salida/notas.json

# Analizar un HTML guardado, sin red
dart run bin/notas.dart --desde-html debug.html
```

Para obtener un ejecutable: `dart compile exe bin/notas.dart -o notas`.
Todas las opciones están en `dart run bin/notas.dart --help`.

Sin `--env-file`, el `.env` se busca en la carpeta desde la que ejecutas el comando.

## Cómo funciona

El inicio de sesión hace `GET` a la raíz del portal para recibir las cookies del
WAF, `POST` a `servlet/Adm/ValidLogin` con `codcia`, `codprs`, `pswprs` y
`logout=In`, y `GET` al cuadro de notas para confirmar la sesión.

El rechazo de credenciales se detecta con la variable `pasmsg` del login
(`passFail` o `userNot`). Los textos "Su clave es incorrecta!!" y "Usuario no
válido!!" no sirven para esto: vienen siempre en el HTML, ocultos.

El parser usa los atributos `name` de las etiquetas de `#GridTable` (por ejemplo
`label_codmat` o `label_defnts`), no las posiciones. Se conservan las filas con
notas distintas de una misma materia y se omiten las copias redondeadas.

## Tests

```bash
(cd core && dart test)
(cd app && flutter test)
```

Los resultados de referencia de `core/test/fixtures/` se generaron con la versión
anterior en Python, para garantizar que la migración produjera la misma salida.

## Problemas comunes

| Síntoma | Solución |
| --- | --- |
| `No pubspec.yaml file found` | Ejecuta el comando dentro de `app/` o `core/`. |
| `Gradle build daemon disappeared` | Falta memoria. Cierra otras compilaciones y programas pesados; no ejecutes dos compilaciones a la vez. |
| `El portal no aceptó el inicio de sesión` | Verifica tus datos en el navegador. Con captcha o doble factor, el POST directo dejará de funcionar. |
| `El portal respondió con una página distinta` | El portal cambió. Ejecuta la CLI con `--guardar-html debug.html` y revisa el HTML. |
| Error de certificado TLS | El certificado del portal cambió. En la CLI, `--insecure` solo como último recurso. |

## Seguridad

- No subas `.env`, `cookies.json` ni los JSON de salida: `.gitignore` los excluye.
- No compartas tu `JSESSIONID`: quien lo tenga puede ver tu información mientras la
  sesión siga viva.
- Evita `--password` en la línea de comandos: queda en el historial del shell.
