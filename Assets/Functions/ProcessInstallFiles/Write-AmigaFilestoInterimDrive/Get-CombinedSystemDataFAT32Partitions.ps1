    function Get-CombinedSystemDataFAT32Partitions {
        param (
            $DiskType 
        )
        
        If ($DiskType  -eq "MBR"){
            $CombinedSystemDataFAT32Partitions = (@($Script:GUICurrentStatus.GPTMBRPartitionsandBoundaries)).Partition.where({ 
                $_.PartitionType -eq $DiskType -and $_.PartitionSubType -eq 'FAT32' 
            })
        }
        elseif ($DiskType -eq "GPT"){
            $CombinedSystemDataFAT32Partitions = (@($Script:GUICurrentStatus.GPTMBRPartitionsandBoundaries)).Partition.where({ 
                $_.PartitionType -eq $DiskType -and $_.PartitionSubType -eq 'System' 
            }) + (@($Script:GUICurrentStatus.GPTMBRPartitionsandBoundaries)).Partition.where({ 
                $_.PartitionType -eq $DiskType -and $_.PartitionSubType -eq 'Data' 
            })  
        }        
        
        return $CombinedSystemDataFAT32Partitions

    }