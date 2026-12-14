    function Write-KickstartRoms { 
        param (
           
        )
        
        $RomstoCopy = $Script:GUIActions.FoundKickstarttoUse.where({$_.Status -eq "Found"})
        $MainKickstart = $RomstoCopy.where({ -not ([string]::IsNullOrWhiteSpace($_.KickstartVersion)) })
        
        If ($Script:GUIActions.CreateCustomKickstart -eq $true){
            $OutputFile = "$([System.IO.Path]::GetFileNameWithoutExtension($MainKickstart.Fat32Name))_custom2mbROM.rom"    
            $Script:GUICurrentStatus.CustomKickstartROMPath = if ($Script:GUIActions.CreateCustomKickstart -eq $true) { Join-PathMulti $Script:Settings.InterimAmigaDrives "Emu68Boot" $OutputFile -UseFullPath -ExtendedPrefix }            
            $Script:Settings.CurrentSubTaskNumber ++
            $Script:Settings.CurrentSubTaskName = "Creating custom Kickstart ROM"
            Write-StartSubTaskMessage
            $CapitolineScript = Get-CustomAmigaKickstartScript -KickstartRom $MainKickstart
            if ((Write-CustomAmigaKickstart -Script $CapitolineScript) -eq $true){ 
                $null = Remove-Item "$($Script:GUICurrentStatus.CustomKickstartROMPath)"
                $null = rename-Item "$($Script:GUICurrentStatus.CustomKickstartROMPath).bin" "$($Script:GUICurrentStatus.CustomKickstartROMPath)"
            }
            else {
                $Script:GUICurrentStatus.CustomKickstartROMPath = $null
            }
        }

        foreach ($ROM in $RomstoCopy){
            $SourcePath = $Rom.KickstartPath
            if ($Rom.KickstartVersion){
                $DestinationPath =  Join-PathMulti $Script:Settings.InterimAmigaDrives "Emu68Boot" $ROM.Fat32Name -UseFullPath -ExtendedPrefix  
                $DestinationFolder = [System.IO.Path]::GetDirectoryName($DestinationPath)
                # Write-debug $DestinationFolder 
                Add-InstallDirectory -Folder $DestinationFolder       
                Copy-FileEmu68Imager -SourcePath $SourcePath -DestinationPath $DestinationPath -OriginalLinetoProcess $ROM
           
            }
            if (($Script:GUIActions.InstallOSFiles -eq $true) -and (-not [string]::IsNullOrWhiteSpace($ROM.WHDLoadName))){
                $DestinationPath = Join-PathMulti $Script:Settings.InterimAmigaDrives "System" "Devs" "Kickstarts" $Rom.WhdLoadName -UseFullPath -ExtendedPrefix  
                $DestinationFolder = [System.IO.Path]::GetDirectoryName($DestinationPath)
                Add-InstallDirectory -Folder $DestinationFolder 
                #Write-host "SourcePath is: $SourcePath DestinationPath is: $DestinationPath"
                Copy-FileEmu68Imager -SourcePath $SourcePath -DestinationPath $DestinationPath -OriginalLinetoProcess $ROM                 
           }
        }    

    }
    