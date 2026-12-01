<div align="center">

# RetroPod

**Idioma:** [English](README.md) | Español

![Capturas de RetroPod](assets/images/hero_readme.webp)

Presentamos "RetroPod": tu experiencia de audio atemporal

Viaja en el tiempo con RetroPod, un reproductor de música diseñado para capturar la esencia nostálgica del icónico iPod Classic. Sumérgete en su clásica rueda táctil (*Click Wheel*) y vuelve a disfrutar tu biblioteca musical con un toque retro.

</div>

**Navegación intuitiva:** Recorre tu biblioteca musical sin esfuerzo usando la rueda táctil virtual. Gira, haz clic y siente la respuesta háptica mientras eliges tus canciones favoritas con la misma comodidad del iPod original.

**Biblioteca de música local:** RetroPod pone en primer plano los archivos de audio almacenados en tu dispositivo. Organiza canciones, álbumes y listas de reproducción como en tu clásico iPod.

**Integración con Spotify App Remote:** Conecta RetroPod directamente a la app oficial de Spotify en Android o iOS para controlar la reproducción (reproducir, pausar, siguiente, anterior y adelantar en la barra de progreso), explorar tus playlists y canciones con Me gusta, e incluso mantener tus listas en memoria local para usar tus canciones ya descargadas en Spotify sin conexión a internet.

**Temas personalizables:** Personaliza la apariencia de RetroPod eligiendo entre carcasa plateada o gris oscuro para adaptarlo a tu estilo.

**Fundas intercambiables:** Cambia el aspecto del dispositivo con múltiples fundas configurables desde ajustes, desde carcasas transparentes hasta diseños con calcomanías.

**Carátulas de álbumes:** Visualiza la portada de cada álbum en la pantalla del reproductor con reflejo estilo iPod clásico.

**Minijuegos integrados:** Tómate un descanso con los clásicos minijuegos de iPod, incluyendo *Brick* y *Music Quiz*, directamente desde la pantalla del dispositivo.

**Fotos y videos:** Explora tus fotos y reproduce videos almacenados en tu dispositivo con los visores integrados.

**Sin distracciones, solo música:** RetroPod conserva la esencia de un reproductor clásico para escuchar tu música sin ruido innecesario.

**Escucha sin internet:** Disfruta tus archivos locales sin depender de conexión a internet, y aprovecha la caché local de listas cuando uses canciones descargadas en Spotify.

Si te gusta este proyecto, apóyalo dejando una estrella en el repositorio.

## Características

- Reproduce audio MP3, WAV, FLAC, M4A, MP4, Ogg, Opus, AAC, AIFF, APE y MOV
- Selección de carpeta personalizada para escanear música (por defecto la carpeta *Music* del dispositivo)
- Múltiples colores de iPod Classic (Plateado y Negro)
- Carcasas y fundas intercambiables (transparentes, con stickers y más)
- Muestra metadatos musicales (carátula del álbum y nombre del artista)
- Avance y retroceso rápido dentro de una canción (manteniendo presionados los botones siguiente o anterior)
- Navegación a canción anterior y siguiente de la lista
- Interfaz fiel al iPod Classic
- Vista *Cover Flow*
- Rueda táctil (*Click Wheel*) con desplazamiento giratorio
- Pantalla *Now Playing* con barra de progreso en vivo
- Listado completo de canciones desde la carpeta seleccionada
- Filtrado y selección por artista, álbum o género
- Diseño adaptable a distintos tamaños de pantalla
- Nivel de batería y estado de carga en la barra superior
- Reproducción en segundo plano con controles en notificaciones
- Reproducción aleatoria (*Shuffle*) y repetición (*Loop*) de una canción o lista completa
- Sonidos de la rueda táctil y vibración al pulsar o girar
- Control de volumen dentro de la app
- Carátula reflectante y pantalla Acerca de (*About*)
- Soporte multilenguaje (más de 197 idiomas)
- Soporte para pantalla táctil y vista dividida (*Split Screen View* de iPod Classic 6ta y 7ma generación)
- Búsqueda de canciones, artistas, playlists y álbumes
- Caché de metadatos para iniciar más rápido
- Creación y almacenamiento de playlists personalizadas locales
- Tutorial de uso integrado
- Calificación de canciones y letras incrustadas en *Now Playing*
- Minijuegos integrados (*Brick* y *Music Quiz*)
- Visor de fotos y reproductor de video desde carpetas personalizadas
- Control de Spotify App Remote con playlists, canciones con Me gusta, caché local para modo sin conexión y pausa automática mutua entre música local y Spotify

