#Requires -Version 5.1
<#
.SYNOPSIS
    Genera un paquete completo de evidencia de soporte técnico (HTML + JSON + CSV + Resumen de Ticket + ZIP).
.DESCRIPTION
    Ejecuta de forma orquestada los módulos de Salud Windows, Diagnóstico de Red (Modelo OSI),
    Triage de Visor de Eventos y Soporte de Aplicaciones/SQL, consolidando todo en un paquete listo
    para adjuntar en Jira Service Management, GLPI, ServiceNow o Freshdesk.
.EXAMPLE
    .\modules\New-SupportBundle.ps1 -TicketId INC-2026-0142 -Technician "Eddy Martinez" -HoursBack 48
#>
[CmdletBinding()]
param(
    [string]$TicketId = "INC-$(Get-Date -Format 'yyyyMMdd-HHmm')",
    [string]$Technician = 'Eddy Martínez',
    [int]$HoursBack = 48,
    [string]$OutputDir = (Join-Path (Split-Path $PSScriptRoot -Parent) 'reports'),
    [switch]$OpenReport
)

Import-Module (Join-Path $PSScriptRoot 'WinOps.Common.psm1') -Force

$safeTicket = $TicketId -replace '[^a-zA-Z0-9\-_]', '_'
$stamp      = Get-Date -Format 'yyyyMMdd_HHmmss'
$bundleRoot = Initialize-WinOpsDirectory -Path (Join-Path $OutputDir "${safeTicket}_${stamp}")
$logFile    = Join-Path $bundleRoot 'ejecucion-winops.log'

Write-WinOpsLog -Message "Generando paquete de diagnóstico completo para ticket [$TicketId]..." -Level INFO -LogFile $logFile

# Ejecutar módulos
$health  = & (Join-Path $PSScriptRoot 'Get-SystemHealth.ps1') -LogFile $logFile
$network = & (Join-Path $PSScriptRoot 'Test-NetworkDiagnostics.ps1') -LogFile $logFile
$events  = & (Join-Path $PSScriptRoot 'Get-EventLogTriage.ps1') -HoursBack $HoursBack -LogFile $logFile
$appSql  = & (Join-Path $PSScriptRoot 'Test-AppSqlReadiness.ps1') -LogFile $logFile

# 1. Reporte HTML ejecutivo
$htmlPath = Join-Path $bundleRoot "Reporte_Diagnostico_${safeTicket}.html"
New-WinOpsHtmlReport -OutputPath $htmlPath `
    -TicketId $TicketId `
    -Technician $Technician `
    -HealthData $health `
    -NetworkData $network `
    -EventData $events `
    -AppSqlData $appSql | Out-Null

# 2. JSON estructurado completo
$jsonPath = Join-Path $bundleRoot 'diagnostico-completo.json'
$bundleObject = [PSCustomObject]@{
    TicketId    = $TicketId
    Technician  = $Technician
    GeneratedAt = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    Computer    = $env:COMPUTERNAME
    Health      = $health
    Network     = $network
    EventLogs   = $events
    AppAndSql   = $appSql
}
$bundleObject | ConvertTo-Json -Depth 6 | Set-Content -Path $jsonPath -Encoding UTF8

# 3. CSV de errores agrupados del Visor de Eventos
$csvPath = Join-Path $bundleRoot 'eventos-agrupados.csv'
if ($events.GroupedErrors.Count -gt 0) {
    $events.GroupedErrors | Export-Csv -Path $csvPath -NoTypeInformation -Encoding UTF8
} else {
    'LogName,Source,EventId,Level,Count,LatestTime,SampleMessage,TriageHint' | Set-Content -Path $csvPath -Encoding UTF8
}

# 4. Nota lista para copiar/pegar en el ticket ITSM
$allFindings = @()
$allFindings += $health.Findings
$allFindings += $network.Findings
$allFindings += $events.Findings
$allFindings += $appSql.Findings

$findingLines = if ($allFindings.Count -gt 0) {
    ($allFindings | ForEach-Object { "- [$($_.Severity)] $($_.Area): $($_.Detail) -> Acción: $($_.Recommendation)" }) -join "`r`n"
} else {
    '- Sin anomalías críticas ni advertencias detectadas.'
}

$ticketNote = @"
====================================================================
RESUMEN DE DIAGNÓSTICO TÉCNICO — TICKET: $TicketId
====================================================================
Fecha/Hora : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
Equipo     : $env:COMPUTERNAME ($($health.OS.Caption))
Técnico    : $Technician

ESTADOS POR ÁREA:
- Sistema y Hardware : $($health.OverallStatus) (RAM: $($health.Memory.UsedPercent)% | CPU: $($health.CPU.LoadPercent)% | Uptime: $($health.OS.UptimeDays) días)
- Red (Modelo OSI)   : $($network.OverallStatus) ($($network.Adapters.Count) adaptador(es) activo(s))
- Event Viewer ($($HoursBack)h) : $($events.OverallStatus) (Críticos: $($events.CriticalCount) | Errores: $($events.ErrorCount))
- Aplicaciones / SQL : $($appSql.OverallStatus)

HALLAZGOS Y ACCIONES RECOMENDADAS:
$findingLines

EVIDENCIA ADJUNTA:
- Reporte HTML visual: $(Split-Path $htmlPath -Leaf)
- Telemetría JSON y eventos CSV incluidos en el archivo ZIP adjunto.
====================================================================
"@
$notePath = Join-Path $bundleRoot 'nota-para-ticket.txt'
Set-Content -Path $notePath -Value $ticketNote -Encoding UTF8

# 5. Comprimir paquete ZIP
$zipPath = Join-Path $OutputDir "SupportBundle_${safeTicket}_${stamp}.zip"
Compress-Archive -Path (Join-Path $bundleRoot '*') -DestinationPath $zipPath -Force

Write-WinOpsLog -Message "Paquete de soporte generado exitosamente:" -Level OK -LogFile $logFile
Write-WinOpsLog -Message "  HTML : $htmlPath" -Level INFO
Write-WinOpsLog -Message "  ZIP  : $zipPath" -Level INFO

if ($OpenReport) {
    Start-Process -FilePath $htmlPath
}

return [PSCustomObject]@{
    TicketId      = $TicketId
    BundleFolder  = $bundleRoot
    HtmlReport    = $htmlPath
    TicketNote    = $notePath
    JsonReport    = $jsonPath
    EventsCsv     = $csvPath
    ZipArchive    = $zipPath
    FindingsCount = $allFindings.Count
}
