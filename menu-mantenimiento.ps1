# ============================================================
#  MAINTENANCE - Menu de mantenimiento de computadoras
#  Proyecto: https://github.com/vmsolisr91/Maintenance
#
#  Uso (PowerShell como Administrador recomendado):
#  irm https://raw.githubusercontent.com/vmsolisr91/Maintenance/main/menu-mantenimiento.ps1 | iex
#
#  Nota: texto sin acentos a proposito, para que se vea bien
#  en Windows PowerShell 5.1 al ejecutarse con irm | iex.
#  Todas las URL de GitHub van en Raw y SIN /blob/.
# ============================================================

$ErrorActionPreference = 'Continue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

$RepoRaw = 'https://raw.githubusercontent.com/vmsolisr91/Maintenance/main'

# ------------------------- Utilidades -------------------------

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

function Asegurar-Winget {
    # Si winget ya existe, no hace nada.
    if (Get-Command winget -ErrorAction SilentlyContinue) { return $true }

    # A veces winget esta instalado pero esta ventana aun no lo ve.
    $rutaAlias = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
    if (Test-Path $rutaAlias) {
        $env:Path = "$env:Path;$env:LOCALAPPDATA\Microsoft\WindowsApps"
        if (Get-Command winget -ErrorAction SilentlyContinue) { return $true }
    }

    Write-Host 'No se encontro winget en este equipo.' -ForegroundColor Yellow
    Write-Host 'Se puede instalar ahora con el modulo oficial de Microsoft'
    Write-Host '(Microsoft.WinGet.Client). Necesita internet y puede tardar'
    Write-Host 'varios minutos.'

    if (-not (Test-Admin)) {
        Write-Host 'Para instalarlo, abre PowerShell como Administrador' -ForegroundColor Yellow
        Write-Host 'y vuelve a entrar al menu.'
        return $false
    }

    if (-not (Confirmar 'Instalar winget ahora?')) { return $false }

    try {
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
        $progressPreference = 'SilentlyContinue'

        Write-Host 'Instalando winget, espera por favor...'
        Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force | Out-Null

        # Confia en PSGallery solo durante esta instalacion y luego restaura.
        $repo = Get-PSRepository -Name PSGallery -ErrorAction SilentlyContinue
        $confianzaOriginal = $null
        if ($repo) { $confianzaOriginal = $repo.InstallationPolicy }
        try {
            if ($confianzaOriginal -and $confianzaOriginal -ne 'Trusted') {
                Set-PSRepository -Name PSGallery -InstallationPolicy Trusted
            }
            Install-Module -Name Microsoft.WinGet.Client -Force -AllowClobber `
                -Repository PSGallery -Scope AllUsers | Out-Null
        }
        finally {
            if ($confianzaOriginal -and $confianzaOriginal -ne 'Trusted') {
                Set-PSRepository -Name PSGallery -InstallationPolicy $confianzaOriginal
            }
        }

        Import-Module Microsoft.WinGet.Client -Force
        Repair-WinGetPackageManager -AllUsers | Out-Null

        if (Test-Path $rutaAlias) {
            $env:Path = "$env:Path;$env:LOCALAPPDATA\Microsoft\WindowsApps"
        }

        if (Get-Command winget -ErrorAction SilentlyContinue) {
            $version = winget --version
            Write-Host "winget instalado correctamente: $version" -ForegroundColor Green
            return $true
        }

        Write-Host 'winget se instalo, pero esta ventana aun no lo reconoce.' -ForegroundColor Yellow
        Write-Host 'Cierra el menu, abre PowerShell de nuevo y vuelve a entrar.'
        return $false
    }
    catch {
        Write-Host "No se pudo instalar winget: $($_.Exception.Message)" -ForegroundColor Red
        if (Confirmar 'Abrir Microsoft Store para instalar App Installer manualmente?') {
            Start-Process 'ms-windows-store://pdp/?ProductId=9NBLGGH4NNS1'
        }
        return $false
    }
}

function Ejecutar-ScriptRepo($archivo) {
    # Corre el .ps1 del repo en una ventana NUEVA como Administrador,
    # para que ese script no cierre este menu (algunos usan exit o reinician).
    $url = "$RepoRaw/$archivo"
    Write-Host "Abriendo ventana nueva como Administrador: $url"
    try {
        Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -Command `"(irm $url).TrimStart([char]0xFEFF) | iex`""
        Write-Host 'Ventana abierta. Revisa esa ventana para ver el avance.' -ForegroundColor Green
    }
    catch {
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    }
}

function Descargar-ZipRepo {
    param(
        [string]$Titulo,
        [string]$ArchivoUrl,
        [string]$NombreZip,
        [string]$CarpetaDestino,
        [string]$TamanoAprox = '28 MB',
        [string]$Ejecutable = '',
        [string]$Argumentos = ''
    )

    Write-Host "--- $Titulo ---" -ForegroundColor Cyan
    $url = "$RepoRaw/$ArchivoUrl"
    $descargas = Join-Path $env:USERPROFILE 'Downloads'
    if (-not (Test-Path $descargas)) { $descargas = $env:TEMP }
    $zip = Join-Path $descargas $NombreZip
    $carpeta = Join-Path $descargas $CarpetaDestino

    Write-Host "Origen:  $url"
    Write-Host "Destino: $zip"
    Write-Host "El archivo pesa unos $TamanoAprox."
    $mensajeConfirmacion = if ([string]::IsNullOrWhiteSpace($Ejecutable)) {
        'Descargar y descomprimir?'
    }
    else {
        'Descargar, descomprimir y ejecutar?'
    }
    if (-not (Confirmar $mensajeConfirmacion)) { return }

    try {
        Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing -ErrorAction Stop
        $bytes = [System.IO.File]::ReadAllBytes($zip)
        if ($bytes.Length -lt 2 -or $bytes[0] -ne 0x50 -or $bytes[1] -ne 0x4B) {
            throw 'Lo descargado no es un .zip valido. Revisa que la URL sea Raw y sin /blob/.'
        }
        Write-Host 'Descarga correcta. Descomprimiendo...' -ForegroundColor Green
        Expand-Archive -LiteralPath $zip -DestinationPath $carpeta -Force -ErrorAction Stop
        Write-Host "Listo en: $carpeta" -ForegroundColor Green
        Start-Process explorer.exe -ArgumentList "`"$carpeta`""

        if (-not [string]::IsNullOrWhiteSpace($Ejecutable)) {
            $rutaExe = Join-Path $carpeta $Ejecutable
            if (-not (Test-Path $rutaExe)) {
                throw "No se encontro $Ejecutable en $carpeta"
            }

            Write-Host "Ejecutando: $Ejecutable $Argumentos" -ForegroundColor Green
            if ([string]::IsNullOrWhiteSpace($Argumentos)) {
                Start-Process -FilePath $rutaExe -WorkingDirectory $carpeta -ErrorAction Stop
            }
            else {
                Start-Process -FilePath $rutaExe -ArgumentList $Argumentos -WorkingDirectory $carpeta -ErrorAction Stop
            }
        }
        else {
            Write-Host 'Abri la carpeta para que ejecutes el instalador que necesites.'
        }
    }
    catch {
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    }
}

# ------------------- Opciones principales -------------------

function Mostrar-InfoSistema {
    Clear-Host
    Write-Host 'Obteniendo informacion del sistema .... ' -ForegroundColor Cyan
    
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $cs = Get-CimInstance Win32_ComputerSystem
        $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
        $serial = (Get-CimInstance -ClassName Win32_BIOS).SerialNumber    

        $esAdmin = if (Test-Admin) { 'Si' } else { 'No' }

        $lineas = @(
            '--- Informacion del sistema ---'
            "Equipo:        $env:COMPUTERNAME"
            "Usuario:       $env:USERNAME"
            "Sistema:       $($os.Caption) $($os.OSArchitecture)"
            "Arquitectura:  $($os.OSArchitecture)"
            "Version:       $($os.Version)  Build $($os.BuildNumber)"
            "Fabricante:    $($cs.Manufacturer) $($cs.Model) "
            "N. de Serie:   $serial"     
            "Procesador:    $($cpu.Name)"
            ("RAM total:     {0:N1} GB" -f ($cs.TotalPhysicalMemory / 1GB))
            ("RAM libre:     {0:N1} GB" -f ($os.FreePhysicalMemory / 1MB))
            "Ultimo inicio: $($os.LastBootUpTime)"
            "Administrador: $esAdmin"
        )

        Clear-Host
        Write-Host $lineas[0] -ForegroundColor Cyan
        for ($i = 1; $i -lt $lineas.Count; $i++) {
            if ($i -in 3, 4) {
                Write-Host $lineas[$i] -ForegroundColor Green
            }
            else {
                Write-Host $lineas[$i]
            }
        }

        Write-Host ''
        $resp = Read-Host 'Presiona Enter para continuar (o escribe 99 para guardar reporte en el Escritorio)'
        if ($resp.Trim() -eq '99') {
            $escritorio = [Environment]::GetFolderPath('Desktop')
            $fecha = Get-Date -Format 'yyyy-MM-dd_HHmm'
            $rutaReporte = Join-Path $escritorio "InfoSistema-$env:COMPUTERNAME-$fecha.txt"
            $lineas | Out-File -LiteralPath $rutaReporte -Encoding UTF8 -Force
            Write-Host "Reporte guardado en: $rutaReporte" -ForegroundColor Green
            Start-Process explorer.exe -ArgumentList "`"$rutaReporte`""
            Pausa
        }
    }
    catch {
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
        Pausa
    }
}

