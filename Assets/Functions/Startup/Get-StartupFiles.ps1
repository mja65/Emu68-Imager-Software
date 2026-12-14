function Get-StartupFiles {
    param (
        $InstallTime
    )
    
    # $InstallTime = "ProcessImage"
    # $InstallTime = "Startup"
 
    $AminetMirrors = (Get-InputFileCSV -CSV 'AminetMirrors')

    $DownloadLocationFolder = Join-PathMulti $Script:Settings.TempFolder "StartupFiles" -UseFullPath -ExtendedPrefix
   
    if (Test-Path -Path $DownloadLocationFolder -pathType Container){
        Remove-Item -Path $DownloadLocationFolder -Force -Recurse -ErrorAction SilentlyContinue
    }

    $null = New-Item -Path $DownloadLocationFolder -ItemType Directory

    $LogPathStandardOutput = Join-PathMulti $Script:Settings.TempFolder "LogStd.txt" -UseFullPath -ExtendedPrefix
    
    $StartupFiles = (Get-InputFileCSV -CSV 'StartupFiles').where({ $_.InstallTime -eq $InstallTime }) | Group-Object -Property PackageName
    
    foreach ($Group in $StartupFiles){
        $PackageName = $Group.Name 
        Write-InformationMessage -Message "Starting check of Package: $PackageName" -NewLineBefore
        $PackageNeedUpdating = $false
        Foreach ($Line in $Group.Group){
            write-informationMessage -Message "Checking file: $($Line.FilestoCheck)"
            $PathtoExtract = join-pathmulti "." $Line.LocationtoInstall -UseFullPath
            $PathtoFiletoCheck = join-pathmulti $PathtoExtract $Line.FilestoCheck
            if (-not (Test-Path $PathtoFiletoCheck)){
                $PackageNeedUpdating = $true
                Write-InformationMessage -Message "$PackageName does not exist! Package will be installed."
                break                
            }
            else {
                $HashtoCheck = (Get-FileHash -Path $PathtoFiletoCheck -Algorithm MD5).hash
                if ($HashtoCheck -ne $Line.FileHash){
                    $PackageNeedUpdating = $true
                    Write-InformationMessage -message "$PackageName is out of date! Package will be reinstalled."
                    break
                }
            }

        }
        if ($PackageNeedUpdating -eq $false){
            write-informationMessage -Message "$PackageName is up-to-date." 
            continue           
        }
        
        write-informationMessage -Message "Downloading required files"
        
        $DownloadLocationFile = join-pathMulti $Script:Settings.TempFolder "StartupFiles" $Line.FileDownloadName -UseFullPath
               
        if ($Line.Source -eq 'Web - Aminet'){
            #Write-host "URL: $($Line.SourceLocation) LocationforDL: $DownloadLocation"
            if (-not (Get-AmigaFileWeb -AminetMirrors $AminetMirrors -URL $Line.SourceLocation -LocationforDL $DownloadLocationFile -turranclient $Script:GUICurrentStatus.HttpClientTurran -httpclient $Script:GUICurrentStatus.HttpClientPowerShell -HashtoCheck $line.hash)){
                Write-ErrorMessage -Message "Error downloading $($Line.PackageName)! Cannot continue!"
                return $false
            }
        }
        elseif ($Line.Source -eq 'Web'){
            #Write-host "URL: $($Line.SourceLocation) LocationforDL: $DownloadLocation"
            if (-not (Get-AmigaFileWeb -URL $Line.SourceLocation -LocationforDL $DownloadLocationFile -BackupURL $Line.SourceLocationBackup -turranclient $Script:GUICurrentStatus.HttpClientTurran -httpclient $Script:GUICurrentStatus.HttpClientPowerShell -HashtoCheck $line.hash)){
                Write-ErrorMessage -Message "Error downloading $($Line.PackageName)! Cannot continue!"
                return $false
            }
        }            
        else {
            Write-ErrorMessage -Message "Unexpected Sourcetype `"$($Line.Source)`"!"
            exit

        }
        
        Write-InformationMessage -Message "Extracting $PackageName"

        $Extension = [System.IO.Path]::GetExtension($Line.FileDownloadName)

        if (Test-Path $PathtoExtract -PathType Container){
            $null = Remove-Item $PathtoExtract -Recurse -Force 
        }
        [System.IO.Directory]::CreateDirectory($PathtoExtract) | Out-Null
        if ($Extension -eq '.zip'){
            [System.IO.Compression.ZipFile]::ExtractToDirectory($DownloadLocationFile, $PathtoExtract)
        }
        elseif ($Extension -eq '.lha'){
            $archive = Get-LhaObject -Path $DownloadLocationFile 
            $archive.ExtractAll($PathtoExtract)
        }
            
    }

    write-informationMessage -Message "All required packages checked and updated where required." -NewLineBefore
    return $true              
    
}