function Get-InputFileCSV {
    param($CSV)

    # $CSV = "OSFilestoInstall"
   
    $Target = $Script:InputCSVs.$CSV
    $HeaderArr = $Target.Headers

    If ($CSV -eq "OSFilestoInstall"){
        $HeaderArr += @('FullPath','InstallMedia','ArchiveinArchiveName','ArchiveinArchivePassword')
    }

    $RowCount = $Target.Rows.Count

    $Results = [System.Collections.Generic.List[PSCustomObject]]::new($RowCount)
     
    $PackagePaths = @{}

    If ($CSV -in @("FolderstoAdd","PackagestoInstall","InfoFiles")){
        $Script:GUIActions.AvailablePackages.DefaultView.Where({
            $_.UserDefinableInstallPath -eq $true -and 
            ($_.PackageUserDrive -ne $_.PackageDefaultDrive -or $_.PackageUserPath -ne $_.PackageDefaultPath)
        }) | ForEach-Object {
            $PackagePaths[$_.PackageName] = @{
                PackageDefaultPath = $_.PackageDefaultPath
                PackageDefaultDrive= $_.PackageDefaultDrive
                PackageUserDrive   = $_.PackageUserDrive
                PackageUserPath    = $_.PackageUserPath
            }
        }
    }
    elseif ($CSV -in @("FileContentsModifyPath")){
        $Script:GUIActions.AvailablePackages.DefaultView | ForEach-Object {
            $PackagePaths[$_.PackageName] = @{
                PackageDefaultPath = $_.PackageDefaultPath
                PackageDefaultDrive= $_.PackageDefaultDrive
                PackageUserDrive   = $_.PackageUserDrive
                PackageUserPath    = $_.PackageUserPath
            }
        }
    }

    $IndexMinimumInstallerVersion = $HeaderArr.IndexOf("MinimumInstallerVersion")
    $IndexSourceLocation = $HeaderArr.IndexOf("SourceLocation")
    $IndexInstallerVersionLessThan = $HeaderArr.IndexOf("InstallerVersionLessThan")
    $IndexEmu68VersionType = if ($CSV -in @("Emu68Versions", "PoseidonVersions", "NetworkStackVersions", "MUIVersions", "DiskTypes","USBStackVersions", "GENETVersions")) { -1 } else { $HeaderArr.IndexOf("Emu68VersionType") }
    $IndexLanguage = if ($CSV -in @("OSLanguages")) { -1 } else { $HeaderArr.IndexOf("Language") }
    $IndexInclude = $HeaderArr.IndexOf("Include")
    $IndexKickstartVersion = $HeaderArr.IndexOf("KickstartVersion")
    $IndexIconSet = $HeaderArr.IndexOf("IconSet")
    $IndexDrivetoInstall = $HeaderArr.IndexOf("DrivetoInstall")
    $IndexLocationtoInstall = $HeaderArr.IndexOf("LocationtoInstall")
    $IndexDestinationPath = $HeaderArr.IndexOf("DestinationPath")
    $IndexPathtoCheck = if ($CSV -eq "FolderstoAdd") { $IndexLocationtoInstall } else { $IndexDestinationPath } # FolderstoAdd has no DestinationPath
    $IndexRevisedPath = $HeaderArr.IndexOf("RevisedPath")
    $IndexRevisedDrive = $HeaderArr.IndexOf("RevisedDrive")
    $IndexPackage = $HeaderArr.IndexOf("PackageName")
    $IndexIconsDefaultInstall = $HeaderArr.IndexOf("IconsDefaultInstall")

    $IndexesToSkip = @(
        $IndexMinimumEmu68Version
        $IndexLanguage 
        $IndexMinimumInstallerVersion
        $IndexInstallerVersionLessThan
        $IndexEmu68VersionLessThan
        $IndexInclude
        $IndexEmu68VersionType
        $IndexMUIVersion
        if ($CSV -ne "IconSets") { $IndexIconSet }    
        if ($CSV -ne "OSVersionstoInstall" -and $CSV -ne "ROMHashes") { $IndexKickstartVersion }
    ) | Where-Object { $_ -ne -1 } # Strip out columns that don't exist in this CSV

    $IndexesToKeep = [System.Collections.Generic.List[int]]::new($HeaderArr.Count)
    for ($i = 0; $i -lt $HeaderArr.Count; $i++) {
        if ($i -notin $IndexesToSkip) {
            $IndexesToKeep.Add($i)
        }
    }

    :rowloop foreach ($RowData in $Target.Rows) {    
        if ($IndexInclude -ne -1) {
            if ($RowData[$IndexInclude] -ne "TRUE"){ 
                # Write-Host "Include is FALSE"
                continue 
            }
        }
        if ($IndexMinimumInstallerVersion -ne -1) {
            if ($Script:Settings.Version -lt [System.Version]$RowData[$IndexMinimumInstallerVersion]){                 
                # Write-host "IndexMinimum"
                continue 
            }
        }
        if ($IndexInstallerVersionLessThan -ne -1) {
            if ($Script:Settings.Version -ge [System.Version]$RowData[$IndexInstallerVersionLessThan]){                 
                # Write-host "IndexMaximum"
                continue 
            }
                
        }
        if ($IndexEmu68VersionType -ne -1) {
            if ((-not [string]::IsNullOrWhiteSpace($RowData[$IndexEmu68VersionType])) -and ($Script:GUIActions.Emu68VersionType -notin ($RowData[$IndexEmu68VersionType] -split ','))) { continue }            
        }
        if ($IndexLanguage -ne -1) {
            if ((-not [string]::IsNullOrWhiteSpace($RowData[$IndexLanguage ])) -and ($RowData[$IndexLanguage] -notin  $Script:GUIActions.Languages)) { continue }
        }

        $RowDatatoUse = $RowData.Clone()
        
        If ($CSV -in @("FolderstoAdd","PackagestoInstall","FileContentsModifyPath","InfoFiles")){
            $PackageName = $RowDatatoUse[$IndexPackage]
            If ($PackagePaths.ContainsKey($PackageName)) {
                $RevisedPackagePaths = $PackagePaths[$PackageName]
                If ($CSV -eq "FileContentsModifyPath"){
                    $RowDatatoUse[$IndexRevisedDrive] = $RevisedPackagePaths.PackageUserDrive
                    $RowDatatoUse[$IndexRevisedPath] = $RevisedPackagePaths.PackageUserPath          
                }
                else {
                    #Write-host "$($RevisedPackagePaths.PackageDefaultPath) $($RowDatatoUse[$IndexDestinationPath])"
                    if  (($RowDatatoUse[$IndexPathtoCheck]).IndexOf($RevisedPackagePaths.PackageDefaultPath) -ge 0) {
                        #Write-Host "Wibble"
                        if ($RevisedPackagePaths.PackageUserPath -ne $RevisedPackagePaths.PackageDefaultPath){
                            If ($CSV -eq "FolderstoAdd"){
                                $RowDatatoUse[$IndexLocationtoInstall] = ($RowDatatoUse[$IndexLocationtoInstall]).replace($RevisedPackagePaths.PackageDefaultPath,$RevisedPackagePaths.PackageUserPath)
                            }
                            elseif ($CSV -eq "PackagestoInstall"){
                                $RowDatatoUse[$IndexDestinationPath] = ($RowDatatoUse[$IndexDestinationPath]).replace($RevisedPackagePaths.PackageDefaultPath,$RevisedPackagePaths.PackageUserPath)
                                  
                            }
                            elseif ($CSV -eq "InfoFiles"){
                                $RowDatatoUse[$IndexDestinationPath] = ($RowDatatoUse[$IndexDestinationPath]).replace($RevisedPackagePaths.PackageDefaultPath,$RevisedPackagePaths.PackageUserPath)
                            }
                        }
                        if ($RevisedPackagePaths.PackageUserDrive -ne $RevisedPackagePaths.PackageDefaultDrive){
                            $RowDatatoUse[$IndexDrivetoInstall] = $RevisedPackagePaths.PackageUserDrive                    
                        }
                    }
                }
            }
        }
        if ($CSV -ne "OSVersionstoInstall" -and $CSV -ne "ROMHashes" -and $CSV -notin @("Emu68Versions", "PoseidonVersions", "NetworkStackVersions", "MUIVersions") -and $IndexKickstartVersion -ne -1) {
            if ($Script:GUIActions.KickstartVersiontoUse -notin $RowDatatoUse[$IndexKickstartVersion].Split(',').Trim()){ continue }
        }
        if ($CSV -ne "IconSets" -and $IndexIconSet -ne -1) {
            $IconSetFound = $RowDatatoUse[$IndexIconSet]
            if ($IconSetFound -ne "" -and $IconSetFound -ne "Any" -and $IconSetFound -ne $Script:GUIActions.SelectedIconSet){ continue }
        }
        If ($CSV -eq "OSFilestoInstall"){
            $SourceLocationtoUse = $RowDatatoUse[$IndexSourceLocation]
            $MediaInformation = $Script:GUICurrentStatus.InstallMediaLookup[$SourceLocationtoUse]
            $RowDatatoUse += @(
                $MediaInformation.FullPath,
                $MediaInformation.InstallMedia,                
                $MediaInformation.ArchiveinArchiveName,
                $MediaInformation.ArchiveinArchivePassword
            )
        }     
        $RowHash = [System.Collections.Specialized.OrderedDictionary]::new($IndexesToKeep.Count)
        
        foreach ($i in $IndexesToKeep) {       
            if ($CSV -eq 'IconSets' -and $i -eq $IndexIconsDefaultInstall){
                $RowHash[$HeaderArr[$i]] = [bool]::Parse($RowDatatoUse[$i])
            }
            else {
                $RowHash[$HeaderArr[$i]] = $RowDatatoUse[$i]
            }       
        }

        [void]$Results.Add([PSCustomObject]$RowHash)
    }

    return $Results
}

