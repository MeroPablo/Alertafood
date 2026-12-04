# Pruebas offline, sin Pester/dependencias/ADB. Solo fixtures en memoria.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Import-Module (Join-Path $PSScriptRoot 'JobSnapshot.psm1') -Force
$script:passed = 0
function Check {
    param([string]$Name, [scriptblock]$Body)
    & $Body
    $script:passed++
    Write-Output "PASS $Name"
}
function Assert {
    param([bool]$Condition, [string]$Message = 'Aserción no satisfecha')
    if (!$Condition) { throw $Message }
}
function Own-Job {
    param([int]$Id = 7, [string]$Uid = 'u0a208')
    return @"
  JOB #${Uid}/${Id}: abc com.example.alertafood/androidx.work.impl.background.systemjob.SystemJobService
    Source: uid=$Uid user=0 pkg=com.example.alertafood
    JobInfo:
      Service: com.example.alertafood/androidx.work.impl.background.systemjob.SystemJobService
      Extras: NO_GUARDAR_DATO_PRIVADO
    Required constraints: TIMING_DELAY [0x80000000]
    Satisfied constraints: TIMING_DELAY DEVICE_NOT_DOZING [0x82000000]
    Unsatisfied constraints: WITHIN_QUOTA TARE_WEALTH [0x3000000]
"@
}
$own = Own-Job
Check 'Identifica ID real 7, no supone job0 y conserva restricciones' {
    $parsed = ConvertFrom-ProbeJobDump -Dump "Registered 1 jobs:`n$own`nPending queue:`n" -AppUid 10208
    Assert $parsed.supported
    Assert ($parsed.jobs.Count -eq 1)
    Assert ($parsed.jobs[0].jobId -eq 7)
    Assert ($parsed.jobs[0].constraints.unsatisfied -match 'WITHIN_QUOTA')
    Assert ($parsed.jobs[0].association -eq 'package_only')
    Assert (($parsed | ConvertTo-Json -Depth 8) -notmatch 'NO_GUARDAR_DATO_PRIVADO')
}
Check 'Excluye otros paquetes e identidades y sus extras' {
    $foreign = (Own-Job -Id 8 -Uid 'u0a999') -replace 'com.example.alertafood', 'otro.paquete.privado'
    $parsed = ConvertFrom-ProbeJobDump -Dump "Registered 2 jobs:`n$own`n$foreign`nPending queue:`n" -AppUid 10208
    Assert $parsed.supported
    Assert ($parsed.jobs.Count -eq 1)
    Assert (($parsed | ConvertTo-Json -Depth 8) -notmatch 'otro.paquete.privado')
}
Check 'Admite UID numérico equivalente sin mezclar usuarios' {
    $numeric = Own-Job -Uid '10208'
    $parsed = ConvertFrom-ProbeJobDump -Dump "Registered 1 jobs:`n$numeric`nPending queue:`n" -AppUid 10208
    Assert $parsed.supported
    Assert ($parsed.jobs[0].uid -eq 10208)
}
Check 'Cuenta IDs negativos ajenos sin filtrarlos y admite IDs propios con signo' {
    $foreign = (Own-Job -Id -9 -Uid 'u0a999') -replace 'com.example.alertafood', 'otro.paquete.privado'
    $negative = Own-Job -Id -2147483648
    $parsed = ConvertFrom-ProbeJobDump -Dump "Registered 2 jobs:`n$negative`n$foreign`nPending queue:`n" -AppUid 10208
    Assert $parsed.supported
    Assert ($parsed.jobs.Count -eq 1)
    Assert ($parsed.jobs[0].jobId -eq [int]::MinValue)
    Assert (($parsed | ConvertTo-Json -Depth 8) -notmatch 'otro.paquete.privado')
}
Check 'Cero registrados no toma historial ni pendientes como trabajos registrados' {
    $parsed = ConvertFrom-ProbeJobDump -Dump "Registered 0 jobs:`nPending queue:`n$own`nJob history:`n$own" -AppUid 10208
    Assert $parsed.supported
    Assert ($parsed.jobs.Count -eq 0)
}
Check 'Formato sin cabecera no se interpreta como cero jobs' {
    $parsed = ConvertFrom-ProbeJobDump -Dump "Job history:`n$own" -AppUid 10208
    Assert (!$parsed.supported)
    Assert ($parsed.reason -eq 'registered_section_missing')
}
Check 'Conteo incompleto y namespace desconocido no se presentan como soporte' {
    $parsed = ConvertFrom-ProbeJobDump -Dump "Registered 2 jobs:`n$own`nPending queue:`n" -AppUid 10208
    Assert (!$parsed.supported)
    $variant = $own -replace '/7:', '/namespace/7:'
    $parsed = ConvertFrom-ProbeJobDump -Dump "Registered 1 jobs:`n$variant`nPending queue:`n" -AppUid 10208
    Assert (!$parsed.supported)
    Assert ($parsed.jobs.Count -eq 0)
}
Check 'Exige source UID, paquete y servicio exactos, no solo substring' {
    foreach ($bad in @(
        ($own -replace 'pkg=com.example.alertafood', 'pkg=com.example.alertafood.otro'),
        ($own -replace 'Source: uid=u0a208', 'Source: uid=u0a209'),
        ($own -replace 'Service: com.example.alertafood/', 'Service: com.example.alertafood.otro/')
    )) {
        $parsed = ConvertFrom-ProbeJobDump -Dump "Registered 1 jobs:`n$bad`nPending queue:`n" -AppUid 10208
        Assert (!$parsed.supported)
        Assert ($parsed.jobs.Count -eq 0)
    }
}
Check 'Rechaza constraints con texto libre sin filtrarlo a salida' {
    $bad = $own -replace 'TIMING_DELAY \[0x80000000\]', 'Nombre privado de alimento'
    $parsed = ConvertFrom-ProbeJobDump -Dump "Registered 1 jobs:`n$bad`nPending queue:`n" -AppUid 10208
    Assert (!$parsed.supported)
    Assert (($parsed | ConvertTo-Json -Depth 8) -notmatch 'Nombre privado')
    $bad = $own -replace 'TIMING_DELAY \[0x80000000\]', 'SECRET FOOD'
    $parsed = ConvertFrom-ProbeJobDump -Dump "Registered 1 jobs:`n$bad`nPending queue:`n" -AppUid 10208
    Assert (!$parsed.supported)
    Assert (($parsed | ConvertTo-Json -Depth 8) -notmatch 'SECRET FOOD')
}
Check 'Campo ausente es formato parcial, no restricción satisfecha' {
    $bad = $own -replace '(?m)^\s*Unsatisfied constraints:[^\r\n]*', ''
    $parsed = ConvertFrom-ProbeJobDump -Dump "Registered 1 jobs:`n$bad`nPending queue:`n" -AppUid 10208
    Assert (!$parsed.supported)
    Assert (!$parsed.jobs[0].constraints.ContainsKey('unsatisfied'))
}
Check 'Restringe usuario 0, sin aplicar identidad de otro perfil' {
    foreach ($uid in @(0, 9999, 110208)) {
        $rejected = $false
        try { ConvertFrom-ProbeJobDump -Dump 'Registered 0 jobs:' -AppUid $uid | Out-Null }
        catch { $rejected = $true }
        Assert $rejected
    }
}
Check 'Estados propios multilínea conservan flags y no implican éxito' {
    $state = ConvertFrom-ProbeJobState -Text "pending active`nready" -ExitCode 0
    Assert ($state.status -eq 'parsed')
    Assert ($state.flags.Count -eq 3)
    Assert ($state.flags -contains 'ready')
}
Check 'Consulta fallida o job desaparecido no equivale a cancelación ni éxito' {
    $state = ConvertFrom-ProbeJobState -Text 'unknown(dato privado)' -ExitCode 1
    Assert ($state.status -eq 'query_failed_or_job_disappeared')
    Assert ($state.flags.Count -eq 0)
    Assert (($state | ConvertTo-Json) -notmatch 'privado')
}
Check 'Estado desconocido o vacío no se transforma en ready' {
    foreach ($text in @('', 'unknown(dato)', 'ready texto-privado')) {
        $state = ConvertFrom-ProbeJobState -Text $text -ExitCode 0
        Assert ($state.status -eq 'unrecognized')
        Assert ($state.flags.Count -eq 0)
    }
}
Check 'Sintaxis de todos los scripts válida sin ejecutarlos' {
    foreach ($file in Get-ChildItem -LiteralPath $PSScriptRoot -File) {
        $tokens = $null; $errors = $null
        [Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors) | Out-Null
        Assert ($errors.Count -eq 0) "Sintaxis no válida: $($file.Name)"
    }
}
Check 'Capturador sin Execute no llama ADB ni crea carpeta' {
    $destination = Join-Path $PSScriptRoot 'NO_CREAR_EN_PRUEBA'
    Assert (!(Test-Path -LiteralPath $destination))
    $answer = & (Join-Path $PSScriptRoot 'Capture-JobSnapshot.ps1') -AdbPath 'NO_EXISTE_ADB.exe' -OutputDirectory $destination
    Assert ($answer -match 'PREPARADO')
    Assert (!(Test-Path -LiteralPath $destination))
}
Write-Output "OFFLINE_TESTS_PASSED=$script:passed; no ADB, no dispositivo, no instalaciones."
