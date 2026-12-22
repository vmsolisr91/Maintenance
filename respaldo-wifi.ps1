# ============================================================
#  MAINTENANCE - Respaldo y restauracion de redes Wi-Fi
#  Proyecto: https://github.com/vmsolisr91/Maintenance
#
#  Uso (PowerShell como Administrador recomendado):
#  irm https://raw.githubusercontent.com/vmsolisr91/Maintenance/main/respaldo-wifi.ps1 | iex
#
#  Nota: texto sin acentos a proposito para compatibilidad con
#  Windows PowerShell 5.1 al ejecutarse con irm | iex.
# ============================================================

$ErrorActionPreference = 'Continue'

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Pausa {
    Write-Host ''
    Read-Host 'Presiona Enter para continuar' | Out-Null
}

function Confirmar($mensaje) {
    $r = Read-Host "$mensaje (S/N)"
    return ($r -match '^(?i:s|si|y|yes)$')
}

function Obtener-PerfilesWiFi {
    $salida = & netsh wlan show profiles 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "No se pudieron consultar los perfiles Wi-Fi. Detalle: $($salida -join ' ')"
    }

    $perfiles = @()
    foreach ($linea in $salida) {
        if ($linea -match '^\s*(?:Perfil de todos los usuarios|Perfil de usuario actual|All User Profile|Current User Profile)\s*:\s*(.+)$') {
            $nombre = $matches[1].Trim()
            if ($nombre -and ($perfiles -notcontains $nombre)) {
                $perfiles += $nombre
            }
        }
    }
    return $perfiles
}

function Obtener-DetallePerfilWiFi([string]$nombre) {
    $salida = & netsh wlan show profile name="$nombre" key=clear 2>&1
    $clave = $null
    $autenticacion = $null

    foreach ($linea in $salida) {
        if (-not $clave -and $linea -match '^\s*(?:Contenido de la clave|Key Content)\s*:\s*(.+)$') {
            $clave = $matches[1].Trim()
        }
        elseif (-not $autenticacion -and $linea -match '^\s*(?:Autenticaci[oó]n|Authentication)\s*:\s*(.+)$') {
            $autenticacion = $matches[1].Trim()
        }
    }

    return [PSCustomObject]@{
        Nombre        = $nombre
        Autenticacion = if ($autenticacion) { $autenticacion } else { 'Desconocida' }
        Contrasena    = if ($clave) { $clave } else { '(Sin clave / Red abierta o requiere certificado)' }
        TieneClave    = [bool]$clave
    }
}

