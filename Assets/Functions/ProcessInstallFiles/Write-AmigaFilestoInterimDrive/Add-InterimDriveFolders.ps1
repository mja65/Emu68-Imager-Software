 function Add-InterimDriveFolders {
    param (
     
    )
    

    $CombinedSystemDataFAT32Partitions = Get-CombinedSystemDataFAT32Partitions -DiskType $Script:GUIActions.DiskType

    
    $CombinedSystemDataFAT32Partitions.ForEach({
        $PathtoCreate = Join-PathMulti $Script:Settings.InterimAmigaDrives $_.VolumeName -UseFullPath -ExtendedPrefix
        if (test-path $PathtoCreate -PathType Container){
            $null = Remove-Item $PathtoCreate -Recurse -Force
        } 
        Write-InformationMessage "Creating temporary folder for: $($_.VolumeName)"           
        $null = New-Item $PathtoCreate -ItemType Directory
    })
   
    if ($Script:GUIActions.InstallOSFiles -eq $true){
        if (-not ($Script:GUICurrentStatus.AmigaPartitionsandBoundaries)){
            $Script:GUICurrentStatus.AmigaPartitionsandBoundaries = @(Get-AllGUIPartitionBoundaries -Amiga)
        }  
        $RDBPartitions = @($Script:GUICurrentStatus.AmigaPartitionsandBoundaries).Partition
        $RDBPartitions.ForEach({
            $VolumeNametoUse = if ($_.VolumeName -eq "Workbench") {"System"} else { $_.VolumeName }
            $PathtoCreate = Join-PathMulti $Script:Settings.InterimAmigaDrives $VolumeNametoUse -UseFullPath -ExtendedPrefix
            if (test-path $PathtoCreate -PathType Container){
                $null = Remove-Item $PathtoCreate -Recurse -Force
            }   
            Write-InformationMessage "Creating temporary folder for: $VolumeNametoUse"             
            $null = New-Item $PathtoCreate -ItemType Directory
        })       
    } 
    
 }

