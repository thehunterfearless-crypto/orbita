# Cómo publicar Órbita en Google Play

El juego ya está programado. Lo que queda son pasos con **tus** cuentas (nadie más puede hacerlos por ti). Nunca compartas contraseñas ni la llave de firma con nadie, tampoco con Claude.

## 1. Subir el proyecto a GitHub (para que se compile solo)
1. En GitHub crea un repositorio **privado** vacío llamado `orbita`.
2. Dile a Claude en el hilo "ya creé el repo" y él sube el proyecto. Cada vez que se suba un cambio, GitHub compila el juego automáticamente (archivo `.github/workflows/android.yml`).
3. En el repo, ve a **Actions** > la última ejecución > **Artifacts** y descarga `orbita-android-N`. Dentro está `orbita-prueba.apk`: pásalo a tu móvil Android e instálalo para probar (con anuncios de prueba de Google).

## 2. Crear la llave de subida (una sola vez, en tu PC)
Necesitas Java instalado (o Android Studio). En una terminal:
```
keytool -genkeypair -v -keystore orbita-upload.keystore -alias orbita -keyalg RSA -keysize 2048 -validity 10000
```
- Te pedirá una contraseña: **apúntala y guarda el archivo `orbita-upload.keystore` en un sitio seguro con copia de seguridad.** Si la pierdes, Google permite resetearla, pero es un trámite.
- Conviértela a texto para GitHub:
  - Windows (PowerShell): `[Convert]::ToBase64String([IO.File]::ReadAllBytes("orbita-upload.keystore")) | Set-Clipboard`
  - Mac/Linux: `base64 -w0 orbita-upload.keystore` (en Mac: `base64 -i orbita-upload.keystore`)
- En el repo de GitHub: **Settings > Secrets and variables > Actions > New repository secret** y crea tres:
  - `UPLOAD_KEYSTORE_BASE64` = el texto que copiaste
  - `UPLOAD_KEY_ALIAS` = `orbita`
  - `UPLOAD_KEYSTORE_PASSWORD` = tu contraseña
- Desde ese momento, cada compilación también genera `orbita.aab`, el archivo que se sube a Google Play.

## 3. Publicar la política de privacidad
Google exige una URL pública. La más fácil:
1. Abre `docs/index.html`, cambia `[NOMBRE DEL DESARROLLADOR]` y `[TU CORREO DE CONTACTO]` (y sus versiones en inglés).
2. En el repo de GitHub: **Settings > Pages > Source: Deploy from a branch > main / docs**. (GitHub Pages en repos privados requiere plan de pago; si tu repo es privado, alternativa gratis: crea un repo público solo con ese archivo, o pega el texto en Google Sites.)
3. Tu URL quedará tipo `https://TU-USUARIO.github.io/orbita/`.

## 4. Cuenta de AdMob (para ganar dinero con los anuncios)
1. Entra en https://admob.google.com con tu cuenta de Google y regístrate (pide datos de pago e impuestos).
2. **Apps > Añadir app > Android > "¿Está publicada?" No** (la vincularás a Play cuando esté publicada). Nombre: Órbita.
3. Copia el **ID de la app** (formato `ca-app-pub-XXXXXXXX~YYYYYYYY`).
4. Crea dos **bloques de anuncios**: uno **Bonificado** (Revivir) y uno **Intersticial** (Entre partidas). Copia sus IDs (formato `ca-app-pub-XXXXXXXX/ZZZZZZZZ`).
5. **Privacidad y mensajes > RGPD**: crea un mensaje de consentimiento para la app y publícalo (el juego ya muestra ese formulario a usuarios europeos).
6. Pásale a Claude los tres IDs (no son secretos) o ponlos tú en `config/ads.cfg`, sección `[real]`, y cambia `is_real=true`.
7. Cuando la app esté en Play, crea el archivo `app-ads.txt` que AdMob te indique en tu sitio web de desarrollador (opcional pero recomendado).

> Importante: nunca toques tus propios anuncios reales. Para probar en tu móvil usa el APK de prueba.

## 5. Cuenta de desarrollador de Google Play
1. Regístrate en https://play.google.com/console (pago único de 25 USD; verificación de identidad).
2. Las **cuentas personales nuevas** deben hacer una **prueba cerrada con al menos 12 personas durante 14 días seguidos** antes de poder publicar en producción. Ve buscando 12 amigos con Android.

## 6. Crear la app en Play Console
1. **Crear aplicación**: nombre `Órbita: salto espacial`, idioma español, Juego, Gratis.
2. **Contenido de la app**: rellena con lo que hay en `store/ficha-play-store.md` (política de privacidad, anuncios = Sí, ID de publicidad, clasificación de contenido, público objetivo 13+, seguridad de los datos).
3. **Ficha de Play Store principal**: textos de `store/ficha-play-store.md`, icono `store/icon-512.png`, gráfico `store/feature-graphic-1024x500.png`, capturas de `store/screenshots/`.
4. **Pruebas > Prueba cerrada > Crear versión**: acepta **Firma de aplicaciones de Play**, sube `orbita.aab`, añade la lista de testers (sus correos de Gmail) y publícala. Comparte el enlace de prueba con ellos.
5. Tras 14 días con 12+ testers: **Producción > Solicitar acceso** y luego crea la versión de producción con el mismo AAB (o uno más nuevo).

## 7. Actualizaciones
Cada cambio que se sube a GitHub genera un AAB nuevo con un número de versión mayor automáticamente. Lo subes en Play Console como nueva versión.
