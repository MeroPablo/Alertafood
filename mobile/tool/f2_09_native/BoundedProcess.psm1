Set-StrictMode -Version Latest

# One budget for process exit AND both pipes. No arbitrary errors in the result.
function Invoke-ProbeBoundedProcess {
    param([Parameter(Mandatory)][string]$Executable,
          [string[]]$Arguments = @(),
          [ValidateRange(1, 600000)][int]$TimeoutMs = 30000)
    foreach ($argument in $Arguments) {
        if ($null -eq $argument -or $argument.Contains('"') -or
            $argument.Contains("`n") -or $argument.Contains("`r") -or
            $argument.EndsWith('\')) { throw [ArgumentException]::new('process_argument_invalid') }
    }
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $Executable
    $info.Arguments = (($Arguments | ForEach-Object { '"' + $_ + '"' }) -join ' ')
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = [Text.Encoding]::UTF8
    $info.StandardErrorEncoding = [Text.Encoding]::UTF8
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $info
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $started = $false; $completed = $false
    $code = 125; $text = ''; $failure = 'process_start_failed'
    try {
        $started = $process.Start()
        if ($started) {
            $stdoutTask = $process.StandardOutput.ReadToEndAsync()
            $stderrTask = $process.StandardError.ReadToEndAsync()
            $remaining = [int][Math]::Max(0, $TimeoutMs - $watch.ElapsedMilliseconds)
            $failure = 'process_timeout'; $code = 124
            if ($process.WaitForExit($remaining)) {
                $failure = 'stream_timeout'
                $tasks = [Threading.Tasks.Task[]]@($stdoutTask, $stderrTask)
                $remaining = [int][Math]::Max(0, $TimeoutMs - $watch.ElapsedMilliseconds)
                if ([Threading.Tasks.Task]::WaitAll($tasks, $remaining) -and $watch.ElapsedMilliseconds -le $TimeoutMs) {
                    # Result is accessed only after both tasks completed successfully.
                    $text = $stdoutTask.Result
                    $code = $process.ExitCode
                    $failure = if ($code -eq 0) { 'none' } else { 'process_exit_nonzero' }
                    $completed = $true
                }
            }
        }
    } catch {
        $text = ''; $code = 125
        $failure = if ($started) { 'process_io_failed' } else { 'process_start_failed' }
    } finally {
        if ($started -and !$completed) {
            # Only the direct PC child created here, never Android or a process tree.
            try { if (!$process.HasExited) { $process.Kill() } } catch { }
            # Close our pipe handles; do not await inherited handles or descendants.
            try { $process.StandardOutput.BaseStream.Close() } catch { }
            try { $process.StandardError.BaseStream.Close() } catch { }
        }
        try { $process.Dispose() } catch { }
    }
    return [pscustomobject]@{ code = $code; text = $text; failureCode = $failure;
        durationMs = [long]$watch.ElapsedMilliseconds }
}

Export-ModuleMember -Function Invoke-ProbeBoundedProcess
