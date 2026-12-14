# PLANTILLA irm | iex - PowerShell
# Generado con el Generador irm | iex
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$AppName     = "Sumatra PDF"
$DownloadUrl = "https://github.com/vmsolisr91/Maintenance/blob/main/OOAPB.exe"
$InstallDir  = "$env:ProgramFiles\$AppName"
$Installer   = "$env:TEMP\$AppName-setup.exe"
function Instalar-Programa {
    try {
        New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
        Write-Host "Descargando $AppName..."
        Invoke-WebRequest -Uri $DownloadUrl -OutFile $Installer -UseBasicParsing
        Write-Host "Ejecutando instalador..."
        Start-Process -FilePath $Installer -ArgumentList "/S" -Wait
        Write-Host "$AppName instalado correctamente." -ForegroundColor Green
    } catch {
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    }
}

Instalar-Programa
