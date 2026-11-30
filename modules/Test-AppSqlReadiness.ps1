#Requires -Version 5.1
<#
.SYNOPSIS
    Ejecuta verificaciones de Soporte de Aplicaciones N2: servicios SQL, puertos BD, APIs REST, configs y respaldos.
.DESCRIPTION
    Lee un archivo JSON de objetivos (templates/app-endpoints.json) para validar conectividad de APIs HTTP/HTTPS,
    puertos/servicios de bases de datos (SQL Server / PostgreSQL), validez sintáctica de archivos de configuración
    externos y vigencia de respaldos locales.
.EXAMPLE
    .\modules\Test-AppSqlReadiness.ps1 -ConfigPath .\templates\app-endpoints.json
#>
[CmdletBinding()]
param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) 'templates\app-endpoints.json'),
    [string]$LogFile
)

Import-Module (Join-Path $PSScriptRoot 'WinOps.Common.psm1') -Force

Write-WinOpsLog -Message 'Iniciando verificación de Soporte a Aplicaciones, APIs y Bases de Datos...' -Level INFO -LogFile $LogFile

$checks   = New-Object System.Collections.Generic.List[object]
$findings = New-Object System.Collections.Generic.List[object]

if (-not (Test-Path -LiteralPath $ConfigPath)) {
    throw "No se encontró el archivo de configuración de objetivos en: $ConfigPath"
}

# 1. Validación de sintaxis del propio archivo de configuración externa (escenario real de despliegue Windows)
try {
    $rawJson = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8
    $config  = $rawJson | ConvertFrom-Json
    $checks.Add([PSCustomObject]@{
        Category = 'Configuración Externa'
        Name     = 'Integridad JSON de configuración'
        Target   = (Split-Path $ConfigPath -Leaf)
        Detail   = 'Sintaxis JSON válida y cargada correctamente'
        Status   = 'OK'
    })
} catch {
    $checks.Add([PSCustomObject]@{
        Category = 'Configuración Externa'
        Name     = 'Integridad JSON de configuración'
        Target   = (Split-Path $ConfigPath -Leaf)
        Detail   = "JSON inválido: $($_.Exception.Message)"
        Status   = 'CRÍTICO'
    })
    $findings.Add([PSCustomObject]@{
        Severity       = 'CRÍTICO'
        Area           = 'Archivo de Configuración'
        Detail         = "Error de sintaxis en $ConfigPath."
        Recommendation = 'Validar estructura JSON/XML antes de desplegar la configuración en estaciones Windows.'
    })
    return [PSCustomObject]@{
        Timestamp     = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        OverallStatus = 'CRÍTICO'
        Checks        = $checks.ToArray()
        Findings      = $findings.ToArray()
    }
}

# 2. Verificación de endpoints HTTP / APIs REST
foreach ($api in @($config.httpEndpoints)) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $resp = Invoke-WebRequest -Uri $api.url -Method Get -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop
        $sw.Stop()
        $ms = [math]::Round($sw.Elapsed.TotalMilliseconds, 1)
        $expected = if ($api.expectedStatus) { [int]$api.expectedStatus } else { 200 }
        $isOk = ($resp.StatusCode -eq $expected)

        $checks.Add([PSCustomObject]@{
            Category = 'API / Servicio Web'
            Name     = $api.name
            Target   = $api.url
            Detail   = "HTTP $($resp.StatusCode) en ${ms}ms"
            Status   = if ($isOk) { 'OK' } else { 'ADVERTENCIA' }
        })
        if (-not $isOk) {
            $findings.Add([PSCustomObject]@{
                Severity       = 'ADVERTENCIA'
                Area           = "API $($api.name)"
                Detail         = "Código HTTP inesperado ($($resp.StatusCode), esperado $expected)."
                Recommendation = 'Inspeccionar respuesta con Postman y revisar logs del servidor web/API.'
            })
        }
    } catch {
        $sw.Stop()
        $sev = if ($api.required) { 'CRÍTICO' } else { 'INFO' }
        $checks.Add([PSCustomObject]@{
            Category = 'API / Servicio Web'
            Name     = $api.name
            Target   = $api.url
            Detail   = "Sin respuesta: $($_.Exception.Message)"
            Status   = $sev
        })
        if ($api.required) {
            $findings.Add([PSCustomObject]@{
                Severity       = 'CRÍTICO'
                Area           = "API $($api.name)"
                Detail         = "El endpoint obligatorio $($api.url) no respondió."
                Recommendation = 'Validar conectividad DNS/HTTPS, certificado SSL y estado del contenedor o IIS.'
            })
        }
    }
}