function Abrir-Antivirus {
    Clear-Host
    Write-Host '--- Deshabilitar temporalmente el antivirus ---' -ForegroundColor Cyan
    if (-not (Confirmar 'Se deshabilitara temporalmente el antivirus. Continuar?')) { return }
    Ejecutar-ScriptRepo 'WindowsSecurityManager.ps1'
}

function Inventario-Software {
    Clear-Host
    Write-Host '--- Inventario de software ---' -ForegroundColor Cyan
    if (-not (Confirmar 'Se generara un inventario del equipo y programas instalados en el Escritorio. Continuar?')) { return }
    Ejecutar-ScriptRepo 'inventario-pre-formateo.ps1'
}

function Respaldar-WiFi {
    Clear-Host
    Write-Host '--- Respaldar contrasenas Wi-Fi ---' -ForegroundColor Cyan
    if (-not (Confirmar 'Se abrira la herramienta de respaldo y restauracion de redes Wi-Fi. Continuar?')) { return }
    Ejecutar-ScriptRepo 'respaldo-wifi.ps1'
}

function Invoke-PreFormateoCompleto {
    Clear-Host
    Write-Host '--- Pre-formateo completo (Info + Software + Wi-Fi) ---' -ForegroundColor Cyan
    Write-Host 'Generara en una sola carpeta del Escritorio:'
    Write-Host ' - InfoSistema.txt (datos del equipo y numero de serie)'
    Write-Host ' - programas-instalados.csv, winget.json y resumen.txt'
    Write-Host ' - Wi-Fi\ (perfiles XML y wifi-claves.txt)'
    Write-Host ''
    if (-not (Confirmar 'Iniciar el respaldo pre-formateo completo?')) { return }

    $fecha = Get-Date -Format 'yyyy-MM-dd_HHmm'
    $escritorio = [Environment]::GetFolderPath('Desktop')
    $carpeta = Join-Path $escritorio "PreFormateo-$env:COMPUTERNAME-$fecha"
    New-Item -ItemType Directory -Path $carpeta -Force | Out-Null

    # 1. Informacion del sistema
    Write-Host '1/3 Guardando informacion del sistema...' -ForegroundColor Cyan
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $cs = Get-CimInstance Win32_ComputerSystem
        $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
        $bios = Get-CimInstance Win32_BIOS
        @(
            '--- Informacion del sistema ---'
            "Fecha:         $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
            "Equipo:        $env:COMPUTERNAME"
            "Usuario:       $env:USERNAME"
            "Sistema:       $($os.Caption) $($os.OSArchitecture)"
            "Version:       $($os.Version)  Build $($os.BuildNumber)"
            "Fabricante:    $($cs.Manufacturer) $($cs.Model)"
            "No. Serie:     $($bios.SerialNumber)"
            "Procesador:    $($cpu.Name)"
            ("RAM total:     {0:N1} GB" -f ($cs.TotalPhysicalMemory / 1GB))
            "Ultimo inicio: $($os.LastBootUpTime)"
        ) | Out-File -LiteralPath (Join-Path $carpeta 'InfoSistema.txt') -Encoding UTF8 -Force
        Write-Host '   InfoSistema.txt listo.' -ForegroundColor Green
    }
    catch {
        Write-Host "   Error en InfoSistema: $($_.Exception.Message)" -ForegroundColor Yellow
    }

    # 2. Inventario de software y resumen
    Write-Host '2/3 Generando inventario de software...' -ForegroundColor Cyan
    try {
        $rutas = @(
            'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
        )
        $programas = Get-ItemProperty $rutas -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -and $_.Publisher -notmatch 'Microsoft Corporation|Windows' } |
            Select-Object @{n = 'Programa'; e = { $_.DisplayName } },
                          @{n = 'Version'; e = { $_.DisplayVersion } },
                          @{n = 'Editor'; e = { $_.Publisher } },
                          @{n = 'FechaInstalacion'; e = { $_.InstallDate } } |
            Sort-Object Programa -Unique

        $programas | Export-Csv (Join-Path $carpeta 'programas-instalados.csv') -NoTypeInformation -Encoding UTF8

        if (Get-Command winget -ErrorAction SilentlyContinue) {
            winget export -o (Join-Path $carpeta 'winget.json') --accept-source-agreements | Out-Null
        }

        $discos = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object {
            "  $($_.DeviceID)  Total: $([math]::Round($_.Size/1GB,1)) GB  Libre: $([math]::Round($_.FreeSpace/1GB,1)) GB"
        }
        $red = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Where-Object { $_.IPAddress -notlike '127.*' } | ForEach-Object {
                "  $($_.InterfaceAlias): $($_.IPAddress)"
            }
        $impresoras = Get-Printer -ErrorAction SilentlyContinue | ForEach-Object {
            "  $($_.Name) [$($_.PortName)]"
        }

        @(
            "=== INVENTARIO PRE-FORMATEO ==="
            "Fecha:    $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
            "Equipo:   $env:COMPUTERNAME"
            "Usuario:  $env:USERNAME"
            "Programas detectados: $(@($programas).Count)"
            ''
            'DISCOS:'
            $discos
            ''
            'RED (IPv4):'
            $red
            ''
            'IMPRESORAS:'
            $impresoras
        ) | Out-File -LiteralPath (Join-Path $carpeta 'resumen.txt') -Encoding UTF8 -Force
        Write-Host '   Inventario listo.' -ForegroundColor Green
    }
    catch {
        Write-Host "   Error en inventario: $($_.Exception.Message)" -ForegroundColor Yellow
    }

    # 3. Respaldo Wi-Fi
    Write-Host '3/3 Exportando perfiles y claves Wi-Fi...' -ForegroundColor Cyan
    try {
        $carpetaWiFi = Join-Path $carpeta 'Wi-Fi'
        New-Item -ItemType Directory -Path $carpetaWiFi -Force | Out-Null
        & netsh wlan export profile folder="$carpetaWiFi" key=clear | Out-Null
        $xmls = Get-ChildItem -Path $carpetaWiFi -Filter '*.xml' -ErrorAction SilentlyContinue
        $claves = foreach ($x in $xmls) {
            try {
                [xml]$doc = Get-Content -LiteralPath $x.FullName -Raw -Encoding UTF8
                $ssid = $doc.WLANProfile.name
                $key = $doc.WLANProfile.MSM.security.sharedKey.keyMaterial
                if (-not $key) { $key = '(sin clave o empresarial)' }
                "SSID: $ssid | Clave: $key"
            } catch {}
        }
        if ($claves) {
            $claves | Out-File -LiteralPath (Join-Path $carpeta 'wifi-claves.txt') -Encoding UTF8 -Force
        }
        Write-Host "   Wi-Fi listo ($(@($xmls).Count) perfiles)." -ForegroundColor Green
    }
    catch {
        Write-Host "   Error exportando Wi-Fi: $($_.Exception.Message)" -ForegroundColor Yellow
    }

    Write-Host ''
    Write-Host "Pre-formateo completo guardado en: $carpeta" -ForegroundColor Green
    Start-Process explorer.exe -ArgumentList "`"$carpeta`""
}

function Limpiar-Temporales {
    Clear-Host
    Write-Host '--- Limpiar archivos temporales y Prefetch ---' -ForegroundColor Cyan
    if (-not (Confirmar 'Se borraran los temporales del usuario, de Windows y el Prefetch. Continuar?')) { return }
    $rutas = @($env:TEMP, "$env:SystemRoot\Temp", "$env:LOCALAPPDATA\Temp")
    $borrados = 0
    foreach ($ruta in ($rutas | Select-Object -Unique)) {
        if (Test-Path $ruta) {
            Get-ChildItem -Path $ruta -Force -ErrorAction SilentlyContinue | ForEach-Object {
                try {
                    Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction Stop
                    $borrados++
                }
                catch {
                    # Archivo en uso: se omite sin detener la limpieza.
                }
            }
        }
    }
    Write-Host "Temporales borrados: $borrados"

    # Prefetch: solo los archivos .pf, y necesita Administrador.
    $prefetch = "$env:SystemRoot\Prefetch"
    if (-not (Test-Admin)) {
        Write-Host 'Prefetch no se limpio: abre PowerShell como Administrador para incluirlo.' -ForegroundColor Yellow
    }
    elseif (Test-Path $prefetch) {
        $borradosPrefetch = 0
        Get-ChildItem -Path $prefetch -Filter '*.pf' -Force -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                Remove-Item -LiteralPath $_.FullName -Force -ErrorAction Stop
                $borradosPrefetch++
            }
            catch {
                # Archivo en uso: se omite sin detener la limpieza.
            }
        }
        Write-Host "Prefetch limpiado. Archivos .pf borrados: $borradosPrefetch"
    }
    else {
        Write-Host "No se encontro la carpeta Prefetch: $prefetch" -ForegroundColor Yellow
    }

    Write-Host 'Limpieza terminada.' -ForegroundColor Green
    Write-Host 'Los archivos en uso se omitieron, eso es normal.'
}

function Limpiar-DNS {
    Clear-Host
    Write-Host '--- Limpiar cache DNS y restablecer red ---' -ForegroundColor Cyan
     if (-not (Confirmar 'Se limpiara la cache DNS y se restablecera la red. Continuarar  ?')) { return }
    if (-not (Test-Admin)) {
        Write-Host 'Aviso: sin permisos de Administrador, Winsock y TCP/IP pueden fallar.' -ForegroundColor Yellow
    }

    $pasos = @(
        @{ Nombre = 'Limpiar cache DNS';       Cmd = { ipconfig /flushdns } }
        @{ Nombre = 'Liberar IP (DHCP)';       Cmd = { ipconfig /release } }
        @{ Nombre = 'Renovar IP (DHCP)';       Cmd = { ipconfig /renew } }
        @{ Nombre = 'Restablecer Winsock';     Cmd = { netsh winsock reset } }
        @{ Nombre = 'Restablecer pila TCP/IP'; Cmd = { netsh int ip reset } }
    )

    foreach ($p in $pasos) {
        Write-Host "Ejecutando: $($p.Nombre)..." -ForegroundColor Cyan
        try {
            & $p.Cmd | Out-Null
            if ($LASTEXITCODE -eq 0) {
                Write-Host "   $($p.Nombre): OK" -ForegroundColor Green
            }
            else {
                Write-Host "   $($p.Nombre): aviso (codigo $LASTEXITCODE)" -ForegroundColor Yellow
            }
        }
        catch {
            Write-Host "   Error en $($p.Nombre): $($_.Exception.Message)" -ForegroundColor Red
        }
    }

    Write-Host 'Red restablecida. Si el problema persiste, reinicia el equipo.' -ForegroundColor Green
}

function Limpiar-PowerShell {
    param(
        [switch]$SinConfirmar,
        [switch]$NoAbrirCarpeta,
        [switch]$LimpiarDescargas
    )
   
    Write-Host '--- Limpiar historial de PowerShell ---' -ForegroundColor Cyan
    if (-not $SinConfirmar) {
        if (-not (Confirmar 'Se limpiara el historial de comandos de PowerShell. Continuar?')) { return }
    }
    try {
        [Microsoft.PowerShell.PSConsoleReadLine]::ClearHistory()
        Write-Host 'Historial en memoria limpiado.' -ForegroundColor Green
    }
    catch {
        Write-Host "No se pudo limpiar con ClearHistory: $($_.Exception.Message)" -ForegroundColor Yellow
    }

    try {
        $rutaHistorial = $null
        try {
            Import-Module PSReadLine -ErrorAction SilentlyContinue
            $rutaHistorial = (Get-PSReadLineOption).HistorySavePath
        }
        catch {}

        if ([string]::IsNullOrWhiteSpace($rutaHistorial)) {
            $rutaHistorial = Join-Path $env:APPDATA 'Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt'
        }

        if ($rutaHistorial) {
            Write-Host "Archivo de historial: $rutaHistorial"
            if (Test-Path -LiteralPath $rutaHistorial) {
                Remove-Item -LiteralPath $rutaHistorial -Force -ErrorAction Stop
                Write-Host 'Archivo de historial eliminado.' -ForegroundColor Green
            }
            else {
                Write-Host 'El archivo de historial no existe.' -ForegroundColor Yellow
            }

            if (-not $NoAbrirCarpeta) {
                $carpeta = Split-Path $rutaHistorial -Parent
                if ($carpeta -and (Test-Path -LiteralPath $carpeta)) {
                    Start-Process explorer.exe -ArgumentList "`"$carpeta`""
                }
            }
        }
    }
    catch {
        Write-Host "Error al eliminar el historial o abrir la carpeta: $($_.Exception.Message)" -ForegroundColor Red
    }

    if ($LimpiarDescargas) {
        Write-Host '--- Limpiar archivos descargados por el script ---' -ForegroundColor Cyan
        if (-not $SinConfirmar) {
            if (-not (Confirmar 'Se eliminaran los archivos y carpetas descargados por el script. Continuar?')) { return }
        }
        $carpetasBase = @((Join-Path $env:USERPROFILE 'Downloads'), $env:TEMP) |
        Where-Object { $_ -and (Test-Path -LiteralPath $_) } |
        Select-Object -Unique

        $elementosZipRepo = @(
            'Office_LTSC_Standard_2024-oficial.zip',
            'OfficeLTSCStandard-Installer',
            'Office 2019To2024-C2R-Installer.zip',
            'Office-Installer',
            'WinRAR.v7.13.Final.ES.x64.zip',
            'WinRAR.v7',
            'CrystalDiskInfo.zip',
            'CrystalDiskInfo',
            'teracopy.zip',
            'TeraCopy'
        )

        $eliminados = 0
        foreach ($base in $carpetasBase) {
            foreach ($nombre in $elementosZipRepo) {
                $ruta = Join-Path $base $nombre
                if (Test-Path -LiteralPath $ruta) {
                    try {
                        Remove-Item -LiteralPath $ruta -Recurse -Force -ErrorAction Stop
                        Write-Host "Eliminado: $ruta" -ForegroundColor Green
                        $eliminados++
                    }
                    catch {
                        Write-Host "No se pudo eliminar $ruta`: $($_.Exception.Message)" -ForegroundColor Red
                    }
                }
            }
        }

        if ($env:TEMP -and (Test-Path -LiteralPath $env:TEMP)) {
            $tempInstaladores = @()
            $chromeExe = Join-Path $env:TEMP 'chrome_installer.exe'
            if (Test-Path -LiteralPath $chromeExe) {
                $tempInstaladores += Get-Item -LiteralPath $chromeExe -ErrorAction SilentlyContinue
            }
            $tempInstaladores += Get-ChildItem -Path $env:TEMP -Filter 'rustdesk*x86_64.exe' -File -ErrorAction SilentlyContinue

            foreach ($archivo in $tempInstaladores) {
                try {
                    Remove-Item -LiteralPath $archivo.FullName -Force -ErrorAction Stop
                    Write-Host "Eliminado: $($archivo.FullName)" -ForegroundColor Green
                    $eliminados++
                }
                catch {
                    Write-Host "No se pudo eliminar $($archivo.FullName): $($_.Exception.Message)" -ForegroundColor Red
                }
            }
        }

        if ($eliminados -eq 0) {
            Write-Host 'No se encontraron archivos descargados por el script.' -ForegroundColor Yellow
        }
        else {
            Write-Host "Limpieza de descargas terminada. Elementos eliminados: $eliminados" -ForegroundColor Green
        }
    }
}

