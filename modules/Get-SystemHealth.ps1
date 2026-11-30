#Requires -Version 5.1
<#
.SYNOPSIS
    Ejecuta auditoría de salud de hardware, sistema operativo, discos y servicios críticos en Windows.
.DESCRIPTION
    Recolecta métricas de CPU, RAM, discos locales, tiempo de actividad (uptime), estado de reinicio pendiente,
    servicios esenciales de Windows y top procesos por consumo de memoria para diagnóstico N1/N2.
.EXAMPLE
    .\modules\Get-SystemHealth.ps1 -DiskWarnPercent 80 -RamWarnPercent 85
#>
[CmdletBinding()]
param(
    [int]$DiskWarnPercent = 80,
    [int]$DiskCritPercent = 90,
    [int]$RamWarnPercent  = 85,
    [string]$LogFile
)

Import-Module (Join-Path $PSScriptRoot 'WinOps.Common.psm1') -Force

Write-WinOpsLog -Message 'Iniciando auditoría de salud del sistema Windows...' -Level INFO -LogFile $LogFile

$findings = New-Object System.Collections.Generic.List[object]

# 1. Sistema Operativo y Hardware base
$os   = Get-CimInstance -ClassName Win32_OperatingSystem
$cs   = Get-CimInstance -ClassName Win32_ComputerSystem
$cpus = @(Get-CimInstance -ClassName Win32_Processor)

$uptime = (Get-Date) - $os.LastBootUpTime
$totalRamGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
$freeRamGB  = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
$usedRamGB  = [math]::Round($totalRamGB - $freeRamGB, 2)
$ramUsedPct = if ($totalRamGB -gt 0) { [math]::Round(($usedRamGB / $totalRamGB) * 100, 1) } else { 0 }

$cpuLoad = ($cpus | Measure-Object -Property LoadPercentage -Average).Average
if ($null -eq $cpuLoad) { $cpuLoad = 0 }
$cpuLoad = [math]::Round($cpuLoad, 1)

if ($ramUsedPct -ge $RamWarnPercent) {
    $findings.Add([PSCustomObject]@{
        Severity       = 'ADVERTENCIA'
        Area           = 'Memoria RAM'
        Detail         = "Uso elevado de RAM: $ramUsedPct% ($usedRamGB / $totalRamGB GB)."
        Recommendation = 'Revisar top procesos consumidores, cerrar aplicaciones residentes innecesarias y evaluar ampliación de memoria.'
    })
}

if ($uptime.TotalDays -ge 14) {
    $findings.Add([PSCustomObject]@{
        Severity       = 'ADVERTENCIA'
        Area           = 'Uptime'
        Detail         = "El equipo lleva $([math]::Round($uptime.TotalDays, 1)) días sin reiniciarse."
        Recommendation = 'Programar reinicio controlado fuera de horario laboral para liberar memoria y aplicar parches.'
    })
}

# 2. Discos locales
$disks = @(Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object {
    $totalGB = [math]::Round($_.Size / 1GB, 2)
    $freeGB  = [math]::Round($_.FreeSpace / 1GB, 2)
    $usedPct = if ($_.Size -gt 0) { [math]::Round((($_.Size - $_.FreeSpace) / $_.Size) * 100, 1) } else { 0 }
    $status  = 'OK'
    if ($usedPct -ge $DiskCritPercent) {
        $status = 'CRÍTICO'
        $findings.Add([PSCustomObject]@{
            Severity       = 'CRÍTICO'
            Area           = "Disco $($_.DeviceID)"
            Detail         = "Espacio crítico: $usedPct% ocupado ($freeGB GB libres de $totalGB GB)."
            Recommendation = 'Ejecutar limpieza de archivos temporales, caché de Windows Update y respaldar archivos grandes de inmediato.'
        })
    } elseif ($usedPct -ge $DiskWarnPercent) {
        $status = 'ADVERTENCIA'
        $findings.Add([PSCustomObject]@{
            Severity       = 'ADVERTENCIA'
            Area           = "Disco $($_.DeviceID)"
            Detail         = "Espacio reducido: $usedPct% ocupado ($freeGB GB libres de $totalGB GB)."
            Recommendation = 'Planificar mantenimiento preventivo de limpieza de disco y revisión de perfiles/logs.'
        })
    }

    [PSCustomObject]@{
        Drive       = $_.DeviceID
        Label       = if ($_.VolumeName) { $_.VolumeName } else { 'Local' }
        TotalGB     = $totalGB
        FreeGB      = $freeGB
        UsedPercent = $usedPct
        Status      = $status
    }
})

# 3. Reinicio pendiente (lectura segura del Registro)
$pendingReboot = $false
$rebootKeys = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending',
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
)
foreach ($key in $rebootKeys) {
    if (Test-Path -LiteralPath $key) { $pendingReboot = $true }
}
try {
    $pfro = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name 'PendingFileRenameOperations' -ErrorAction SilentlyContinue
    if ($pfro -and $pfro.PendingFileRenameOperations) { $pendingReboot = $true }
} catch { }

if ($pendingReboot) {
    $findings.Add([PSCustomObject]@{
        Severity       = 'ADVERTENCIA'
        Area           = 'Actualizaciones Windows'
        Detail         = 'Se detectó un reinicio pendiente para completar actualizaciones o cambios de sistema.'
        Recommendation = 'Coordinar reinicio del equipo con el usuario final antes de desplegar nuevas aplicaciones.'
    })
}

