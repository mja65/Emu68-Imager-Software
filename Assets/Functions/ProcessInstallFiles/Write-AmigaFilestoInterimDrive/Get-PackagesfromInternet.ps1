function Get-PackagesfromInternet {
    param (
        
    )
    
    $PackagestoDownload = $Script:GUICurrentStatus.ListofPackagestoDownload
    
    $WebSourceTypes = @("Web","Web - WHDLoadWrapper")
    $GithubSourceTypes = @("Web - Github","Web - Github Emu68 Documentation")
    $AminetSourceTypes = @("Web - AminetSearch", "Web - Aminet")       

    $AminetMirrors = Get-InputFileCSV -CSV 'AminetMirrors'

    $TotalDownloads = $PackagestoDownload.Count
    $DownloadNumber = 0

    foreach ( $Line in $PackagestoDownload ){
        $DownloadNumber ++
        Write-InformationMessage -Message  "Processing Package(s): `"$($line.PackageName)`" File: `"$($line.SourceLocation)`" ($DownloadNumber/$TotalDownloads)" -NewLineBefore
        If ($Line.DownloadFileFlag -eq $true) {
            $DownloadSuccess = $false
            $Hash = if ($line.PerformHashCheck -eq $true) { $line.Hash } else { $null }
            $DownloadParams = @{
                URL                     = $line.RevisedDownloadURL
                BackupURL               = $null
                LocationforDL           = $line.OutputLocation
                AminetMirrors           = $null
                NumberofAttempts        = $null
                RunParallel             = $false
                HashtoCheck             = $Hash
                TurranClient            = $Script:GUICurrentStatus.HttpClientTurran  
                HttpClient              = $Script:GUICurrentStatus.HttpClientPowerShell 
            }
            if ( $Line.SourceType -in $AminetSourceTypes ) {
                $DownloadParams['AminetMirrors'] = $AminetMirrors
                $DownloadParams['NumberofAttempts'] = 1 
            }
            elseif ( $Line.SourceType -in $GithubSourceTypes ){
                $DownloadParams['NumberofAttempts'] = 3 
            }
            elseif ( $Line.SourceType -in $WebSourceTypes ){
                $DownloadParams['NumberofAttempts'] = 3
                $DownloadParams['BackupURL'] =  $Line.BackupURL
            }
            else {
                Write-ErrorMessage "Unexpected SourceType: $($Line.SourceType)"
                exit
            }
            
            $DownloadStatus = Get-AmigaFileWeb @DownloadParams
            
            if ($DownloadStatus.DownloadSuccess -eq $false){
                Write-ErrorMessage -Message "Error in downloaded package! Unable to continue!"
                Write-InformationMessage -Message "Deleting package $($line.OutputLocation)"
                if (Test-path -Path $($line.OutputLocation)){
                    Remove-Item -Path $($line.OutputLocation) -Force -ErrorAction SilentlyContinue
                }
                exit                                    
            }  
             
        }
        else {
            Write-InformationMessage -Message  "File already downloaded."
        }
        
    }         

}