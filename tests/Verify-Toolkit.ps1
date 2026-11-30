#Requires -Version 5.1
<#
.SYNOPSIS
    Script de verificación automatizada (smoke tests) para WinOps Support Toolkit.
.DESCRIPTION
    Valida la sintaxis PowerShell de todos los scripts y módulos mediante el AST Parser oficial,
    ejecuta todos los módulos en modo no interactivo y comprueba que los artefactos de salida
    (HTML, JSON, CSV, nota ITSM, ZIP y script AD) se generen correctamente.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Path $PSScriptRoot -Parent
$passed = 0
$failed = 0

function Assert-Check {
    param([string]$Name, [bool]$Condition, [string]$Detail = '')
    if ($Condition) {
        Write-Host "[PASS] $Name" -ForegroundColor Green
        $script:passed++
    } else {
        Write-Host "[FAIL] $Name :: $Detail" -ForegroundColor Red
        $script:failed++
    }
}

Write-Host '=== VERIFICACION AUTOMATIZADA: WINOPS SUPPORT TOOLKIT ===' -ForegroundColor Cyan

# 1. Validación sintáctica AST de todos los .ps1 y .psm1
$psFiles = Get-ChildItem -Path $root -Include '*.ps1', '*.psm1' -Recurse | Where-Object { $_.FullName -notmatch '\\reports\\' }
foreach ($file in $psFiles) {
    $tokens = $null
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
    Assert-Check -Name "Sintaxis AST: $($file.Name)" -Condition ($errors.Count -eq 0) -Detail (($errors | ForEach-Object { $_.Message }) -join '; ')
}

# 2. Validar existencia de los 10 artículos KB
$kbFiles = @(Get-ChildItem -Path (Join-Path $root 'knowledge-base') -Filter 'KB-*.md')
Assert-Check -Name "Artículos Knowledge Base (>=10)" -Condition ($kbFiles.Count -ge 10) -Detail "Encontrados: $($kbFiles.Count)"

# 3. Ejecutar módulo Onboarding en modo Simulation
$onbResult = & (Join-Path $root 'modules\Invoke-UserOnboarding.ps1') -Mode Simulation
Assert-Check -Name 'Onboarding AD/M365 procesó 5 registros' -Condition ($onbResult.ProcessedCount -eq 5) -Detail "Procesados: $($onbResult.ProcessedCount)"
Assert-Check -Name 'Script AD generado existe' -Condition (Test-Path -LiteralPath $onbResult.AdScriptPath)
Assert-Check -Name 'Auditoría CSV onboarding existe' -Condition (Test-Path -LiteralPath $onbResult.AuditCsvPath)

# 4. Ejecutar paquete completo de ticket (Health + Network + Events + AppSql + HTML + ZIP)
$bundleResult = & (Join-Path $root 'modules\New-SupportBundle.ps1') -TicketId 'INC-2026-DEMO' -Technician 'Eddy Martínez' -HoursBack 24
Assert-Check -Name 'Reporte HTML generado y no vacío' -Condition ((Test-Path -LiteralPath $bundleResult.HtmlReport) -and ((Get-Item $bundleResult.HtmlReport).Length -gt 2000))
Assert-Check -Name 'JSON de telemetría generado' -Condition (Test-Path -LiteralPath $bundleResult.JsonReport)
Assert-Check -Name 'CSV de eventos generado' -Condition (Test-Path -LiteralPath $bundleResult.EventsCsv)
Assert-Check -Name 'Nota lista para ticket ITSM generada' -Condition (Test-Path -LiteralPath $bundleResult.TicketNote)
Assert-Check -Name 'Archivo ZIP de soporte generado' -Condition (Test-Path -LiteralPath $bundleResult.ZipArchive)

Write-Host ''
Write-Host "RESUMEN: $passed pruebas exitosas | $failed fallidas" -ForegroundColor $(if ($failed -eq 0) { 'Green' } else { 'Red' })
if ($failed -gt 0) { exit 1 }
exit 0
