#Requires -Version 5.1
<#
.SYNOPSIS
    Analiza y agrupa eventos Críticos y de Error del Visor de Eventos de Windows (System y Application).
.DESCRIPTION
    Realiza triage rápido de logs del Visor de Eventos para identificar fallas recurrentes de servicios,
    aplicaciones .NET, red/DNS, energía o disco, añadiendo sugerencias prácticas de soporte N1/N2.
.EXAMPLE
    .\modules\Get-EventLogTriage.ps1 -HoursBack 48
#>
[CmdletBinding()]
param(
    [int]$HoursBack = 48,
    [int]$MaxEventsPerLog = 100,
    [string]$LogFile
)

Import-Module (Join-Path $PSScriptRoot 'WinOps.Common.psm1') -Force

Write-WinOpsLog -Message "Analizando Visor de Eventos de Windows (últimas $HoursBack horas)..." -Level INFO -LogFile $LogFile

$startTime = (Get-Date).AddHours(-$HoursBack)
$findings  = New-Object System.Collections.Generic.List[object]
$rawEvents = New-Object System.Collections.Generic.List[object]

# Diccionario de pistas técnicas para Event IDs frecuentes en Soporte TI
$knownHints = @{
    41    = 'Kernel-Power: reinicio inesperado o pérdida de energía. Revisar fuente, sobrecalentamiento o BSOD.'
    6008  = 'Apagado inesperado previo del sistema. Validar estabilidad eléctrica o pantallazos azules recientes.'
    1014  = 'DNS Client timeout: demora o falla al resolver nombres DNS. Revisar conectividad y servidor DNS.'
    1000  = 'Application Error: cierre inesperado de una aplicación. Validar versión, permisos y dependencias.'
    1026  = '.NET Runtime crash: excepción no controlada en aplicación .NET. Revisar logs de app y configuración.'
    7000  = 'Servicio de Windows no pudo iniciar. Verificar cuenta de servicio, ruta ejecutable y permisos.'
    7001  = 'Falla de dependencia al iniciar un servicio de Windows. Revisar servicio padre.'
    7031  = 'Servicio terminó inesperadamente. Validar integridad de archivos y parches recientes.'
    7034  = 'Servicio se detuvo de forma imprevista. Revisar memoria disponible y logs asociados.'
    7     = 'Bloque defectuoso en disco duro/SSD. Respaldar información urgente y ejecutar diagnóstico SMART/chkdsk.'
    51    = 'Error de paginación en disco durante operación I/O. Verificar salud del almacenamiento.'
    55    = 'Posible corrupción del sistema de archivos NTFS. Programar chkdsk /f y respaldo previo.'
    10016 = 'Permisos DCOM (generalmente ruido benigno de Windows si no impacta un servicio específico).'
}

foreach ($logName in @('System', 'Application')) {
    try {
        $filter = @{
            LogName   = $logName
            Level     = @(1, 2) # 1 = Crítico, 2 = Error
            StartTime = $startTime
        }
        $events = @(Get-WinEvent -FilterHashtable $filter -MaxEvents $MaxEventsPerLog -ErrorAction Stop)
        foreach ($ev in $events) {
            $msgClean = if ($ev.Message) {
                (($ev.Message -replace '\r?\n', ' ') -replace '\s+', ' ').Trim()
            } else {
                'Sin descripción disponible'
            }
            if ($msgClean.Length -gt 180) {
                $msgClean = $msgClean.Substring(0, 177) + '...'
            }

            $rawEvents.Add([PSCustomObject]@{
                TimeCreated = $ev.TimeCreated.ToString('yyyy-MM-dd HH:mm:ss')
                LogName     = $logName
                Level       = if ($ev.Level -eq 1) { 'CRÍTICO' } else { 'ERROR' }
                EventId     = $ev.Id
                Source      = $ev.ProviderName
                Message     = $msgClean
            })
        }
    } catch {
        # Get-WinEvent lanza excepción cuando no existen coincidencias; ignorar ese caso limpio
        if ($_.Exception.Message -notmatch 'No events were found|No se encontraron eventos') {
            Write-WinOpsLog -Message "No se pudo consultar el log '$logName': $($_.Exception.Message)" -Level WARN -LogFile $LogFile
        }
    }
}

$criticalCount = ($rawEvents | Where-Object { $_.Level -eq 'CRÍTICO' }).Count
$errorCount    = ($rawEvents | Where-Object { $_.Level -eq 'ERROR' }).Count

$grouped = @($rawEvents | Group-Object -Property LogName, Source, EventId | Sort-Object -Property Count -Descending | Select-Object -First 15 | ForEach-Object {
    $first = $_.Group[0]
    $hint = if ($knownHints.ContainsKey([int]$first.EventId)) {
        $knownHints[[int]$first.EventId]
    } else {
        'Revisar detalle del mensaje en Event Viewer y correlacionar con cambios o incidentes del usuario.'
    }

    [PSCustomObject]@{
        LogName       = $first.LogName
        Source        = $first.Source
        EventId       = $first.EventId
        Level         = $first.Level
        Count         = $_.Count
        LatestTime    = $first.TimeCreated
        SampleMessage = $first.Message
        TriageHint    = $hint
    }
})

# Alertas accionables (ignorando DCOM 10016 como falso positivo crítico)
$actionableCritical = @($grouped | Where-Object { $_.Level -eq 'CRÍTICO' -or $_.EventId -in @(7, 51, 55, 41) })
$actionableFrequent = @($grouped | Where-Object { $_.EventId -ne 10016 -and $_.Count -ge 5 })

foreach ($item in $actionableCritical) {
    $findings.Add([PSCustomObject]@{
        Severity       = 'CRÍTICO'
        Area           = "Event Viewer ($($item.LogName) ID $($item.EventId))"
        Detail         = "Se registraron $($item.Count) evento(s) de '$($item.Source)' en las últimas ${HoursBack}h."
        Recommendation = $item.TriageHint
    })
}

foreach ($item in $actionableFrequent) {
    if ($item.EventId -notin ($actionableCritical | Select-Object -ExpandProperty EventId)) {
        $findings.Add([PSCustomObject]@{
            Severity       = 'ADVERTENCIA'
            Area           = "Error recurrente (ID $($item.EventId))"
            Detail         = "'$($item.Source)' generó $($item.Count) errores en $($item.LogName)."
            Recommendation = $item.TriageHint
        })
    }
}

$overall = 'OK'
if ($findings | Where-Object { $_.Severity -eq 'CRÍTICO' }) {
    $overall = 'CRÍTICO'
} elseif ($findings | Where-Object { $_.Severity -eq 'ADVERTENCIA' }) {
    $overall = 'ADVERTENCIA'
}

$result = [PSCustomObject]@{
    Timestamp     = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    HoursBack     = $HoursBack
    OverallStatus = $overall
    CriticalCount = $criticalCount
    ErrorCount    = $errorCount
    GroupedErrors = $grouped
    RecentEvents  = @($rawEvents.ToArray() | Select-Object -First 25)
    Findings      = $findings.ToArray()
}

Write-WinOpsLog -Message "Triage de logs finalizado. Críticos: $criticalCount | Errores: $errorCount | Estado: $overall." -Level $(if ($overall -eq 'OK') { 'OK' } elseif ($overall -eq 'ADVERTENCIA') { 'WARN' } else { 'ERROR' }) -LogFile $LogFile

return $result
