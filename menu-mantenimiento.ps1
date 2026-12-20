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
        [string]$TamanoAprox = '28 MB'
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
    if (-not (Confirmar 'Descargar y descomprimir?')) { return }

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
        Write-Host 'Abri la carpeta para que ejecutes el instalador que necesites.'
    }
    catch {
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    }
}

# ------------------- Opciones principales -------------------

function Mostrar-InfoSistema {
    Write-Host '--- Informacion del sistema ---' -ForegroundColor Cyan
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $cs = Get-CimInstance Win32_ComputerSystem
        $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
        Write-Host "Equipo:        $env:COMPUTERNAME"
        Write-Host "Usuario:       $env:USERNAME"
        Write-Host "Sistema:       $($os.Caption) $($os.OSArchitecture)" -ForegroundColor Green 
        Write-Host "Arquitectura:  $($os.OSArchitecture)" -ForegroundColor Green 
        Write-Host "Version:       $($os.Version)  Build $($os.BuildNumber)"
        Write-Host "Fabricante:    $($cs.Manufacturer) $($cs.Model)"
        Write-Host "Procesador:    $($cpu.Name)"
        Write-Host ("RAM total:     {0:N1} GB" -f ($cs.TotalPhysicalMemory / 1GB))
        Write-Host ("RAM libre:     {0:N1} GB" -f ($os.FreePhysicalMemory / 1MB))
        Write-Host "Ultimo inicio: $($os.LastBootUpTime)"
        if (Test-Admin) { Write-Host 'Administrador: Si' } else { Write-Host 'Administrador: No' }
    }
    catch {
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    }
}

function Abrir-Antivirus {
    Write-Host '--- Deshabilitar temporalmente el antivirus ---' -ForegroundColor Cyan
    if (-not (Confirmar 'Se deshabilitara temporalmente el antivirus. Continuar?')) { return }
    Ejecutar-ScriptRepo 'WindowsSecurityManager.ps1'
}

function Inventario-Software {
    Write-Host '--- Inventario de software ---' -ForegroundColor Cyan
    if (-not (Confirmar 'Se generara un inventario del equipo y programas instalados en el Escritorio. Continuar?')) { return }
    Ejecutar-ScriptRepo 'inventario-pre-formateo.ps1'
}

function Limpiar-Temporales {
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
    Write-Host '--- Limpiar cache DNS ---' -ForegroundColor Cyan
    try {
        ipconfig /flushdns | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "ipconfig devolvio codigo $LASTEXITCODE" }
        Write-Host 'Cache DNS limpiada.' -ForegroundColor Green
    }
    catch {
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    }
}