function Reiniciar-Equipo {
    Write-Host '--- Reiniciar equipo ---' -ForegroundColor Cyan
    Write-Host 'Guarda tu trabajo antes de continuar.' -ForegroundColor Yellow
    if (-not (Confirmar 'Seguro que quieres reiniciar ahora?')) { return }
    if (-not (Confirmar 'Ultima confirmacion: reiniciar?')) { return }
    Restart-Computer -Force
}

function Analizar-DiscoDuro {
    Clear-Host
    $ejecutable = if ([System.Environment]::Is64BitOperatingSystem) { 'DiskInfo64.exe' } else { 'DiskInfo32.exe' }
    Descargar-ZipRepo `
        -Titulo 'Analizar estado del disco duro usando CrystalDiskInfo' `
        -ArchivoUrl 'CrystalDiskInfo.zip' `
        -NombreZip 'CrystalDiskInfo.zip' `
        -CarpetaDestino 'CrystalDiskInfo' `
        -TamanoAprox '8 MB' `
        -Ejecutable $ejecutable
}

function Respaldo-DocumentosUSB {
    Write-Host '--- Respaldo de documentos a USB ---' -ForegroundColor Cyan
    Write-Host 'Copia Escritorio, Documentos, Imagenes y Descargas del usuario'
    Write-Host 'actual a una USB o disco externo. No borra nada del equipo.'
    Write-Host ''

    # Unidades disponibles: todas menos la del sistema (normalmente C:).
    $unidadSistema = $env:SystemDrive
    $unidades = @(Get-CimInstance Win32_LogicalDisk |
        Where-Object { $_.DriveType -in 2, 3 -and $_.DeviceID -ne $unidadSistema -and $_.Size -gt 0 } |
        Sort-Object DeviceID)

    if ($unidades.Count -eq 0) {
        Write-Host 'No se encontro ninguna USB o disco externo.' -ForegroundColor Yellow
        Write-Host 'Conecta la USB y vuelve a entrar a esta opcion.'
        return
    }

    Write-Host 'Unidades disponibles:'
    for ($i = 0; $i -lt $unidades.Count; $i++) {
        $u = $unidades[$i]
        $tipo = if ($u.DriveType -eq 2) { 'USB / extraible' } else { 'Disco' }
        $libreGB = [math]::Round($u.FreeSpace / 1GB, 1)
        $totalGB = [math]::Round($u.Size / 1GB, 1)
        Write-Host "   $($i + 1). $($u.DeviceID)  $($u.VolumeName)  [$tipo]  libre: $libreGB GB de $totalGB GB"
    }
    Write-Host '   0. Cancelar'
    Write-Host ''

    $sel = Read-Host 'Elige la unidad destino'
    if ($sel.Trim() -eq '0') { return }
    $indice = 0
    if (-not [int]::TryParse($sel.Trim(), [ref]$indice) -or $indice -lt 1 -or $indice -gt $unidades.Count) {
        Write-Host 'Opcion no valida.' -ForegroundColor Yellow
        return
    }
    $destinoUnidad = $unidades[$indice - 1]

    # Carpetas a respaldar (rutas reales del usuario, aunque esten en OneDrive).
    $carpetas = @(
        @{ Nombre = 'Escritorio'; Ruta = [Environment]::GetFolderPath('Desktop') }
        @{ Nombre = 'Documentos'; Ruta = [Environment]::GetFolderPath('MyDocuments') }
        @{ Nombre = 'Imagenes'; Ruta = [Environment]::GetFolderPath('MyPictures') }
        @{ Nombre = 'Music'; Ruta = [Environment]::GetFolderPath('MyMusic') }
        @{ Nombre = 'Videos'; Ruta = [Environment]::GetFolderPath('MyVideos') }
        @{ Nombre = 'Descargas'; Ruta = (Join-Path $env:USERPROFILE 'Downloads') }

    ) | Where-Object { $_.Ruta -and (Test-Path $_.Ruta) }

    if (@($carpetas).Count -eq 0) {
        Write-Host 'No se encontraron las carpetas del usuario.' -ForegroundColor Yellow
        return
    }

    # Tamano aproximado de cada carpeta y total.
    Write-Host ''
    Write-Host 'Calculando tamano del respaldo, espera...'
    $totalBytes = 0
    foreach ($c in $carpetas) {
        $bytes = (Get-ChildItem -Path $c.Ruta -Recurse -File -Force -ErrorAction SilentlyContinue |
            Measure-Object -Property Length -Sum).Sum
        if (-not $bytes) { $bytes = 0 }
        $c.Bytes = $bytes
        $totalBytes += $bytes
        Write-Host "   $($c.Nombre): $([math]::Round($bytes / 1GB, 2)) GB"
    }
    Write-Host "   TOTAL: $([math]::Round($totalBytes / 1GB, 2)) GB"
    Write-Host "   Espacio libre en $($destinoUnidad.DeviceID): $([math]::Round($destinoUnidad.FreeSpace / 1GB, 1)) GB"

    if ($totalBytes -gt $destinoUnidad.FreeSpace) {
        Write-Host ''
        Write-Host 'El respaldo no cabe en esa unidad.' -ForegroundColor Red
        Write-Host 'Usa una USB mas grande o libera espacio y vuelve a intentarlo.'
        return
    }

    $fecha = Get-Date -Format 'yyyy-MM-dd_HHmm'
    $carpetaDestino = Join-Path "$($destinoUnidad.DeviceID)\" "Respaldo-$env:COMPUTERNAME-$fecha"
    Write-Host ''
    Write-Host "Destino: $carpetaDestino"
    if (-not (Confirmar 'Iniciar el respaldo ahora?')) { return }

    New-Item -ItemType Directory -Path $carpetaDestino -Force | Out-Null
    $log = Join-Path $carpetaDestino 'respaldo-log.txt'
    $conError = @()

    foreach ($c in $carpetas) {
        $destinoCarpeta = Join-Path $carpetaDestino $c.Nombre
        Write-Host ''
        Write-Host "Copiando $($c.Nombre)..." -ForegroundColor Cyan
        # /E copia subcarpetas; sin /MIR, nunca borra en el destino.
        robocopy $c.Ruta $destinoCarpeta /E /COPY:DAT /DCOPY:T /R:1 /W:1 /NP /TEE "/LOG+:$log" | Out-Null
        # Robocopy: codigos 0 a 7 son correctos; 8 o mas es error.
        if ($LASTEXITCODE -ge 8) {
            $conError += $c.Nombre
            Write-Host "   $($c.Nombre) termino con errores (codigo $LASTEXITCODE). Revisa respaldo-log.txt" -ForegroundColor Yellow
        }
        else {
            Write-Host "   $($c.Nombre) listo." -ForegroundColor Green
        }
    }

    Write-Host ''
    if ($conError.Count -eq 0) {
        Write-Host "Respaldo terminado en $carpetaDestino" -ForegroundColor Green
    }
    else {
        Write-Host "Respaldo terminado con errores en: $($conError -join ', ')" -ForegroundColor Yellow
        Write-Host 'Los archivos en uso se omiten; cierra los programas abiertos y repite si hace falta.'
    }
    if (Confirmar 'Abrir la carpeta del respaldo?') {
        Start-Process explorer.exe $carpetaDestino
    }
}

