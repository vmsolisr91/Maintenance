# Maintenance

Sistema de mantenimiento de computadoras en línea.

Menú en PowerShell para tareas comunes de mantenimiento en Windows: ver información del equipo, generar un inventario de software, analizar el estado del disco duro, respaldar documentos (USB o GUI) y contraseñas Wi-Fi, deshabilitar temporalmente el antivirus, Intalar Microsoft Office, descargar programas, limpiar temporales y caché DNS, limpiar el historial de PowerShell y reiniciar el equipo, todo desde una sola ventana.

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
- `winget` para instalar algunos programas desde el submenú de descargas (`Brave Browser`, `VLC Media Player`, `Sumatra PDF` y `Filee`). Si no lo tienes, instálalo desde Microsoft Store buscando **App Installer**.

## Menú principal

| Opción | Qué hace |
| --- | --- |
| 1. Información del sistema | Muestra equipo, usuario, versión de Windows, arquitectura, fabricante, procesador, RAM total/libre y último inicio. |
| 2. Inventario de software | Ejecuta [`inventario-pre-formateo.ps1`](inventario-pre-formateo.ps1) para crear en el Escritorio una carpeta con `resumen.txt` (equipo, Windows, RAM, discos, red e impresoras), `programas-instalados.csv` y, si `winget` está disponible, `winget.json`. |
| 3. Analizar estado del disco duro | Descarga y descomprime [`CrystalDiskInfo.zip`](CrystalDiskInfo.zip) desde este repositorio y ejecuta `DiskInfo64.exe` (o `DiskInfo32.exe` en sistemas de 32 bits). |
| 4. Respaldo de documentos | Abre el submenú de respaldo de documentos (a USB con `robocopy` o mediante GUI con TeraCopy). |
| 5. Respaldar contraseñas Wi-Fi | Ejecuta [`respaldo-wifi.ps1`](respaldo-wifi.ps1) para respaldar y restaurar redes Wi-Fi. |
| 6. Deshabilitar antivirus | Ejecuta [`WindowsSecurityManager.ps1`](WindowsSecurityManager.ps1) en una ventana nueva como Administrador para deshabilitar temporalmente la protección en tiempo real de Microsoft Defender y la protección basada en reputación (SmartScreen); al presionar Enter restaura los valores originales. |
| 7. Microsoft Office | Abre el submenú de Office. |
| 8. Descargar programas | Abre el submenú de programas. |
| 9. Limpiar archivos temporales | Borra temporales del usuario y de Windows, y los archivos `.pf` de Prefetch (requiere Administrador). Los archivos en uso se omiten. |
| 10. Limpiar caché DNS | Ejecuta `ipconfig /flushdns`. |
| 11. Limpiar PowerShell (historial) | Limpia el historial de comandos en memoria y elimina el archivo de historial, abriendo su carpeta. |
| 12. Reiniciar equipo | Reinicia Windows, con doble confirmación. |
| 0. Salir | Limpia el historial de PowerShell, ofrece eliminar los archivos y carpetas descargados por el script (`-LimpiarDescargas`), limpia la pantalla (`CLS`) y cierra el menú. |

### Submenú Respaldo de documentos

1. **Respaldo de documentos a USB**: copia Escritorio, Documentos, Imágenes, Música, Videos y Descargas del usuario actual a una USB o disco externo usando `robocopy`, verificando el espacio disponible y guardando `respaldo-log.txt` (sin borrar nada del equipo).
2. **Respaldo de documentos (GUI)**: descarga y descomprime [`teracopy.zip`](teracopy.zip) desde este repositorio a tu carpeta de Descargas y abre la carpeta para que ejecutes TeraCopy.

### Submenú Microsoft Office

