# ============================================================
#  MAINTENANCE - Proteccion de Windows temporal
#  Deshabilita TEMPORALMENTE mientras instalas un programa:
#   - Proteccion en tiempo real de Microsoft Defender
#   - Control de aplicaciones y navegador (Proteccion basada en reputacion):
#     * Comprobar aplicaciones y archivos
#     * SmartScreen para Microsoft Edge
#     * Bloqueo de aplicaciones potencialmente no deseadas (Defender y Edge)
#     * SmartScreen para aplicaciones de Microsoft Store
#     * Proteccion contra suplantacion de identidad (phishing)
#  Al presionar Enter restaura los valores originales.
#
#  Uso: PowerShell como Administrador
#       .\WindowsSecurityManager.ps1
#
#  Notas:
#  - No desactiva el firewall, el aislamiento del nucleo,
#    la proteccion contra vulnerabilidades (exploit) ni el
#    Control inteligente de aplicaciones (Smart App Control),
#    porque ese ultimo no se puede volver a encender sin
#    restablecer Windows.
#  - Si la proteccion contra alteraciones (Tamper Protection)
#    esta activada, Windows puede bloquear algunos cambios;
#    el script abre la ventana de Seguridad de Windows para
#    apagar manualmente lo que no se pudo por script.
#  - Cierra Microsoft Edge antes de correrlo, para que no
#    sobrescriba su configuracion al salir.
#  - Usalo solo en tu computadora y con instaladores de
#    confianza. No cierres esta ventana hasta que confirme
#    que todo se reactivo.
# ============================================================

