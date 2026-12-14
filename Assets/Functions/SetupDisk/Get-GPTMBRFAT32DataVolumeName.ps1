function Get-GPTMBRFAT32DataVolumeName {
    param (
        $DiskType,
        $PartitionType
    )
    
    # $DiskType = 'GPT'
    # $PartitionType = 'Data'

    $PartitionDetails = (Get-InputFileCSV -CSV 'PartitionTypes').where({ $_.DiskType -eq $DiskType -and $_.UserCanAdd -eq $true -and $_.PartitionType -eq $PartitionType }) 
    $ExistingPartitions = ($Script:GUICurrentStatus.GPTMBRPartitionsandBoundaries).where({ $_.PartitionType -eq $DiskType -and $_.PartitionSubType -eq $PartitionType })
    
    $Prefix = $PartitionDetails.PartitionName
    $Counter = 1
    
    while ($ExistingPartitions.VolumeName -contains "$Prefix$Counter") {
        $Counter++
    }

    return "$Prefix$Counter"    

}