function Limpiar-PowerShell {
    param(
        [switch]$SinConfirmar,
        [switch]$NoAbrirCarpeta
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
        $rutaHistorial = (Get-PSReadLineOption).HistorySavePath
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
}

function Reiniciar-Equipo {
    Write-Host '--- Reiniciar equipo ---' -ForegroundColor Cyan
    Write-Host 'Guarda tu trabajo antes de continuar.' -ForegroundColor Yellow
    if (-not (Confirmar 'Seguro que quieres reiniciar ahora?')) { return }
    if (-not (Confirmar 'Ultima confirmacion: reiniciar?')) { return }
    Restart-Computer -Force
}

# ---------------------- Submenu Office ----------------------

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

function Menu-Office {
    do {
        Clear-Host
        Write-Host '==================================================' -ForegroundColor Cyan
        Write-Host '   MAINTENANCE - Microsoft Office' -ForegroundColor Cyan
        Write-Host '==================================================' -ForegroundColor Cyan
        Write-Host ''
        Write-Host '   1. Descargar Microsoft Office'
        Write-Host '   2. Desinstalar Office (limpieza completa, reinicia solo)'
        Write-Host '   3. Desinstalar Office 365'
        Write-Host '   4. Activacion de Office'
        Write-Host '   0. Volver al menu principal'
        Write-Host ''
        $op = Read-Host 'Elige una opcion'
        Write-Host ''
        switch ($op.Trim()) {
            '1' { Descargar-Office; Pausa }
            '2' { Desinstalar-Office; Pausa }
            '3' { Desinstalar-Office365; Pausa }
            '4' { Ver-ActivacionOffice; Pausa }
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
    winget install --id Brave.Brave -e --accept-package-agreements --accept-source-agreements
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
    winget install --id VideoLAN.VLC --exact --accept-source-agreements --accept-package-agreements
}

function Instalar-SumatraPDF {
    Write-Host '--- Instalar Sumatra PDF ---' -ForegroundColor Cyan
    if (-not (Asegurar-Winget)) { return }
    winget install --id SumatraPDF.SumatraPDF --exact --silent --accept-source-agreements --accept-package-agreements
}

function Menu-Programas {
    do {
        Clear-Host
        Write-Host '==================================================' -ForegroundColor Cyan
        Write-Host '   MAINTENANCE - Descargar programas' -ForegroundColor Cyan
        Write-Host '==================================================' -ForegroundColor Cyan
        Write-Host ''
        Write-Host '   1. RustDesk'
        Write-Host '   2. Google Chrome'
        Write-Host '   3. Brave Browser'
        Write-Host '   4. WinRAR'
        Write-Host '   5. VLC Media Player'
        Write-Host '   6. Sumatra PDF'
        Write-Host '   0. Volver al menu principal'
        Write-Host ''
        $op = Read-Host 'Elige una opcion'
        Write-Host ''
        switch ($op.Trim()) {
            '1' { Instalar-RustDesk; Pausa }
            '2' { Instalar-Chrome; Pausa }
            '3' { Instalar-Brave; Pausa }
            '4' { Instalar-WinRAR; Pausa }
            '5' { Instalar-VLC; Pausa }
            '6' { Instalar-SumatraPDF; Pausa }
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
    Write-Host '   1. Informacion del sistema'
    Write-Host '   2. Inventario de software'
    Write-Host ''
    Write-Host '================== ANTIVIRUS ====================' -ForegroundColor Magenta
    Write-Host '   3. Deshabilitar antivirus'
    Write-Host ''
    Write-Host '============== MICROSOFT OFFICE =================' -ForegroundColor Magenta
    Write-Host '   4. Microsoft Office'
    Write-Host ''
    Write-Host '================ PROGRAMAS ======================' -ForegroundColor Magenta
    Write-Host '   5. Descargar programas'
    Write-Host ''
    Write-Host '=============== LIMPIADORES =====================' -ForegroundColor Magenta
    Write-Host '   6. Limpiar archivos temporales'
    Write-Host '   7. Limpiar cache DNS'
    Write-Host '   8. Limpiar PowerShell (historial)'
    Write-Host ''
    Write-Host '=================================================' -ForegroundColor Magenta
    Write-Host '   9. Reiniciar equipo'
    Write-Host '   0. Salir'
    Write-Host ''

    $opcion = Read-Host 'Elige una opcion'
    Write-Host ''

    switch ($opcion.Trim()) {
        '1' { Mostrar-InfoSistema; Pausa }
        '2' { Inventario-Software; Pausa }
        '3' { Abrir-Antivirus; Pausa }
        '4' { Menu-Office }
        '5' { Menu-Programas }
        '6' { Limpiar-Temporales; Pausa }
        '7' { Limpiar-DNS; Pausa }
        '8' { Limpiar-PowerShell; Pausa }
        '9' { Reiniciar-Equipo }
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
            Limpiar-PowerShell #-SinConfirmar -NoAbrirCarpeta
            Clear-Host
           
        }
        default { Write-Host 'Opcion no valida, elige un numero del 0 al 9.' -ForegroundColor Yellow; Pausa }
    }
} while ($opcion.Trim() -ne '0')