function Respaldo-DocumentosGUI {
    Write-Host '--- Respaldo de documentos de modo gráfico ---' -ForegroundColor Cyan
    Write-Host '' 
    Descargar-ZipRepo `
        -Titulo 'Respaldo de documentos (GUI) - TeraCopy' `
        -ArchivoUrl 'teracopy.zip' `
        -NombreZip 'teracopy.zip' `
        -CarpetaDestino 'TeraCopy' `
        -TamanoAprox '11 MB'
}

function Menu-RespaldoDocumentos {
    do {
        Clear-Host
        Write-Host '==================================================' -ForegroundColor Cyan
        Write-Host '   MAINTENANCE - Respaldo de documentos' -ForegroundColor Cyan
        Write-Host '==================================================' -ForegroundColor Cyan
        Write-Host ''
        Write-Host ' Se respalda los datos usando Teracopy por consola o por GUI'
        Write-Host '  [ 1 ]. Respaldo de documentos a USB'
        Write-Host '  [ 2 ]. Respaldo de documentos (GUI)'
        Write-Host ''
        Write-Host '  [ 0 ]. Volver'
        Write-Host ''
        $op = Read-Host 'Elige una opcion: '
        Write-Host ''
        switch ($op.Trim()) {
            '1' { Respaldo-DocumentosUSB; Pausa }
            '2' { Respaldo-DocumentosGUI; Pausa }
            '0' { }
            default { Write-Host 'Opcion no valida.' -ForegroundColor Yellow; Pausa }
        }
    } while ($op.Trim() -ne '0')
}

# ---------------------- Submenu Office ----------------------

function Descargar-OfficeLTSC2024Oficial {
    Descargar-ZipRepo `
        -Titulo 'Descargar Microsoft Office 2024 oficial' `
        -ArchivoUrl 'Office_LTSC_Standard_2024-oficial.zip' `
        -NombreZip 'Office_LTSC_Standard_2024-oficial.zip' `
        -CarpetaDestino 'OfficeLTSCStandard-Installer' `
        -Ejecutable 'setup.exe' `
        -Argumentos '/configure configuration.xml'
}

function Descargar-Office {
    Descargar-ZipRepo `
        -Titulo 'Descargar Microsoft Office' `
        -ArchivoUrl 'Office%202019To2024-C2R-Installer.zip' `
        -NombreZip 'Office 2019To2024-C2R-Installer.zip' `
        -CarpetaDestino 'Office-Installer'
}

function Desinstalar-Office {
    Write-Host '--- Desinstalar Office (limpieza completa) ---' -ForegroundColor Cyan
    Write-Host 'ATENCION: este script cierra Office, borra sus carpetas y claves' -ForegroundColor Yellow
    Write-Host 'de registro, y REINICIA el equipo solo al terminar (10 segundos).' -ForegroundColor Yellow
    Write-Host 'Guarda tu trabajo y cierra tus documentos antes de seguir.'
    if (-not (Confirmar 'Continuar con la desinstalacion completa de Office?')) { return }
    if (-not (Confirmar 'Ultima confirmacion: se reiniciara el equipo. Continuar?')) { return }
    Ejecutar-ScriptRepo 'desintalacion_offices_full.ps1'
}

function Desinstalar-Office365 {
    Write-Host '--- Desinstalar Office 365 / Microsoft 365 ---' -ForegroundColor Cyan
    if (-not (Confirmar 'Continuar con la desinstalacion de Office 365?')) { return }
    Ejecutar-ScriptRepo 'Office365-Uninstaller.ps1'
}

function Ver-ActivacionOffice {
    Write-Host '--- Activacion de Microsoft Office ---' -ForegroundColor Cyan
    if (-not (Confirmar 'Continuar con activacion de Office?')) { return }
    Ejecutar-ScriptRepo 'Office-Comand-4ct1v473.ps1'
}

function Descargar-OfficeVersionesOficial {
    Write-Host '--- Descargar versiones Microsoft Offices (Oficial) ---' -ForegroundColor Cyan
    if (-not (Confirmar 'Se abrira el instalador oficial de versiones Microsoft Office. Continuar?')) { return }
    Ejecutar-ScriptRepo 'Instalador-Office-v21-v24.ps1'
}

function Menu-Office {
    do {
        Clear-Host
        Write-Host '==================================================' -ForegroundColor Cyan
        Write-Host '   MAINTENANCE - Microsoft Office' -ForegroundColor Cyan
        Write-Host '==================================================' -ForegroundColor Cyan
        Write-Host ''
        Write-Host '  [ 1 ]. Descargar Office LTSC Standard 2024 Oficial(Opcion rapida)'
        Write-Host '  [ 2 ]. Descargar versiones Microsoft Offices (Oficial)'
        Write-Host '  [ 3 ]. Descargar Microsoft Office C2R(No oficial)'
        Write-Host '  [ 4 ]. Desinstalar Office (limpieza completa, reinicia solo)'
        Write-Host '  [ 5 ]. Desinstalar Office 365'
        Write-Host '  [ 6 ]. Activacion de Office'
        Write-Host ''
        Write-Host '  [ 0 ]. Volver '
        Write-Host ''
        $op = Read-Host 'Elige una opcion'
        Write-Host ''
        switch ($op.Trim()) {
            '1' { Descargar-OfficeLTSC2024Oficial; Pausa }
            '2' { Descargar-OfficeVersionesOficial; Pausa }
            '3' { Descargar-Office; Pausa }
            '4' { Desinstalar-Office; Pausa }
            '5' { Desinstalar-Office365; Pausa }
            '6' { Ver-ActivacionOffice; Pausa }
            '0' { }
            default { Write-Host 'Opcion no valida.' -ForegroundColor Yellow; Pausa }
        }
    } while ($op.Trim() -ne '0')
}

# -------------------- Submenu Programas ---------------------

function Instalar-RustDesk {
    Write-Host '--- Instalar RustDesk ---' -ForegroundColor Cyan
    if (-not (Asegurar-Winget)) { return }
    $out = $null
    try {
        # Obtener la URL del instalador .exe x86_64 mas reciente desde GitHub
        $headers = @{ 'User-Agent' = 'PowerShell-Maintenance' }
        $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/rustdesk/rustdesk/releases/latest' -Headers $headers -ErrorAction Stop
        $asset = $release.assets | Where-Object { $_.name -like '*x86_64.exe' } | Select-Object -First 1
        if (-not $asset) {
            throw 'No se encontro el instalador x86_64.exe en el ultimo release de RustDesk.'
        }

        $out = Join-Path $env:TEMP $asset.name
        Write-Host "Descargando $($asset.name)..."
        Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $out -UseBasicParsing -ErrorAction Stop

        Write-Host 'Instalando RustDesk de forma silenciosa...'
        Start-Process -FilePath $out -ArgumentList '--silent-install' -Verb RunAs -Wait
        Write-Host 'RustDesk instalado.' -ForegroundColor Green
    }
    catch {
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    }
    finally {
        if ($out -and (Test-Path $out)) {
            Remove-Item -LiteralPath $out -Force -ErrorAction SilentlyContinue
        }
    }
}

function Instalar-Chrome {
    Write-Host '--- Instalar Google Chrome ---' -ForegroundColor Cyan
    if (-not (Asegurar-Winget)) { return }
    $Path = $env:TEMP
    $Installer = 'chrome_installer.exe'
    $destino = Join-Path $Path $Installer
    try {
        Write-Host 'Descargando Chrome desde Google...'
        Invoke-WebRequest -Uri 'https://dl.google.com/chrome/install/latest/chrome_installer.exe' -OutFile $destino -UseBasicParsing -ErrorAction Stop
        Write-Host 'Instalando (acepta el permiso de Administrador si aparece)...'
        Start-Process -FilePath $destino -Args '/silent /install' -Verb RunAs -Wait
        Write-Host 'Chrome instalado.' -ForegroundColor Green
    }
    catch {
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    }
    finally {
        if (Test-Path $destino) { Remove-Item $destino -Force -ErrorAction SilentlyContinue }
    }
}

function Instalar-Brave {
    Write-Host '--- Instalar Brave Browser ---' -ForegroundColor 
    if (-not (Asegurar-Winget)) { return }
    winget install --id Brave.Brave -e --silent --accept-source-agreements --accept-package-agreements

}

function Instalar-WinRAR {
    Descargar-ZipRepo `
        -Titulo 'Instalar WinRAR' `
        -ArchivoUrl 'WinRAR.v7.13.Final.ES.x64.zip' `
        -NombreZip 'WinRAR.v7.13.Final.ES.x64.zip' `
        -CarpetaDestino 'WinRAR.v7'
}

function Instalar-VLC {
    Write-Host '--- Instalar VLC Media Player ---' -ForegroundColor Cyan
    if (-not (Asegurar-Winget)) { return }
    winget install --id VideoLAN.VLC --exact --silent --accept-source-agreements --accept-package-agreements

}

function Instalar-SumatraPDF {
    Write-Host '--- Instalar Sumatra PDF ---' -ForegroundColor Cyan
    if (-not (Asegurar-Winget)) { return }
    winget install --id SumatraPDF.SumatraPDF --exact --silent --accept-source-agreements --accept-package-agreements
}

function Instalar-Filee {
    Write-Host '--- Instalar Filee ---' -ForegroundColor Cyan
    if (-not (Asegurar-Winget)) { return }
    winget install --id KnifeLemon.Filee --exact --silent --accept-source-agreements --accept-package-agreements
}

function Instalar-Todos {
    Write-Host '--- Instalar todos (kit basico) ---' -ForegroundColor Cyan
    Write-Host 'Se instalaran uno por uno:'
    Write-Host ' - Office LTSC Standard 2024 Oficial'
    Write-Host ' - RustDesk'
    Write-Host ' - Google Chrome'
    Write-Host ' - Brave'
    Write-Host ' - WinRAR'
    Write-Host ' - VLC'
    Write-Host ' - Sumatra PDF'
    Write-Host ' - Filee'
    Write-Host 'Si winget no existe, primero se ofrece instalarlo.'
    Write-Host ''
    if (-not (Confirmar 'Instalar todos ahora?')) { return }

    $programas = @(
        @{ Nombre = 'Office LTSC Standard 2024 Oficial'; Funcion = 'Descargar-OfficeLTSC2024Oficial' }
        @{ Nombre = 'RustDesk'; Funcion = 'Instalar-RustDesk' }
        @{ Nombre = 'Google Chrome'; Funcion = 'Instalar-Chrome' }
        @{ Nombre = 'Brave Browser'; Funcion = 'Instalar-Brave' }
        @{ Nombre = 'WinRAR'; Funcion = 'Instalar-WinRAR' }
        @{ Nombre = 'VLC Media Player'; Funcion = 'Instalar-VLC' }
        @{ Nombre = 'Sumatra PDF'; Funcion = 'Instalar-SumatraPDF' }
        @{ Nombre = 'Filee'; Funcion = 'Instalar-Filee' }
    )

    $i = 0
    foreach ($p in $programas) {
        $i++
        Write-Host ''
        Write-Host "[$i/$($programas.Count)] $($p.Nombre)" -ForegroundColor Cyan
        try {
            & $p.Funcion
        }
        catch {
            Write-Host "Error con $($p.Nombre): $($_.Exception.Message)" -ForegroundColor Red
            Write-Host 'Se continua con el siguiente programa.'
        }
    }

    Write-Host ''
    Write-Host 'Proceso terminado. Revisa arriba si algun programa marco error.' -ForegroundColor Green
}

function Get-WingetPackages {
    param([string[]]$Arguments)

    $prevEncoding = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $RawLines = & winget @Arguments 2>$null
    }
    finally {
        [Console]::OutputEncoding = $prevEncoding
    }

    if ($LASTEXITCODE -ne 0 -or -not $RawLines) { return @() }

    $Lines = @($RawLines | ForEach-Object {
        $text = "$_".Split("`r")[-1]
        if (-not [string]::IsNullOrWhiteSpace($text)) { $text }
    })

    $SepIndex = -1
    for ($i = 1; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -match '^-{10,}') { $SepIndex = $i; break }
    }
    if ($SepIndex -lt 1) { return @() }

    $Header = $Lines[$SepIndex - 1]
    $IdStart = $Header.IndexOf('Id')
    if ($IdStart -lt 0) { return @() }

    $VerMatch = [regex]::Match($Header.Substring($IdStart), '\s+(Version|Versi[oó]n)\b')
    $VerStart = if ($VerMatch.Success) {
        $IdStart + $VerMatch.Index + ($VerMatch.Value.Length - $VerMatch.Groups[1].Value.Length)
    } else { -1 }

    $NextColStart = -1
    if ($VerStart -ge 0) {
        $AfterVer = $Header.Substring($VerStart)
        $NextMatch = [regex]::Match($AfterVer, '^(?:Version|Versi[oó]n)\s+\S')
        if ($NextMatch.Success) { $NextColStart = $VerStart + $NextMatch.Length - 1 }
    }

    $Packages = @{}
    for ($i = $SepIndex + 1; $i -lt $Lines.Count; $i++) {
        $Line = $Lines[$i]
        if ($Line.Length -le $IdStart) { continue }

        $Name = $Line.Substring(0, $IdStart).Trim()
        if ($VerStart -gt $IdStart -and $Line.Length -gt $VerStart) {
            $Id = $Line.Substring($IdStart, $VerStart - $IdStart).Trim()
            if ($NextColStart -gt $VerStart -and $Line.Length -gt $NextColStart) {
                $Version = $Line.Substring($VerStart, $NextColStart - $VerStart).Trim()
            }
            else {
                $Version = $Line.Substring($VerStart).Trim()
            }
        }
        else {
            $Rest = $Line.Substring($IdStart).Trim() -split '\s{2,}'
            $Id = if ($Rest.Count -ge 1) { $Rest[0].Trim() } else { '' }
            $Version = if ($Rest.Count -ge 2) { $Rest[1].Trim() } else { '' }
        }

        if ([string]::IsNullOrWhiteSpace($Name) -or [string]::IsNullOrWhiteSpace($Id)) { continue }

        $Key = $Id.ToLowerInvariant()
        if (-not $Packages.ContainsKey($Key)) {
            $Packages[$Key] = [PSCustomObject]@{
                Name    = $Name
                Id      = $Id
                Version = $Version
            }
        }
    }

    return @($Packages.Values | Sort-Object Name)
}

