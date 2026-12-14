function Get-OSSources {
    param (        
    )
    
    $InstallMediaDescriptions = @{}

    if ($Script:GUICurrentStatus.AvailablePackagesNeedingGeneration -eq "TRUE"){
        Get-SelectablePackages
        $Script:GUICurrentStatus.AvailablePackagesNeedingGeneration = "FALSE"
    }
    elseif ($Script:GUICurrentStatus.AvailablePackagesNeedingGeneration -eq "KeepInstallPaths"){
        Get-SelectablePackages -KeepInstallStatus
        $Script:GUICurrentStatus.AvailablePackagesNeedingGeneration = "FALSE"
    }
      
    Get-InputFileCSV -CSV 'InstallMediaHashes' | Select-Object ADF_Name, FriendlyName -Unique | ForEach-Object {
        $InstallMediaDescriptions[$_.ADF_Name] = $_.FriendlyName
    }
       
    $DiskIcons = (Get-InputFileCSV -CSV 'DiskIcons').where({ "Amiga" -in ($_.DiskType -split '\s*,\s*') -or $Script:GUIActions.DiskType -in ($_.DiskType -split '\s*,\s*')  })

    $IconSources = @(
        Foreach ($Icon in $DiskIcons){
            If ($Icon.IconType -eq "RamDisk") { continue }
            [PSCustomObject]@{ 
                ArchiveinArchiveName     = $null
                ArchiveinArchivePassword = $null                
                SourceLocation           = $Icon.IconSource
                SourceType               = $Icon.InstallMedia
            }
        }
    ) | Select-Object -Property 'PackageName', 'SourceLocation', 'SourceType', 'PackageSelected','ArchiveinArchiveName','ArchiveinArchivePassword' -Unique

        
    $OSSources = (Get-InputFileCSV -CSV 'OSSources') + $IconSources | Select-Object -Property 'PackageName', 'SourceLocation', 'SourceType', 'PackageSelected','ArchiveinArchiveName','ArchiveinArchivePassword' -Unique
   
    $TotalSources = [System.Collections.Generic.List[PSCustomObject]]::new()
    
    Foreach ($Source in $OSSources) {
        $InstallMediaFriendlyName = $InstallMediaDescriptions[$Source.SourceLocation]
        $TotalSources.Add([PSCustomObject]@{
            SourceType     = $Source.SourceType
            SourceLocation = $Source.SourceLocation
            ArchiveinArchiveName = $Source.ArchiveinArchiveName
            ArchiveinArchivePassword = $Source.ArchiveinArchivePassword
            InstallMediaFriendlyName  = $InstallMediaFriendlyName
        })   
    }

    $ListofFieldstoGroup = $TotalSources[0].psobject.Properties.Name | Where-Object { $_ -notin 'PackageName', 'ArchiveinArchiveName', 'ArchiveinArchivePassword'}
        
    $TotalSourcesGrouped = $TotalSources | Group-Object -Property $ListofFieldstoGroup | ForEach-Object {
        $mergedObject = $_.Group[0].psobject.Copy()
        $mergedObject.ArchiveinArchiveName = ($_.Group.ArchiveinArchiveName | Where-Object { $_ }) -join ', '
        $mergedObject.ArchiveinArchivePassword = ($_.Group.ArchiveinArchivePassword | Where-Object { $_ }) -join ', '
        $mergedObject
    }  

    return $TotalSourcesGrouped
   
}