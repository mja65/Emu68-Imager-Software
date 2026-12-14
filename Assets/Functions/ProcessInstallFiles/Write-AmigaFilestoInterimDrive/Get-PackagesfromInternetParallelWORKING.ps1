#  function Get-PackagesfromInternetParallel {
#     param (
#         $ListofNonOSPackages
#     )

#     # $ListofNonOSPackages = $ListofPackagestoInstall
#     # $ListofNonOSPackages | Export-Csv -Path "test.txt" -delimiter ";" -NoTypeInformation
#     # $ListofNonOSPackages = $null
    
#     $WebSourceTypes = @('Web','Web - WHDLoadWrapper')
#     $GithubSourceTypes = @('Web - Github Emu68 Documentation','Web - Github')
#     $AminetSourceTypes = @('Web - Aminet','Web - AminetSearch')

#     $ListofNonOSPackagestoProcess = $ListofNonOSPackages.where{($_.SourceType -in ($WebSourceTypes + $GithubSourceTypes + $AminetSourceTypes)  )} 

#     Get-Job | Remove-Job -Force -ErrorAction SilentlyContinue

#     Remove-TempFolderFiles

#     $AminetMirrors = Get-InputFileCSV -CSV 'AminetMirrors'

#     $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    
#     $BatchSize = 1 
#     $Index = 0
 
#     $Jobs = @()

#     while ($Index -lt $ListofNonOSPackagestoProcess.Count) {
#         $EndIndex = [Math]::Min(($Index + $BatchSize - 1), ($ListofNonOSPackagestoProcess.Count - 1))
#         $CurrentBatch = $ListofNonOSPackagestoProcess[$Index..$EndIndex]
#         $Index += $BatchSize        
    
#         $ThreadArgs = @{
#             WebSourceTypes = $WebSourceTypes
#             GithubSourceTypes = $GithubSourceTypes
#             AminetSourceTypes = $AminetSourceTypes            
#             HSTImagerPath = [System.IO.Path]::GetFullPath($Script:ExternalProgramSettings.HSTImagerPath)
#             WebPackagesDownloadLocation = [System.IO.Path]::GetFullPath($Script:Settings.WebPackagesDownloadLocation)
#             TempFolder = [System.IO.Path]::GetFullPath($Script:Settings.TempFolder)
#             Packages = $CurrentBatch
#             Mirrors  = $AminetMirrors
#             HttpClientPowerShell = $Script:GUICurrentStatus.HttpClientPowerShell 
#             HttpClientTurran = $Script:GUICurrentStatus.HttpClientTurran             
#         }

#         $Jobs += Start-ThreadJob -ThrottleLimit 50 -ArgumentList $ThreadArgs -ScriptBlock {

#             param($Bundle)
    
#             $PackageList = $Bundle.Packages
#             $Mirrors     = $Bundle.Mirrors
#             $WebSourceTypes = $Bundle.WebSourceTypes
#             $GithubSourceTypes = $Bundle.GithubSourceTypes
#             $AminetSourceTypes = $Bundle.AminetSourceTypes          
#             $WebPackagesDownloadLocation = $Bundle.WebPackagesDownloadLocation
#             $TempFolder = $Bundle.TempFolder
#             $HttpClientTurran = $Bundle.HttpClientTurran
#             $HttpClientPowerShell = $Bundle.HttpClientPowerShell
#             . .\Assets\Functions\Get-AmigaFileWeb.ps1
#             . .\Assets\Functions\Join-PathMulti.ps1
#             . .\Assets\Functions\ProcessInstallFiles\Write-AmigaFilestoInterimDrive\Compare-FileHash.ps1
#             . .\Assets\Functions\Test-ArchiveFileType.ps1

#             $DownloadResults = [System.Collections.Generic.List[PSObject]]::new()

#             $JobResults = [PSCustomObject]@{
#                 ThreadID = "Thread-$([System.Threading.Thread]::CurrentThread.ManagedThreadId)"
#                 StartTime = [datetime]::Now
#                 EndTime = $null
#                 ElapsedTime = $null
#                 DownloadResults = [System.Collections.Generic.List[PSObject]]::new()
#             }
       
#             foreach ($Line in $PackageList) {          
#                 $Time = (Get-Date -Format "HH:mm:ss")
#                 $ThreadDetails = "[Thread-$([System.Threading.Thread]::CurrentThread.ManagedThreadId)][$Time] Dedicated OS"
#                 $Result = [PSCustomObject]@{
#                     Thread                             = $ThreadDetails
#                     FileName                           = $Line.OutputLocation
#                     StartTime = $null
#                     EndTime = $null  
#                     ElapsedTime = $null                  
#                     DownloadStatus                     = $(if ($Line.DownloadFileFlag -eq $true) { "To Be Downloaded" } else { "Already Downloaded" })
#                     DownloadDetails                    = [System.Collections.Generic.List[PSCustomObject]]::new()
#                     HashforDL                          = $(if ($line.PerformHashCheck -eq $true) { $line.Hash})
#                     DownloadSuccess                    = $false
#                     FileNamewithoutExtension           = $([System.IO.Path]::GetFileNameWithoutExtension($Line.OutputLocation))  
#                     FileNameExtension                  = $([System.IO.Path]::GetExtension($Line.OutputLocation))
#                 }
                       
