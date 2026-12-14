# Verificar si PowerShell se está ejecutando como administrador
$esAdministrador = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)

# Solicitar permisos de administrador si es necesario
if (-not $esAdministrador) {
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoExit -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}

Write-Host "Iniciando ejecución..." -ForegroundColor Cyan

# Descargar y ejecutar el script remoto
irm https://get.activated.win | iex

Write-Host "Proceso finalizado." -ForegroundColor Green
