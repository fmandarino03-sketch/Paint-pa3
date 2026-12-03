# PS3 Paint (homebrew, PSL1GHT)

App de dibujo con capas para PS3 CFW/HEN. Motor 100 % software (CPU) + framebuffer RSX a 720p.
`canvas.c`, `ui.c` y `fileio.c` no dependen del SDK de PS3: se prueban en PC con `tests/host_test.c`.

## Estructura
```
PS3Paint/
├─ Makefile            compila, genera .self y .pkg
├─ sfo.xml             plantilla de PARAM.SFO (TITLE_ID = PS3PAINT0)
├─ ICON0.PNG           320x176  (icono en el XMB)
├─ PIC1.PNG            1920x1080 (fondo en el XMB)
├─ include/            canvas.h ui.h input.h fileio.h
├─ source/
│  ├─ main.c           init RSX/video, bucle, mapeo de controles
│  ├─ input.c          DualShock 3 (libio)
│  ├─ canvas.c         capas, pinceles, composicion, deshacer por tiles
│  ├─ ui.c             panel, selector HSV, fuente 5x7 integrada
│  └─ fileio.c         BMP + proyecto .p3p (USB o HDD)
└─ tests/host_test.c   prueba en PC (gcc + sanitizers)
```

## Controles
| Modo lienzo | |
|---|---|
| Stick izq. | Mover cursor (L1 = precisión lenta) |
| X (mantener) | Pintar |
| Cuadrado / Círculo | Deshacer / Rehacer (32 pasos) |
| R1 | Cuentagotas |
| L2 / R2 | Tamaño − / + (1–200) |
| D-pad ←/→ | Cambiar pincel |
| D-pad ↑/↓ | Capa superior / inferior |
| Stick der. X | Flujo (opacidad del pincel) |
| Triángulo | Abrir/cerrar selector de color |
| Select | Abrir/cerrar panel de capas |
| Start | Guardar (BMP numerado + project.p3p) |
| L3 | Cargar project.p3p |
| Botón PS | Salir |

Selector de color: stick izq. = saturación/valor, stick der. X = tono; X/O/△ aceptan.
Panel de capas: ↑/↓ elegir, ←/→ opacidad (±5 %), □ mostrar/ocultar, X nueva, O borrar, L1/R1 bajar/subir.

Pinceles: SOLID (duro), SOFT (aerógrafo), MARKER (opacidad tope por trazo, no se acumula),
WATER (acuarela: arrastra color de lo que hay debajo), SMUDGE (difuminar), ERASER.

## Compilar y generar el .pkg
1. Instala el toolchain: https://github.com/ps3dev/ps3toolchain (incluye PSL1GHT).
2. Variables de entorno (ajusta la ruta):
   ```
   export PS3DEV=/usr/local/ps3dev
   export PSL1GHT=$PS3DEV
   export PATH=$PATH:$PS3DEV/bin:$PS3DEV/ppu/bin
   ```
3. `make` → produce `build/PS3Paint.elf` y **`PS3Paint.pkg`**.
   `make self` → `PS3Paint.self` (para ejecutarlo sin instalar, p. ej. con ps3load).
4. Copia el `.pkg` a USB (`/dev_usb000/`) e instálalo desde *Juego → Instalar Package Files*.
   Datos guardados: `/dev_usb000/PS3Paint/` si hay USB; si no, `/dev_hdd0/game/PS3PAINT0/USRDIR/saves/`.

Detrás de `make pkg` ocurre esto (por si quieres hacerlo a mano):
```
powerpc64-ps3-elf-strip app.elf -o app.stripped.elf && sprxlinker app.stripped.elf
make_self_npdrm app.stripped.elf pkg/USRDIR/EBOOT.BIN UP0001-PS3PAINT0_00-0000000000000000
sfo.py --title "PS3 Paint" --appid PS3PAINT0 -f sfo.xml pkg/PARAM.SFO
pkg.py --contentid UP0001-PS3PAINT0_00-0000000000000000 pkg/ PS3Paint.pkg
```
(`.sprx` no hace falta: es una app autónoma, no una librería.)

## Compilar sin instalar nada (GitHub Actions)
1. Crea un repositorio en GitHub y sube TODO el contenido de esta carpeta (incluida `.github/`).
2. Pestaña **Actions** → se ejecuta `build-pkg` solo al subir (o "Run workflow").
3. Al terminar, abre la ejecución → **Artifacts → PS3Paint** → descarga `PS3Paint.pkg`.
4. Si `build-pkg` falla porque la imagen Docker no existe, ejecuta a mano `build-from-source` (tarda 30-60 min la primera vez).

## Límites reales de la PS3 y por qué el diseño es así
* **CPU**: un PPU en orden a 3,2 GHz. Recomponer 8 capas de 960×600 entero cada frame costaría decenas de ms.
  Solución: cachés `below/above` y composición **solo del rectángulo tocado**.
* **RAM**: ~213 MB útiles para la app (256 MB totales, el resto es del sistema). 8 capas ≈ 18 MB + cachés ≈ 7 MB + deshacer (máx. 32 pasos por tiles).
* **VRAM/RSX**: 256 MB, de sobra; la CPU **no debe leer** de VRAM (muy lento), por eso la UI se compone en RAM y se hace `memcpy` + cursor solo-escritura.
* **1080p**: un frame son 8 MB; el `memcpy` por CPU lo hace inviable a 60 fps. Se fuerza **720p** (el TV lo escala). Alternativa futura: copiar con DMA del RSX (`rsxSetTransferImage`).
* **Filtros en tiempo real** (desenfoque gaussiano, etc.): no incluidos. Alternativa: aplicarlos por bloques de tiles repartidos en varios frames, o en las SPUs (libspe2).
* **Deshacer**: no cubre operaciones de capa (crear/borrar/mover vaciar el historial: cambia los índices).
* Guardar 8 capas en USB 2.0 puede tardar unos segundos (la UI se congela mientras escribe).

## Cosas a verificar al compilar con TU versión de PSL1GHT
La lógica de dibujo está probada en PC, pero `main.c`/`input.c` usan APIs del SDK que no pude compilar aquí. Si tu SDK difiere, los puntos probables son:
* `rsxInit(&ctx, cmdSize, ioSize, ioAddr)` (en SDK antiguos: `gcmInitBody`).
* `videoGetResolutionAvailability(...)` y los campos de `videoConfiguration`.
* Nombres de campos de `padData` (`BTN_*`, `ANA_*`) y `padInfo.status[]`.
* Rutas/nombres de herramientas en el `Makefile` (`BIN`, `PPUBIN`).

## Compilar sin instalar nada (GitHub Actions)
1. Crea un repositorio en GitHub y sube todo el contenido de esta carpeta (incluida `.github/`).
2. Ve a la pestaña **Actions** y espera a que termine "Build PS3 Paint".
3. Entra en esa ejecución y descarga el artefacto **PS3Paint** (contiene `PS3Paint.pkg` y `PS3Paint.self`).
4. Si falla, copia el error del log: lo más probable es un nombre de función del SDK que cambió.
