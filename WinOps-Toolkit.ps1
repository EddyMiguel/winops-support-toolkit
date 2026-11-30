#Requires -Version 5.1
<#
.SYNOPSIS
    WinOps Support Toolkit — Consola interactiva y CLI automatizada para Soporte Técnico TI (N1/N2).
.DESCRIPTION
    Herramienta modular en PowerShell para técnicos de Soporte TI y Soporte de Aplicaciones:
      1. Auditoría de salud Windows (CPU, RAM, discos, servicios críticos, uptime y reinicio pendiente).
      2. Diagnóstico de red por capas del Modelo OSI (IPv4, subnetting, DHCP, Gateway, DNS y TCP).
      3. Triage del Visor de Eventos de Windows (System & Application) con pistas de resolución.
      4. Automatización de Onboarding / Offboarding de usuarios (Active Directory + Microsoft 365).
      5. Verificación de Soporte de Aplicaciones (APIs REST, puertos SQL y validación de configs).
      6. Generación de paquete completo de evidencia (Reporte HTML + JSON + CSV + ZIP) para tickets ITSM.
.EXAMPLE
    .\WinOps-Toolkit.ps1
    Abre el menú interactivo en consola.
.EXAMPLE
    .\WinOps-Toolkit.ps1 -Action Bundle -TicketId INC-2026-0142 -OpenReport
    Ejecuta diagnóstico completo en modo desatendido y abre el reporte HTML.
#>
[CmdletBinding()]
param(
    [ValidateSet('Menu', 'Health', 'Network', 'Events', 'Onboarding', 'AppSql', 'Bundle')]
    [string]$Action = 'Menu',
    [string]$TicketId = "INC-$(Get-Date -Format 'yyyyMMdd-HHmm')",
    [string]$Technician = 'Eddy Martínez',
    [int]$HoursBack = 48,
    [string]$CsvPath,
    [switch]$OpenReport
)

$modulesDir = Join-Path $PSScriptRoot 'modules'
Import-Module (Join-Path $modulesDir 'WinOps.Common.psm1') -Force

function Show-HealthConsole {
    $res = & (Join-Path $modulesDir 'Get-SystemHealth.ps1')
    Write-Host "`n--- RESUMEN DEL EQUIPO ---" -ForegroundColor Cyan
    Write-Host "Equipo : $($res.ComputerName) | $($res.Hardware.Manufacturer) $($res.Hardware.Model)"
    Write-Host "SO     : $($res.OS.Caption) (Build $($res.OS.BuildNumber)) | Uptime: $($res.OS.UptimeDays) días"
    Write-Host "CPU    : $($res.CPU.Name) | Carga: $($res.CPU.LoadPercent)%"
    Write-Host "RAM    : $($res.Memory.UsedGB) / $($res.Memory.TotalGB) GB ($($res.Memory.UsedPercent)%)"
    Write-Host "Reinicio pendiente: $(if ($res.PendingReboot) { 'Sí' } else { 'No' })"
    Write-Host "`n--- DISCOS LOCALES ---" -ForegroundColor Cyan
    $res.Disks | Format-Table -AutoSize
    Write-Host "--- SERVICIOS CRÍTICOS ---" -ForegroundColor Cyan
    $res.CriticalServices | Format-Table -AutoSize
    Write-Host "--- TOP 5 PROCESOS POR RAM ---" -ForegroundColor Cyan
    $res.TopMemoryProcesses | Format-Table -AutoSize
    if ($res.Findings.Count -gt 0) {
        Write-Host "--- HALLAZGOS ---" -ForegroundColor Yellow
        $res.Findings | Format-Table Severity, Area, Detail -Wrap -AutoSize
    }
}

function Show-NetworkConsole {
    $res = & (Join-Path $modulesDir 'Test-NetworkDiagnostics.ps1')
    Write-Host "`n--- ADAPTADORES ACTIVOS (IPv4 / SUBNET / DHCP / DNS) ---" -ForegroundColor Cyan
    $res.Adapters | Format-Table InterfaceAlias, IPv4Address, SubnetMask, DefaultGateway, DhcpEnabled, Status -AutoSize
    Write-Host "--- PRUEBAS POR CAPA OSI ---" -ForegroundColor Cyan
    $res.ConnectivityTests | Format-Table OsiLayer, TestName, Target, LatencyMs, Status, Detail -AutoSize
    if ($res.Findings.Count -gt 0) {
        Write-Host "--- ACCIONES RECOMENDADAS ---" -ForegroundColor Yellow
        $res.Findings | Format-Table Severity, Area, Recommendation -Wrap -AutoSize
    }
}

function Show-EventsConsole {
    param([int]$Hours = 48)
    $res = & (Join-Path $modulesDir 'Get-EventLogTriage.ps1') -HoursBack $Hours
    Write-Host "`n--- EVENT VIEWER TRIAGE (Últimas ${Hours}h) ---" -ForegroundColor Cyan
    Write-Host "Críticos: $($res.CriticalCount) | Errores: $($res.ErrorCount) | Estado: $($res.OverallStatus)"
    if ($res.GroupedErrors.Count -gt 0) {
        $res.GroupedErrors | Format-Table LogName, Source, EventId, Count, LatestTime, TriageHint -Wrap -AutoSize
    } else {
        Write-Host 'No se encontraron eventos críticos ni de error en el rango consultado.' -ForegroundColor Green
    }
}