#                 if ($Result.DownloadStatus -eq "To Be Downloaded") {

#                     $DownloadParams = @{
#                         HashtoCheck         = $result.HashforDL
#                         URL                 = $Line.RevisedDownloadURL
#                         LocationforDL       = $Result.FileName
#                         RunParallel         = $true
#                         turranclient        = $HttpClientTurran
#                         httpclient          = $HttpClientPowerShell
#                     }

#                     if ($Line.SourceType -in $AminetSourceTypes) {
#                         $DownloadParams['AminetMirrors'] = $Mirrors
#                         $DownloadParams['NumberofAttempts'] = 1 
#                     }
#                     elseif ($Line.SourceType -in $GithubSourceTypes){
#                         $DownloadParams['NumberofAttempts'] = 3 
#                     }
#                     elseif ($Line.SourceType -in $WebSourceTypes){
#                         $DownloadParams['NumberofAttempts'] = 3
#                         $DownloadParams['BackupURL'] =  $Line.BackupURL
#                     }
                    
#                     $DownloadStatus = Get-AmigaFileWeb @DownloadParams
                    
#                     $result.StartTime = $DownloadStatus.StartTime
#                     $result.EndTime = $DownloadStatus.EndTime 
#                     $result.ElapsedTime = $DownloadStatus.ElapsedTime
#                     $result.DownloadDetails = $DownloadStatus.Events
#                     $result.DownloadSuccess = $DownloadStatus.SuccessFlag
  
#                     if ($DownloadStatus.SuccessFlag -ne $true){
#                         Remove-Item -Path $Result.FileName -Force -ErrorAction SilentlyContinue
#                     }
#                 }   
                                      
#                 $DownloadResults.Add($Result)
           
#             }
                        
#             $JobResults.EndTime = [datetime]::Now 
#             $JobResults.ElapsedTime = ($JobResults.EndTime - $JobResults.StartTime) 
#             $JobResults.DownloadResults = $DownloadResults
#             Write-Output $JobResults  
#         }        
#     }

#      $totalJobs = $jobs.Count
    
#     Write-InformationMessage -Message "Downloading files" -NewLineAfter
#     Write-InformationMessage -Message "Processing $totalJobs batches..."

#     # Use a tracker that only INCREASES
#     $maxFinished = 0
    
#     while ($maxFinished -lt $totalJobs) {
#        # We only count jobs that are in a terminal state
#        $currentFinished = ($jobs | Where-Object { $_.State -in 'Completed', 'Failed', 'Stopped' }).Count
       
#        # Only update the UI if we have made actual progress
#        if ($currentFinished -gt $maxFinished) {
#            $maxFinished = $currentFinished
#        }

#        $percentComplete = [Math]::Min(100, [int](($maxFinished / $totalJobs) * 100))
       
#        Write-Progress -Activity "Processing Batches" `
#                    -Status "$maxFinished / $totalJobs batches done" `
#                    -PercentComplete $percentComplete

#         Start-Sleep -Milliseconds 400
                   
#     }
    
#     Write-Progress -Activity "Processing Batches" -Completed
    
#     Write-InformationMessage -Message "Processing complete" -NewLineBefore

#     $results = $jobs | Receive-Job
#     $jobs | Remove-Job -Force
    
#     $stopwatch.Stop()  # Stop timer
#     $Elapsed = $stopwatch.Elapsed


#     $IsError = $false

#     Write-InformationMessage -Message -NewLineBefore "The results of the downloads were:"
    
#     $results | Get-DownloadSummary | ForEach-Object {
#         if ($_.Success -eq $true){
#             $TotalSeconds = [Math]::Round(([timespan]($_.Duration)).TotalSeconds,2)
#             Write-InformationMessage "Downloaded $($_.Filename) in $TotalSeconds seconds. $($_.Message)"
#         }
#         else {
#             # if ($_.ThreadID -match 'Thread-(\d+)') {
#             #     $ThreadNumber = $Matches[1]
#             #     $OtherResults = $results.Where({ $_.ThreadID -eq "Thread-$ThreadNumber" })
#             #     $OtherResults.DownloadResults
#             # }               
#             Write-ErrorMessage "Error with $($_.Filename)! Thread was: `"$($_.ThreadID)`". Error messages were: $($_.Message)"
#             $IsError = $true
#         }
#     }

#     # $results[0]
#     # $results[0].DownloadResults[0]
#     # $results[0].DownloadResults[0].DownloadDetails[0]
#     # ($results.Where({ $_.ThreadID -eq "Thread-305" })).DownloadResults[2].DownloadDetails

#     if ($IsError -eq $true){
#         exit
#     }
#     else {
#         $TotalTime = [Math]::Round($Elapsed.TotalSeconds,2)
#         Write-InformationMessage -Message "All files downloaded where applicable. Total time of processing was $TotalTime seconds." 
#     }
    
#     return           
# }          