function Show-WingetPackages {
    param($Packages)

    Clear-Host
    Write-Host '==================================================' -ForegroundColor Cyan
    Write-Host '                RESULTADOS WINGET' -ForegroundColor Cyan
    Write-Host '==================================================' -ForegroundColor Cyan

    for ($i = 0; $i -lt $Packages.Count; $i++) {
        Write-Host ''
        Write-Host "[$($i + 1)] $($Packages[$i].Name)" -ForegroundColor Green
        Write-Host "    ID: $($Packages[$i].Id)" -ForegroundColor Gray
        Write-Host "    Version: $($Packages[$i].Version)" -ForegroundColor Gray
    }

    Write-Host ''
    Write-Host '==================================================' -ForegroundColor Cyan
}

function Install-WingetSelection {
    param($Packages)

    Clear-Host
    Write-Host 'PAQUETES SELECCIONADOS' -ForegroundColor Cyan
    foreach ($Package in $Packages) {
        Write-Host "$($Package.Name) [$($Package.Id)]" -ForegroundColor Green
    }

    Write-Host ''
    if (-not (Confirmar 'Deseas continuar?')) {
        Write-Host 'Operacion cancelada.' -ForegroundColor Yellow
        return
    }

    $UseSilent = Confirmar 'Instalacion silenciosa?'

    foreach ($Package in $Packages) {
        Write-Host "`nInstalando $($Package.Name)..." -ForegroundColor Cyan
        $Arguments = @(
            'install',
            '--id', $Package.Id,
            '--exact',
            '--accept-package-agreements',
            '--accept-source-agreements'
        )
        if ($UseSilent) { $Arguments += '--silent' }

        & winget @Arguments
        if ($LASTEXITCODE -eq 0) {
            Write-Host 'Instalacion completada.' -ForegroundColor Green
        }
        else {
            Write-Host "Error al instalar $($Package.Name). Codigo: $LASTEXITCODE" -ForegroundColor Red
        }
    }
}

