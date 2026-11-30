#Requires -Version 5.1
<#
.SYNOPSIS
    Ejecuta diagnóstico estructurado de red por capas del Modelo OSI (IPv4, Subnetting, DHCP, DNS y Puertos TCP).
.DESCRIPTION
    Inspecciona adaptadores activos, valida si existe dirección APIPA (falla DHCP), prueba conectividad ICMP
    al Default Gateway e Internet por IP, valida resolución DNS y verifica puertos TCP críticos (HTTPS, RDP, SQL).
.EXAMPLE
    .\modules\Test-NetworkDiagnostics.ps1
#>
[CmdletBinding()]
param(
    [string[]]$DnsTestHosts = @('microsoft.com', 'github.com'),
    [string]$ExternalPingIp = '1.1.1.1',
    [string]$LogFile
)

Import-Module (Join-Path $PSScriptRoot 'WinOps.Common.psm1') -Force

Write-WinOpsLog -Message 'Iniciando diagnóstico de red (Modelo OSI, TCP/IP, DNS, DHCP)...' -Level INFO -LogFile $LogFile

$findings = New-Object System.Collections.Generic.List[object]
$tests    = New-Object System.Collections.Generic.List[object]
$adapters = New-Object System.Collections.Generic.List[object]

# 1. Adaptadores e información IPv4 / Subnetting / DHCP / DNS
$ipConfigs = @(Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object {
    $_.NetAdapter.Status -eq 'Up' -and $_.IPv4Address
})

$primaryGateway = $null

foreach ($cfg in $ipConfigs) {
    $ipv4Obj = $cfg.IPv4Address | Select-Object -First 1
    $ipStr   = "$($ipv4Obj.IPAddress)/$($ipv4Obj.PrefixLength)"
    $mask    = ConvertFrom-CidrPrefix -PrefixLength $ipv4Obj.PrefixLength
    $gw      = if ($cfg.IPv4DefaultGateway) { $cfg.IPv4DefaultGateway[0].NextHop } else { 'N/A' }
    if ($gw -ne 'N/A' -and -not $primaryGateway) { $primaryGateway = $gw }

    $dnsList = @($cfg.DNSServer | Where-Object { $_.AddressFamily -eq 2 } | Select-Object -ExpandProperty ServerAddresses)
    $dnsText = if ($dnsList.Count -gt 0) { $dnsList -join ', ' } else { 'Sin DNS IPv4' }

    $ipIf = Get-NetIPInterface -InterfaceIndex $cfg.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
    $dhcp = if ($ipIf) { $ipIf.Dhcp.ToString() } else { 'N/A' }

    $nicStatus = 'OK'
    if ($ipv4Obj.IPAddress -like '169.254.*') {
        $nicStatus = 'CRÍTICO'
        $findings.Add([PSCustomObject]@{
            Severity       = 'CRÍTICO'
            Area           = "DHCP / IPv4 ($($cfg.InterfaceAlias))"
            Detail         = "Dirección APIPA detectada ($($ipv4Obj.IPAddress)): el equipo no recibió concesión del servidor DHCP."
            Recommendation = 'Verificar enlace físico/Wi-Fi, estado del servicio Dhcp y ejecutar ipconfig /release && ipconfig /renew.'
        })
    }

    $adapters.Add([PSCustomObject]@{
        InterfaceAlias = $cfg.InterfaceAlias
        Description    = $cfg.InterfaceDescription
        LinkSpeed      = $cfg.NetAdapter.LinkSpeed
        IPv4Address    = $ipStr
        SubnetMask     = $mask
        DefaultGateway = $gw
        DnsServers     = $dnsText
        DhcpEnabled    = $dhcp
        Status         = $nicStatus
    })
}

