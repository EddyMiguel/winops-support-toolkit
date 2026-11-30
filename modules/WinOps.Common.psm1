#Requires -Version 5.1
<#
.SYNOPSIS
    Módulo compartido de utilidades para WinOps Support Toolkit.
.DESCRIPTION
    Provee funciones comunes de logging, validación de privilegios, pruebas TCP rápidas,
    sanitización de texto y generación de reportes HTML profesionales listos para adjuntar a tickets ITSM.
#>

function Test-IsAdministrator {
    [CmdletBinding()]
    param()
    try {
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($identity)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

function Initialize-WinOpsDirectory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )
    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -Path $Path -ItemType Directory -Force | Out-Null
    }
    return (Resolve-Path -LiteralPath $Path).Path
}

function Write-WinOpsLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,
        [ValidateSet('INFO', 'OK', 'WARN', 'ERROR')]
        [string]$Level = 'INFO',
        [string]$LogFile
    )
    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line = "[$timestamp] [$Level] $Message"

    $color = switch ($Level) {
        'OK'    { 'Green' }
        'WARN'  { 'Yellow' }
        'ERROR' { 'Red' }
        default { 'Cyan' }
    }

    Write-Host $line -ForegroundColor $color

    if ($LogFile) {
        try {
            $parent = Split-Path -Path $LogFile -Parent
            if ($parent -and -not (Test-Path -LiteralPath $parent)) {
                New-Item -Path $parent -ItemType Directory -Force | Out-Null
            }
            Add-Content -Path $LogFile -Value $line -Encoding UTF8
        } catch {
            # Evitar que un fallo de escritura de log interrumpa el diagnóstico
        }
    }
}

function Write-WinOpsBanner {
    [CmdletBinding()]
    param(
        [string]$Title = 'WINOPS SUPPORT TOOLKIT v1.0',
        [string]$Subtitle = 'Diagnóstico Windows, Redes, Logs, Aplicaciones & Operación N1/N2'
    )
    $border = '=' * 74
    Write-Host ''
    Write-Host $border -ForegroundColor DarkCyan
    Write-Host ("  $Title") -ForegroundColor Cyan
    Write-Host ("  $Subtitle") -ForegroundColor Gray
    Write-Host $border -ForegroundColor DarkCyan
}

function ConvertTo-HtmlSafe {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [AllowEmptyString()]
        [object]$Value
    )
    if ($null -eq $Value) { return '' }
    return [System.Net.WebUtility]::HtmlEncode([string]$Value)
}

function Test-FastTcpPort {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$TargetHost,
        [Parameter(Mandatory = $true)]
        [int]$Port,
        [int]$TimeoutMs = 1500
    )
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $async = $client.BeginConnect($TargetHost, $Port, $null, $null)
        $connected = $async.AsyncWaitHandle.WaitOne($TimeoutMs, $false)
        if ($connected -and $client.Connected) {
            $client.EndConnect($async)
            $sw.Stop()
            return [PSCustomObject]@{
                Host      = $TargetHost
                Port      = $Port
                Open      = $true
                LatencyMs = [math]::Round($sw.Elapsed.TotalMilliseconds, 1)
                Detail    = 'Puerto accesible'
            }
        }
        $sw.Stop()
        return [PSCustomObject]@{
            Host      = $TargetHost
            Port      = $Port
            Open      = $false
            LatencyMs = $null
            Detail    = "Sin respuesta (timeout ${TimeoutMs}ms)"
        }
    } catch {
        $sw.Stop()
        return [PSCustomObject]@{
            Host      = $TargetHost
            Port      = $Port
            Open      = $false
            LatencyMs = $null
            Detail    = $_.Exception.Message
        }
    } finally {
        $client.Close()
        $client.Dispose()
    }
}

function ConvertFrom-CidrPrefix {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [ValidateRange(0, 32)]
        [int]$PrefixLength
    )
    $bits = ('1' * $PrefixLength) + ('0' * (32 - $PrefixLength))
    $octets = for ($i = 0; $i -lt 32; $i += 8) {
        [Convert]::ToInt32($bits.Substring($i, 8), 2)
    }
    return ($octets -join '.')
}

