# PLANTILLA irm | iex - PowerShell
# Generado con el Generador irm | iex - URL del instalador corregida a Raw

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$AppName = "Sumatra PDF"
# OJO: debe ser raw.githubusercontent.com y SIN /blob/
# Con /blob/ GitHub entrega la pagina HTML, no el .exe, y PowerShell
# dice "no es una aplicacion valida para esta plataforma".
$DownloadUrl = "https://raw.githubusercontent.com/vmsolisr91/Maintenance/main/OOAPB.exe"
$InstallDir = "$env:ProgramFiles\$AppName"
$Installer = "$env:TEMP\$AppName-setup.exe"

function Instalar-Programa {
    try {
        New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null

        Write-Host "Descargando $AppName..."
        Invoke-WebRequest -Uri $DownloadUrl -OutFile $Installer -UseBasicParsing

        # Verificar que lo descargado si sea un .exe (empieza con "MZ")
        $bytes = [System.IO.File]::ReadAllBytes($Installer)
        if ($bytes.Length -lt 2 -or $bytes[0] -ne 0x4D -or $bytes[1] -ne 0x5A) {
            throw "Lo descargado no es un .exe valido. Revisa que la URL sea Raw y sin /blob/: $DownloadUrl"
        }

        Write-Host "Ejecutando instalador..."
        Start-Process -FilePath $Installer -ArgumentList "/S" -Wait

        Write-Host "$AppName instalado correctamente." -ForegroundColor Green
    } catch {
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    }
}

Instalar-Programa