function Exportar-WiFi {
    Write-Host '--- Exportar redes y contrasenas Wi-Fi ---' -ForegroundColor Cyan

    if (-not (Test-Admin)) {
        Write-Host 'AVISO: Ejecuta PowerShell como Administrador para ver todas las contrasenas.' -ForegroundColor Yellow
    }

    try {
        $perfiles = Obtener-PerfilesWiFi
    }
    catch {
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
        return
    }

    if ($perfiles.Count -eq 0) {
        Write-Host 'No se encontraron perfiles Wi-Fi guardados en este equipo.' -ForegroundColor Yellow
        return
    }

    $escritorio = [Environment]::GetFolderPath('Desktop')
    $fecha = Get-Date -Format 'yyyy-MM-dd_HHmm'
    $carpetaDestino = Join-Path $escritorio "Respaldo-WiFi-$env:COMPUTERNAME-$fecha"
    $carpetaXml = Join-Path $carpetaDestino 'Perfiles-XML'
    $archivoTxt = Join-Path $carpetaDestino 'WiFi-Contrasenas.txt'

    New-Item -ItemType Directory -Path $carpetaXml -Force | Out-Null

    $lineasTxt = @(
        '============================================================'
        "  RESPALDO DE REDES WI-FI - $env:COMPUTERNAME"
        "  Fecha: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
        '============================================================'
        ''
    )

    Write-Host "Redes encontradas: $($perfiles.Count)" -ForegroundColor Green
    $exportadas = 0
    foreach ($nombre in $perfiles) {
        $info = Obtener-DetallePerfilWiFi -nombre $nombre
        if (-not $info.TieneClave) { continue }

        Write-Host " - $($info.Nombre) : $($info.Contrasena)"

        $lineasTxt += "Red:           $($info.Nombre)"
        $lineasTxt += "Autenticacion: $($info.Autenticacion)"
        $lineasTxt += "Contrasena:    $($info.Contrasena)"
        $lineasTxt += '------------------------------------------------------------'

        # Exportar tambien el perfil XML oficial (conserva el cifrado exacto para restaurar)
        & netsh wlan export profile name="$nombre" key=clear folder="$carpetaXml" | Out-Null
        $exportadas++
    }

    if ($exportadas -eq 0) {
        Write-Host 'No se encontraron redes con contrasena guardada.' -ForegroundColor Yellow
        return
    }

    $lineasTxt | Out-File -FilePath $archivoTxt -Encoding UTF8 -Force

    Write-Host ''
    Write-Host "Archivo TXT guardado en: $archivoTxt" -ForegroundColor Green
    Write-Host "Perfiles XML guardados en: $carpetaXml" -ForegroundColor Green
    Start-Process explorer.exe -ArgumentList "`"$carpetaDestino`""
}

function Restablecer-WiFiDesdeXml([string]$carpetaXml) {
    $archivos = Get-ChildItem -LiteralPath $carpetaXml -Filter '*.xml' -File -ErrorAction SilentlyContinue
    if (-not $archivos -or $archivos.Count -eq 0) {
        Write-Host "No se encontraron archivos .xml en: $carpetaXml" -ForegroundColor Yellow
        return
    }

    $ok = 0
    foreach ($xml in $archivos) {
        Write-Host "Importando $($xml.Name)..."
        $salida = & netsh wlan add profile filename="$($xml.FullName)" user=all 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Host "   OK: $($xml.Name)" -ForegroundColor Green
            $ok++
        }
        else {
            Write-Host "   Error en $($xml.Name): $($salida -join ' ')" -ForegroundColor Red
        }
    }
    Write-Host "Perfiles restaurados: $ok de $($archivos.Count)" -ForegroundColor Green
}

function Restablecer-WiFiDesdeTxt([string]$archivoTxt) {
    if (-not (Test-Path -LiteralPath $archivoTxt)) {
        Write-Host "No se encontro el archivo: $archivoTxt" -ForegroundColor Red
        return
    }

    $contenido = Get-Content -LiteralPath $archivoTxt -Encoding UTF8
    $redActual = $null
    $redes = @()

    foreach ($linea in $contenido) {
        if ($linea -match '^Red:\s*(.+)$') {
            $redActual = $matches[1].Trim()
        }
        elseif ($redActual -and $linea -match '^Contrasena:\s*(.+)$') {
            $pass = $matches[1].Trim()
            if ($pass -and $pass -notlike '(Sin clave*') {
                $redes += [PSCustomObject]@{ Nombre = $redActual; Contrasena = $pass }
            }
            $redActual = $null
        }
    }

    if ($redes.Count -eq 0) {
        Write-Host 'No se encontraron redes con contrasena valida en el TXT.' -ForegroundColor Yellow
        return
    }

    $ok = 0
    foreach ($r in $redes) {
        $ssidEsc = [Security.SecurityElement]::Escape($r.Nombre)
        $passEsc = [Security.SecurityElement]::Escape($r.Contrasena)
        $xmlTemp = Join-Path $env:TEMP "wifi_restore_$([Guid]::NewGuid().ToString('N')).xml"

        $xmlContenido = @"
<?xml version="1.0"?>
<WLANProfile xmlns="http://www.microsoft.com/networking/WLAN/profile/v1">
    <name>$ssidEsc</name>
    <SSIDConfig>
        <SSID>
            <name>$ssidEsc</name>
        </SSID>
    </SSIDConfig>
    <connectionType>ESS</connectionType>
    <connectionMode>auto</connectionMode>
    <MSM>
        <security>
            <authEncryption>
                <authentication>WPA2PSK</authentication>
                <encryption>AES</encryption>
                <useOneX>false</useOneX>
            </authEncryption>
            <sharedKey>
                <keyType>passPhrase</keyType>
                <protected>false</protected>
                <keyMaterial>$passEsc</keyMaterial>
            </sharedKey>
        </security>
    </MSM>
</WLANProfile>
"@
        try {
            $xmlContenido | Out-File -FilePath $xmlTemp -Encoding UTF8 -Force
            $salida = & netsh wlan add profile filename="$xmlTemp" user=all 2>&1
            if ($LASTEXITCODE -eq 0) {
                Write-Host "   Restaurada: $($r.Nombre)" -ForegroundColor Green
                $ok++
            }
            else {
                Write-Host "   Error en $($r.Nombre): $($salida -join ' ')" -ForegroundColor Red
            }
        }
        finally {
            if (Test-Path -LiteralPath $xmlTemp) {
                Remove-Item -LiteralPath $xmlTemp -Force -ErrorAction SilentlyContinue
            }
        }
    }
    Write-Host "Redes restauradas desde TXT: $ok de $($redes.Count)" -ForegroundColor Green
}

function Menu-RestablecerWiFi {
    Write-Host '--- Restablecer redes Wi-Fi ---' -ForegroundColor Cyan
    if (-not (Test-Admin)) {
        Write-Host 'AVISO: Para agregar perfiles para todos los usuarios (user=all) ejecuta como Administrador.' -ForegroundColor Yellow
    }

    Write-Host '1. Restablecer desde carpeta Perfiles-XML (recomendado)'
    Write-Host '2. Restablecer desde archivo WiFi-Contrasenas.txt (WPA2-Personal)'
    Write-Host '0. Cancelar'
    $op = Read-Host 'Elige una opcion'

    switch ($op.Trim()) {
        '1' {
            $ruta = Read-Host 'Ingresa la ruta de la carpeta Perfiles-XML'
            $ruta = $ruta.Trim().Trim('"')
            if ($ruta -and (Test-Path -LiteralPath $ruta -PathType Container)) {
                Restablecer-WiFiDesdeXml -carpetaXml $ruta
            }
            else {
                Write-Host 'La carpeta indicada no existe.' -ForegroundColor Red
            }
        }
        '2' {
            $ruta = Read-Host 'Ingresa la ruta del archivo WiFi-Contrasenas.txt'
            $ruta = $ruta.Trim().Trim('"')
            if ($ruta -and (Test-Path -LiteralPath $ruta -PathType Leaf)) {
                Restablecer-WiFiDesdeTxt -archivoTxt $ruta
            }
            else {
                Write-Host 'El archivo indicado no existe.' -ForegroundColor Red
            }
        }
        default { return }
    }
}

do {
    Clear-Host
    Write-Host '==================================================' -ForegroundColor Cyan
    Write-Host '   MAINTENANCE - Respaldo y Restauracion Wi-Fi' -ForegroundColor Cyan
    Write-Host '==================================================' -ForegroundColor Cyan
    Write-Host ''
    Write-Host '   1. Exportar redes Wi-Fi a TXT y perfiles XML'
    Write-Host '   2. Restablecer redes Wi-Fi desde respaldo'
    Write-Host '   0. Salir'
    Write-Host ''
    $opcion = Read-Host 'Elige una opcion'
    Write-Host ''

    switch ($opcion.Trim()) {
        '1' { Exportar-WiFi; Pausa }
        '2' { Menu-RestablecerWiFi; Pausa }
        '0' { }
        default { Write-Host 'Opcion no valida.' -ForegroundColor Yellow; Pausa }
    }
} while ($opcion.Trim() -ne '0')
