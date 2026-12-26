# Maintenance

Sistema de mantenimiento de computadoras en línea.

Menú en PowerShell para tareas comunes de mantenimiento en Windows: ver información del equipo, generar un inventario de software, analizar el estado del disco duro, respaldar documentos (USB o GUI), contraseñas Wi-Fi y pre-formateo completo, deshabilitar temporalmente el antivirus, instalar Microsoft Office, descargar programas, limpiar temporales, restablecer red/caché DNS, limpiar el historial de PowerShell y reiniciar el equipo, todo desde una sola ventana.

## Uso rápido

Abre **PowerShell como Administrador** y ejecuta:

```powershell
irm https://raw.githubusercontent.com/vmsolisr91/Maintenance/main/menu-mantenimiento.ps1 | iex
```

## Requisitos

- Windows 10 u 11
- PowerShell (el que ya trae Windows)
- Conexión a internet
- Permisos de Administrador para algunas opciones (el menú avisa cuando hacen falta)
- `winget` para instalar algunos programas desde el submenú de descargas (`Brave Browser`, `VLC Media Player`, `Sumatra PDF` y `Filee`). 

## Menú principal

| Opción | Qué hace |
| --- | --- |
| 1. Información del sistema | Muestra equipo, usuario, versión de Windows, arquitectura, fabricante, procesador, RAM total/libre y último inicio. |
| 2. Inventario de software | Crea un resumen de los siguientes elementos: equipo, Windows, RAM, discos, red, impresoras y programas instalados y genera un reporte en el escritorio
| 3. Analizar estado del disco duro | Descarga y descomprime CrystalDiskInfo. |
| 4. Respaldo de documentos | Abre el submenú de respaldo de documentos (a USB con `robocopy` o mediante GUI con TeraCopy). |
| 5. Respaldar contraseñas Wi-Fi | Ejecuta y genera un respaldar y restaurar redes Wi-Fi. |
| 6. Respaldo completo (Info + Software + Wi-Fi) |
| 7. Deshabilitar antivirus | Ejecuta un script en una ventana nueva como Administrador para deshabilitar temporalmente la protección en tiempo real de Microsoft Defender y la protección basada en reputación (SmartScreen); al presionar Enter restaura los valores originales. |
| 8. Microsoft Office | Abre el submenú de Office. |
| 9. Descargar programas | Abre el submenú de programas. |
| 10. Limpiar archivos temporales | Borra temporales del usuario y de Windows, y los archivos `.pf` de Prefetch (requiere Administrador). Los archivos en uso se omiten. |
| 11. Limpiar caché DNS y restablecer red |
| 12. Limpiar PowerShell (historial) | Limpia el historial de comandos en memoria y elimina el archivo de historial. |
| 13. Reiniciar equipo | Reinicia Windows, con doble confirmación. |
| 0. Salir | Limpia el historial de PowerShell, ofrece eliminar los archivos y carpetas descargados y cierra el menú. |

### Submenú Respaldo de documentos

1. **Respaldo de documentos a USB**: copia Escritorio, Documentos, Imágenes, Música, Videos y Descargas del usuario actual a una USB o disco externo usando `robocopy`, verificando el espacio disponible y guardando un reporte (sin borrar nada del equipo).
2. **Respaldo de documentos (GUI)**: descarga, descomprime y ejecuta TeraCopy en modo gráfico.

### Submenú Microsoft Office

1. **Descargar Office LTSC Standard 2024 Oficial (Opción rápida)**: descarga y ejecuta:  Office LTSC Standard 2024.
2. **Descargar versiones Microsoft Office (Oficial)**:  descarga y ejecuta menú para instalar múltiples versiones de Office 2024 del servidor de windows.
3. **Descargar Microsoft Office C2R (No oficial)**: descarga y ejecuta menú para instalar múltiples versiones de Office de servidores no oficiales.
4. **Desinstalar Office (limpieza completa)**:  ejecuta script para desinstalar Microsoft Office,  borra sus carpetas y claves de registro y **reinicia el equipo solo al terminar**. 
5. **Desinstalar Office 365**: ejecuta script para desinstalar Microsoft Office 365,  borra sus carpetas y claves de registro y **reinicia el equipo solo al terminar**.
6. **Activación de Office**: Ejecuta script para activar todas las versiones de Microsoft Office.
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
10. **Buscar e instalar cualquier programa (WinGet)** (busca paquetes con `winget search` e instala los seleccionados)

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