function Search-Applications {
    Write-Host '--- Buscar e instalar con WinGet ---' -ForegroundColor Cyan
    if (-not (Asegurar-Winget)) { return }

    $Query = Read-Host 'Nombre del software a buscar'
    if ([string]::IsNullOrWhiteSpace($Query)) { return }

    Write-Host 'Consultando repositorios...' -ForegroundColor Yellow
    $Packages = @(Get-WingetPackages -Arguments @(
        'search',
        $Query,
        '--accept-source-agreements'
    ))

    if ($Packages.Count -eq 0) {
        Write-Host "No se encontraron paquetes para '$Query'." -ForegroundColor Yellow
        return
    }

    Show-WingetPackages $Packages
    Write-Host '[0] Cancelar'
    $Selection = Read-Host "`nSelecciona los paquetes (Ejemplo: 1,2,3)"
    if ($Selection.Trim() -eq '0' -or [string]::IsNullOrWhiteSpace($Selection)) { return }

    $Indexes = @($Selection -split ',' | ForEach-Object { $_.Trim() })
    $SelectedPackages = @()
    foreach ($Index in $Indexes) {
        if ($Index -notmatch '^\d+$' -or [int]$Index -lt 1 -or [int]$Index -gt $Packages.Count) {
            Write-Host 'Seleccion no valida.' -ForegroundColor Red
            return
        }
        $SelectedPackages += $Packages[[int]$Index - 1]
    }

    $SelectedPackages = @($SelectedPackages | Sort-Object Id -Unique)
    Install-WingetSelection $SelectedPackages
}