function Deshabilitar-ProteccionTemporal {
    Write-Host '--- Deshabilitar proteccion de Windows (temporal) ---' -ForegroundColor Cyan

    $identidad = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identidad)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Host 'Ejecuta PowerShell como Administrador y vuelve a intentarlo.' -ForegroundColor Yellow
        return
    }

    if (-not (Get-Command Get-MpComputerStatus -ErrorAction SilentlyContinue)) {
        Write-Host 'No se encontro Microsoft Defender en este equipo.' -ForegroundColor Yellow
        return
    }

    if (Get-Process msedge -ErrorAction SilentlyContinue) {
        Write-Host 'Microsoft Edge esta abierto. Cierralo antes de continuar,' -ForegroundColor Yellow
        Write-Host 'para que no sobrescriba su configuracion de SmartScreen.'
        return
    }

    Write-Host ''
    Write-Host 'Se va a deshabilitar TEMPORALMENTE:' -ForegroundColor Yellow
    Write-Host ' - Proteccion en tiempo real de Microsoft Defender'
    Write-Host ' - Proteccion basada en reputacion:'
    Write-Host '   * Comprobar aplicaciones y archivos (SmartScreen)'
    Write-Host '   * SmartScreen para Microsoft Edge'
    Write-Host '   * Bloqueo de aplicaciones potencialmente no deseadas (Defender y Edge)'
    Write-Host '   * SmartScreen para aplicaciones de Microsoft Store'
    Write-Host '   * Proteccion contra suplantacion de identidad (phishing)'
    Write-Host 'Al terminar y presionar Enter, se restaura todo.'
    Write-Host ''

    $confirmacion = Read-Host 'Escribe SI para continuar'
    if ($confirmacion -ne 'SI') {
        Write-Host 'Cancelado. No se hizo ningun cambio.'
        return
    }

    # Validar si la Proteccion contra alteraciones (Tamper Protection) esta activa.
    $tamperEstabaActivo = $false
    $estadoInicial = Get-MpComputerStatus
    if ($estadoInicial.PSObject.Properties['IsTamperProtected'] -and $estadoInicial.IsTamperProtected) {
        $tamperEstabaActivo = $true
        Write-Host ''
        Write-Host 'La Proteccion contra alteraciones (Tamper Protection) esta ACTIVADA.' -ForegroundColor Yellow
        Write-Host 'Esto impide que el script deshabilite Microsoft Defender.'
        Write-Host 'Abriendo Seguridad de Windows > Configuracion de proteccion contra virus y amenazas...' -ForegroundColor Cyan
        Start-Process 'windowsdefender://threatsettings/'

        while ((Get-MpComputerStatus).IsTamperProtected) {
            Write-Host ''
            Read-Host 'Desactiva "Proteccion contra alteraciones" en la ventana abierta y presiona Enter (Ctrl+C para cancelar)' | Out-Null
            if ((Get-MpComputerStatus).IsTamperProtected) {
                Write-Host 'La Proteccion contra alteraciones sigue activada. Apagala antes de continuar.' -ForegroundColor Red
            }
        }
        Write-Host 'Proteccion contra alteraciones desactivada. Continuando...' -ForegroundColor Green
    }

    # Valores de registro de Proteccion basada en reputacion (Control de aplicaciones y navegador).
    $ajustes = @(
        @{ Ruta = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer'
            Nombre = 'SmartScreenEnabled'; Tipo = 'String'; Apagado = 'Off'
            Descripcion = 'Comprobar aplicaciones y archivos' 
        },
        @{ Ruta = 'HKCU:\Software\Microsoft\Edge'
            Nombre = 'SmartScreenEnabled'; Tipo = 'DWord'; Apagado = 0
            Descripcion = 'SmartScreen para Microsoft Edge' 
        },
        @{ Ruta = 'HKCU:\Software\Microsoft\Edge'
            Nombre = 'SmartScreenPuaEnabled'; Tipo = 'DWord'; Apagado = 0
            Descripcion = 'Bloqueo de aplicaciones potencialmente no deseadas (Edge)' 
        },
        @{ Ruta = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AppHost'
            Nombre = 'EnableWebContentEvaluation'; Tipo = 'DWord'; Apagado = 0
            Descripcion = 'SmartScreen para aplicaciones de Microsoft Store (usuario)' 
        },
        @{ Ruta = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppHost'
            Nombre = 'EnableWebContentEvaluation'; Tipo = 'DWord'; Apagado = 0
            Descripcion = 'SmartScreen para aplicaciones de Microsoft Store (sistema)' 
        },
        @{ Ruta = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WTDS\Components'
            Nombre = 'ServiceEnabled'; Tipo = 'DWord'; Apagado = 0
            Descripcion = 'Proteccion contra suplantacion de identidad (phishing)' 
        }
    )

    # Respaldo de los valores originales para restaurarlos al final.
    foreach ($ajuste in $ajustes) {
        $ajuste.RutaExistia = Test-Path $ajuste.Ruta
        $ajuste.Existia = $false
        $ajuste.Original = $null
        try {
            $prop = Get-ItemProperty -Path $ajuste.Ruta -Name $ajuste.Nombre -ErrorAction Stop
            $ajuste.Existia = $true
            $ajuste.Original = $prop.($ajuste.Nombre)
        }
        catch {
            # El valor no existe: al restaurar se elimina.
        }
    }

    $puaOriginal = $null
    try { $puaOriginal = (Get-MpPreference).PUAProtection } catch {}

    $defenderDeshabilitado = $false
    $defenderYaEstabaApagado = $false
    $puaDeshabilitado = $false
    $puaYaEstabaApagado = $false
    $huboBloqueo = $false

    try {
        # 1) Proteccion en tiempo real de Defender.
        $estado = Get-MpComputerStatus
        if (-not $estado.RealTimeProtectionEnabled) {
            $defenderYaEstabaApagado = $true
            Write-Host 'Proteccion en tiempo real: ya estaba deshabilitada.' -ForegroundColor Yellow
        }
        else {
            try {
                Set-MpPreference -DisableRealtimeMonitoring $true -ErrorAction Stop
                Start-Sleep -Seconds 2
                $estado = Get-MpComputerStatus
                if ($estado.RealTimeProtectionEnabled) {
                    $huboBloqueo = $true
                    Write-Host 'Proteccion en tiempo real: Windows bloqueo el cambio (Tamper Protection).' -ForegroundColor Red
                }
                else {
                    $defenderDeshabilitado = $true
                    Write-Host 'Proteccion en tiempo real: DESHABILITADA.' -ForegroundColor Green
                }
            }
            catch {
                $huboBloqueo = $true
                Write-Host "Proteccion en tiempo real: no se pudo deshabilitar. $($_.Exception.Message)" -ForegroundColor Red
            }
        }

        # 2) Bloqueo de aplicaciones potencialmente no deseadas (Defender).
        if ($puaOriginal -eq 0) {
            $puaYaEstabaApagado = $true
            Write-Host 'Bloqueo de aplicaciones potencialmente no deseadas (Defender): ya estaba deshabilitado.' -ForegroundColor Yellow
        }
        else {
            try {
                Set-MpPreference -PUAProtection Disabled -ErrorAction Stop
                Start-Sleep -Seconds 1
                $puaActual = (Get-MpPreference).PUAProtection
                if ($puaActual -ne 0) {
                    $huboBloqueo = $true
                    Write-Host 'Bloqueo de aplicaciones potencialmente no deseadas (Defender): Windows bloqueo el cambio (Tamper Protection).' -ForegroundColor Red
                }
                else {
                    $puaDeshabilitado = $true
                    Write-Host 'Bloqueo de aplicaciones potencialmente no deseadas (Defender): DESHABILITADO.' -ForegroundColor Green
                }
            }
            catch {
                $huboBloqueo = $true
                Write-Host "Bloqueo de aplicaciones potencialmente no deseadas (Defender): no se pudo. $($_.Exception.Message)" -ForegroundColor Red
            }
        }

        # 3) Proteccion basada en reputacion (registro).
        foreach ($ajuste in $ajustes) {
            try {
                if (-not (Test-Path $ajuste.Ruta)) {
                    New-Item -Path $ajuste.Ruta -Force -ErrorAction Stop | Out-Null
                }
                New-ItemProperty -Path $ajuste.Ruta -Name $ajuste.Nombre `
                    -PropertyType $ajuste.Tipo -Value $ajuste.Apagado -Force -ErrorAction Stop | Out-Null
                Write-Host "$($ajuste.Descripcion): DESHABILITADO." -ForegroundColor Green
            }
            catch {
                $huboBloqueo = $true
                Write-Host "$($ajuste.Descripcion): no se pudo. $($_.Exception.Message)" -ForegroundColor Red
            }
        }

        if ($huboBloqueo) {
            Write-Host ''
            Write-Host 'Algunas opciones no se pudieron apagar por script.' -ForegroundColor Yellow
            Write-Host 'Abriendo Seguridad de Windows para apagarlas manualmente:'
            Write-Host ' - Proteccion contra virus y amenazas > Configuracion'
            Write-Host ' - Control de aplicaciones y navegador > Configuracion de'
            Write-Host '   proteccion basada en reputacion (apaga todas las opciones)'
            Start-Process 'windowsdefender://threatsettings/'
            Start-Process 'windowsdefender://appbrowser/'
        }

        Write-Host ''
        Write-Host 'Ahora instala tu programa. No cierres esta ventana.' -ForegroundColor Green
        Write-Host ''
        Read-Host 'Cuando termines de instalar, presiona Enter para reactivar todo' | Out-Null
    }
    finally {
        Write-Host ''
        Write-Host 'Restaurando la proteccion...'

        # Restaurar registro de Proteccion basada en reputacion.
        foreach ($ajuste in $ajustes) {
            try {
                if ($ajuste.Existia) {
                    New-ItemProperty -Path $ajuste.Ruta -Name $ajuste.Nombre `
                        -PropertyType $ajuste.Tipo -Value $ajuste.Original -Force -ErrorAction Stop | Out-Null
                }
                else {
                    Remove-ItemProperty -Path $ajuste.Ruta -Name $ajuste.Nombre -ErrorAction SilentlyContinue
                    if (-not $ajuste.RutaExistia -and (Test-Path $ajuste.Ruta)) {
                        $item = Get-Item -Path $ajuste.Ruta -ErrorAction SilentlyContinue
                        if ($item -and $item.Property.Count -eq 0 -and $item.SubKeyCount -eq 0) {
                            Remove-Item -Path $ajuste.Ruta -ErrorAction SilentlyContinue
                        }
                    }
                }
                Write-Host "$($ajuste.Descripcion): restaurado." -ForegroundColor Green
            }
            catch {
                Write-Host "$($ajuste.Descripcion): ATENCION, no se pudo restaurar. Revisalo en Seguridad de Windows > Control de aplicaciones y navegador." -ForegroundColor Red
            }
        }

        # Restaurar bloqueo de aplicaciones potencialmente no deseadas.
        if ($puaDeshabilitado -and $null -ne $puaOriginal) {
            try {
                Set-MpPreference -PUAProtection $puaOriginal -ErrorAction Stop
                Start-Sleep -Seconds 1
                $puaFinal = (Get-MpPreference).PUAProtection
                if ($puaFinal -eq $puaOriginal) {
                    Write-Host 'Bloqueo de aplicaciones potencialmente no deseadas (Defender): restaurado.' -ForegroundColor Green
                }
                else {
                    Write-Host 'ATENCION: no se pudo confirmar la restauracion del bloqueo PUA en Defender.' -ForegroundColor Red
                }
            }
            catch {
                Write-Host 'ATENCION: no se pudo restaurar el bloqueo de aplicaciones potencialmente no deseadas.' -ForegroundColor Red
            }
        }
        elseif ($puaYaEstabaApagado) {
            Write-Host 'Recuerda: el bloqueo PUA de Defender ya estaba apagado antes.' -ForegroundColor Yellow
        }

        # Reactivar proteccion en tiempo real solo si este script la apago.
        if ($defenderDeshabilitado) {
            try {
                Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction Stop
                Start-Sleep -Seconds 2
                $estadoFinal = Get-MpComputerStatus
                if ($estadoFinal.RealTimeProtectionEnabled) {
                    Write-Host 'Proteccion en tiempo real: REACTIVADA correctamente.' -ForegroundColor Green
                }
                else {
                    Write-Host 'ATENCION: la proteccion en tiempo real sigue deshabilitada.' -ForegroundColor Red
                    Write-Host 'Activala manualmente en Seguridad de Windows.'
                    Start-Process 'windowsdefender://threatsettings/'
                }
            }
            catch {
                Write-Host 'ATENCION: no se pudo reactivar la proteccion en tiempo real.' -ForegroundColor Red
                Write-Host 'Activala manualmente en Seguridad de Windows.'
                Start-Process 'windowsdefender://threatsettings/'
            }
        }
        elseif ($defenderYaEstabaApagado) {
            Write-Host 'Recuerda: la proteccion en tiempo real ya estaba apagada antes.' -ForegroundColor Yellow
            Write-Host 'Enciendela en Seguridad de Windows si ya terminaste de instalar.'
        }

        if ($tamperEstabaActivo) {
            try {
                $estadoTamperFinal = Get-MpComputerStatus
                if ($estadoTamperFinal.PSObject.Properties['IsTamperProtected'] -and -not $estadoTamperFinal.IsTamperProtected) {
                    Write-Host ''
                    Write-Host 'Recuerda volver a activar la "Proteccion contra alteraciones" manualmente' -ForegroundColor Yellow
                    Write-Host 'en la ventana de Seguridad de Windows que se abrira ahora.'
                    Start-Process 'windowsdefender://threatsettings/'
                }
            }
            catch {}
        }

        if ($huboBloqueo) {
            Write-Host ''
            Write-Host 'Si apagaste alguna opcion manualmente, vuelve a encenderla' -ForegroundColor Yellow
            Write-Host 'en Seguridad de Windows > Control de aplicaciones y navegador'
            Write-Host 'y en Proteccion contra virus y amenazas.'
        }
    }
}

Deshabilitar-ProteccionTemporal