function Remove-SpanishDiacritics {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text
    )
    $normalized = $Text.Normalize([System.Text.NormalizationForm]::FormD)
    $sb = New-Object System.Text.StringBuilder
    foreach ($char in $normalized.ToCharArray()) {
        $cat = [System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($char)
        if ($cat -ne [System.Globalization.UnicodeCategory]::NonSpacingMark) {
            [void]$sb.Append($char)
        }
    }
    return $sb.ToString().Normalize([System.Text.NormalizationForm]::FormC)
}

function Get-StatusBadgeHtml {
    param([string]$Status)
    $upper = if ($Status) { $Status.ToUpperInvariant() } else { 'INFO' }
    $cssClass = switch -Regex ($upper) {
        'OK|PASS|UP|ONLINE|RUNNING|ACTIVO|SALUDABLE' { 'badge-ok' }
        'WARN|ADVERTENCIA|PARCIAL|DEGRADADO'        { 'badge-warn' }
        'CRIT|FAIL|ERROR|DOWN|STOPPED|FALLO'        { 'badge-crit' }
        default                                     { 'badge-info' }
    }
    return "<span class='badge $cssClass'>$(ConvertTo-HtmlSafe $Status)</span>"
}

function New-WinOpsHtmlReport {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$OutputPath,
        [string]$TicketId = 'SIN-TICKET',
        [string]$Technician = $env:USERNAME,
        [object]$HealthData,
        [object]$NetworkData,
        [object]$EventData,
        [object]$AppSqlData
    )

    $generatedAt = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $computer = $env:COMPUTERNAME
    $isAdminText = if (Test-IsAdministrator) { 'Elevado (Administrador)' } else { 'Usuario Estándar' }

    # Estado global
    $statuses = @()
    if ($HealthData)  { $statuses += $HealthData.OverallStatus }
    if ($NetworkData) { $statuses += $NetworkData.OverallStatus }
    if ($EventData)   { $statuses += $EventData.OverallStatus }
    if ($AppSqlData)  { $statuses += $AppSqlData.OverallStatus }

    $overall = 'OK'
    if ($statuses -contains 'CRÍTICO') {
        $overall = 'CRÍTICO'
    } elseif ($statuses -contains 'ADVERTENCIA') {
        $overall = 'ADVERTENCIA'
    }

    # Secciones HTML
    $sb = New-Object System.Text.StringBuilder

    # --- Resumen de hallazgos ---
    $allFindings = @()
    if ($HealthData -and $HealthData.Findings)   { $allFindings += $HealthData.Findings }
    if ($NetworkData -and $NetworkData.Findings) { $allFindings += $NetworkData.Findings }
    if ($EventData -and $EventData.Findings)     { $allFindings += $EventData.Findings }
    if ($AppSqlData -and $AppSqlData.Findings)   { $allFindings += $AppSqlData.Findings }

    $findingsHtml = if ($allFindings.Count -gt 0) {
        $items = foreach ($f in $allFindings) {
            "<li>$(Get-StatusBadgeHtml $f.Severity) <strong>$(ConvertTo-HtmlSafe $f.Area):</strong> $(ConvertTo-HtmlSafe $f.Detail) &mdash; <em>Acción sugerida: $(ConvertTo-HtmlSafe $f.Recommendation)</em></li>"
        }
        "<ul class='findings-list'>$($items -join "`n")</ul>"
    } else {
        "<p class='ok-note'>No se detectaron alertas críticas ni anomalías operativas durante el diagnóstico.</p>"
    }

    # --- Salud del sistema ---
    $healthHtml = ''
    if ($HealthData) {
        $diskRows = foreach ($d in $HealthData.Disks) {
            "<tr><td>$(ConvertTo-HtmlSafe $d.Drive)</td><td>$(ConvertTo-HtmlSafe $d.Label)</td><td>$($d.TotalGB) GB</td><td>$($d.FreeGB) GB</td><td>$($d.UsedPercent)%</td><td>$(Get-StatusBadgeHtml $d.Status)</td></tr>"
        }
        $svcRows = foreach ($s in $HealthData.CriticalServices) {
            "<tr><td>$(ConvertTo-HtmlSafe $s.Name)</td><td>$(ConvertTo-HtmlSafe $s.DisplayName)</td><td>$(ConvertTo-HtmlSafe $s.StartType)</td><td>$(Get-StatusBadgeHtml $s.Status)</td></tr>"
        }
        $procRows = foreach ($p in $HealthData.TopMemoryProcesses) {
            "<tr><td>$(ConvertTo-HtmlSafe $p.Name)</td><td>$($p.Id)</td><td>$($p.MemoryMB) MB</td><td>$($p.CpuSec) s</td></tr>"
        }
        $rebootText = if ($HealthData.PendingReboot) { 'Sí (requiere reinicio)' } else { 'No' }
        $healthHtml = @"
        <section class='card'>
            <div class='section-head'>
                <h2>1. Salud de Sistema Operativo y Hardware</h2>
                $(Get-StatusBadgeHtml $HealthData.OverallStatus)
            </div>
            <div class='grid-4'>
                <div class='metric'><span class='label'>Sistema Operativo</span><span class='val'>$(ConvertTo-HtmlSafe $HealthData.OS.Caption)</span><small>Build $(ConvertTo-HtmlSafe $HealthData.OS.BuildNumber)</small></div>
                <div class='metric'><span class='label'>Uso de Memoria RAM</span><span class='val'>$($HealthData.Memory.UsedPercent)%</span><small>$($HealthData.Memory.UsedGB) / $($HealthData.Memory.TotalGB) GB</small></div>
                <div class='metric'><span class='label'>Carga CPU Actual</span><span class='val'>$($HealthData.CPU.LoadPercent)%</span><small>$(ConvertTo-HtmlSafe $HealthData.CPU.Name)</small></div>
                <div class='metric'><span class='label'>Uptime / Reinicio</span><span class='val'>$($HealthData.OS.UptimeDays) días</span><small>Reinicio pendiente: $rebootText</small></div>
            </div>
            <h3>Almacenamiento (Discos Locales)</h3>
            <table>
                <thead><tr><th>Unidad</th><th>Etiqueta</th><th>Total</th><th>Libre</th><th>Uso</th><th>Estado</th></tr></thead>
                <tbody>$($diskRows -join "`n")</tbody>
            </table>
            <h3>Servicios Críticos de Windows</h3>
            <table>
                <thead><tr><th>Servicio</th><th>Descripción</th><th>Inicio</th><th>Estado</th></tr></thead>
                <tbody>$($svcRows -join "`n")</tbody>
            </table>
            <h3>Top 5 Procesos por Consumo de Memoria</h3>
            <table>
                <thead><tr><th>Proceso</th><th>PID</th><th>RAM</th><th>CPU Acum.</th></tr></thead>
                <tbody>$($procRows -join "`n")</tbody>
            </table>
        </section>
"@
    }

    # --- Red ---
    $netHtml = ''
    if ($NetworkData) {
        $nicRows = foreach ($n in $NetworkData.Adapters) {
            "<tr><td>$(ConvertTo-HtmlSafe $n.InterfaceAlias)</td><td>$(ConvertTo-HtmlSafe $n.IPv4Address)</td><td>$(ConvertTo-HtmlSafe $n.SubnetMask)</td><td>$(ConvertTo-HtmlSafe $n.DefaultGateway)</td><td>$(ConvertTo-HtmlSafe $n.DnsServers)</td><td>$(ConvertTo-HtmlSafe $n.DhcpEnabled)</td><td>$(Get-StatusBadgeHtml $n.Status)</td></tr>"
        }
        $osiRows = foreach ($t in $NetworkData.ConnectivityTests) {
            $lat = if ($null -ne $t.LatencyMs) { "$($t.LatencyMs) ms" } else { 'N/A' }
            "<tr><td>$(ConvertTo-HtmlSafe $t.OsiLayer)</td><td>$(ConvertTo-HtmlSafe $t.TestName)</td><td>$(ConvertTo-HtmlSafe $t.Target)</td><td>$lat</td><td>$(ConvertTo-HtmlSafe $t.Detail)</td><td>$(Get-StatusBadgeHtml $t.Status)</td></tr>"
        }
        $netHtml = @"
        <section class='card'>
            <div class='section-head'>
                <h2>2. Diagnóstico de Red (Modelo OSI, TCP/IP, DNS y DHCP)</h2>
                $(Get-StatusBadgeHtml $NetworkData.OverallStatus)
            </div>
            <h3>Adaptadores Activos y Direccionamiento IPv4</h3>
            <table>
                <thead><tr><th>Interfaz</th><th>IPv4 / CIDR</th><th>Máscara</th><th>Gateway</th><th>Servidores DNS</th><th>DHCP</th><th>Estado</th></tr></thead>
                <tbody>$($nicRows -join "`n")</tbody>
            </table>
            <h3>Pruebas de Conectividad por Capa OSI</h3>
            <table>
                <thead><tr><th>Capa OSI</th><th>Prueba</th><th>Destino</th><th>Latencia</th><th>Detalle</th><th>Resultado</th></tr></thead>
                <tbody>$($osiRows -join "`n")</tbody>
            </table>
        </section>
"@
    }

    # --- Visor de Eventos ---
    $evtHtml = ''
    if ($EventData) {
        $grpRows = if ($EventData.GroupedErrors.Count -gt 0) {
            foreach ($g in $EventData.GroupedErrors) {
                "<tr><td>$(ConvertTo-HtmlSafe $g.LogName)</td><td>$(ConvertTo-HtmlSafe $g.Source)</td><td>$($g.EventId)</td><td>$($g.Count)</td><td>$(ConvertTo-HtmlSafe $g.LatestTime)</td><td>$(ConvertTo-HtmlSafe $g.TriageHint)</td></tr>"
            }
        } else {
            "<tr><td colspan='6'>Sin eventos críticos ni de error registrados en las últimas $($EventData.HoursBack) horas.</td></tr>"
        }
        $evtHtml = @"
        <section class='card'>
            <div class='section-head'>
                <h2>3. Triage de Logs — Visor de Eventos de Windows (Últimas $($EventData.HoursBack)h)</h2>
                $(Get-StatusBadgeHtml $EventData.OverallStatus)
            </div>
            <div class='grid-4'>
                <div class='metric'><span class='label'>Eventos Críticos</span><span class='val'>$($EventData.CriticalCount)</span><small>Nivel 1</small></div>
                <div class='metric'><span class='label'>Eventos de Error</span><span class='val'>$($EventData.ErrorCount)</span><small>Nivel 2</small></div>
                <div class='metric'><span class='label'>Fuentes Únicas</span><span class='val'>$($EventData.GroupedErrors.Count)</span><small>System + Application</small></div>
                <div class='metric'><span class='label'>Ventana Analizada</span><span class='val'>$($EventData.HoursBack) h</span><small>Event Viewer</small></div>
            </div>
            <h3>Errores Agrupados por Origen y Event ID</h3>
            <table>
                <thead><tr><th>Log</th><th>Origen</th><th>Event ID</th><th>Cant.</th><th>Última Ocurrencia</th><th>Guía de Triage</th></tr></thead>
                <tbody>$($grpRows -join "`n")</tbody>
            </table>
        </section>
"@
    }

    # --- Aplicaciones y SQL ---
    $appHtml = ''
    if ($AppSqlData) {
        $chkRows = foreach ($c in $AppSqlData.Checks) {
            "<tr><td>$(ConvertTo-HtmlSafe $c.Category)</td><td>$(ConvertTo-HtmlSafe $c.Name)</td><td>$(ConvertTo-HtmlSafe $c.Target)</td><td>$(ConvertTo-HtmlSafe $c.Detail)</td><td>$(Get-StatusBadgeHtml $c.Status)</td></tr>"
        }
        $appHtml = @"
        <section class='card'>
            <div class='section-head'>
                <h2>4. Soporte a Aplicaciones, APIs, SQL y Respaldos</h2>
                $(Get-StatusBadgeHtml $AppSqlData.OverallStatus)
            </div>
            <table>
                <thead><tr><th>Categoría</th><th>Verificación</th><th>Objetivo</th><th>Detalle</th><th>Estado</th></tr></thead>
                <tbody>$($chkRows -join "`n")</tbody>
            </table>
        </section>
"@
    }

    $html = @"