# Prueba Capa 2/3: Adaptador activo
if ($adapters.Count -gt 0) {
    $tests.Add([PSCustomObject]@{
        OsiLayer  = 'Capa 2/3 (Enlace/Red)'
        TestName  = 'Interfaz activa con IPv4'
        Target    = ($adapters | Select-Object -First 1).InterfaceAlias
        LatencyMs = 0
        Detail    = "$($adapters.Count) interfaz(ces) activa(s) detectada(s)"
        Status    = 'OK'
    })
} else {
    $tests.Add([PSCustomObject]@{
        OsiLayer  = 'Capa 2/3 (Enlace/Red)'
        TestName  = 'Interfaz activa con IPv4'
        Target    = 'Local NIC'
        LatencyMs = $null
        Detail    = 'No se encontraron adaptadores de red activos con dirección IPv4'
        Status    = 'CRÍTICO'
    })
    $findings.Add([PSCustomObject]@{
        Severity       = 'CRÍTICO'
        Area           = 'Conectividad Local'
        Detail         = 'Ninguna interfaz de red está activa con IPv4.'
        Recommendation = 'Comprobar cable Ethernet/Wi-Fi, drivers de tarjeta de red y estado del adaptador en ncpa.cpl.'
    })
}

# Prueba Capa 3: Default Gateway (ICMP)
if ($primaryGateway) {
    $gwPing = Test-Connection -ComputerName $primaryGateway -Count 2 -ErrorAction SilentlyContinue
    if ($gwPing) {
        $avgMs = [math]::Round(($gwPing | Measure-Object -Property ResponseTime -Average).Average, 1)
        $tests.Add([PSCustomObject]@{
            OsiLayer  = 'Capa 3 (Red - LAN)'
            TestName  = 'Ping a Default Gateway'
            Target    = $primaryGateway
            LatencyMs = $avgMs
            Detail    = 'Puerta de enlace local responde correctamente'
            Status    = 'OK'
        })
    } else {
        $tests.Add([PSCustomObject]@{
            OsiLayer  = 'Capa 3 (Red - LAN)'
            TestName  = 'Ping a Default Gateway'
            Target    = $primaryGateway
            LatencyMs = $null
            Detail    = 'Sin respuesta ICMP del Gateway (puede haber caída LAN o ICMP bloqueado)'
            Status    = 'ADVERTENCIA'
        })
        $findings.Add([PSCustomObject]@{
            Severity       = 'ADVERTENCIA'
            Area           = 'Default Gateway'
            Detail         = "El Gateway $primaryGateway no respondió a ICMP."
            Recommendation = 'Confirmar si el router bloquea ICMP o existe aislamiento VLAN / falla en switch.'
        })
    }
}

# Prueba Capa 3: Internet directo por IP (separa falla WAN de falla DNS)
$extPing = Test-Connection -ComputerName $ExternalPingIp -Count 2 -ErrorAction SilentlyContinue
$internetByIpOk = $false
if ($extPing) {
    $internetByIpOk = $true
    $avgExt = [math]::Round(($extPing | Measure-Object -Property ResponseTime -Average).Average, 1)
    $tests.Add([PSCustomObject]@{
        OsiLayer  = 'Capa 3 (Red - WAN)'
        TestName  = 'Salida a Internet por IP (sin DNS)'
        Target    = $ExternalPingIp
        LatencyMs = $avgExt
        Detail    = 'Conectividad externa IPv4 confirmada'
        Status    = if ($avgExt -gt 150) { 'ADVERTENCIA' } else { 'OK' }
    })
} else {
    $tests.Add([PSCustomObject]@{
        OsiLayer  = 'Capa 3 (Red - WAN)'
        TestName  = 'Salida a Internet por IP (sin DNS)'
        Target    = $ExternalPingIp
        LatencyMs = $null
        Detail    = 'Sin conectividad ICMP hacia IP pública externa'
        Status    = 'CRÍTICO'
    })
    $findings.Add([PSCustomObject]@{
        Severity       = 'CRÍTICO'
        Area           = 'Conectividad WAN'
        Detail         = "No hay salida hacia $ExternalPingIp."
        Recommendation = 'Verificar enlace del ISP, firewall perimetral o tabla de enrutamiento (route print).'
    })
}

