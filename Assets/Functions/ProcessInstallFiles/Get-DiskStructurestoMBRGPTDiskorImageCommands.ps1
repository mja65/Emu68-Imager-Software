function Get-DiskStructurestoGPTMBRDiskorImageCommands {
    param (
        
    )

    $DiskStructures = [System.Collections.Generic.List[PSCustomObject]]::New()

    $HSTOutputPath = if ($Script:GUIActions.OutputType -eq "Image") { "`"$($Script:GUIActions.OutputPath)`""} else { $Script:GUIActions.OutputPath }
   
    if ($Script:GUIActions.DiskType -eq 'MBR' -or $Script:GUIActions.DiskType -eq 'GPT'){
        $GPTMBRPartitionstoAddtoDisk = @($Script:GUICurrentStatus.GPTMBRPartitionsandBoundaries)
        if (-not ($Script:GUICurrentStatus.AmigaPartitionsandBoundaries)){
            $Script:GUICurrentStatus.AmigaPartitionsandBoundaries = @(Get-AllGUIPartitionBoundaries -Amiga)
        }      
        $RDBPartitionstoAddtoDisk = @($Script:GUICurrentStatus.AmigaPartitionsandBoundaries)
    }
    elseif ($Script:GUIActions.DiskType -eq 'RDB'){
        Write-ErrorMessage -Message "Error in Coding - WPF_Window_Button_Run !"
        $WPF_MainWindow.Close()
        exit
    }
        
    $GPTMBRPartitionCounter = 1
   
    $StartingSector = ((Get-InputFileCSV -CSV "DiskTypes").where({ $Script:GUIActions.DiskType -eq $_.DiskType })).FirstPartitionStartSector
    $PartitionTypeDetails = (Get-InputFileCSV -CSV "PartitionTypes").where({ $Script:GUIActions.DiskType -eq $_.DiskType })

    foreach ($GPTMBRPartition in $GPTMBRPartitionstoAddtoDisk) {
        if ($GPTMBRPartition.Partition.PartitionSubType -eq 'System'){
            $PartitionTypetoUse = ($PartitionTypeDetails.where({ $_.PartitionType -eq 'Emu68BOOT' })).PartitionCode
        }
        else {
            $PartitionTypetoUse = ($PartitionTypeDetails.where({ $GPTMBRPartition.Partition.PartitionSubType -eq $_.PartitionCodeEmu68Imager })).PartitionCode
        }
        # For GPT, HST Imager also needs a partition name to add a partition and a file system to format one
        $GPTPartitionName = $null
        $GPTFormatType = $null
        if ($Script:GUIActions.DiskType -eq 'GPT'){
            $NametoUse = if ($GPTMBRPartition.Partition.VolumeName) { $GPTMBRPartition.Partition.VolumeName } else { $GPTMBRPartition.Partition.PartitionSubType }
            $GPTPartitionName = "`"$NametoUse`" "
            $GPTFormatType = "Fat32 "
        }
        Write-InformationMessage -Message "Adding command to create $($Script:GUIActions.DiskType) partition #$GPTMBRPartitionCounter of type $PartitionTypetoUse"

        $GPTMBRPartitionStartSector = $GPTMBRPartition.Partition.StartingPositionSector + $StartingSector
     
        $DiskStructures.Add([PSCustomObject]@{
            Command = "$($($Script:GUIActions.Disktype).ToLowerInvariant()) part add $HSTOutputPath $PartitionTypetoUse $GPTPartitionName$([int64]($GPTMBRPartition.Partition.partitionsizebytes)) --start-sector $([int64]$GPTMBRPartitionStartSector)"
        })  
        if ($GPTMBRPartition.Partition.PartitionSubType -in @('FAT32','Data','System') ){
            Write-InformationMessage -Message "Adding command to format partition for partition #$GPTMBRPartitionCounter"
            $DiskStructures.Add([PSCustomObject]@{
                Command = "$($($Script:GUIActions.Disktype).ToLowerInvariant()) part format $HSTOutputPath $GPTMBRPartitionCounter $GPTFormatType$($GPTMBRPartition.Partition.VolumeName)"  
            })  
        }
        $GPTMBRPartitionCounter ++
    }
    
    $HashTableforFileSystemPath = Get-AvailableAmigaFileSystems -FilesystemsbyDosTypesFLAG | Group-Object DosType -AsHashTable

    $FileSystemstoAdd = foreach ($RDBPartition in $RDBPartitionstoAddtoDisk){
        $FileSystemDetails = $HashTableforFileSystemPath[$RDBPartition.Partition.DosType]
        $FileSystemPath = $FileSystemDetails.FileSystemPath
        $FileSystemName = split-path -Path $FileSystemPath -Leaf
        [PSCustomObject]@{
            GPTMBRPartition = $RDBPartition.Partitionname.Substring(0,($RDBPartition.Partitionname.IndexOf('_AmigaDisk_Partition_')))
            DosType = $RDBPartition.Partition.DosType
            FileSystemPath = $FileSystemPath
            FileSystemName = $FileSystemName
        }        

    }

    $FileSystemstoAdd = $FileSystemstoAdd | Select-Object 'GPTMBRPartition','DosType','FileSystemPath','FileSystemName'  -Unique
 
    $Script:GUICurrentStatus.PathstoRDBPartitions = [System.Collections.Generic.List[PSCustomObject]]::New()
   
    $GPTMBRPartitionCounter = 1
  
    Write-InformationMessage -Message "Preparing commands for Amiga disks on $($Script:GUIActions.DiskType) Partitions" -NewLineBefore
   
    foreach ($GPTMBRPartition in $GPTMBRPartitionstoAddtoDisk) {
        if ($GPTMBRPartition.Partition.PartitionSubType -in @('FAT32','Data','System')){
            Write-InformationMessage -Message "No Amiga disk for partition. Skipping $($Script:GUIActions.Disktype) partition #$GPTMBRPartitionCounter"
        }       
        elseif ($GPTMBRPartition.Partition.PartitionSubType -in @('ID76','Amiga')){
            $RDBPartitionCounter = 1       
            Write-InformationMessage -Message "Preparing commands to set up Amiga Disk for $($Script:GUIActions.Disktype) partition #$GPTMBRPartitionCounter"
            If ($Script:GUIActions.OutputType -eq "Image"){
                $DiskStructures.Add([PSCustomObject]@{
                    Command = "rdb init `"$($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRPartitionCounter`""
                }) 
            }
            else {
                $DiskStructures.Add([PSCustomObject]@{
                    Command = "rdb init $($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRPartitionCounter"
                })                  
            }
            foreach ($FileSystem in $FileSystemstoAdd){
                if ($FileSystem.GPTMBRPartition -eq $GPTMBRPartition.PartitionName){
                    $DosTypetoUse = $FileSystem.DosType.Replace("\","")
                    Write-InformationMessage -Message "Adding filesystem `"$($FileSystem.FileSystemName)`" to Disk"
                    If ($Script:GUIActions.OutputType -eq "Image"){
                        $DiskStructures.Add([PSCustomObject]@{
                            Command = "rdb filesystem add `"$($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRPartitionCounter`" `"$($FileSystem.FileSystemPath)`" $DosTypetoUse"    
                        })            
                    }
                    else{
                        $DiskStructures.Add([PSCustomObject]@{
                            Command = "rdb filesystem add $($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRPartitionCounter `"$($FileSystem.FileSystemPath)`" $DosTypetoUse"       
                        })            
                    }                    
                }               
            }
            foreach ($RDBPartition in $RDBPartitionstoAddtoDisk) {
                if (($RDBPartition.PartitionName -split '_AmigaDisk_')[0] -eq $GPTMBRPartition.PartitionName){
                    write-informationMessage -Message "Preparing commands for Device: `"$($RDBPartition.Partition.DeviceName)`"" -NewLineBefore
                    $Script:GUICurrentStatus.PathstoRDBPartitions  += [PSCustomObject]@{
                        GPTMBRPartitionNumber = $GPTMBRPartitionCounter
                        RDBPartitionNumber = $RDBPartitionCounter
                        DeviceName = $($RDBPartition.Partition.DeviceName)
                        VolumeName = $($RDBPartition.Partition.VolumeName)
                        DefaultWorkbenchPartition = $($RDBPartition.Partition.DefaultAmigaWorkbenchPartition)
                    }               
                    $DosTypetoUse = $RDBPartition.Partition.DosType.replace('\','')
                    $MasktoUse = $RDBPartition.Partition.mask
                    $MaxTransfertoUse = $RDBPartition.Partition.MaxTransfer 
                    $BufferstoUse = $RDBPartition.Partition.Buffers
                    if ($RDBPartition.Partition.NoMount -eq 'True'){
                        $NoMountflagtouse = "--no-mount True " #Need space in case some partitions don't have flag
                    }
                    else {
                        $NoMountflagtouse = "--no-mount False " 
                    }
                    if ($RDBPartition.Partition.Bootable -eq 'True'){
                        $bootableflagtouse = "--bootable True " #Need space in case some partitions don't have flag
                    }
                    else {
                        $bootableflagtouse = "--bootable False "
                    }
                    $BootPrioritytouse = $RDBPartition.Partition.Priority
                    Write-InformationMessage -Message "Adding command to create partition for Device: $($RDBPartition.Partition.DeviceName) of size(bytes): $($RDBPartition.Partition.PartitionSizeBytes)"
                    Write-InformationMessage -Message "Adding command to format Device: `"$($RDBPartition.Partition.DeviceName)`" with volume name: `"$($RDBPartition.Partition.VolumeName)`""
                    If ($Script:GUIActions.OutputType -eq "Image"){
                        $DiskStructures.Add([PSCustomObject]@{
                            Command = "rdb part add `"$($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRPartitionCounter`" $($RDBPartition.Partition.DeviceName) $DosTypetoUse $($RDBPartition.Partition.PartitionSizeBytes) --buffers $bufferstouse --max-transfer $maxtransfertouse --mask $masktouse $nomountflagtouse$bootableflagtouse--boot-priority $BootPrioritytouse"   
                        })
                        $DiskStructures.Add([PSCustomObject]@{
                            Command = "rdb part format `"$($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRPartitionCounter`" $RDBPartitionCounter $($RDBPartition.Partition.VolumeName)"
                        })
                    }
                    else {
                        $DiskStructures.Add([PSCustomObject]@{
                            Command = "rdb part add $($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRPartitionCounter $($RDBPartition.Partition.DeviceName) $DosTypetoUse $($RDBPartition.Partition.PartitionSizeBytes) --buffers $bufferstouse --max-transfer $maxtransfertouse --mask $masktouse $nomountflagtouse$bootableflagtouse--boot-priority $BootPrioritytouse"
                        })
                        $DiskStructures.Add([PSCustomObject]@{
                            Command = "rdb part format $($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRPartitionCounter $RDBPartitionCounter $($RDBPartition.Partition.VolumeName)"
                        })                            
                    }
                    If ($RDBPartition.Partition.ImportedFilesPath){
                        if (test-path ($RDBPartition.Partition.ImportedFilesPath)){                                
                            Write-InformationMessage -Message "Adding command to import files from $($RDBPartition.Partition.ImportedFilesPath) to RDB Partition $($RDBPartition.Partition.DeviceName)"
                            If ($Script:GUIActions.OutputType -eq "Image"){
                                $DiskStructures.Add([PSCustomObject]@{
                                    Command = "fs mkdir `"$($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRPartitionCounter\rdb\$($RDBPartition.Partition.DeviceName)\ImportedFiles`""                                       
                                })  
                                $DiskStructures.Add([PSCustomObject]@{
                                    Command = "fs copy `"$($RDBPartition.Partition.ImportedFilesPath)\`*`" `"$($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRPartitionCounter\rdb\$($RDBPartition.Partition.DeviceName)\ImportedFiles`" --makedir --recursive TRUE --force TRUE" 
                                })  
                            }
                            else {
                                $DiskStructures.Add([PSCustomObject]@{
                                    Command = "fs mkdir $($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRPartitionCounter\rdb\$($RDBPartition.Partition.DeviceName)\ImportedFiles"                                      
                                })  
                                $DiskStructures.Add([PSCustomObject]@{
                                    Command = "fs copy `"$($RDBPartition.Partition.ImportedFilesPath)\`*`" $($Script:GUIActions.OutputPath)\$($($Script:GUIActions.Disktype).ToLowerInvariant())\$GPTMBRPartitionCounter\rdb\$($RDBPartition.Partition.DeviceName)\ImportedFiles --makedir --recursive TRUE --force TRUE"
                                })                                      
                            }
                        }
                        else {
                            Write-ErrorMessage -Message "Path for imported files no longer exists! Cannot import files"
                        }
                    }
                    else {
                        Write-InformationMessage -Message "No imported files for device so no import commands added"                            
                    }                           
                    $RDBPartitionCounter++   
                }   
            }
        }  
        $GPTMBRPartitionCounter ++
    }    
    
    return $DiskStructures
            
}