# SolutecStore | Instalador Microsoft Office en linea
# Ejecutar como administrador. Requiere Internet y licencia valida.
$ErrorActionPreference = 'Stop'
$admin = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $admin.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Abra PowerShell como administrador.' -ForegroundColor Red
    return
}
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$products = [ordered]@{
    '1' = @{Name = 'Office 2021 LTSC Professional Plus'; ID = 'ProPlus2021Volume'; Channel = 'PerpetualVL2021' }
    '2' = @{Name = 'Office 2021 Professional Plus Retail'; ID = 'ProPlus2021Retail'; Channel = 'Current' }
    '3' = @{Name = 'Office 2024 LTSC Professional Plus'; ID = 'ProPlus2024Volume'; Channel = 'PerpetualVL2024' }
    '4' = @{Name = 'Office 2024 Professional Plus Retail'; ID = 'ProPlus2024Retail'; Channel = 'Current' }
    '5' = @{Name = 'Project Professional 2021 (Volumen)'; ID = 'ProjectPro2021Volume'; Channel = 'PerpetualVL2021' }
    '6' = @{Name = 'Project Professional 2024 (Volumen)'; ID = 'ProjectPro2024Volume'; Channel = 'PerpetualVL2024' }
    '7' = @{Name = 'Visio LTSC Professional 2021'; ID = 'VisioPro2021Volume'; Channel = 'PerpetualVL2021' }
    '8' = @{Name = 'Visio LTSC Professional 2024'; ID = 'VisioPro2024Volume'; Channel = 'PerpetualVL2024' }
    '9' = @{Name = 'Microsoft 365 / Office 365'; ID = 'O365ProPlusRetail'; Channel = 'Current' }
}
$languages = [ordered]@{
    '1' = @{Name = 'Español'; ID = 'es-es' }
    '2' = @{Name = 'Inglés'; ID = 'en-us' }
    # '3' = @{Name = 'Francés'; ID = 'fr-fr' }
    # '4' = @{Name = 'Italiano'; ID = 'it-it' }
    # '5' = @{Name = 'Alemán'; ID = 'de-de' }
    # '6' = @{Name = 'Portugués (Brasil)'; ID = 'pt-br' }
    # '7' = @{Name = 'Portugués (Portugal)'; ID = 'pt-pt' }
}
function Read-Choice($prompt, $allowed) {
    do {
        $choice = (Read-Host $prompt).Trim()
        if ($allowed -contains $choice) { return $choice }
        Write-Host 'Opcion invalida.' -ForegroundColor Yellow
    } while ($true)
}
function Test-MicrosoftSignature($file) {
    $sig = Get-AuthenticodeSignature -FilePath $file
    if ($sig.Status -ne 'Valid' -or -not $sig.SignerCertificate -or
        $sig.SignerCertificate.Subject -notmatch '(?i)(?:CN|O)=Microsoft Corporation(?:,|$)') {
        throw "No se pudo validar la firma oficial de Microsoft: $file"
    }
}
function Get-ODT($folder) {
    $pages = @('https://www.microsoft.com/en-us/download/details.aspx?id=49117',
        'https://www.microsoft.com/en-us/download/confirmation.aspx?id=49117')
    $odt = Join-Path $folder 'odt.exe'
    $ok = $false
    foreach ($page in $pages) {
        try {
            $html = [Net.WebUtility]::HtmlDecode((Invoke-WebRequest -Uri $page -UseBasicParsing -TimeoutSec 45).Content)
            $html = $html.Replace('\/', '/')
            $links = [regex]::Matches($html, '(?i)https://download\.microsoft\.com/download/[^\s"''<>\\]+?/officedeploymenttool_[0-9-]+\.exe') |
            ForEach-Object { $_.Value } | Select-Object -Unique
            foreach ($url in $links) {
                try {
                    Write-Host 'Descargando Office Deployment Tool...' -ForegroundColor Cyan
                    Invoke-WebRequest -Uri $url -OutFile $odt -UseBasicParsing -TimeoutSec 180
                    Test-MicrosoftSignature $odt
                    $ok = $true; break
                }
                catch { Write-Warning $_.Exception.Message }
            }
            if ($ok) { break }
        }
        catch { Write-Warning $_.Exception.Message }
    }
    if (-not $ok) {
        Write-Host 'Descargue el ODT desde la pagina oficial:' -ForegroundColor Yellow
        Write-Host $pages[0]
        Start-Process $pages[0]
        $local = (Read-Host 'Ruta completa del EXE descargado (0 para cancelar)').Trim().Trim('"')
        if ($local -eq '0') { throw 'Operacion cancelada.' }
        Test-MicrosoftSignature $local
        Copy-Item -LiteralPath $local -Destination $odt -Force
        Test-MicrosoftSignature $odt
    }
    $p = Start-Process -FilePath $odt -ArgumentList ('/quiet /extract:"{0}"' -f $folder) -Wait -PassThru
    $setup = Join-Path $folder 'setup.exe'
    if ($p.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $setup)) {
        throw "Error al extraer ODT: $($p.ExitCode)"
    }
    Test-MicrosoftSignature $setup
    return $setup
}
$setup = $null
$folder = $null
do {
    Clear-Host
    Write-Host '==================================================' -ForegroundColor Cyan
    Write-Host '   MAINTENANCE - INSTALADOR MICROSOFT OFFICE' -ForegroundColor Cyan
    Write-Host '==================================================' -ForegroundColor Cyan
    foreach ($key in $products.Keys) { Write-Host "[$key] $($products[$key].Name)" }
    Write-Host ''
    Write-Host '[ 0 ]. Salir'
    Write-Host ''
    $pick = Read-Choice 'Elige una opcion: ' (@($products.Keys) + '0')
    if ($pick -eq '0') { break }
    $product = $products[$pick].Clone()
    if ($pick -eq '9') {
        Write-Host ''
        Write-Host '[1] Enterprise E3/E5'
        Write-Host '[2] Business Standard/Premium'
        Write-Host '[3] Personal/Familia'
        Write-Host '[0] Volver'
        $plan = Read-Choice 'Plan de Microsoft 365: ' @('0', '1', '2', '3')
        if ($plan -eq '0') { continue }
        switch ($plan) {
            '2' { $product.ID = 'O365BusinessRetail' }
            '3' { $product.ID = 'O365HomePremRetail' }
        }
    }
    Write-Host 'Seleccione el idioma:' -ForegroundColor Yellow
    foreach ($key in $languages.Keys) { Write-Host "[$key] $($languages[$key].Name)" }
    Write-Host '[0] Volver'
    $lang = Read-Choice 'Idioma' (@($languages.Keys) + '0')
    if ($lang -eq '0') { continue }
    $language = $languages[$lang]
    $existing = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
    if ($existing.Platform -eq 'x86') { $arch = '32' }
    elseif ($existing.Platform -eq 'x64') { $arch = '64' }
    elseif ([Environment]::Is64BitOperatingSystem) {
        Write-Host '[1] 64 bits (recomendado)  [2] 32 bits'
        $bits = Read-Choice 'Arquitectura' @('1', '2')
        if ($bits -eq '1') { $arch = '64' } else { $arch = '32' }
    }
    else { $arch = '32' }
    Write-Host "Producto: $($product.Name) | $($product.ID)" -ForegroundColor Cyan
    Write-Host "Idioma: $($language.Name) | Arquitectura: $arch bits"
    if ($existing.ProductReleaseIds) {
        Write-Warning "Office existente: $($existing.ProductReleaseIds). Revise compatibilidad de canales y ediciones."
    }
    Write-Host 'Cierre las aplicaciones de Office. Al confirmar acepta los terminos de licencia.'
    if ((Read-Choice 'Instalar? (S/N)' @('S', 'N')) -ne 'S') { continue }
    try {
        if (-not $setup -or -not (Test-Path -LiteralPath $setup)) {
            $folder = Join-Path $env:TEMP ('SolutecStore-Office-' + [guid]::NewGuid().ToString('N'))
            New-Item -ItemType Directory -Path $folder | Out-Null
            $setup = Get-ODT $folder
        }
        $config = Join-Path $folder 'configuration.xml'
        $xml = @"
<Configuration>
  <Add OfficeClientEdition="$arch" Channel="$($product.Channel)">
    <Product ID="$($product.ID)">
      <Language ID="$($language.ID)" />
    </Product>
  </Add>
  <Display Level="Full" AcceptEULA="TRUE" />
  <Updates Enabled="TRUE" />
</Configuration>
"@
        ([xml]$xml).Save($config)
        Write-Host 'Descargando e instalando desde Microsoft...' -ForegroundColor Cyan
        $p = Start-Process -FilePath $setup -ArgumentList ('/configure "{0}"' -f $config) -WorkingDirectory $folder -Wait -PassThru
        if ($p.ExitCode -ne 0) { throw "Error de instalacion: $($p.ExitCode). Revise los registros en %TEMP%." }
        Write-Host 'ODT finalizo correctamente. Active con su licencia o cuenta.' -ForegroundColor Green
    }
    catch { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red }
    $null = Read-Host 'Presione Enter para regresar al menu'
} while ($true)
Write-Host 'Gracias por utilizar SolutecStore.' -ForegroundColor Cyan