function Menu-Programas {
    do {
        Clear-Host
        Write-Host '==================================================' -ForegroundColor Cyan
        Write-Host '   MAINTENANCE - Descargar programas' -ForegroundColor Cyan
        Write-Host '==================================================' -ForegroundColor Cyan
        Write-Host ''
        Write-Host '  [  1 ]. Descargar Office LTSC Standard 2024 Oficial(Opcion rapida)'
        Write-Host '  [  2 ]. RustDesk'
        Write-Host '  [  3 ]. Google Chrome'
        Write-Host '  [  4 ]. Brave Browser'
        Write-Host '  [  5 ]. WinRAR'
        Write-Host '  [  6 ]. VLC Media Player'
        Write-Host '  [  7 ]. Sumatra PDF'
        Write-Host '  [  8 ]. Filee ( Conversor de archivos Offline)'
        Write-Host ''
        Write-Host '  [  9 ].    * Instalar todos *'
        Write-Host '_________________________________________________'
        Write-Host ''
        Write-Host '  [ 10 ]. Buscar e instalar cualquier programa (WinGet)'
        Write-Host ''
        Write-Host '_________________________________________________'
        Write-Host ''
        Write-Host '  [  0 ]. Volver '
        Write-Host ''
        $op = Read-Host 'Elige una opcion'
        Write-Host ''
        switch ($op.Trim()) {
            '1' { Descargar-OfficeLTSC2024Oficial; Pausa }
            '2' { Instalar-RustDesk; Pausa }
            '3' { Instalar-Chrome; Pausa }
            '4' { Instalar-Brave; Pausa }
            '5' { Instalar-WinRAR; Pausa }
            '6' { Instalar-VLC; Pausa }
            '7' { Instalar-SumatraPDF; Pausa }
            '8' { Instalar-Filee; Pausa }
            '9' { Instalar-Todos; Pausa }
            '10' { Search-Applications; Pausa }
            '0' { }
            default { Write-Host 'Opcion no valida.' -ForegroundColor Yellow; Pausa }
        }
    } while ($op.Trim() -ne '0')
}