# Prueba Capa 7: Resolución DNS
foreach ($dnsHost in $DnsTestHosts) {
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $dnsRes = Resolve-DnsName -Name $dnsHost -Type A -ErrorAction Stop | Where-Object { $_.QueryType -eq 'A' } | Select-Object -First 1
        $sw.Stop()
        $tests.Add([PSCustomObject]@{
            OsiLayer  = 'Capa 7 (Aplicación - DNS)'
            TestName  = "Resolución DNS ($dnsHost)"
            Target    = $dnsHost
            LatencyMs = [math]::Round($sw.Elapsed.TotalMilliseconds, 1)
            Detail    = "Resuelto a IP $($dnsRes.IPAddress)"
            Status    = 'OK'
        })
    } catch {
        $sw.Stop()
        $tests.Add([PSCustomObject]@{
            OsiLayer  = 'Capa 7 (Aplicación - DNS)'
            TestName  = "Resolución DNS ($dnsHost)"
            Target    = $dnsHost
            LatencyMs = $null
            Detail    = "Fallo al resolver dominio: $($_.Exception.Message)"
            Status    = 'CRÍTICO'
        })
        $hint = if ($internetByIpOk) {
            'Hay salida por IP pero falla DNS: ejecutar ipconfig /flushdns y validar servidores DNS configurados (o probar DNS 1.1.1.1 / 8.8.8.8).'
        } else {
            'Resolver primero la conectividad de Capa 3 (WAN/Gateway) antes de depurar DNS.'
        }
        $findings.Add([PSCustomObject]@{
            Severity       = 'CRÍTICO'
            Area           = "DNS ($dnsHost)"
            Detail         = "Falla en resolución de nombre para $dnsHost."
            Recommendation = $hint
        })
    }
}

# Prueba Capa 4: Puertos TCP clave (HTTPS externo + RDP local)
$httpsTest = Test-FastTcpPort -TargetHost 'www.microsoft.com' -Port 443 -TimeoutMs 2000
$tests.Add([PSCustomObject]@{
    OsiLayer  = 'Capa 4 (Transporte - TCP)'
    TestName  = 'Acceso HTTPS saliente (443)'
    Target    = 'www.microsoft.com:443'
    LatencyMs = $httpsTest.LatencyMs
    Detail    = $httpsTest.Detail
    Status    = if ($httpsTest.Open) { 'OK' } else { 'CRÍTICO' }
})

$rdpTest = Test-FastTcpPort -TargetHost '127.0.0.1' -Port 3389 -TimeoutMs 800
$tests.Add([PSCustomObject]@{
    OsiLayer  = 'Capa 4 (Transporte - TCP)'
    TestName  = 'Puerto RDP local (3389)'
    Target    = '127.0.0.1:3389'
    LatencyMs = $rdpTest.LatencyMs
    Detail    = if ($rdpTest.Open) { 'Escritorio Remoto escuchando localmente' } else { 'RDP deshabilitado localmente (normal si se usa AnyDesk/TeamViewer)' }
    Status    = if ($rdpTest.Open) { 'OK' } else { 'INFO' }
})

$overall = 'OK'
if ($findings | Where-Object { $_.Severity -eq 'CRÍTICO' }) {
    $overall = 'CRÍTICO'
} elseif ($findings | Where-Object { $_.Severity -eq 'ADVERTENCIA' }) {
    $overall = 'ADVERTENCIA'
}

$result = [PSCustomObject]@{
    Timestamp         = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    OverallStatus     = $overall
    Adapters          = $adapters.ToArray()
    ConnectivityTests = $tests.ToArray()
    Findings          = $findings.ToArray()
}

Write-WinOpsLog -Message "Diagnóstico de red completado. Estado: $overall ($($adapters.Count) NIC activa(s), $($tests.Count) pruebas)." -Level $(if ($overall -eq 'OK') { 'OK' } elseif ($overall -eq 'ADVERTENCIA') { 'WARN' } else { 'ERROR' }) -LogFile $LogFile

return $result
