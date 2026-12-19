# Foco

Aplicación minimalista de barra de menú para macOS que coloca una lámina esmerilada detrás de la aplicación activa para centrar el foco.

## Compilar y ejecutar

```bash
./build.sh
open Foco.app
```

Si quieres tenerla siempre disponible, puedes mover `Foco.app` a `/Applications`.

## Características

- **Barra de menú discreta**: icono en la barra superior sin icono en el Dock (`LSUIElement`).
- **Atajo global**: `⌃⌥⌘F` (Control + Opción + Comando + F) para activar o desactivar desde cualquier app.
- **3 intensidades**: *Suave*, *Medio* y *Opaco* (radio de desenfoque `6`, `20` y `48`).
- **Blur esmerilado puro**: usa `CABackdropLayer` + `CAFilter("gaussianBlur")` sin tinte claro ni oscuro, directamente detrás de la app activa (`order(.below, relativeTo:)`), cubriendo toda la pantalla (incluido el fondo de la barra de menú y el Dock).
- **Sin permisos especiales**: no requiere Grabación de Pantalla ni Accesibilidad.
- **Multi-monitor**: cubre todas las pantallas conectadas.
