# Maintenance

Sistema de mantenimiento de computadoras en línea.

Menú en PowerShell para tareas comunes de mantenimiento en Windows: ver información del equipo, trabajar con Microsoft Office, descargar programas, limpiar temporales y caché DNS, limpiar el historial de PowerShell y reiniciar el equipo, todo desde una sola ventana.

## Uso rápido

Abre **PowerShell como Administrador** y ejecuta:

```powershell
irm https://raw.githubusercontent.com/vmsolisr91/Maintenance/main/menu-mantenimiento.ps1 | iex
```

Eso descarga el menú desde este repositorio y lo ejecuta. No necesitas instalar nada antes.

> Antes de ejecutar cualquier script con `irm | iex`, revisa su contenido. Este menú está en [`menu-mantenimiento.ps1`](menu-mantenimiento.ps1).

## Requisitos

- Windows 10 u 11
- PowerShell (el que ya trae Windows)
- Conexión a internet
- Permisos de Administrador para algunas opciones (el menú avisa cuando hacen falta)
- `winget` para instalar programas desde el submenú de descargas. Si no lo tienes, instálalo desde Microsoft Store buscando **App Installer**.

## Menú principal

| Opción | Qué hace |
| --- | --- |
| 1. Información del sistema | Muestra equipo, usuario, versión de Windows, fabricante, procesador, RAM y último inicio. |
| 2. Microsoft Office | Abre el submenú de Office. |
| 3. Descargar programas | Abre el submenú de programas. |
| 4. Limpiar archivos temporales y Prefetch | Borra temporales del usuario y de Windows, y los archivos `.pf` de Prefetch (requiere Administrador). Los archivos en uso se omiten. |
| 5. Limpiar caché DNS | Ejecuta `ipconfig /flushdns`. |
| 6. Limpiar PowerShell (historial) | Limpia el historial de comandos y abre la carpeta del archivo de historial. |
| 7. Reiniciar equipo | Reinicia Windows, con doble confirmación. |
| 0. Salir | Limpia el historial de PowerShell, limpia la pantalla (`CLS`) y cierra el menú. |

### Submenú Microsoft Office

1. **Descargar Microsoft Office**: descarga `Office 2019To2024-C2R-Installer.zip` desde este repositorio a tu carpeta de Descargas, lo descomprime y abre la carpeta para que ejecutes el instalador.
2. **Desinstalar Office (limpieza completa)**: ejecuta [`desintalacion_offices_full.ps1`](desintalacion_offices_full.ps1) en una ventana nueva como Administrador. Cierra Office, borra sus carpetas y claves de registro y **reinicia el equipo solo al terminar**. Guarda tu trabajo antes de usarla.
3. **Desinstalar Office 365**: ejecuta [`Office365-Uninstaller.ps1`](Office365-Uninstaller.ps1) en una ventana nueva como Administrador.
4. **Ver estado de activación de Office**: consulta el estado de activación con `ospp.vbs /dstatus`.

### Submenú Descargar programas

1. **RustDesk**: `winget install --id RustDesk.RustDesk`
2. **Google Chrome**: instalador oficial de Google, en modo silencioso.
3. **Brave Browser**: `winget install --id Brave.Brave`
4. **WinRAR**: `winget install --id RARLab.WinRAR`
5. **VLC Media Player**: `winget install --id VideoLAN.VLC`

## Advertencias

- Guarda tu trabajo antes de desinstalar Office o reiniciar el equipo.
- La desinstalación completa de Office reinicia el equipo automáticamente al terminar. El menú avisa y pide doble confirmación antes de lanzarla.
- Antes de borrar, reparar o reiniciar, el menú siempre pide confirmación.
- Usa este menú solo en equipos tuyos o con autorización de su dueño.

## Nota sobre las URL de GitHub

Para descargar archivos de este repositorio con PowerShell usa siempre la URL **Raw**:

```text
https://raw.githubusercontent.com/vmsolisr91/Maintenance/main/menu-mantenimiento.ps1
```

No uses la URL con `/blob/`, porque esa entrega la página web de GitHub en lugar del archivo, y PowerShell marca errores como “no es una aplicación válida para esta plataforma” o `404 Not Found`.

## Archivos del repositorio

| Archivo | Descripción |
| --- | --- |
| `menu-mantenimiento.ps1` | Menú principal de mantenimiento. |
| `desintalacion_offices_full.ps1` | Limpieza completa de Office. Reinicia al terminar. |
| `Office365-Uninstaller.ps1` | Desinstalador de Office 365 / Microsoft 365. |
| `Office 2019To2024-C2R-Installer.zip` | Instalador de Office que descarga el menú. |
| `plantilla-irm-iex-con-menu.ps1` | Plantilla base `irm \| iex` con menú. |

## Licencia

Este proyecto está bajo la licencia Apache 2.0. Revisa el archivo `LICENSE` del repositorio.
