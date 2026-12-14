function Update-PackageDownloadDetails { 
    param (

    )
      
    $PackagetoReport = $null

    $FilestoDelete = [System.Collections.Generic.List[PSCustomObject]]::New()

    $GithubLookup = $Script:GUICurrentStatus.AmigaGithubReleases | Group-Object SourceLocation -AsHashTable

    foreach ($Line in $Script:GUICurrentStatus.ListofPackagestoDownload ) {       
        if ($Line.PackageName -ne $PackagetoReport) {
            $PackagetoReport = $Line.PackageName            
            Write-informationMessage -Message "Determining download details for Package(s): $PackagetoReport" -NewLineBefore           
        }                    
        $Line.DownloadFileFlag = $true        
        $FileExists = (Test-Path -Path $Line.OutputLocation)
        
        if ($Line.SourceType -in @("Web - Github","Web - Github Emu68 Documentation")){
            $GithubDetails = $GithubLookup[$line.SourceLocation]
            Write-InformationMessage -Message "Release: `"$($GithubDetails.Release_TagName)`" found at URL: `"$($GithubDetails.DownloadURL)`""
            $HashSha256 = if ($GithubDetails.digest) { $GithubDetails.digest.replace('sha256:','') } else { $null }       
            if ($FileExists){
                if ($HashSha256) {
                    $HashtoCheck = Get-FileHash -Path $Line.OutputLocation -Algorithm SHA256
                    if ($HashtoCheck.hash -eq $HashSha256){
                        Write-InformationMessage -Message "Existing download matches latest Github release. File will not be downloaded again."
                        $Line.DownloadFileFlag = $false
                    }
                    else{
                        Write-InformationMessage -Message "Existing download does not match latest Github release. File will be deleted and re-downloaded."
                        $Line.DownloadFileFlag = $true
                    }
                }
                else {
                    Write-InformationMessage -Message "Existing download could not be validated. File will be deleted and re-downloaded."
                    $Line.DownloadFileFlag = $true
                }
            }
            else {
                Write-InformationMessage "No existing file. File will be downloaded."
                $Line.DownloadFileFlag = $true
            }
            if ($Line.DownloadFileFlag -eq $true){
                $Line.RevisedDownloadURL = $GithubDetails.DownloadURL                        
            }
        }                        
        elseif ($Line.SourceType -in @("Web","Web - Aminet","Web - AminetSearch")){
            if ($FileExists){
                $Extension = [System.IO.Path]::GetExtension($Line.OutputLocation).ToLowerInvariant()
                if ($Line.PerformHashCheck -eq $true){
                    $InvalidHash = (Compare-FileHash -FiletoCheck $Line.OutputLocation -HashtoCheck $Line.Hash -RunParallel $false)
                    if ($InvalidHash){
                        Write-InformationMessage -Message "File: $($line.SourceLocation) - $InvalidHash. File will be deleted and re-downloaded."
                        $Line.DownloadFileFlag = $true  
                    }
                    else {
                        Write-InformationMessage -Message "File: $($line.SourceLocation) - Hash matches. File will not be downloaded again."
                        $Line.DownloadFileFlag = $false
                    }    
                }
                elseif (($Extension -notin @('.lha', '.lzx', '.zip')) -and (Test-ArchiveFileType -Path $Line.OutputLocation)){
                        Write-InformationMessage -Message "File: $($line.SourceLocation) - File is a valid archive. File will not be downloaded again."
                        $Line.DownloadFileFlag = $false
                }
                else {
                    Write-InformationMessage "File: $($line.SourceLocation) - File could not be validated. File will be deleted and re-downloaded."
                    $Line.DownloadFileFlag = $true  
                }
                if ($Line.DownloadFileFlag -eq $true){   
                    $FilestoDelete.Add($Line.OutputLocation)
                }
            }
            else {
                Write-InformationMessage -Message "File: $($line.SourceLocation) - File not found. File will be downloaded."
                $Line.DownloadFileFlag = $true  
            }                
        }
        else {
            Write-ErrorMessage "Unexpected SourceType: `"$($line.sourcetype)`" found!"
            exit
        }             
        If ($Line.DownloadFileFlag -eq $false){ continue }
        if ($Line.SourceType -in @("Web - Github","Web - Github Emu68 Documentation")){ continue }
        If ($Line.SourceType -eq "Web - AminetSearch") {
            $Line.RevisedDownloadURL = (Find-LatestAminetPackage -PackagetoFind $Line.UpdatePackageSearchTerm -Exclusion $Line.UpdatePackageSearchExclusionTerm -DateNewerthan $Line.UpdatePackageSearchMinimumDate -Architecture 'm68k-amigaos') 
        }
        elseIf ($Line.SourceType -eq "Web - WHDLoadWrapper"){
            $Line.RevisedDownloadURL = (Find-WHDLoadWrapperURL -SearchCriteria 'WHDLoadWrapper' -ResultLimit '10') 
            If (-not ($Line.RevisedDownloadURL)){
                Write-InformationMessage -Message "Using backup location for WHDLoadWrapper"
                $Line.RevisedDownloadURL = $Line.BackupSourceLocation            
            }
        }
        elseif ($Line.SourceType -in @("Web","Web - Aminet")) {
            $Line.RevisedDownloadURL = $Line.URL
        }   
        else {
            Write-ErrorMessage "Unexpected source type: $($Line.SourceType)" 
            exit
        }             
                        
    }

    If ($FilestoDelete){
        Write-InformationMessage -Message "Deleting previously downloaded files before re-downloading" -NewLineBefore
        foreach ($file in $FilestoDelete) {
            Write-InformationMessage "Removing $file"
            Remove-Item -Path $file -Force -ErrorAction SilentlyContinue                
        }

    }
}    