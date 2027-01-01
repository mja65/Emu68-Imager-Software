function Get-CopyFilestoDiskCommands {
    param (

    )

    $CopyFilestoDiskCommands = [System.Collections.Generic.List[PSCustomObject]]::New()
    
    $GPTMBRNumber = 0

    # Count every partition, so the number matches the partition on the disk
    foreach ($Partition in (@($Script:GUICurrentStatus.GPTMBRPartitionsandBoundaries)).Partition){
        $GPTMBRNumber ++
        if ($Partition.PartitionSubType -notin @('FAT32','Data','System')){
            continue
        }
        $SourcePath = Join-PathMulti $Script:Settings.InterimAmigaDrives $Partition.VolumeName -UseFullPath
        $DestinationPath = "$($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRNumber"
        $HSTDestinationPath = if ($Script:GUIActions.OutputType -eq "Image") { "`"$DestinationPath`"" } else { $DestinationPath }
        #Write-debug "SourcePath is: $SourcePath DestinationPath is: $DestinationPath"
        Write-InformationMessage -Message "Adding commands for copying file(s) to $($Partition.VolumeName)"
        $CopyFilestoDiskCommands.Add([PSCustomObject]@{
            Command = "fs copy `"$SourcePath\`*`" $HSTDestinationPath --makedir TRUE --recursive TRUE --uaemetadata UaeFsDb --force TRUE"                
            Sequence = 5
        })        
    }
    
    if ($Script:GUIActions.InstallOSFiles -ne $true){
        return $CopyFilestoDiskCommands
    }
        
    $Script:GUICurrentStatus.PathstoRDBPartitions.ForEach({
        $GPTMBRNumber = $_.GPTMBRPartitionNumber
        $RDBDeviceName = $_.DeviceName
        $DestinationPath = "$($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRNumber\rdb\$RDBDeviceName"
        $HSTDestinationPath = if ($Script:GUIActions.OutputType -eq "Image") { "`"$DestinationPath`"" } else { $DestinationPath }
        $DriveName = If ($_.DefaultWorkbenchPartition -eq $true) {"System"} else {$_.VolumeName}
        $SourcePath = Join-PathMulti $Script:Settings.InterimAmigaDrives $DriveName -UseFullPath
        #Write-debug "SourcePath is: $SourcePath DestinationPath is: $DestinationPath"
        Write-InformationMessage -Message "Adding commands for copying file(s) to $RDBDeviceName for Drive $DriveName"
        $CopyFilestoDiskCommands.Add([PSCustomObject]@{
            Command = "fs copy `"$SourcePath\`*`" $HSTDestinationPath --makedir TRUE --recursive TRUE --uaemetadata UaeFsDb --force TRUE"                
            Sequence = 5
        })
            
    })  
 
    return $CopyFilestoDiskCommands
}
