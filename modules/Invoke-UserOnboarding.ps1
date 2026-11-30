#Requires -Version 5.1
<#
.SYNOPSIS
    Automatiza el aprovisionamiento (Onboarding) y baja (Offboarding) de usuarios en Active Directory y Microsoft 365.
.DESCRIPTION
    Procesa un archivo CSV de solicitudes de RRHH/Tickets, normaliza nombres de cuenta (SamAccountName/UPN),
    asigna Unidades Organizativas (OU) y grupos de seguridad RBAC por departamento, y genera:
      1) Script PowerShell listo para ejecución en Controlador de Dominio (ActiveDirectory).
      2) Registro de auditoría CSV para evidencia del ticket.
      3) Checklist de tareas de Microsoft 365 y entrega de equipo.
    Por defecto opera en modo Simulation (seguro en cualquier PC Windows sin dominio).
.EXAMPLE
    .\modules\Invoke-UserOnboarding.ps1 -CsvPath .\templates\onboarding-users.csv -Mode Simulation
#>
[CmdletBinding()]
param(
    [string]$CsvPath = (Join-Path (Split-Path $PSScriptRoot -Parent) 'templates\onboarding-users.csv'),
    [string]$DomainFqdn = 'empresa.local',
    [ValidateSet('Simulation', 'LiveAD')]
    [string]$Mode = 'Simulation',
    [string]$OutputDir = (Join-Path (Split-Path $PSScriptRoot -Parent) 'reports\onboarding'),
    [string]$LogFile
)

Import-Module (Join-Path $PSScriptRoot 'WinOps.Common.psm1') -Force

Write-WinOpsLog -Message "Iniciando motor de Onboarding/Offboarding AD & M365 (Modo: $Mode)..." -Level INFO -LogFile $LogFile

if (-not (Test-Path -LiteralPath $CsvPath)) {
    throw "No se encontró el archivo CSV de solicitudes en: $CsvPath"
}

$resolvedOut = Initialize-WinOpsDirectory -Path $OutputDir
$timestamp   = Get-Date -Format 'yyyyMMdd_HHmmss'

# Mapeo estándar RBAC por departamento (OU + Grupos de Seguridad)
$departmentMap = @{
    'TI'          = @{ OU = 'OU=TI,OU=Usuarios,DC=empresa,DC=local';          Groups = @('GRP_TI_Soporte', 'GRP_VPN_Acceso', 'GRP_M365_E3') }
    'Finanzas'    = @{ OU = 'OU=Finanzas,OU=Usuarios,DC=empresa,DC=local';    Groups = @('GRP_Finanzas_ERP', 'GRP_Reportes_SQL', 'GRP_M365_Business') }
    'Ventas'      = @{ OU = 'OU=Ventas,OU=Usuarios,DC=empresa,DC=local';      Groups = @('GRP_CRM_Usuarios', 'GRP_M365_Business') }
    'Operaciones' = @{ OU = 'OU=Operaciones,OU=Usuarios,DC=empresa,DC=local'; Groups = @('GRP_App_Operaciones', 'GRP_M365_Business') }
    'RRHH'        = @{ OU = 'OU=RRHH,OU=Usuarios,DC=empresa,DC=local';        Groups = @('GRP_RRHH_Confidencial', 'GRP_M365_Business') }
}

$hasAdModule = [bool](Get-Module -ListAvailable -Name ActiveDirectory)
if ($Mode -eq 'LiveAD' -and -not $hasAdModule) {
    Write-WinOpsLog -Message 'Módulo ActiveDirectory (RSAT) no disponible en este equipo. Cambiando a modo Simulation seguro.' -Level WARN -LogFile $LogFile
    $Mode = 'Simulation'
}

$rows = @(Import-Csv -Path $CsvPath -Encoding UTF8)
$usedSamNames = New-Object System.Collections.Generic.HashSet[string]
$auditRows    = New-Object System.Collections.Generic.List[object]
$adScript     = New-Object System.Collections.Generic.List[string]

