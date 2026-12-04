# Preparado para un ensayo autorizado. Sin -Execute no llama ADB ni escribe.
[CmdletBinding()]
param(
    [switch]$Execute,
    [string]$Device,
    [string]$Run,
    [ValidateRange(1, 240)][int]$DurationSeconds = 150,
    [ValidateRange(2, 30)][int]$IntervalSeconds = 10,
    [ValidateRange(0, 2147483647)][int]$ExpectedPid = 0,
    [string]$OutputDirectory,
    [string]$AdbPath = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if (!$Execute) {
    Write-Output 'PREPARADO: no se llamó ADB ni se creó evidencia. Ejecutar solo con autorización específica.'
    return
}
if ($Device -notmatch '^[A-Za-z0-9][A-Za-z0-9._:-]{0,127}$' -or
    $Run -notmatch '^f2_09_probe_[1-9][0-9]{12,19}$' -or
    [string]::IsNullOrWhiteSpace($OutputDirectory)) { throw 'Dispositivo, run o salida no válidos.' }
if ($Device.Contains("`n") -or $Run.Contains("`n")) { throw 'Entrada no válida.' }
if (!(Test-Path -LiteralPath $AdbPath -PathType Leaf)) { throw 'ADB no disponible; no se instala.' }
Import-Module (Join-Path $PSScriptRoot 'JobSnapshot.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'BoundedProcess.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'ProbeCapture.psm1') -Force
$package = 'com.example.alertafood'
function Read-ProbeAdb {
    param([string[]]$Arguments, [ValidateRange(1,30000)][int]$TimeoutMs = 5000)
    $reply = Invoke-ProbeBoundedProcess -Executable $AdbPath -Arguments (@('-s', $Device) + $Arguments) -TimeoutMs $TimeoutMs
    return [pscustomobject]@{ text = $reply.text; exitCode = $reply.code }
}
$connected = Read-ProbeAdb -Arguments @('get-state')
if ($connected.exitCode -ne 0 -or $connected.text.Trim() -ne 'device') { throw 'Dispositivo no conectado/autorizado.' }
$uidResult = Read-ProbeAdb -Arguments @('shell', 'cmd', 'package', 'list', 'packages', '--user', '0', '-U', $package)
if ($uidResult.exitCode -ne 0 -or $uidResult.text -notmatch '^package:com\.example\.alertafood uid:(\d+)\s*$') {
    throw 'No se pudo identificar exclusivamente el paquete del usuario 0.'
}
$appUid = [int]$Matches[1]
if ($appUid -lt 10000 -or $appUid -ge 100000) { throw 'UID de usuario no soportado.' }
# Crear carpeta NUEVA con exclusión mutua; no reutilizar ni sobrescribir evidencia.
$destination = [IO.Path]::GetFullPath($OutputDirectory)
if (Test-Path -LiteralPath $destination) { throw 'La salida ya existe; no se sobrescribe.' }
New-Item -ItemType Directory -Path $destination -ErrorAction Stop | Out-Null
$watch = [Diagnostics.Stopwatch]::StartNew()
function Write-ProbeCaptureJson {
    param([string]$Name, $Value)
    $file = Join-Path $destination $Name
    $bytes = [Text.Encoding]::UTF8.GetBytes(($Value | ConvertTo-Json -Depth 10))
    $stream = [IO.File]::Open($file, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
    try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
}
$capturePorts = @{
    Query = {
        param([string[]]$Arguments, [int]$TimeoutMs)
        $reply = Read-ProbeAdb -Arguments $Arguments -TimeoutMs $TimeoutMs
        return [pscustomobject]@{ code = $reply.exitCode; text = $reply.text }
    }
    Save = {
        param([int]$Index, $JobSnapshot, $ProcessSnapshot)
        if ($null -ne $JobSnapshot) { Write-ProbeCaptureJson -Name ('snapshot-{0:D4}.json' -f $Index) -Value $JobSnapshot }
        if ($null -ne $ProcessSnapshot) { Write-ProbeCaptureJson -Name ('process-{0:D4}.json' -f $Index) -Value $ProcessSnapshot }
    }
    ClockMs = { return [long]$watch.ElapsedMilliseconds }
    UtcNow = { return [DateTime]::UtcNow }
    DelayMs = { param([int]$Milliseconds) Start-Sleep -Milliseconds $Milliseconds }
}
$summary = Invoke-ProbeCaptureWindow -Run $Run -AppUid $appUid -ExpectedPid $ExpectedPid -DurationMs ($DurationSeconds * 1000) -IntervalMs ($IntervalSeconds * 1000) -Ports $capturePorts
Write-ProbeCaptureJson -Name 'capture-summary.json' -Value $summary
if (!$summary.completed) { throw 'Captura incompleta; conservar evidencia y revisar el codigo cerrado del resumen.' }
Write-Output "Captura terminada: $($summary.sampleCount) muestras propias. No acredita ejecución ni entrega por sí sola."
