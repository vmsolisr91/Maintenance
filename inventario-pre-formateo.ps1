# Inventario antes de formatear - solo lectura, sin Administrador
# Crea una carpeta en el Escritorio con el resumen del equipo y la lista
# de programas instalados, para saber que reinstalar despues.
# No instala, no desinstala y no cambia nada del sistema.

$ErrorActionPreference = "SilentlyContinue"
$fecha = Get-Date -Format "yyyy-MM-dd_HHmm"
$equipo = $env:COMPUTERNAME
$carpeta = Join-Path ([Environment]::GetFolderPath("Desktop")) "Inventario-$equipo-$fecha"
New-Item -ItemType Directory -Path $carpeta -Force | Out-Null

# --- Programas instalados (registro de desinstalacion, 64 y 32 bits) ---
$rutas = @(
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*"
)
$programas = Get-ItemProperty $rutas |
    Where-Object { $_.DisplayName -and
        $_.Publisher -notmatch 'Microsoft Corporation|Windows' } |
    Select-Object @{n="Programa";e={$_.DisplayName}},
                  @{n="Version";e={$_.DisplayVersion}},
                  @{n="Editor";e={$_.Publisher}},
                  @{n="FechaInstalacion";e={$_.InstallDate}} |
    Sort-Object Programa -Unique

$programas | Export-Csv (Join-Path $carpeta "programas-instalados.csv") -NoTypeInformation -Encoding UTF8

# --- Lista de winget, si esta disponible (sirve para reinstalar en lote) ---
if (Get-Command winget -ErrorAction SilentlyContinue) {
    winget export -o (Join-Path $carpeta "winget.json") --accept-source-agreements | Out-Null
}

# --- Resumen del equipo ---
$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem
$discos = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" |
    ForEach-Object { "  {0} {1} GB libres de {2} GB" -f $_.DeviceID,
        [math]::Round($_.FreeSpace/1GB,1), [math]::Round($_.Size/1GB,1) }
$impresoras = (Get-Printer | Select-Object -ExpandProperty Name) -join ", "
$red = Get-NetIPConfiguration |
    Where-Object { $_.IPv4Address } |
    ForEach-Object { "  {0}: {1} (puerta {2})" -f $_.InterfaceAlias,
        $_.IPv4Address.IPAddress, $_.IPv4DefaultGateway.NextHop }

$resumen = @(
    "Inventario de $equipo - $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
    "Equipo: $($cs.Manufacturer) $($cs.Model)"
    "Windows: $($os.Caption) $($os.Version) ($($os.OSArchitecture))"
    "RAM: $([math]::Round($cs.TotalPhysicalMemory/1GB,1)) GB"
    "Usuario: $env:USERNAME"
    ""
    "Discos:"
    $discos
    ""
    "Red:"
    $red
    ""
    "Impresoras: $impresoras"
    ""
    "Programas instalados: $($programas.Count) (ver programas-instalados.csv)"
)
$resumen | Out-File (Join-Path $carpeta "resumen.txt") -Encoding UTF8

Write-Host ""
Write-Host "Listo. Inventario guardado en:" -ForegroundColor Green
Write-Host "  $carpeta"
Write-Host "  - resumen.txt"
Write-Host "  - programas-instalados.csv ($($programas.Count) programas)"
if (Test-Path (Join-Path $carpeta "winget.json")) {
    Write-Host "  - winget.json (para reinstalar en lote con: winget import -i winget.json)"
}
Write-Host ""
Read-Host "Presiona Enter para abrir la carpeta"
Invoke-Item $carpeta
