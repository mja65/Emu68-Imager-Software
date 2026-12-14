function Write-FoldersandIcons {
    param (
  
   )
   
   $ScreenModeDetails = $Script:GUIActions.AvailableScreenModesWB.where({ $Script:GUIActions.ScreenModetoUseWB -eq $_.FriendlyName })
   $Height = $ScreenModeDetails.Height

   $IconFileDetails = (Get-InputFileCSV -CSV 'DiskIcons')
   $PartitionTypes = (Get-InputFileCSV -CSV 'PartitionTypes')
   
   if (-not ($Script:GUICurrentStatus.AmigaPartitionsandBoundaries)){
       $Script:GUICurrentStatus.AmigaPartitionsandBoundaries = @(Get-AllGUIPartitionBoundaries -Amiga)
    }      

    $IconTasks = [System.Collections.Generic.List[PSCustomObject]]::new()
    $RDBPartitions = @($Script:GUICurrentStatus.AmigaPartitionsandBoundaries).Partition

    foreach ($RDBPartition in ($Script:GUICurrentStatus.AmigaPartitionsandBoundaries)){
        $NewFolderInfoPath = Join-PathMulti $Script:Settings.InterimAmigaDrives $RDBPartition.Partition.VolumeName "ImportedFiles.info" -UseFullPath -ExtendedPrefix 
        if ($RDBPartition.Partition.ImportedFilesPath){
            if (test-path ($RDBPartition.Partition.ImportedFilesPath)){
                $IconTasks.Add([PSCustomObject]@{
                    InfoFileType     = "Drawer"
                    DiskType         = "Amiga"
                    IconType         = "NewFolder" 
                    DestinationPath  = $NewFolderInfoPath
                })
            }
        }
    }                      
       
   $CombinedSystemDataFAT32Partitions = Get-CombinedSystemDataFAT32Partitions -DiskType $Script:GUIActions.DiskType 

   foreach ($Drive in $CombinedSystemDataFAT32Partitions) {
       $IconTasks.Add([PSCustomObject]@{
           InfoFileType     = "Disk"
           DiskType         = $Script:GUIActions.DiskType
           IconType         = ($PartitionTypes.Where({ $_.PartitionCodeEmu68Imager -eq $Drive.PartitionSubType })).PartitionType    
           VolumeName       = $Drive.VolumeName
           DestinationPath  = Join-PathMulti $Script:Settings.InterimAmigaDrives $Drive.VolumeName "disk.info" -UseFullPath -ExtendedPrefix
        })
    }
    foreach ($Drive in $RDBPartitions) {
        $VolumeName = if ($Drive.DefaultAmigaWorkbenchPartition) { "System" } else { $Drive.VolumeName }
        $IconTasks.Add([PSCustomObject]@{
            InfoFileType     = "Disk"
            DiskType         = "Amiga"
            IconType         = if ($Drive.DefaultAmigaWorkbenchPartition) { "System" } else { "Work" }
            VolumeName       = $VolumeName
            DestinationPath  = Join-PathMulti $Script:Settings.InterimAmigaDrives $VolumeName "disk.info" -UseFullPath -ExtendedPrefix
        })
    }
    foreach ($Folder in $Script:GUICurrentStatus.FolderstoAdd){
        $DestinationFolder = Join-PathMulti $Script:Settings.InterimAmigaDrives $Folder.DrivetoInstall $Folder.LocationtoInstall -UseFullPath -ExtendedPrefix
        $DestinationPath = "$($DestinationFolder).info"
        Add-InstallDirectory -Folder $DestinationFolder
        If ($folder.CreateInfoFile -eq $true){
            $IconTasks.Add([PSCustomObject]@{
                InfoFileType     = "Drawer"
                DiskType         = "Amiga"
                IconType         = "NewFolder" 
                DestinationPath  = $DestinationPath
            })
        }
    }
                        
    $CurrentYPosition = $Script:Settings.AmigaDiskIconYPosition
    $CurrentXPosition = $Script:Settings.AmigaDiskIconXPosition

    foreach ($Task in $IconTasks) {
        $IconFileDetail = $IconFileDetails.where({ 
            ($_.DiskType -split '\s*,\s*') -contains $Task.DiskType -and 
            ($_.IconType -split '\s*,\s*') -contains $Task.IconType 
        })
        $Icon = $Script:GUICurrentStatus.AmigaDefaultIcons.where({ $_.SourceLocation -eq $IconFileDetail.IconSource -and $_.SourcePath -eq $IconFileDetail.FilesToInstall  })
        $IconObject = $Icon.IconData 
        $IconObject.IconType = $task.InfoFileType
        if ($task.InfoFileType -eq "Disk"){
            $IconObject.CurrentX = $CurrentXPosition
            $IconObject.CurrentY = $CurrentYPosition            
            $IconObject.DrawerX = $IconFileDetail.DrawerX
            $IconObject.DrawerY = $IconFileDetail.DrawerY
            $IconObject.DWidth = $IconFileDetail.DWidth
            $IconObject.DHeight = $IconFileDetail.DHeight
            Write-InformationMessage -Message "Writing disk icon for drive: $($task.volumename)"
            If (($CurrentYPosition + $Script:Settings.AmigaDiskIconHeight + $Script:Settings.AmigaDiskIconHeight) -gt $Height){
                $CurrentXPosition += $Script:Settings.AmigaDiskIconWidth
                $CurrentYPosition = $Script:Settings.AmigaDiskIconYPosition  
            }
            else {
                $CurrentYPosition += $Script:Settings.AmigaDiskIconHeight
            }
        }
        if ($task.InfoFileType -eq "Drawer"){   
            $StringtoReplace = "\\?\$([System.IO.Path]::GetFullPath($Script:Settings.InterimAmigaDrives))\"      
            $DestinationPathtoReport = $task.DestinationPath.Replace($StringtoReplace,'').replace('.info','')
            Write-InformationMessage -Message "Writing folder icon for folder: $DestinationPathtoReport"

        }
        [AmigaIconKit.AmigaIconEngine]::SaveIcon($IconObject, $Task.DestinationPath)

    }

}