# ----------------------- Menu principal ---------------------

do {
    Clear-Host
    Write-Host '==================================================' -ForegroundColor Cyan
    Write-Host '   MAINTENANCE - Mantenimiento de computadoras' -ForegroundColor Cyan
    Write-Host '==================================================' -ForegroundColor Cyan
    if (Test-Admin) {
        Write-Host '   Ejecutando como Administrador' -ForegroundColor Green
    }
    else {
        Write-Host '   Sin permisos de Administrador (algunas opciones los piden)' -ForegroundColor Yellow
    }
    Write-Host ''
    Write-Host '================== SISTEMA =====================' -ForegroundColor Magenta
    Write-Host '  [ 1 ]. Informacion del sistema'
    Write-Host '  [ 2 ]. Inventario de software'
    Write-Host '  [ 3 ]. Analizar estado del disco duro'
    Write-Host ''
    Write-Host '=========== RESPALDO DE INFORMACION =============' -ForegroundColor Magenta
    Write-Host '  [ 4 ]. Respaldo de documentos'
    Write-Host '  [ 5 ]. Respaldar contrasenas Wi-Fi'
    Write-Host '  [ 6 ]. Respaldo completo (Info + Software + Wi-Fi)'
    Write-Host ''
    Write-Host '================== ANTIVIRUS ====================' -ForegroundColor Magenta
    Write-Host '  [ 7 ]. Deshabilitar antivirus'
    Write-Host ''
    Write-Host '============== MICROSOFT OFFICE =================' -ForegroundColor Magenta
    Write-Host '  [ 8 ]. Microsoft Office'
    Write-Host ''
    Write-Host '================ PROGRAMAS ======================' -ForegroundColor Magenta
    Write-Host '  [ 9 ]. Descargar programas'
    Write-Host ''
    Write-Host '=============== LIMPIADORES =====================' -ForegroundColor Magenta
    Write-Host '  [ 10 ] . Limpiar archivos temporales'
    Write-Host '  [ 11 ] . Limpiar cache DNS y restablecer red'
    Write-Host '  [ 12 ] . Limpiar PowerShell (historial)'
    Write-Host ''
    Write-Host '=================================================' -ForegroundColor Magenta
    Write-Host '                        [ 13 ]. Reiniciar equipo'
    Write-Host ''
    Write-Host '                        [  0 ]. Salir'
    Write-Host ''

    $opcion = Read-Host 'Elige una opcion: '
    Write-Host ''

    switch ($opcion.Trim()) {
        '1' { Mostrar-InfoSistema }
        '2' { Inventario-Software; Pausa }
        '3' { Analizar-DiscoDuro; Pausa }
        '4' { Menu-RespaldoDocumentos }
        '5' { Respaldar-WiFi; Pausa }
        '6' { Invoke-PreFormateoCompleto; Pausa }
        '7' { Abrir-Antivirus; Pausa }
        '8' { Menu-Office }
        '9' { Menu-Programas }
        '10' { Limpiar-Temporales; Pausa }
        '11' { Limpiar-DNS; Pausa }
        '12' { Limpiar-PowerShell; Pausa }
        '13' { Reiniciar-Equipo }
        '0' {
            # Al salir: limpia el historial de PowerShell y la pantalla (CLS).
            Clear-Host
            Write-Host ''
            Write-Host ' ============================================================== ' -ForegroundColor Red
            Write-Host ''
            Write-Host ' ████   ███   ███  █████     ████ █   █  ████ █████ █████ █   █ ' -ForegroundColor Red
            Write-Host ' █   █ █   █ █   █   █      █      █ █  █       █   █     ██ ██ ' -ForegroundColor Red
            Write-Host ' ████  █   █ █   █   █       ███    █    ███    █   ████  █ █ █ ' -ForegroundColor Red
            Write-Host ' █  █  █   █ █   █   █          █   █       █   █   █     █   █ ' -ForegroundColor Red
            Write-Host ' █   █  ███   ███    █      ████    █   ████    █   █████ █   █ ' -ForegroundColor Red
            Write-Host ''
            Write-Host 'Versión 3.1'
            Write-Host ''
            Write-Host ' =============================================================== ' -ForegroundColor Red
            Write-Host ''
            Write-Host 'Hasta luego.'
            Write-Host ''
            Write-Host ''
            Limpiar-PowerShell -LimpiarDescargas
            Pausa
            Clear-Host
           
        }
        default { Write-Host 'Opcion no valida, elige un numero del 0 al 13.' -ForegroundColor Yellow; Pausa }
    }
} while ($opcion.Trim() -ne '0')