function Show-OnboardingConsole {
    param([string]$InputCsv)
    $params = @{ Mode = 'Simulation' }
    if ($InputCsv) { $params['CsvPath'] = $InputCsv }
    $res = & (Join-Path $modulesDir 'Invoke-UserOnboarding.ps1') @params
    Write-Host "`n--- SOLICITUDES AD & MICROSOFT 365 PROCESADAS ---" -ForegroundColor Cyan
    $res.Records | Format-Table TicketId, Action, FullName, SamAccountName, Department, M365License, Status -AutoSize
    Write-Host "Script AD generado : $($res.AdScriptPath)" -ForegroundColor Green
    Write-Host "Auditoría CSV      : $($res.AuditCsvPath)" -ForegroundColor Green
}

function Show-AppSqlConsole {
    $res = & (Join-Path $modulesDir 'Test-AppSqlReadiness.ps1')
    Write-Host "`n--- SOPORTE DE APLICACIONES, APIS Y SQL ---" -ForegroundColor Cyan
    $res.Checks | Format-Table Category, Name, Target, Status, Detail -Wrap -AutoSize
}

function Show-BundleConsole {
    param([string]$Tkt, [string]$Tech, [int]$Hours, [switch]$Open)
    $res = & (Join-Path $modulesDir 'New-SupportBundle.ps1') -TicketId $Tkt -Technician $Tech -HoursBack $Hours -OpenReport:$Open
    Write-Host "`n--- PAQUETE DE SOPORTE LISTO PARA TICKET ---" -ForegroundColor Green
    Write-Host "Ticket       : $($res.TicketId)"
    Write-Host "Reporte HTML : $($res.HtmlReport)"
    Write-Host "Nota ITSM    : $($res.TicketNote)"
    Write-Host "Archivo ZIP  : $($res.ZipArchive)"
    Write-Host "Hallazgos    : $($res.FindingsCount)"
}

# Ejecución directa por parámetro (modo CLI / Automatización)
if ($Action -ne 'Menu') {
    Write-WinOpsBanner
    switch ($Action) {
        'Health'     { Show-HealthConsole }
        'Network'    { Show-NetworkConsole }
        'Events'     { Show-EventsConsole -Hours $HoursBack }
        'Onboarding' { Show-OnboardingConsole -InputCsv $CsvPath }
        'AppSql'     { Show-AppSqlConsole }
        'Bundle'     { Show-BundleConsole -Tkt $TicketId -Tech $Technician -Hours $HoursBack -Open:$OpenReport }
    }
    exit 0
}

# Modo Menú Interactivo
do {
    Write-WinOpsBanner
    $roleLabel = if (Test-IsAdministrator) { 'Administrador' } else { 'Usuario Estándar' }
    Write-Host ("  Equipo: {0}  |  Usuario: {1}  |  Permisos: {2}" -f $env:COMPUTERNAME, $env:USERNAME, $roleLabel) -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [1] Auditoría de Salud Windows (CPU, RAM, Discos, Servicios, Uptime)' -ForegroundColor White
    Write-Host '  [2] Diagnóstico de Red — Modelo OSI (IPv4, Subnet, DHCP, DNS, TCP)' -ForegroundColor White
    Write-Host '  [3] Triage del Visor de Eventos (Errores Críticos System/Application)' -ForegroundColor White
    Write-Host '  [4] Automatización Onboarding/Offboarding (Active Directory & M365)' -ForegroundColor White
    Write-Host '  [5] Verificación de Aplicaciones, APIs REST y Puertos SQL' -ForegroundColor White
    Write-Host '  [6] Generar Paquete Completo de Ticket (HTML + JSON + CSV + ZIP)' -ForegroundColor Green
    Write-Host '  [7] Ver Índice de Base de Conocimiento (Runbooks ITIL N1/N2)' -ForegroundColor Yellow
    Write-Host '  [0] Salir' -ForegroundColor DarkGray
    Write-Host ''

    $choice = Read-Host 'Seleccione una opción (0-7)'

    switch ($choice) {
        '1' { Show-HealthConsole }
        '2' { Show-NetworkConsole }
        '3' {
            $h = Read-Host 'Horas hacia atrás a analizar [Enter = 48]'
            $hrs = if ($h -match '^\d+$') { [int]$h } else { 48 }
            Show-EventsConsole -Hours $hrs
        }
        '4' { Show-OnboardingConsole }
        '5' { Show-AppSqlConsole }
        '6' {
            $tkt = Read-Host "ID del Ticket [Enter = $TicketId]"
            if (-not $tkt) { $tkt = $TicketId }
            $openAns = Read-Host '¿Abrir reporte HTML al finalizar? (S/N) [Enter = S]'
            $shouldOpen = ($openAns -ne 'N' -and $openAns -ne 'n')
            Show-BundleConsole -Tkt $tkt -Tech $Technician -Hours $HoursBack -Open:$shouldOpen
        }
        '7' {
            $kbIndex = Join-Path $PSScriptRoot 'knowledge-base\README.md'
            if (Test-Path -LiteralPath $kbIndex) {
                Write-Host ''
                Get-Content -LiteralPath $kbIndex -Encoding UTF8 | Write-Host
            }
        }
        '0' {
            Write-Host "`nCerrando WinOps Support Toolkit. ¡Hasta pronto!" -ForegroundColor Cyan
        }
        default {
            Write-Host "`nOpción no válida. Ingrese un número del 0 al 7." -ForegroundColor Red
        }
    }

    if ($choice -ne '0') {
        Write-Host ''
        Read-Host 'Presione Enter para volver al menú' | Out-Null
    }
} while ($choice -ne '0')