# 4. Servicios críticos de Windows
$targetServices = @(
    @{ Name = 'Dhcp';              Desc = 'Cliente DHCP' },
    @{ Name = 'Dnscache';          Desc = 'Cliente DNS' },
    @{ Name = 'EventLog';          Desc = 'Registro de eventos de Windows' },
    @{ Name = 'LanmanWorkstation'; Desc = 'Estación de trabajo (Red SMB)' },
    @{ Name = 'Spooler';           Desc = 'Cola de impresión (Print Spooler)' },
    @{ Name = 'W32Time';           Desc = 'Hora de Windows (Sincronización Kerberos/AD)' },
    @{ Name = 'Winmgmt';           Desc = 'Instrumental de administración (WMI)' },
    @{ Name = 'wuauserv';          Desc = 'Windows Update' },
    @{ Name = 'TermService';       Desc = 'Servicios de Escritorio Remoto (RDP)' }
)

$servicesResult = @(foreach ($item in $targetServices) {
    $svc = Get-Service -Name $item.Name -ErrorAction SilentlyContinue
    if ($svc) {
        $cimSvc = Get-CimInstance -ClassName Win32_Service -Filter "Name='$($item.Name)'" -ErrorAction SilentlyContinue
        $startMode = if ($cimSvc) { $cimSvc.StartMode } else { 'Desconocido' }
        $svcStatus = $svc.Status.ToString()
        $healthTag = 'OK'
        if ($startMode -eq 'Auto' -and $svcStatus -ne 'Running') {
            $healthTag = 'CRÍTICO'
            $findings.Add([PSCustomObject]@{
                Severity       = 'CRÍTICO'
                Area           = "Servicio $($item.Name)"
                Detail         = "El servicio automático '$($item.Desc)' se encuentra detenido ($svcStatus)."
                Recommendation = "Intentar iniciar con 'Start-Service $($item.Name)' y revisar Event Viewer (System) por errores 7000/7031."
            })
        } elseif ($svcStatus -ne 'Running') {
            $healthTag = 'INFO'
        }

        [PSCustomObject]@{
            Name        = $svc.Name
            DisplayName = $item.Desc
            StartType   = $startMode
            Status      = if ($healthTag -eq 'CRÍTICO') { 'CRÍTICO (Detenido)' } else { $svcStatus }
        }
    }
})

# 5. Top 5 procesos por memoria
$topProcs = @(Get-Process | Sort-Object -Property WorkingSet64 -Descending | Select-Object -First 5 | ForEach-Object {
    [PSCustomObject]@{
        Name     = $_.ProcessName
        Id       = $_.Id
        MemoryMB = [math]::Round($_.WorkingSet64 / 1MB, 1)
        CpuSec   = if ($null -ne $_.CPU) { [math]::Round($_.CPU, 1) } else { 0 }
    }
})

# Estado global del módulo
$overall = 'OK'
if ($findings | Where-Object { $_.Severity -eq 'CRÍTICO' }) {
    $overall = 'CRÍTICO'
} elseif ($findings | Where-Object { $_.Severity -eq 'ADVERTENCIA' }) {
    $overall = 'ADVERTENCIA'
}

$result = [PSCustomObject]@{
    Timestamp          = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    ComputerName       = $env:COMPUTERNAME
    OverallStatus      = $overall
    OS                 = [PSCustomObject]@{
        Caption      = $os.Caption.Trim()
        Version      = $os.Version
        BuildNumber  = $os.BuildNumber
        Architecture = $os.OSArchitecture
        LastBootTime = $os.LastBootUpTime.ToString('yyyy-MM-dd HH:mm:ss')
        UptimeDays   = [math]::Round($uptime.TotalDays, 2)
    }
    Hardware           = [PSCustomObject]@{
        Manufacturer = $cs.Manufacturer
        Model        = $cs.Model
        Domain       = $cs.Domain
        PartOfDomain = $cs.PartOfDomain
    }
    CPU                = [PSCustomObject]@{
        Name              = ($cpus[0].Name).Trim()
        Cores             = ($cpus | Measure-Object -Property NumberOfCores -Sum).Sum
        LogicalProcessors = ($cpus | Measure-Object -Property NumberOfLogicalProcessors -Sum).Sum
        LoadPercent       = $cpuLoad
    }
    Memory             = [PSCustomObject]@{
        TotalGB     = $totalRamGB
        UsedGB      = $usedRamGB
        FreeGB      = $freeRamGB
        UsedPercent = $ramUsedPct
    }
    PendingReboot      = $pendingReboot
    Disks              = $disks
    CriticalServices   = $servicesResult
    TopMemoryProcesses = $topProcs
    Findings           = $findings.ToArray()
}

Write-WinOpsLog -Message "Auditoría de sistema completada. Estado: $overall (RAM: $ramUsedPct%, CPU: $cpuLoad%)." -Level $(if ($overall -eq 'OK') { 'OK' } elseif ($overall -eq 'ADVERTENCIA') { 'WARN' } else { 'ERROR' }) -LogFile $LogFile

return $result