<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Reporte de Diagnóstico TI — $(ConvertTo-HtmlSafe $TicketId)</title>
<style>
  :root { --bg:#f4f6f9; --card:#ffffff; --ink:#1f2937; --muted:#6b7280; --primary:#1f4e79; --border:#e5e7eb; }
  * { box-sizing: border-box; }
  body { margin:0; font-family: 'Segoe UI', Arial, sans-serif; background:var(--bg); color:var(--ink); line-height:1.45; }
  header { background:var(--primary); color:#fff; padding:24px 32px; }
  header h1 { margin:0 0 6px 0; font-size:22px; }
  .meta { display:flex; flex-wrap:wrap; gap:18px; font-size:13px; opacity:0.92; }
  main { max-width:1180px; margin:24px auto; padding:0 18px 40px; }
  .card { background:var(--card); border:1px solid var(--border); border-radius:8px; padding:20px 22px; margin-bottom:20px; box-shadow:0 1px 3px rgba(0,0,0,0.04); }
  .section-head { display:flex; justify-content:space-between; align-items:center; border-bottom:2px solid var(--border); padding-bottom:10px; margin-bottom:16px; }
  h2 { margin:0; font-size:17px; color:var(--primary); }
  h3 { margin:18px 0 8px; font-size:14px; color:#374151; }
  .grid-4 { display:grid; grid-template-columns:repeat(auto-fit, minmax(210px, 1fr)); gap:12px; margin-bottom:14px; }
  .metric { background:#f9fafb; border:1px solid var(--border); border-radius:6px; padding:12px 14px; }
  .metric .label { display:block; font-size:11px; text-transform:uppercase; color:var(--muted); letter-spacing:0.4px; }
  .metric .val { display:block; font-size:19px; font-weight:700; margin:4px 0 2px; color:#111827; }
  .metric small { color:var(--muted); font-size:12px; }
  table { width:100%; border-collapse:collapse; font-size:13px; margin-top:6px; }
  th, td { text-align:left; padding:8px 10px; border-bottom:1px solid var(--border); vertical-align:top; }
  th { background:#f3f4f6; font-weight:600; color:#374151; }
  .badge { display:inline-block; padding:2px 8px; border-radius:12px; font-size:11px; font-weight:700; text-transform:uppercase; }
  .badge-ok { background:#dcfce7; color:#166534; }
  .badge-warn { background:#fef3c7; color:#92400e; }
  .badge-crit { background:#fee2e2; color:#991b1b; }
  .badge-info { background:#dbeafe; color:#1e40af; }
  .findings-list { margin:0; padding-left:18px; font-size:13.5px; }
  .findings-list li { margin-bottom:8px; }
  .ok-note { color:#166534; font-weight:600; margin:0; }
  footer { text-align:center; color:var(--muted); font-size:12px; margin-top:20px; }
</style>
</head>
<body>
<header>
  <h1>WinOps Support Toolkit — Reporte de Diagnóstico Técnico</h1>
  <div class="meta">
    <span><strong>Ticket:</strong> $(ConvertTo-HtmlSafe $TicketId)</span>
    <span><strong>Equipo:</strong> $(ConvertTo-HtmlSafe $computer)</span>
    <span><strong>Técnico:</strong> $(ConvertTo-HtmlSafe $Technician)</span>
    <span><strong>Contexto:</strong> $isAdminText</span>
    <span><strong>Fecha:</strong> $generatedAt</span>
    <span><strong>Estado Global:</strong> $(Get-StatusBadgeHtml $overall)</span>
  </div>
</header>
<main>
  <section class="card">
    <div class="section-head">
      <h2>Resumen Ejecutivo y Hallazgos Accionables</h2>
      $(Get-StatusBadgeHtml $overall)
    </div>
    $findingsHtml
  </section>
  $healthHtml
  $netHtml
  $evtHtml
  $appHtml
  <footer>Generado automáticamente por WinOps Support Toolkit &bull; Estándar operativo N1/N2</footer>
</main>
</body>
</html>
"@

    $parentDir = Split-Path -Path $OutputPath -Parent
    if ($parentDir) { Initialize-WinOpsDirectory -Path $parentDir | Out-Null }
    [System.IO.File]::WriteAllText($OutputPath, $html, [System.Text.Encoding]::UTF8)
    return $OutputPath
}

Export-ModuleMember -Function @(
    'Test-IsAdministrator',
    'Initialize-WinOpsDirectory',
    'Write-WinOpsLog',
    'Write-WinOpsBanner',
    'ConvertTo-HtmlSafe',
    'Test-FastTcpPort',
    'ConvertFrom-CidrPrefix',
    'Remove-SpanishDiacritics',
    'New-WinOpsHtmlReport'
)
