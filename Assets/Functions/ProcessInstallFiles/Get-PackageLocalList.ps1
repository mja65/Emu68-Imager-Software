function Get-PackageLocalList {
    param (
      $ValidPackages
    )
    
    $SourceTypesLocal = @('UserFiles - Local - Files','UserFiles - Local - Archive','Local - Archive')
    
    $CombinedUserFiles = [System.Collections.Generic.List[object]]::new()
    if ($Script:GUICurrentStatus.MiamiUserFiles)    { $CombinedUserFiles.AddRange(@($Script:GUICurrentStatus.MiamiUserFiles)) }
    if ($Script:GUICurrentStatus.RoadshowUserFiles) { $CombinedUserFiles.AddRange(@($Script:GUICurrentStatus.RoadshowUserFiles)) }
    if ($Script:GUICurrentStatus.Picasso96UserFiles) { $CombinedUserFiles.AddRange(@($Script:GUICurrentStatus.Picasso96UserFiles)) }
 
    $UserFileLookup = @{}

    foreach ($item in $CombinedUserFiles) {
        if ($item -and $item.Package) {
            $UserFileLookup[$item.Package] = [PSCustomObject]@{
                SourceLocation = $item.SourceLocation
                SourceType = $item.SourceType
            }
        }
    }

    $PackageSourcesLocal = foreach ($line in (Get-InputFileCSV -CSV 'PackageSources')) {
        if (-not ($ValidPackages[$line.PackageName].PackageSelected -eq $true -and $line.SourceType -in $SourceTypesLocal)){ continue }
        If ($line.SourceType -eq "Local - Archive"){
            $NewSourceLocation = Join-PathMulti $Script:Settings.LocalAmigaPackagesLocation $line.SourceLocation -UseFullPath -ExtendedPrefix      
        }
        elseif ($line.SourceType -in @('UserFiles - Local - Files','Userfiles - Local - Archive')){
            $NewSourceLocation = $UserFileLookup[$line.PackageName].SourceLocation 
        }            
        else {
            Write-ErrorMessage -Message "Unexpected sourcetype: `"$($line.SourceType)`"!"
            exit            
        }
        $line.SourceLocation = $NewSourceLocation
        $line 
    }
    
    return $PackageSourcesLocal 

}