### Formatos de audio compatibles

RetroPod importa cada formato cuando puede leer sus metadatos y existe un motor de reproducción compatible según la plataforma:

| Formato        | Extensiones              | Plataformas esperadas                          |
| -------------- | ------------------------ | ---------------------------------------------- |
| MP3            | `.mp3`                   | Android, iOS, Windows, Linux, web              |
| PCM WAV        | `.wav`                   | Android, iOS, Windows, Linux, web              |
| FLAC           | `.flac`                  | Android, iOS, Windows, Linux, navegadores      |
| AAC en MP4     | `.m4a`, `.mp4`           | Android, iOS, Windows, Linux, navegadores      |
| Ogg Vorbis     | `.ogg`                   | Android, Windows, Linux, algunos navegadores   |
| Ogg Opus       | `.opus`                  | Android, Windows, Linux, algunos navegadores   |
| Raw ADTS AAC   | `.aac`                   | Android, iOS, Windows, Linux, según navegador  |
| AIFF / AIFF-C  | `.aif`, `.aiff`, `.aifc` | iOS, Windows, Linux                            |
| Monkey's Audio | `.ape`                   | Windows, Linux                                 |
| QuickTime      | `.mov`                   | iOS, Windows, Linux, según navegador           |

## Enlaces de instalación

<table>
  <tr>
    <th>Plataforma</th>
    <th>Descarga</th>
  </tr>
  <tr>
    <td>Android</td>
    <td>
      <a href="https://github.com/RchrdAriza/RetroPod/releases/latest/download/RetroPod-Android.apk">
        <img alt="Descargar APK" src="https://img.shields.io/static/v1?label=Download&message=Android+.apk&color=2ea44f&style=for-the-badge&logo=Android&logoColor=white&logoSize=auto">
      </a>
    </td>
  </tr>
</table>

## Plugins principales

