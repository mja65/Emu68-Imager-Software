function Get-AmigaFileWeb {
    Param (
        [string]$URL,         
        [string]$BackupURL = $null,
        [string]$LocationforDL,
        [array]$AminetMirrors,
        [int]$NumberofAttempts = 1,
        [bool]$RunParallel = $false,
        $HashtoCheck,
        $TurranClient,
        $HttpClient
    )  

    # Write-host "`$URL = `"$URL`""
    # Write-host "`$BackupURL = `"$BackupURL`""
    # Write-host "`$LocationforDL = `"$LocationforDL`""
    # Write-host "`$AminetMirrors = `"$AminetMirrors`""
    # Write-host "`$NumberofAttempts = `"$NumberofAttempts`""
    # Write-host "`$RunParallel = `"$RunParallel`""
    # Write-host "`$HashtoCheck = `"$HashtoCheck`""
    # Write-host "`$TurranClient = `"$TurranClient`""
    # Write-host "`$HttpClient = `"$HttpClient`""

    # $URL = "http://aminet.net/comm/www/Amelinium.lha"
    # $BackupURL = $null
    # $LocationforDL = "C:\Users\Matt\OneDrive\Documents\DiskPartitioner\Temp\WebPackagesDownload\Amelinium.lha"
    # $AminetMirrors = Get-InputFileCSV -CSV 'AminetMirrors'
    # $NumberofAttempts = 1
    # $RunParallel = $true
    # $HashtoCheck = $null
    # $TurranClient = $Script:GUICurrentStatus.HttpClientTurran
    # $HttpClient = $Script:GUICurrentStatus.HttpClientPowerShell 
    

    If ($RunParallel){
        $DownloadResult = [PSCustomObject]@{
            FileName = Split-Path -Path $LocationforDL -Leaf
            SuccessFlag = $false
            StartTime = [datetime]::Now
            EndTime = $null
            ElapsedTime = $null
            Events = [System.Collections.Generic.List[PSCustomObject]]::new()
            ThreadID = [System.Threading.Thread]::CurrentThread.ManagedThreadId
        }       
    }
    else {
        $DownloadResult = [PSCustomObject]@{
            SuccessFlag = $false
        }
    }
            
    $LogAction = {
        param(
            [string]$Message,
            [string]$Type
        ) 
        if ($RunParallel) {
            $DownloadResult.Events.Add([PSCustomObject]@{
                Timestamp  = [datetime]::Now
                Type       = $Type
                Message    = $Message
            })            

        }
        else {
            Write-InformationMessage -Message $Message
        }
    }
            

    function Get-Download {
    param (
        $URL,
        $UserAgenttoUse,
        $TurranClient,
        $HttpClient            
    )
    
        $response = $null
        $stream = $null
        $fileStream = $null
        $CancellationTokenSource = $null
        $success = $true    
        
        try {
            $TimeoutSeconds = 30
            $TimeSpan = [System.TimeSpan]::FromSeconds($TimeoutSeconds)                
            $CancellationTokenSource = [System.Threading.CancellationTokenSource]::new($TimeSpan)
            $response = if ($UserAgenttoUse -eq "PowerShell") {
                $HttpClient.GetAsync($URL, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead, $CancellationTokenSource.Token).Result
            }
            elseif ($UserAgenttoUse -eq "Amiga") {
                $TurranClient.GetAsync($URL, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead, $CancellationTokenSource.Token).Result
            }
            if ($RunParallel) {
                & $LogAction -Message "UserAgent for DL is: $UserAgenttoUse" -Type "Information"
            }                               
            if ($response -and $response.IsSuccessStatusCode) {
                $FileLength = $response.Content.Headers.ContentLength
                $stream = $response.Content.ReadAsStreamAsync().Result
                $fileStream = [System.IO.FileStream]::new(
                    $LocationforDL,
                    [System.IO.FileMode]::Create,
                    [System.IO.FileAccess]::Write,
                    [System.IO.FileShare]::None,
                    65536,  # 64 KB FileStream buffer size matching your read buffer
                    [System.IO.FileOptions]::SequentialScan # Hints to Windows OS to optimize disk caching for sequential writes
                )

                $buffer = New-Object byte[] 65536  # 64 KB
                $read = 0
                $totalRead = 0
                $percentComplete = 0
    
                if ($RunParallel) {
                    & $LogAction -Message "Stream open. Starting while loop..." -Type "Information"
                }
    
                if ($stream.CanTimeout) {
                    $stream.ReadTimeout = $TimeoutSeconds * 1000
                    
                }
    
                while ($true) {
                    $task = $stream.ReadAsync($buffer, 0, $buffer.Length, $CancellationTokenSource.Token)
                    if (-not $task.Wait($TimeSpan)) {
                        & $LogAction -Message "Download stream timed out after $TimeoutSeconds seconds of inactivity." -Type "Error"
                        $success = $false
                        break
                    }
                    $read = $task.Result
                    if ($read -le 0) {
                        $success = $true
                        break
                    }
                    $fileStream.Write($buffer, 0, $read)
                    $CancellationTokenSource.CancelAfter($TimeSpan)

                    if (-not ($RunParallel)) {
                        $totalRead += $read
                        if ($FileLength) {
                            $newPercent = [math]::Floor(($totalRead / $FileLength) * 100)
                            if ($newPercent -ne $percentComplete) {
                                $percentComplete = $newPercent
                                Write-Progress -Activity "Downloading" -Status "$percentComplete% Complete" -PercentComplete $percentComplete
                            }
                        }
                    }                    
                            

                }
                
                if ($RunParallel) {
                    & $LogAction -Message "Finished while loop" -Type "Information"
                } 
    
            }
            else {
                & $LogAction -Message "HTTP request failed. Status Code: $($response.StatusCode) Reason Phrase: $($response.ReasonPhrase)" -Type "Error"
                $success = $false
                break
            }
        }
        catch {
            $ErrorMessage = $_.Exception.GetBaseException().Message
            & $LogAction -Message "Error: $ErrorMessage" -Type "Error"
            $Success = $false
        }
        finally {                                
            if ($response) { $response.Dispose() }
            if ($stream) { $stream.Dispose() }
            if ($fileStream) { $fileStream.Dispose() }
            if ($CancellationTokenSource) { $CancellationTokenSource.Dispose() }            
        }
        return $Success 
    }
    
    ################
        
    $uri = [System.Uri]$URL

    If ($uri.Host -eq "aminet.net") {
        $AminetDL = $true
        $AminetMirrors = $AminetMirrors | Sort-Object { $_.FirstServer -eq $true}, { Get-Random } -Descending
        $URLstoTry = foreach ($mirror in $AminetMirrors) {
            [PSCustomObject]@{
                Type             = "Aminet Mirror"
                URL              = "$($mirror.Type)://$($mirror.MirrorURL)$($uri.PathAndQuery)"
                NumberofAttempts = $NumberofAttempts
            }
        }            
    }
    else {
        $AminetDL = $false
        $URLstoTry = @(
            [PSCustomObject]@{
                Type = 'Main Server'
                URL = $URL
                NumberofAttempts = $NumberofAttempts
            })
        if ($BackupURL) {
            $URLstoTry += [PSCustomObject]@{
                Type = 'Backup Server'
                URL = $BackupURL
                NumberofAttempts = $NumberofAttempts
            }
        }
    }

    $DownloadResult.SuccessFlag = $false
    $FileName = Split-Path $LocationforDL -Leaf
    & $LogAction -Message "Starting download of file: `"$FileName`"" -Type "Information"    
    
    :MirrorLoop foreach ($item in $URLstoTry) {
        & $LogAction -Message "Trying Download from URL: $($item.URL)" -Type "Information"
        $URLHost = ([System.Uri]$item.URL).Host        
        $UserAgenttoUse = if (($URLHost -eq 'ftp2.grandis.nu') -or ($URLHost -eq 'ftp.grandis.nu')) { "Amiga" } else { "PowerShell" }
        for ($attempt = 1; $attempt -le $item.NumberofAttempts; $attempt++) {
            if ($AminetDL -ne $true -and $attempt -gt 1) {
                $TimeforRetry = (5 * ($attempt - 1))
                & $LogAction -Message "Waiting $TimeforRetry seconds before trying again" -Type "Information"
                Start-Sleep -Seconds $TimeforRetry
            }
            if ((Get-Download -URL $item.URL -UserAgenttoUse $UserAgenttoUse -TurranClient $TurranClient -HttpClient $HttpClient) -eq $false){
                & $LogAction -Message "Attempt #$attempt failed!" -Type "Error"
                continue
            }
            if ((Test-Path -Path $LocationforDL) -and ((Get-Item -Path $LocationforDL).Length -gt 0)) {
                if ($HashtoCheck){
                    $Message = (Compare-FileHash -FiletoCheck $LocationforDL -HashtoCheck $HashtoCheck -RunParallel $true)
                    If ($Message){
                        & $LogAction -Message $Message -Type "Error"
                        continue
                    }
                    else {
                        & $LogAction -Message "Expected Hash $HashtoCheck. Hash matches" -Type "ValidationMethod"
                        $DownloadResult.SuccessFlag = $true
                        break MirrorLoop
                    }
                }
                else {
                    $Extension = [System.IO.Path]::GetExtension($LocationforDL)
                    if ($Extension -notin @('.lha', '.lzx', '.zip')){
                        & $LogAction -Message "Not an archive and no hash available so no checks performed" -Type "ValidationMethod"
                        $DownloadResult.SuccessFlag = $true
                        break MirrorLoop                                        
                    }
                    else { 
                        if (Test-ArchiveFileType -Path $LocationforDL){ 
                            & $LogAction -Message "File is a valid archive." -Type "ValidationMethod"
                            $DownloadResult.SuccessFlag = $true
                            break MirrorLoop                                  
                        
                        }
                        else{
                            & $LogAction -Message "Downloaded content does not match the $Extension file extension." -Type "Error"
                            continue
                        }
                    }
                }
            }
            else { 
                & $LogAction -Message "File is empty! Attempt #$attempt failed!" -Type "Error"
                continue 
            }
        }
    }

    if (-not $RunParallel) {
        Write-Progress -Activity "Downloading" -Completed
    }

    if ($DownloadResult.SuccessFlag) {
        If ($RunParallel){
            $DownloadResult.EndTime = [datetime]::Now
            $DownloadResult.ElapsedTime = ($DownloadResult.EndTime - $DownloadResult.StartTime)
        }
        else {
            & $LogAction -Message "Download completed" -Type "Information"       
        }
    }
    else {
        If (-not ($RunParallel)){
            Write-ErrorMessage -Message "All download attempts failed for `"$(Split-Path $LocationforDL -Leaf)`"!" 
        }
    }

    If ($RunParallel){
        return $DownloadResult
    }
    else {
        return $DownloadResult.SuccessFlag
    }
}
