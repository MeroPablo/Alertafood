# Local PC helpers only. Never execute ADB or a phone runner with Execute.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Import-Module (Join-Path $PSScriptRoot 'BoundedProcess.psm1') -Force
$script:passed = 0
function Assert { param([bool]$Value) if (!$Value) { throw 'Local process assertion failed' } }
function Check { param([string]$Name, [scriptblock]$Body) & $Body; $script:passed++; Write-Output "PASS $Name" }
function Encoded { param([string]$Code) return [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Code)) }
function Local-Process {
    param([string]$Code, [int]$Budget = 5000)
    return Invoke-ProbeBoundedProcess -Executable 'powershell.exe' -Arguments @('-NoProfile', '-NonInteractive', '-EncodedCommand', (Encoded $Code)) -TimeoutMs $Budget
}
# Cleanup observes our exact finite descendant, not an assumed sleep duration.
# This is outside the measured call and never changes its budget or kills a tree.
function Child-Fixture {
    param([int]$SleepMs, [string]$Redirect = '')
    $identity = Join-Path $env:LOCALAPPDATA ('Temp/opencode/f2-process-' + [Guid]::NewGuid().ToString('N') + '.json')
    $output = $identity + '.txt'
    Assert (!(Test-Path -LiteralPath $identity) -and !(Test-Path -LiteralPath $output))
    $helper = Encoded "Start-Sleep -Milliseconds $SleepMs"
    $redirectArgument = if ($Redirect) { "-$Redirect '$($output.Replace("'", "''"))'" } else { '' }
    $escaped = $identity.Replace("'", "''")
    $code = "`$child = Start-Process -FilePath powershell.exe -ArgumentList '-NoProfile -NonInteractive -EncodedCommand $helper' -NoNewWindow -PassThru $redirectArgument; try { [IO.File]::WriteAllText('$escaped', (([ordered]@{id=`$child.Id; startTicks=`$child.StartTime.ToUniversalTime().Ticks}) | ConvertTo-Json -Compress)) } finally { `$child.Dispose() }"
    return [pscustomobject]@{ code = $code; identity = $identity; output = $output }
}
function Complete-Fixture {
    param($Fixture, [int]$Budget)
    $watch = [Diagnostics.Stopwatch]::StartNew()
    Assert (Test-Path -LiteralPath $Fixture.identity)
    $identity = [IO.File]::ReadAllText($Fixture.identity) | ConvertFrom-Json
    Assert ($identity.id -gt 0 -and $identity.startTicks -gt 0)
    $child = $null
    try { $child = [Diagnostics.Process]::GetProcessById([int]$identity.id) }
    catch [ArgumentException] { } # Already exited; no process with that PID exists.
    if ($null -ne $child) {
        try {
            # Never wait on an unrelated process after PID reuse.
            if (!$child.HasExited) {
                Assert ($child.StartTime.ToUniversalTime().Ticks -eq [long]$identity.startTicks)
                $remaining = [int][Math]::Max(0, $Budget - $watch.ElapsedMilliseconds)
                Assert ($child.WaitForExit($remaining))
            }
        } finally { $child.Dispose() }
    }
    Assert ($watch.ElapsedMilliseconds -lt $Budget)
    # Still fail on a retained file handle; no retry hides cleanup failures.
    if (Test-Path -LiteralPath $Fixture.output) { Remove-Item -LiteralPath $Fixture.output -ErrorAction Stop }
    Remove-Item -LiteralPath $Fixture.identity -ErrorAction Stop
}
Check 'Successful exit drains stdout and stderr without exporting stderr' {
    $r = Local-Process '[Console]::Out.Write("OK"); [Console]::Error.Write("PRIVATE_SENTINEL")'
    Assert ($r.code -eq 0 -and $r.text -eq 'OK' -and $r.failureCode -eq 'none')
    Assert (($r | ConvertTo-Json) -notmatch 'PRIVATE_SENTINEL')
    Assert ($r.durationMs -ge 0 -and $r.durationMs -lt 5000)
}
Check 'Nonzero exit is not success' {
    $r = Local-Process '[Console]::Error.Write("PRIVATE_SENTINEL"); exit 7'
    Assert ($r.code -eq 7 -and $r.failureCode -eq 'process_exit_nonzero')
    Assert (($r | ConvertTo-Json) -notmatch 'PRIVATE_SENTINEL')
}
Check 'Missing executable yields closed failure without arbitrary error output' {
    $r = Invoke-ProbeBoundedProcess -Executable 'NO_EXISTE_PRIVATE_SENTINEL.exe' -TimeoutMs 1000
    Assert ($r.code -eq 125 -and $r.failureCode -eq 'process_start_failed' -and $r.text -eq '')
    Assert (($r | ConvertTo-Json) -notmatch 'PRIVATE_SENTINEL')
}
Check 'Live direct process times out and discards partial output' {
    $r = Local-Process '[Console]::Out.Write("PRIVATE_SENTINEL"); Start-Sleep -Seconds 10' 1200
    Assert ($r.code -eq 124 -and $r.failureCode -eq 'process_timeout' -and $r.text -eq '')
    Assert ($r.durationMs -lt 3000)
}
Check 'Inherited pipes cannot extend shared budget after parent exit' {
    $fixture = Child-Fixture 3000
    try {
        $r = Local-Process $fixture.code 1500
        Assert ($r.code -eq 124 -and $r.failureCode -eq 'stream_timeout' -and $r.text -eq '')
        Assert ($r.durationMs -lt 2800)
    } finally { Complete-Fixture $fixture 5000 }
}
Check 'Both pipes are drained concurrently under output pressure' {
    $r = Local-Process '$s = "x" * 100000; [Console]::Error.Write($s); [Console]::Out.Write("OK")'
    Assert ($r.code -eq 0 -and $r.text -eq 'OK' -and $r.failureCode -eq 'none')
}
foreach ($redirect in @('RedirectStandardOutput', 'RedirectStandardError')) {
    Check "Retained other pipe times out when $redirect is already closed" {
        $fixture = Child-Fixture 3000 $redirect
        try {
            $r = Local-Process $fixture.code 1500
            Assert ($r.code -eq 124 -and $r.failureCode -eq 'stream_timeout' -and $r.text -eq '')
            Assert ($r.durationMs -lt 2800)
        } finally {
            Complete-Fixture $fixture 5000
        }
    }
}
Check 'Pipe wait uses remaining budget instead of starting a fresh timeout' {
    $fixture = Child-Fixture 4000
    $code = 'Start-Sleep -Milliseconds 600; ' + $fixture.code
    try {
        $r = Local-Process $code 2200
        Assert ($r.code -eq 124 -and $r.failureCode -eq 'stream_timeout' -and $r.durationMs -lt 2900)
    } finally {
        Complete-Fixture $fixture 6000
    }
}
Check 'Ambiguous arguments and invalid budgets rejected before start' {
    foreach ($value in @('bad"argument', "bad`nargument", "bad`rargument", 'bad\')) {
        $rejected = $false
        try { Invoke-ProbeBoundedProcess -Executable 'NEVER_RUN.exe' -Arguments @($value) | Out-Null } catch { $rejected = $true }
        Assert $rejected
    }
    $rejected = $false
    try { Invoke-ProbeBoundedProcess -Executable 'NEVER_RUN.exe' -TimeoutMs 0 | Out-Null } catch { $rejected = $true }
    Assert $rejected
}
foreach ($failure in @('identity_mismatch', 'cleanup_timeout')) {
    Check "Cleanup fails closed on $failure without deleting evidence or killing child" {
        $fixture = Child-Fixture 1500
        # No inherited CLIXML progress fragments may corrupt the suite's stderr.
        # Only progress is suppressed; errors and exit status are not hidden.
        $child = Start-Process -FilePath powershell.exe -ArgumentList @('-NoProfile', '-NonInteractive', '-EncodedCommand', (Encoded '$ProgressPreference = "SilentlyContinue"; Start-Sleep -Milliseconds 1500')) -NoNewWindow -PassThru
        try {
            $identity = [ordered]@{ id = $child.Id; startTicks = $child.StartTime.ToUniversalTime().Ticks }
            $invalid = [ordered]@{ id = $identity.id; startTicks = 1 }
            $stored = if ($failure -eq 'identity_mismatch') { $invalid } else { $identity }
            [IO.File]::WriteAllText($fixture.identity, ($stored | ConvertTo-Json -Compress))
            [IO.File]::WriteAllText($fixture.output, '')
            $rejected = $false
            try { Complete-Fixture $fixture 1 } catch { $rejected = $true }
            Assert $rejected
            Assert ((Test-Path -LiteralPath $fixture.identity) -and (Test-Path -LiteralPath $fixture.output))
            Assert (!$child.HasExited)
        } finally {
            [IO.File]::WriteAllText($fixture.identity, ($identity | ConvertTo-Json -Compress))
            try { Complete-Fixture $fixture 5000 } finally { $child.Dispose() }
        }
    }
}
Write-Output "BOUNDED_PROCESS_TESTS_PASSED=$script:passed; local helpers only, no ADB."