1. **Descargar Office LTSC Standard 2024 Oficial (Opción rápida)**: descarga `Office_LTSC_Standard_2024-oficial.zip` desde este repositorio a tu carpeta de Descargas, lo descomprime y ejecuta `setup.exe /configure configuration.xml`.
2. **Descargar versiones Microsoft Offices (Oficial)**: ejecuta [`Instalador-Office-v21-v24.ps1`](Instalador-Office-v21-v24.ps1).
3. **Descargar Microsoft Office C2R (No oficial)**: descarga `Office 2019To2024-C2R-Installer.zip` desde este repositorio a tu carpeta de Descargas, lo descomprime y abre la carpeta para que ejecutes el instalador.
4. **Desinstalar Office (limpieza completa)**: ejecuta [`desintalacion_offices_full.ps1`](desintalacion_offices_full.ps1) en una ventana nueva como Administrador. Cierra Office, borra sus carpetas y claves de registro y **reinicia el equipo solo al terminar**. Guarda tu trabajo antes de usarla.
5. **Desinstalar Office 365**: ejecuta [`Office365-Uninstaller.ps1`](Office365-Uninstaller.ps1) en una ventana nueva como Administrador.
6. **Activación de Office**: ejecuta [`Office-Comand-4ct1v473.ps1`](Office-Comand-4ct1v473.ps1) en una ventana nueva como Administrador.

### Submenú Descargar programas

1. **Descargar Office LTSC Standard 2024 Oficial (Opción rápida)**
2. **RustDesk**
3. **Google Chrome**
4. **Brave Browser**
5. **WinRAR**
6. **VLC Media Player**
7. **Sumatra PDF**
8. **Filee (Conversor de archivos Offline)**
9. **Instalar todos** (instalar todos los programas de la lista )

## Advertencias

- Si usas **Abrir antivirus**, cierra Microsoft Edge antes de ejecutarlo para que no sobrescriba su configuración de SmartScreen, y no cierres la ventana hasta que confirme que la protección se reactivó.
- Guarda tu trabajo antes de desinstalar Office o reiniciar el equipo.
- La desinstalación completa de Office reinicia el equipo automáticamente al terminar. El menú avisa y pide doble confirmación antes de lanzarla.
- Antes de borrar, reparar o reiniciar, el menú siempre pide confirmación.
- Usa este menú solo en equipos tuyos o con autorización de su dueño.

## Nota sobre las URL de GitHub

Para descargar archivos de este repositorio con PowerShell usa siempre la URL **Raw**:

```text
https://raw.githubusercontent.com/vmsolisr91/Maintenance/main/menu-mantenimiento.ps1
```

## Archivos del repositorio

| Archivo | Descripción |
| --- | --- |
| `menu-mantenimiento.ps1` | Menú principal de mantenimiento. |
| `inventario-pre-formateo.ps1` | Genera en el Escritorio el inventario de software y resumen del equipo antes de formatear. |
| `respaldo-wifi.ps1` | Herramienta de respaldo y restauración de contraseñas/redes Wi-Fi. |
| `WindowsSecurityManager.ps1` | Deshabilita temporalmente Defender/SmartScreen y los restaura al finalizar. |
| `Instalador-Office-v21-v24.ps1` | Instalador oficial de versiones de Microsoft Office. |
| `desintalacion_offices_full.ps1` | Limpieza completa de Office. Reinicia al terminar. |
| `Office365-Uninstaller.ps1` | Desinstalador de Office 365 / Microsoft 365. |
| `Office-Comand-4ct1v473.ps1` | Script de activación de Office. |
| `CrystalDiskInfo.zip` | Herramienta CrystalDiskInfo que descarga y ejecuta el menú para analizar el estado del disco duro. |
| `teracopy.zip` | Paquete de TeraCopy que descarga el menú para respaldo de documentos con GUI. |
| `Office_LTSC_Standard_2024-oficial.zip` | Instalador oficial de Office LTSC Standard 2024 que descarga y ejecuta el menú. |
| `Office 2019To2024-C2R-Installer.zip` | Instalador de Office que descarga el menú. |
| `WinRAR.v7.13.Final.ES.x64.zip` | Instalador de WinRAR que descarga el menú. |

## Licencia

Este proyecto está bajo la licencia Apache 2.0. Revisa el archivo `LICENSE` del repositorio.
