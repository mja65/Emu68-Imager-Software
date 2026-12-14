function Start-HSTCommands {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        $HSTScript,
        [switch]$ReportTime
    )

    # $HSTScript = $HSTImagerCommandstoProcess

    $imagerDir = [System.IO.Path]::GetFullPath((Split-Path -Path $Script:ExternalProgramSettings.HSTImagerPath -Parent))

    $HSTCommandScriptPath = Join-PathMulti $Script:Settings.TempFolder "HSTCommandstoRun.txt" -UseFullPath

    if (Test-Path -LiteralPath $HSTCommandScriptPath ) {
        Remove-Item -LiteralPath $HSTCommandScriptPath  -Force
    }

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllLines($HSTCommandScriptPath , [string[]]$HSTScript.Command, $utf8NoBom)

    $TotalCommands = $HSTScript.Command.Count
    $CurrentCommand = [int]0

    $startInfo = [System.Diagnostics.ProcessStartInfo]@{
        FileName               = [System.IO.Path]::GetFullPath($Script:ExternalProgramSettings.HSTImagerPath)
        Arguments              = "script `"$HSTCommandScriptPath`""
        RedirectStandardOutput = $true
        RedirectStandardError  = $true
        UseShellExecute        = $false
        CreateNoWindow         = $true
    }

    $process = [System.Diagnostics.Process]@{
        StartInfo = $startInfo
    }

    $stopwatch = $null
    if ($ReportTime) {
        $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    }

    $stdErrTask = $null

    try {
        $null = $process.Start()
        $stdErrReader = $process.StandardError

        $stdErrTask = $process.StandardError.ReadToEndAsync()

        while ($null -ne ($line = $process.StandardOutput.ReadLine())) {
            if ($line -match '\[CMD\]') {
                $cmdText = ($line -replace '^.*?\[CMD\]\s*', '').Trim()
                If ($CurrentCommand -ne 0){
                    Write-InformationMessage -Message "(#$CurrentCommand/#$TotalCommands) - Running command $cmdText"                
                }
                $CurrentCommand ++
            }
            if ($line -match '\[.*?ERR\]') {
                Write-ErrorMessage -Message "Error running HST Imager to write image! Error was: $line"
                Write-ErrorMessage -Message "Examine the HST script at `"$fullScriptPath`" for issues."
                Write-ErrorMessage -Message "Run an elevated terminal in `"$imagerDir`" with: HST.imager $arguments"
                throw "HST Imager reported an error: $line"
            }
        }

        $process.WaitForExit()
        $stdErr = if ($stdErrTask) { $stdErrTask.GetAwaiter().GetResult() } else { "" }

        if ($process.ExitCode -ne 0) {
            throw "HST Imager exited with code $($process.ExitCode). $($stdErr.Trim())"
        }
    }
    finally {
        if ($stopwatch -and $stopwatch.IsRunning) {
            $stopwatch.Stop()
        }
        if ($process -and -not $process.HasExited) {
            try { $process.Kill() } catch {}
        }
        if ($stdErrTask -and -not $stdErrTask.IsCompleted) {
            try { $stdErrTask.Wait(1000) | Out-Null } catch {}
        }
        if ($stdErrTask) {
            $stdErrTask.Dispose()
        }
        if ($process) {
            $process.Dispose()
        }
    }

    if ($ReportTime -and $stopwatch) {
        $elapsed = $stopwatch.Elapsed
        $formatted = "{0}h {1}m {2}s" -f $elapsed.Hours, $elapsed.Minutes, $elapsed.Seconds
        Write-InformationMessage -Message "Total time to run was: $formatted"
    }
}