 function Get-PackagesfromInternetParallel {
    param (

    )

    # $Script:GUICurrentStatus.ListofPackagestoDownload.RevisedDownloadURL > test.txt
    # $PackagestoDownload = $Script:GUICurrentStatus.ListofPackagestoDownload.where({ $_.PackageName -in @("WHDLoadWrapper","Demo - State of the Art") })
    $PackagestoDownload = $Script:GUICurrentStatus.ListofPackagestoDownload

    $WebSourceTypes = @("Web","Web - WHDLoadWrapper")
    $GithubSourceTypes = @("Web - Github","Web - Github Emu68 Documentation")
    $AminetSourceTypes = @("Web - AminetSearch", "Web - Aminet")       

    Get-Job | Remove-Job -Force -ErrorAction SilentlyContinue

    $Results = [System.Collections.Generic.List[PSObject]]::new()

    $AminetMirrors = Get-InputFileCSV -CSV 'AminetMirrors'

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $Script:GUICurrentStatus.RunParallelInstalljob = $true
    
    $BatchSize = 1 
    $Index = 0
 
    $Jobs = @()

    while ($Index -lt $PackagestoDownload.Count) {
        $EndIndex = [Math]::Min(($Index + $BatchSize - 1), ($PackagestoDownload.Count - 1))
        $CurrentBatch = $PackagestoDownload[$Index..$EndIndex]
        $Index += $BatchSize        
    
        $ThreadArgs = @{
            WebSourceTypes = $WebSourceTypes
            GithubSourceTypes = $GithubSourceTypes
            AminetSourceTypes = $AminetSourceTypes            
            CurrentBatch = $CurrentBatch
            AminetMirrors  = $AminetMirrors
            HttpClientPowerShell = $Script:GUICurrentStatus.HttpClientPowerShell 
            HttpClientTurran = $Script:GUICurrentStatus.HttpClientTurran             
        }

        $Jobs += Start-ThreadJob -ThrottleLimit 50 -ArgumentList $ThreadArgs -ScriptBlock {

            param($Bundle)
            
            $WebSourceTypes = $Bundle.WebSourceTypes
            $GithubSourceTypes = $Bundle.GithubSourceTypes
            $AminetSourceTypes = $Bundle.AminetSourceTypes 
            $CurrentBatch = $Bundle.CurrentBatch
            $AminetMirrors     = $Bundle.AminetMirrors
            $HttpClientTurran = $Bundle.HttpClientTurran
            $HttpClientPowerShell = $Bundle.HttpClientPowerShell
                     
            . .\Assets\Functions\Get-AmigaFileWeb.ps1
            . .\Assets\Functions\Join-PathMulti.ps1
            . .\Assets\Functions\ProcessInstallFiles\Write-AmigaFilestoInterimDrive\Compare-FileHash.ps1
            . .\Assets\Functions\Test-ArchiveFileType.ps1

            $DownloadResults = [System.Collections.Generic.List[PSObject]]::new()

            $JobResults = [PSCustomObject]@{
                ThreadID = "Thread-$([System.Threading.Thread]::CurrentThread.ManagedThreadId)"
                StartTime = [datetime]::Now
                EndTime = $null
                ElapsedTime = $null
                DownloadResults = [System.Collections.Generic.List[PSObject]]::new()
            }
       
            foreach ($Line in $CurrentBatch) {          
                $Time = (Get-Date -Format "HH:mm:ss")
                $ThreadDetails = "[Thread-$([System.Threading.Thread]::CurrentThread.ManagedThreadId)][$Time] Dedicated OS"
                $FileNamewithoutExtension = [System.IO.Path]::GetFileNameWithoutExtension($Line.OutputLocation)
                $FileNameExtension = [System.IO.Path]::GetExtension($Line.OutputLocation)

                $DownloadResult = [PSCustomObject]@{
                    Thread                             = $ThreadDetails
                    StartTime                          = $null
                    EndTime                            = $null  
                    ElapsedTime                        = $null     
                    PackageName                        = $Line.PackageName             
                    SourceType                         = $Line.SourceType 
                    SourceLocation                     = $Line.SourceLocation
                    OutputLocation                     = $Line.OutputLocation 
                    URL                                = $Line.URL
                    BackupURL                          = $Line.BackupURL
                    PerformHashCheck                   = $Line.PerformHashCheck
                    Hash                               = $Line.Hash 
                    DownloadFileFlag                   = $Line.DownloadFileFlag
                    RevisedDownloadURL                 = $line.RevisedDownloadURL
                    DownloadDetails                    = [System.Collections.Generic.List[PSCustomObject]]::new()
                    DownloadSuccess                    = $false
                    FileNamewithoutExtension           = $FileNamewithoutExtension  
                    FileNameExtension                  = $FileNameExtension
                }
                if ($DownloadResult.DownloadFileFlag  -eq $false) {
                    $Timestamp = [datetime]::Now
                    $Timestamp - $Timestamp
                    $DownloadResult.DownloadSuccess = $true
                    $DownloadResult.StartTime = $Timestamp
                    $DownloadResult.EndTime = $Timestamp
                    $DownloadResult.ElapsedTime = $DownloadResult.EndTime - $DownloadResult.StartTime
                    
                }       
                elseif ($DownloadResult.DownloadFileFlag  -eq $true) {

                    $Hash = if ($DownloadResult.PerformHashCheck -eq $true) { $DownloadResult.Hash } else { $null }

                    $DownloadParams = @{
                        URL                     = $DownloadResult.RevisedDownloadURL
                        BackupURL               = $null
                        LocationforDL           = $DownloadResult.OutputLocation
                        AminetMirrors           = $null
                        NumberofAttempts        = $null
                        RunParallel             = $true
                        HashtoCheck             = $Hash
                        TurranClient            = $HttpClientTurran
                        HttpClient              = $HttpClientPowerShell
                    }

                    if ( $DownloadResult.SourceType -in $AminetSourceTypes ) {
                        $DownloadParams['AminetMirrors'] = $AminetMirrors
                        $DownloadParams['NumberofAttempts'] = 1 
                    }
                    elseif ( $DownloadResult.SourceType -in $GithubSourceTypes ){
                        $DownloadParams['NumberofAttempts'] = 3 
                    }
                    elseif ($DownloadResult.SourceType -in $WebSourceTypes ){
                        $DownloadParams['NumberofAttempts'] = 3
                        $DownloadParams['BackupURL'] =  $Line.BackupURL
                    }
                    
                    $DownloadStatus = Get-AmigaFileWeb @DownloadParams
                    $DownloadResult.StartTime = $DownloadStatus.StartTime
                    $DownloadResult.EndTime = $DownloadStatus.EndTime 
                    $DownloadResult.ElapsedTime = $DownloadStatus.ElapsedTime
                    $DownloadResult.DownloadDetails = $DownloadStatus.Events
                    $DownloadResult.DownloadSuccess = $DownloadStatus.SuccessFlag
  
                    if ($DownloadStatus.SuccessFlag -ne $true){
                        Remove-Item -Path $DownloadResult.OutputLocation -Force -ErrorAction SilentlyContinue
                    }
                }   
                                      
                $DownloadResults.Add($DownloadResult)
           
            }
                        
            $JobResults.EndTime = [datetime]::Now 
            $JobResults.ElapsedTime = ($JobResults.EndTime - $JobResults.StartTime) 
            $JobResults.DownloadResults = $DownloadResults
            Write-Output $JobResults  
        }        
    }

    $totalJobs = $jobs.Count
    $activeJobs = [System.Collections.Generic.List[psobject]]::new()
    foreach ($job in $jobs) {
        [void]$activeJobs.Add($job)
    }
     
    $completedCount = 0

    Write-OSInstallLines

    Write-FoldersandIcons

    $Script:GUICurrentStatus.ListofPackagesLocal | ForEach-Object {
        Write-PackageInstallLines -SourceLocationToProcess $_.SourceLocation -SourceType $_.SourceType
    }
          
    while ($activeJobs.Count -gt 0) {
        $finishedJob = $activeJobs | Wait-Job -Any        
        if ($finishedJob) {
            # Capture output from the finished thread job
            $jobOutput = Receive-Job -Job $finishedJob
            Remove-Job -Job $finishedJob -Force
            [void]$activeJobs.Remove($finishedJob)
            $completedCount ++

            foreach ($line in $jobOutput.DownloadResults)  {
                $hasFailure = if ($line.DownloadFileFlag -eq $true -and $line.DownloadSuccess -eq $false) { $true } else { $false }
                $FileName = $line.SourceLocation
                $Package = $line.Package
                break 
            }

            if ($hasFailure) {
                $Script:GUICurrentStatus.RunParallelInstalljob = $false
                Write-ErrorMessage "Error in download batch from Thread $($jobOutput.ThreadID) for package(s): `"$Package`" file: `"$FileName`"! Halting additional processing."
                Get-Job | Remove-Job -Force -ErrorAction SilentlyContinue
                exit
            }
            
            if ($jobOutput) {
                [void]$Results.Add($jobOutput)
                if ($Script:GUICurrentStatus.RunParallelInstalljob -eq $true){
                    Invoke-SequentialFileOperation -JobResultPayload $jobOutput -JobNumber $completedCount -TotalJobs $totalJobs
                }
            }

        }
    }
        
    Write-InformationMessage -Message "Processing complete" -NewLineBefore
       
    $stopwatch.Stop()  # Stop timer
    $Elapsed = $stopwatch.Elapsed

    $IsError = $false

    Write-InformationMessage -Message "The results of the downloads were:" -NewLineBefore
    
    $results | Get-DownloadSummary | ForEach-Object {
        if ($_.DownloadFileFlag -eq $false) {
             Write-InformationMessage "File: `"$($_.Filename)`" already existed and was not re-downloaded" 
        }
        else {
            if ($_.Success -eq $true){
                $TotalSeconds = [Math]::Round(([timespan]($_.Duration)).TotalSeconds,2)
                Write-InformationMessage "Downloaded `"$($_.Filename)`" in $TotalSeconds seconds. $($_.Message)"
            }
            else {         
                Write-ErrorMessage "Error with File: `"$($_.Filename)`"! Thread was: `"$($_.ThreadID)`". Error messages were: $($_.Message)"
                $IsError = $true
            }
        }
    }

    if ($IsError -eq $true){
        exit
    }
    else {
        $TotalTime = [Math]::Round($Elapsed.TotalSeconds,2)
        Write-InformationMessage -Message "All files downloaded where applicable. Total time of processing was $TotalTime seconds." 
    }
    
    return           
}          