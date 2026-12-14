    function Write-IconCleanScript {
        param (
        )
        
        $RDBPartitions = @($Script:GUICurrentStatus.AmigaPartitionsandBoundaries).Partition
        $IconCleanScript = @()
        $DestinationPath = join-pathMulti $Script:Settings.InterimAmigaDrives "System" "S" "OneTimeRunWB" "IconClean" -UseFullPath -ExtendedPrefix  
        
        $RDBPartitions.ForEach({
            $VolumeNametoUse = if ($_.VolumeName -eq "Workbench") {"Sys"} else { $_.VolumeName }
            #$IconCleanScript += "C:iconclean $($VolumeNametoUse): -r sort name RESIZE CENTRE >$($VolumeNametoUse):Log.txt"
            $IconCleanScript += "C:iconclean $($VolumeNametoUse): -r sort name RESIZE CENTRE QUIET" 
        })    
        
        $IconCleanScript += "c:iconpos >NIL: Sys:WBStartup/Disabled.info XPOS=13 YPOS=222 DWIDTH=244 DHEIGHT=235"
        $IconCleanScript += "C:iconclean SYS:WBSstartup/Disabled -r sort name CENTRE QUIET"
        $IconCleanScript += "c:iconpos >NIL: Sys:WBStartup.info XPOS=13 YPOS=222 DWIDTH=244 DHEIGHT=235"
        Export-TextFile -Amiga -ExportFile $DestinationPath -DatatoExport $IconCleanScript -AddLineFeeds  

    }