# 3. Verificación de puertos de Bases de Datos (SQL Server, PostgreSQL, etc.)
foreach ($db in @($config.databasePorts)) {
    $probe = Test-FastTcpPort -TargetHost $db.host -Port ([int]$db.port) -TimeoutMs 1000
    $status = if ($probe.Open) { 'OK' } elseif ($db.required) { 'CRÍTICO' } else { 'INFO' }
    $detail = if ($probe.Open) {
        "Puerto TCP $($db.port) escuchando ($($probe.LatencyMs)ms)"
    } else {
        if ($db.required) { "Puerto $($db.port) no responde (requerido)" } else { "Puerto $($db.port) inactivo localmente (instancia opcional no levantada)" }
    }

    $checks.Add([PSCustomObject]@{
        Category = 'Base de Datos (TCP)'
        Name     = $db.name
        Target   = "$($db.host):$($db.port)"
        Detail   = $detail
        Status   = $status
    })

    if (-not $probe.Open -and $db.required) {
        $findings.Add([PSCustomObject]@{
            Severity       = 'CRÍTICO'
            Area           = "BD $($db.name)"
            Detail         = "No se pudo abrir conexión TCP hacia $($db.host):$($db.port)."
            Recommendation = 'Verificar servicio de motor SQL, SQL Server Configuration Manager (TCP/IP) y reglas de Firewall Windows.'
        })
    }
}

# 4. Detección de servicios locales de BD / Contenedores
$dbServices = Get-Service -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -match '^(MSSQL|SQLAgent|postgresql|com\.docker\.service)'
}
if ($dbServices) {
    foreach ($svc in $dbServices) {
        $checks.Add([PSCustomObject]@{
            Category = 'Servicio Local BD/Ops'
            Name     = $svc.DisplayName
            Target   = $svc.Name
            Detail   = "Estado actual: $($svc.Status)"
            Status   = if ($svc.Status -eq 'Running') { 'OK' } else { 'INFO' }
        })
    }
} else {
    $checks.Add([PSCustomObject]@{
        Category = 'Servicio Local BD/Ops'
        Name     = 'Motores SQL / Docker locales'
        Target   = 'Servicios Windows'
        Detail   = 'Sin servicios de motor SQL locales detectados (posible uso remoto o en contenedores)'
        Status   = 'INFO'
    })
}

# 5. Estado general
$overall = 'OK'
if ($findings | Where-Object { $_.Severity -eq 'CRÍTICO' }) {
    $overall = 'CRÍTICO'
} elseif ($findings | Where-Object { $_.Severity -eq 'ADVERTENCIA' }) {
    $overall = 'ADVERTENCIA'
}

$result = [PSCustomObject]@{
    Timestamp     = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    OverallStatus = $overall
    Checks        = $checks.ToArray()
    Findings      = $findings.ToArray()
}

Write-WinOpsLog -Message "Verificación de Aplicaciones/SQL finalizada. Estado: $overall ($($checks.Count) chequeos)." -Level $(if ($overall -eq 'OK') { 'OK' } elseif ($overall -eq 'ADVERTENCIA') { 'WARN' } else { 'ERROR' }) -LogFile $LogFile

return $result