| Paquete                                                                                       | Uso                                                                                  |
| --------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------ |
| [**audio_metadata_reader**](https://pub.dev/packages/audio_metadata_reader)                   | Lectura de metadatos en archivos de audio locales                                    |
| [**audio_service**](https://pub.dev/packages/audio_service)                                   | Soporte para reproducción de audio en segundo plano                                  |
| [**battery_plus**](https://pub.dev/packages/battery_plus)                                     | Muestra el porcentaje y estado de carga de la batería                                |
| [**cupertino_icons**](https://pub.dev/packages/cupertino_icons)                               | Iconos estilo iOS                                                                    |
| [**device_preview_plus**](https://pub.dev/packages/device_preview_plus)                       | Previsualización en distintos tamaños de dispositivo                                 |
| [**disable_battery_optimization**](https://github.com/adeeteya/Disable-Battery-Optimizations) | Desactivar optimizaciones de batería del sistema para audio en segundo plano         |
| [**file_picker**](https://pub.dev/packages/file_picker)                                       | Selección de carpetas locales de música, fotos y videos                              |
| [**flutter_localizations**](https://pub.dev/packages/flutter_localizations)                   | Localización e idiomas de la interfaz                                                |
| [**flutter_riverpod**](https://pub.dev/packages/flutter_riverpod)                             | Gestión de estado                                                                    |
| [**go_router**](https://pub.dev/packages/go_router)                                           | Navegación entre pantallas                                                           |
| [**hive_ce**](https://pub.dev/packages/hive_ce)                                               | Almacenamiento en caché de metadatos y playlists locales                             |
| [**hive_ce_flutter**](https://pub.dev/packages/hive_ce_flutter)                               | Integración de Hive con Flutter                                                      |
| [**intl**](https://pub.dev/packages/intl)                                                     | Internacionalización y formato de textos                                             |
| [**just_audio**](https://pub.dev/packages/just_audio)                                         | Reproducción de archivos de audio locales                                            |
| [**just_audio_background**](https://pub.dev/packages/just_audio_background)                   | Controles multimedia en notificaciones del sistema                                   |
| [**just_audio_media_kit**](https://pub.dev/packages/just_audio_media_kit)                     | Reproducción de audio en Windows y Linux                                             |
| [**media_kit_libs_linux**](https://pub.dev/packages/media_kit_libs_linux)                     | Librerías multimedia para Linux                                                      |
| [**media_kit_libs_windows_audio**](https://pub.dev/packages/media_kit_libs_windows_audio)     | Librerías multimedia para Windows                                                    |
| [**on_audio_query**](https://github.com/adeeteya/on_audio_query)                              | Consulta de archivos musicales en Android e iOS                                      |
| [**path_provider**](https://pub.dev/packages/path_provider)                                   | Acceso a rutas y directorios de la aplicación                                        |
| [**permission_handler**](https://pub.dev/packages/permission_handler)                         | Solicitud y verificación de permisos de almacenamiento y audio                       |
| [**shared_preferences**](https://pub.dev/packages/shared_preferences)                         | Guardado de ajustes del usuario y caché offline de listas de Spotify                 |
| [**spotify_sdk**](https://pub.dev/packages/spotify_sdk)                                       | Control remoto de la app oficial de Spotify mediante Spotify App Remote              |
| [**tutorial_coach_mark**](https://pub.dev/packages/tutorial_coach_mark)                       | Guía interactiva inicial para nuevos usuarios                                        |
| [**universal_html**](https://pub.dev/packages/universal_html)                                 | Modo pantalla completa en la versión web                                             |
| [**url_launcher**](https://pub.dev/packages/url_launcher)                                     | Apertura de enlaces externos                                                         |
| [**vibration**](https://pub.dev/packages/vibration)                                           | Respuesta háptica al usar la rueda y botones                                         |
| [**vibration_web**](https://pub.dev/packages/vibration_web)                                   | Vibración en la versión web                                                          |
| [**build_runner**](https://pub.dev/packages/build_runner)                                     | Generación de código y adaptadores                                                   |
| [**custom_lint**](https://pub.dev/packages/custom_lint)                                       | Reglas personalizadas de análisis estático                                           |
| [**flutter_lints**](https://pub.dev/packages/flutter_lints)                                   | Reglas recomendadas de estilo Dart/Flutter                                           |
| [**flutter_test**](https://pub.dev/packages/flutter_test)                                     | Pruebas unitarias y de interfaz (*widgets*)                                          |
| [**hive_ce_generator**](https://pub.dev/packages/hive_ce_generator)                           | Generación automática de adaptadores Hive                                            |
| [**riverpod_lint**](https://pub.dev/packages/riverpod_lint)                                   | Reglas de análisis específicas para Riverpod                                         |

### Configuración de Spotify App Remote

Para conectar RetroPod con la aplicación móvil de Spotify en compilaciones de desarrollo o lanzamiento:

1. Crea una aplicación en el [Spotify Developer Dashboard](https://developer.spotify.com/dashboard).
2. Registra el paquete Android `com.rchrdariza.retropod`, la huella SHA-1 del certificado de firma de tu APK y el enlace de retorno (*Redirect URI*) `retropod://spotify-callback`.
3. Marca tanto **Android** como **Web API** en las opciones de la aplicación.
4. Pasa tu *Client ID* al momento de compilar:

```bash
flutter build apk --release --flavor=production --target=lib/main.dart \
  --dart-define=SPOTIFY_CLIENT_ID=tu_spotify_client_id
```

## Compilaciones reproducibles

Las compilaciones de lanzamiento en Android son reproducibles: al ejecutar dos veces

```bash
flutter build apk --release --no-pub --suppress-analytics \
  --flavor=production --target=lib/main.dart
```

se obtienen archivos APK idénticos byte por byte (verificado con `scripts/verify_reproducible_build.sh`). No pases `--obfuscate` ni `--split-debug-info` en compilaciones reproducibles estándar.

## Versiones y etiquetas

Cada lanzamiento debe etiquetarse en el commit que actualiza la versión en `pubspec.yaml` (por ejemplo, etiqueta `1.13.0` en `1.13.0+26`). Las etiquetas se generan desde el flujo de CI (`.github/workflows/build-and-deploy.yaml`).

## Autoría

Autor original: **[Aditya R](https://github.com/adeeteya)**

Mantenido y actualizado por: **[Richard Ariza](https://rchrdariza.dev)**

## Licencia

Las modificaciones y aportes originales de este repositorio se publican bajo la [Licencia MIT](https://github.com/RchrdAriza/RetroPod/blob/master/LICENSE).

Este proyecto es un fork de [ClassiPod](https://github.com/adeeteya/Classipod) (copyright (c) 2025 Aditya R), cuyo código original mantiene la [Licencia BSD-4-Clause](https://github.com/RchrdAriza/RetroPod/blob/master/LICENSE-CLASSIPOD). Consulta [NOTICE](https://github.com/RchrdAriza/RetroPod/blob/master/NOTICE) para más detalles.

## Atribuciones

<a href="https://www.flaticon.com/free-icons/ipod" title="ipod icons">Ipod icons created by Freepik - Flaticon</a>
