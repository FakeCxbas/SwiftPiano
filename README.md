<p align="center">
  <img src="docs/images/banner.jpg" alt="SwiftPiano — 88-Key Concert Piano & 3D Synthesizer" width="100%" />
</p>

<h1 align="center">SwiftPiano</h1>

<p align="center">
  Piano de concierto de 88 teclas, sintetizador polifónico y escenario 3D nativo en Godot 4 (GDScript).
</p>

<p align="center">
  <a href="https://github.com/FakeCxbas/SwiftPiano/actions/workflows/ci.yml">
    <img src="https://github.com/FakeCxbas/SwiftPiano/actions/workflows/ci.yml/badge.svg" alt="CI Status" />
  </a>
  <img src="https://img.shields.io/badge/Godot-4.7.2-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.7.2" />
  <img src="https://img.shields.io/badge/Windows-x64%20Portable-0078D6?logo=windows&logoColor=white" alt="Windows x64" />
  <img src="https://img.shields.io/badge/Linux-x86__64-FCC624?logo=linux&logoColor=black" alt="Linux x86_64" />
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-MIT-84CC16.svg" alt="License MIT" />
  </a>
</p>

Incluye muestras estéreo de **Salamander Grand Piano V3** (Yamaha C5) junto con diez instrumentos adicionales. No requiere Python, FluidSynth, plugins externos ni conexión a internet para tocar. La implementación anterior en Python se conserva en `legacy_python/`, excluida del importador de Godot mediante `.gdignore`.

---

## Descargar (Windows)

