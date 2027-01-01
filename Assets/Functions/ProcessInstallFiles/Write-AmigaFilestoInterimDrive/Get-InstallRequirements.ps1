function Get-InstallRequirements {
    param (
  
    )
    
    $Script:GUICurrentStatus.AmigaGithubReleases = Get-AmigaGithubReleases

    if ($Script:GUIActions.InstallOSFiles -eq $true) {
               
        $SourceLocationHash = @{}
    
        (Get-InputFileCSV -CSV 'OSSources') | Group-Object SourceLocation | ForEach-Object {
            $_.Group | 
                Sort-Object { if ([string]::IsNullOrWhiteSpace($_.ArchiveinArchiveName)) { 1 } else { 0 } } | 
                Select-Object -First 1
        } | Select-Object SourceLocation, ArchiveinArchiveName, ArchiveinArchivePassword | ForEach-Object {
            $SourceLocationHash[$_.SourceLocation] = $_
        }
            
        $Script:GUICurrentStatus.InstallMediaLookup = @{}
    
        $Script:GUIActions.FoundInstallMediatoUse | ForEach-Object {
            $key = $_.ADF_Name 
            $SourceLocationMatch = $SourceLocationHash[$key]
            $Script:GUICurrentStatus.InstallMediaLookup[$key] = [PSCustomObject]@{
                InstallMedia             = $_.InstallMedia
                FileName                 = [System.IO.Path]::GetFileNameWithoutExtension($_.Path)
                FullPath                 = $_.Path
                ArchiveinArchiveName     = if ($SourceLocationMatch) { $SourceLocationMatch.ArchiveinArchiveName } else { $null }
                ArchiveinArchivePassword = if ($SourceLocationMatch) { $SourceLocationMatch.ArchiveinArchivePassword } else { $null }
            }
        }

        $Script:GUICurrentStatus.ListofOSFilestoInstall = Get-InputFileCSV -CSV "OSFilestoInstall" | Sort-Object -Property SourceLocation
        
        $ValidPackages = Get-PackagestoInstall 
    }
    else {
        $ValidPackages = Get-PackagestoInstall  -Emu68Only        
    } 
    
    $Script:GUICurrentStatus.ListofPackagestoDownload = Get-PackageDownloadList -ValidPackages $ValidPackages

    $Script:GUICurrentStatus.ListofPackagesLocal = @(Get-PackageLocalList -ValidPackages $ValidPackages)
 
    $LocalFileLookup = @{}

    foreach ($item in $Script:GUICurrentStatus.ListofPackagesLocal) {
        if ($item -and $item.PackageName) {
            $LocalFileLookup[$item.PackageName] = [PSCustomObject]@{
                SourceLocation = $item.SourceLocation
                SourceType = $item.SourceType
            }
        }
    }

    $SourceTypesLocal = @('UserFiles - Local - Files','UserFiles - Local - Archive','Local - Archive')

    $groupedPackages = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[psobject]]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $pathCache = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::OrdinalIgnoreCase)

    foreach ($row in (Get-InputFileCSV -CSV "PackagestoInstall")) {
        $package = $ValidPackages[$row.PackageName]
        if (-not $package -or -not $package.PackageSelected) { continue }
        $localLookup = $LocalFileLookup[$row.PackageName]
        if ($localLookup -and $row.SourceType -in $SourceTypesLocal -and -not [string]::IsNullOrWhiteSpace($localLookup.SourceLocation)) {
            $sourceLocation = $localLookup.SourceLocation
        }
        else {
            $resolvedWebPath = $null
            if (-not $pathCache.TryGetValue($row.SourceLocation, [ref]$resolvedWebPath)) {
                $resolvedWebPath = Join-PathMulti $Script:Settings.WebPackagesDownloadLocation $row.SourceLocation -UseFullPath -ExtendedPrefix
                $pathCache[$row.SourceLocation] = $resolvedWebPath
            }
            $sourceLocation = $resolvedWebPath
        }
        $targetList = $null
        if (-not $groupedPackages.TryGetValue($sourceLocation, [ref]$targetList)) {
            $targetList = [System.Collections.Generic.List[psobject]]::new()
            $groupedPackages[$sourceLocation] = $targetList
        }
        $targetList.Add($row)
    }

    $Script:GUICurrentStatus.ListofPackageFilestoInstall = $groupedPackages

    if ($Script:GUIActions.InstallOSFiles -eq $true) {

        $Script:GUICurrentStatus.ListofScriptstoChange = (Get-InputFileCSV -CSV "ScriptModify").where({ $ValidPackages[$_.PackageName].PackageSelected }) | Sort-Object -Property InstallOrder
    
        $Script:GUICurrentStatus.ListofScriptstoModifyFilePath =  @(Get-InputFileCSV -CSV "FileContentsModifyPath").where({ $ValidPackages[$_.PackageName].PackageSelected })
      
        $Script:GUICurrentStatus.FolderstoAdd = @(
            (Get-InputFileCSV -CSV "FolderstoAdd").where({ 
                $ValidPackages[$_.PackageName].PackageSelected
            })
            Get-NewInstallPathFolders
        ) | Select-Object DrivetoInstall, LocationtoInstall, CreateInfoFile -Unique
    
        $Script:GUICurrentStatus.ListofInfoFilestoChange = @(Get-InputFileCSV 'InfoFiles').Where({ $ValidPackages[$_.PackageName].PackageSelected })
    
    }

}