$adScript.Add('#Requires -Modules ActiveDirectory')
$adScript.Add("# Script generado por WinOps Support Toolkit el $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
$adScript.Add('# Revisar y ejecutar en Controlador de Dominio o estación con RSAT (incluye -WhatIf por seguridad inicial)')
$adScript.Add('')

foreach ($row in $rows) {
    $action = ($row.Action).Trim()
    $first  = ($row.FirstName).Trim()
    $last   = ($row.LastName).Trim()
    $dept   = ($row.Department).Trim()
    $title  = ($row.JobTitle).Trim()
    $ticket = ($row.TicketId).Trim()
    $lic    = ($row.M365License).Trim()

    if (-not $first -or -not $last) {
        Write-WinOpsLog -Message "Registro incompleto en ticket '$ticket' (falta nombre o apellido). Omitido." -Level WARN -LogFile $LogFile
        continue
    }

    # Normalizar SamAccountName (primera letra del nombre + primer apellido sin tildes)
    $cleanFirst = (Remove-SpanishDiacritics -Text $first).ToLowerInvariant() -replace '[^a-z]', ''
    $cleanLast  = (Remove-SpanishDiacritics -Text ($last.Split(' ')[0])).ToLowerInvariant() -replace '[^a-z]', ''
    $baseSam    = ($cleanFirst.Substring(0, 1) + $cleanLast)
    if ($baseSam.Length -gt 18) { $baseSam = $baseSam.Substring(0, 18) }

    $sam = $baseSam
    $suffix = 1
    while ($usedSamNames.Contains($sam)) {
        $sam = "$baseSam$suffix"
        $suffix++
    }
    [void]$usedSamNames.Add($sam)

    $upn = "$sam@$DomainFqdn"
    $map = if ($departmentMap.ContainsKey($dept)) {
        $departmentMap[$dept]
    } else {
        @{ OU = 'OU=General,OU=Usuarios,DC=empresa,DC=local'; Groups = @('GRP_Usuarios_Estandar') }
    }

    if ($action -eq 'Onboarding') {
        $adScript.Add("# --- [$ticket] ONBOARDING: $first $last ($dept) ---")
        $adScript.Add("`$tempPass = ConvertTo-SecureString 'Cambiar.2026!' -AsPlainText -Force")
        $adScript.Add("New-ADUser -Name '$first $last' -GivenName '$first' -Surname '$last' -SamAccountName '$sam' -UserPrincipalName '$upn' -Department '$dept' -Title '$title' -Path '$($map.OU)' -AccountPassword `$tempPass -ChangePasswordAtLogon `$true -Enabled `$true -WhatIf")
        foreach ($grp in $map.Groups) {
            $adScript.Add("Add-ADGroupMember -Identity '$grp' -Members '$sam' -WhatIf")
        }
        $adScript.Add("# M365: Asignar licencia '$lic' y habilitar MFA en Microsoft Entra ID.")
        $adScript.Add('')

        $auditRows.Add([PSCustomObject]@{
            Timestamp      = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
            TicketId       = $ticket
            Action         = 'Onboarding'
            FullName       = "$first $last"
            SamAccountName = $sam
            UPN            = $upn
            Department     = $dept
            TargetOU       = $map.OU
            SecurityGroups = ($map.Groups -join '; ')
            M365License    = $lic
            ExecutionMode  = $Mode
            Status         = 'Validado / Script Generado'
        })
    } elseif ($action -eq 'Offboarding') {
        $adScript.Add("# --- [$ticket] OFFBOARDING: $first $last ($dept) ---")
        $adScript.Add("Disable-ADAccount -Identity '$sam' -WhatIf")
        $adScript.Add("Move-ADObject -Identity (Get-ADUser '$sam').DistinguishedName -TargetPath 'OU=Deshabilitados,DC=empresa,DC=local' -WhatIf")
        $adScript.Add("# M365: Revocar sesiones activas en Entra ID, convertir buzón a Shared Mailbox y retirar licencia '$lic'.")
        $adScript.Add('')

        $auditRows.Add([PSCustomObject]@{
            Timestamp      = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
            TicketId       = $ticket
            Action         = 'Offboarding'
            FullName       = "$first $last"
            SamAccountName = $sam
            UPN            = $upn
            Department     = $dept
            TargetOU       = 'OU=Deshabilitados,DC=empresa,DC=local'
            SecurityGroups = 'Revocar grupos y sesiones activas'
            M365License    = "Revocar ($lic)"
            ExecutionMode  = $Mode
            Status         = 'Validado / Baja Preparada'
        })
    }
}

$auditCsvPath  = Join-Path $resolvedOut "onboarding-audit_$timestamp.csv"
$adScriptPath  = Join-Path $resolvedOut "ad-provisioning_$timestamp.ps1"

$auditRows | Export-Csv -Path $auditCsvPath -NoTypeInformation -Encoding UTF8
[System.IO.File]::WriteAllLines($adScriptPath, $adScript, [System.Text.Encoding]::UTF8)

Write-WinOpsLog -Message "Procesadas $($auditRows.Count) solicitud(es) AD/M365. Auditoría: $auditCsvPath" -Level OK -LogFile $LogFile

return [PSCustomObject]@{
    Timestamp        = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    Mode             = $Mode
    ProcessedCount   = $auditRows.Count
    AuditCsvPath     = $auditCsvPath
    AdScriptPath     = $adScriptPath
    Records          = $auditRows.ToArray()
}