- **Descarga directa (Windows 10/11 64-bit):** [SwiftPiano-Windows-x64.zip](https://github.com/FakeCxbas/SwiftPiano/releases/latest/download/SwiftPiano-Windows-x64.zip)
- **Todas las versiones y sumas SHA-256:** [GitHub Releases](https://github.com/FakeCxbas/SwiftPiano/releases/latest)

Instalación portable (sin instalador ni dependencias externas):

1. Descarga y descomprime `SwiftPiano-Windows-x64.zip`.
2. Ejecuta `SwiftPiano.exe`.
3. En equipos sin soporte Vulkan o con drivers gráficos antiguos, ejecuta `SwiftPiano-Compatibilidad.bat` (inicia con `--rendering-method gl_compatibility`).

> Nota sobre Windows SmartScreen: al tratarse de un ejecutable independiente sin certificado comercial de firma, Windows puede mostrar una advertencia inicial; selecciona **Más información** y luego **Ejecutar de todas formas**.

---

## Vistas previas

| Escenario 3D (Manos 3D y notas en perspectiva) | Modo 2D (Cascada HDR y teclado de 88 teclas) |
| :---: | :---: |
| <img src="docs/images/stage_3d.png" alt="SwiftPiano Escenario 3D" width="100%" /> | <img src="docs/images/stage_2d.png" alt="SwiftPiano Modo 2D" width="100%" /> |

---

## Especificaciones técnicas

| Área | Especificación |
| :--- | :--- |
| **Motor y renderizado** | Godot **4.7.2** (GDScript 2.0), `Forward Mobile` (Vulkan) con respaldo `gl_compatibility` (OpenGL 3), `WorldEnvironment` ACES, HDR 2D y límite de **120 FPS** (`Engine.max_fps = 120`). |
| **Tesitura y entrada** | **88 teclas completas** (`A0`–`C8`, MIDI `21`–`108`; 52 blancas y 36 negras) con mapeo QWERTY permanente (61 centrales Virtual Piano + 27 extremas dedicadas) y clic/arrastre con ratón. |
| **Bancos de sonido** | **11 instrumentos**: *Piano de Cola* (Salamander C5, 30 Ogg Vorbis 44.1 kHz cada 3 semitonos), *Gran Steinway*, *Piano Brillante*, *Piano Honky-Tonk*, *Grand CP-80*, *Piano Rhodes*, *Piano Digital FM*, *Órgano Catedral*, *Synth Strings*, *Celesta* y *Clavecín*, más respaldo procedural. |
| **Polifonía y voces** | Pool preasignado de **64 voces** con expansión automática en bloques de 16, corte antirrebote de `25 ms` por nota repetida, amortiguación armónica de graves y curvas de sustain diferenciadas (`2.60 s` graves, `3.40 s` agudos, `0.12 s` sin pedal). |
| **Voicing de concierto** | Motor `ConcertVoicing` con separación automática de roles (`lead`, `inner`, `bass`), detección de ostinatos tipo campana, revoicing manual en ventana de `90 ms` y buses dedicados (`PianoLead`, `PianoWarm`, `PianoBass`). |
| **Cadena DSP y EQ** | Filtro pasa-altos subsónico (`28 Hz`, 12 dB/oct), estabilización estéreo (`AudioEffectStereoEnhance`, coherencia `Side-Mid <= -5 dB` para audífonos 5.1/7.1), pad de headroom (`-10.0 dB`), compresión lenta transparente (`21–25 ms` de ataque), `AudioEffectEQ10` unitario en `Master` y limitadores con lookahead (`AudioEffectHardLimiter` a `-2.5 dBFS` y `-2.0 dBFS`). |
| **Escenario 3D y efectos** | Manos 3D articuladas con cinemática inversa (`IK`), sombreado de teclas basculantes, píldoras en perspectiva alternables (`Desde abajo` / `En cascada`, `Ctrl+N`), 7 estilos de barra, 6 modos de iluminación y contador de FPS en vivo. |
| **Partituras y MIDI** | Importador/exportador **Standard MIDI File 0/1** (hasta 8 MB, 256 pistas, 200.000 eventos, 10.000 pasos), notación Virtual Piano + directiva `MIDI:`, modo **Auto** y reproducción autónoma **Bot** (`Ctrl+P`) con BPM ajustable. |
| **Estudio y grabación** | Grabación directa de la salida `Master` a `.wav` (`Ctrl+R`), modo **Zen** (`\|`), fondo personalizable (imagen/video), overlay para creadores y exportación portable a Windows x64 (`tools/build_windows.sh`). |

---

## Ejecutar desde el código fuente

```sh
git clone https://github.com/FakeCxbas/SwiftPiano.git
cd SwiftPiano
godot --path .
```

También puedes iniciar con `./run.sh`, o abrir el editor con:

```sh
godot --editor --path .
```

En equipos sin Vulkan (por ejemplo GPUs antiguas o máquinas virtuales), inicia con OpenGL Compatibility:

```sh
godot --path . --rendering-method gl_compatibility
```

La ventana solicita `1600×900` y se adapta dinámicamente al tamaño asignado por el gestor de ventanas.

---

## Controles y atajos

### Teclado de 88 teclas
- **Rango central (61 notas Virtual Piano):**
  - Blancas: `1234567890qwertyuiopasdfghjklzxcvbnm`
  - Negras (con `Shift`): `! @ $ % ^ * ( Q W E T Y I O P S D G H J L Z C V B`
- **Graves extremos (`A0`–`B1`, 15 notas):** `F1`–`F12`, `` ` ``, `-`, `=`
- **Agudos extremos (`C#7`–`C8`, 12 notas):** `[`, `]`, `\`, `;`, `'`, `,`, `.`, `/`, `Insert`, `Delete`, `PageUp`, `PageDown`
- **Ratón:** clic y arrastre continuo sobre cualquiera de las 88 teclas.

### Atajos de estudio y reproducción
| Atajo / Control | Acción |
| :--- | :--- |
| `Space` | Sostiene el pedal Sustain mientras está pulsado (cuando el botón Sustain está apagado). |
| `Shift + Space` | Alterna el enclavamiento del pedal Sustain. |
| `Flecha Arriba` / `Flecha Abajo` | Transpone semitono a semitono (`+1` / `-1`) en tiempo real en modo manual, Auto y Bot. |
| `Ctrl + P` | Activa o pausa la reproducción autónoma (**Bot**). |
| `Ctrl + N` | Alterna en modo Auto entre notas **Desde abajo** y **En cascada**. |
| `Ctrl + R` | Inicia o detiene la grabación de audio en `.wav` (`user://recordings`). |
| `\|` (Pipe) | Activa o desactiva el **Modo Zen** (oculta la barra superior). |
| `Tab` | Reinicia el índice de pasos en modo Auto al paso 0. |
| `Escape` | Libera el foco del editor de hojas o buscador para volver a tocar. |

---

## Modos Auto, Bot e Importación MIDI

### Modo Auto y Hoja
1. Abre **Hoja** en la barra superior o carga una canción desde **Biblioteca**.
2. Pulsa **Activar Auto**: cada letra o número del teclado toca el siguiente acorde o nota de la partitura, manteniendo el acorde mientras sostengas la tecla.
3. **Pausar Auto** conserva tu posición actual; **Reiniciar** vuelve al primer paso.
4. El parser admite bloques entre corchetes `[er]`, directivas `Title:` / `Transposition:` / `Transpose -N`, líneas absolutas `MIDI: 21 60 108` y recuperación automática de corchetes incompletos.

### Conversor MIDI a hoja tocable
1. Abre **Hoja → Importar MIDI** y selecciona un archivo `.mid` o `.midi` (SMF formato 0 o 1 con división PPQN).
2. Se omite automáticamente el canal de percusión (canal 10) y cualquier nota fuera de `A0`–`C8`.
3. **Guardar hoja** exporta la transcripción como `.txt` preservando dinámicas y notas absolutas para Auto y Bot.

---

## Biblioteca pública y privada

- **Biblioteca pública (`assets/library/youtube_songs.json`):** contiene las **22 partituras** publicadas en el canal de YouTube `@DragonCxbas` con sus enlaces de referencia y Pastebin. Es el único catálogo incluido en el repositorio y en las compilaciones distribuibles.
- **Biblioteca privada local (opcional):** si creas un catálogo personal en `res://assets/private_library/private_songs.json` (o `user://private_library/private_songs.json`), [music_library.gd](scripts/music_library.gd) lo carga automáticamente solo en tu equipo; el directorio `assets/private_library/` está ignorado en `.gitignore`, `.gdignore` y `export_presets.cfg`.

---

## Estructura del proyecto

```text
project.godot
export_presets.cfg                  # Presets Linux/X11 y Windows Desktop (PCK embebido)
scenes/main.tscn                    # Escena raíz Control + script principal
scripts/
  main.gd                           # Orquestación, foco, modos Auto/Bot y fuentes de entrada
  audio_engine.gd                   # Salamander C5 + 10 instrumentos, DSP, EQ10 y grabación WAV
  concert_voicing.gd                # Análisis de melodía/bajo/acompañamiento y voicing en vivo
  music_library.gd                  # Cargador del catálogo público de YouTube y privado local
  keymap_data.gd                    # 88 notas A0-C8; 61 asignaciones Virtual Piano + extremas
  sheet_parser.gd                   # Parser de notación Virtual Piano, acordes y MIDI:
  sheet_converter.gd                # Conversor de pasos y exportador de hojas
  midi_importer.gd                  # Lector Standard MIDI File 0/1
  piano_keyboard_renderer.gd        # Teclado 2D, etiquetas dinámicas y clic/arrastre
  piano_stage_3d.gd                 # Escenario 3D, píldoras en perspectiva y teclas basculantes
  stage3d/                          # KeyMap3D, HandIKController y FingeringSolver
  synth_visualizer.gd               # Cascada 2D a 340 px/s, HDR y shaders de barras/iluminación
  studio_menu.gd                    # Barra superior, Biblioteca, Hoja, Estudio y Creador
  studio_theme.gd                   # Tema visual compartido
  conversion_panel.gd               # Panel de conversión MIDI
  creator_overlay.gd                # Overlay de marca, HUD, KPS y controles de creador
shaders/                            # Shaders GLSL de barras, iluminación 2D y manos 3D
assets/
  grand_piano/                      # 30 muestras Salamander C5 + licencia CC BY 3.0
  instruments/                      # 10 bancos de instrumentos adicionales + atribución
  hands/                            # Texturas y recursos para manos articuladas
  library/youtube_songs.json        # Catálogo público de 22 partituras (@DragonCxbas)
tools/build_windows.sh              # Script reproducible de compilación y ZIP para Windows x64
tests/                              # Suite automatizada headless (Godot 4)
docs/images/                        # Banner y capturas para documentación (excluidas del build)
```

---

## Compilación para Windows

Desde Linux (con Godot `4.7.2.stable` y las plantillas de exportación instaladas en `~/.local/share/godot/export_templates/4.7.2.stable/`):

```sh
./tools/build_windows.sh
```

Genera `build/windows/SwiftPiano-Windows-x64.zip` y `build/windows/SHA256SUMS.txt` validando automáticamente la cabecera `PE32+ x86_64`, el bloque `GDPC` embebido, el lanzador `SwiftPiano-Compatibilidad.bat` y las licencias.

---

## Verificación y pruebas

```sh
godot --headless --path . --editor --quit
godot --headless --path . --script tests/test_library.gd
godot --headless --path . --script tests/test_piano.gd
godot --headless --path . --script tests/test_midi_import.gd
godot --headless --path . --script tests/test_sheet_converter.gd
godot --headless --audio-driver Dummy --path . --script tests/test_concert_voicing.gd
godot --headless --audio-driver Dummy --path . --script tests/test_audio_mix.gd
godot --headless --audio-driver Dummy --path . --script tests/test_audio_clarity.gd
godot --headless --path . --script tests/test_instruments.gd
godot --headless --path . --script tests/test_creator_studio.gd
```

---

## Licencia y autoría

Este proyecto está disponible bajo la licencia [MIT](LICENSE). Consulta [AUTHORS.md](AUTHORS.md) para ver los créditos de desarrollo.

Los bancos de sonido de terceros conservan sus licencias abiertas originales:
- **Piano de cola:** [Salamander Grand Piano](assets/grand_piano/ATTRIBUTION.md) (Creative Commons CC BY 3.0).
- **Instrumentos adicionales:** [Attribution Instruments](assets/instruments/ATTRIBUTION.md).
