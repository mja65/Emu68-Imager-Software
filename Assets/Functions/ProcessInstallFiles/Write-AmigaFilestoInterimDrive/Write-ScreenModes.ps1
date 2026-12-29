function Write-ScreenModes {
    param (
       
    )

    $EnvarcScreenModeChipsetPath = join-pathMulti $Script:Settings.InterimAmigaDrives "System" "Prefs" "Env-Archive" "ScreenModeChipset" -UseFullPath -ExtendedPrefix  
    
    $P96SettingsPath = Join-PathMulti $Script:Settings.InterimAmigaDrives "System" "Devs" "Picasso96Settings" -UseFullPath -ExtendedPrefix
    $ScreenModePrefsFile = join-pathMulti $Script:Settings.InterimAmigaDrives "System" "Prefs" "Env-Archive" "Sys" "ScreenMode.prefs" -UseFullPath -ExtendedPrefix
    $ScreenModePrefsFileUser = "$ScreenModePrefsFile.User"
    $ScreenModePrefsFileUAE = "$ScreenModePrefsFile.UAE"
            
    If ($Script:GUICurrentStatus.Picasso96UserFiles){
        Write-InformationMessage -Message "Creating P96 settings for version 3.x (Full) at: `"Devs:Picasso96Settings`" with shareware version at: `"Devs:Picasso96Settings_P96v2`" "
        $P96Version = "3.x" 
        $Alternate96Version = "2.x"
        $AlternativeP96SettingsPath = "$($P96SettingsPath)_P96v2"         
    }
    else {
        Write-InformationMessage -Message "Creating P96 settings for version 2.x (Shareware) at: `"Devs:Picasso96Settings`" with Full version at: `"Devs:Picasso96Settings_P96v3`" "
        $P96Version = "2.x" 
        $Alternate96Version = "3.x"
        $AlternativeP96SettingsPath = "$($P96SettingsPath)_P96v3"      
    }
    
    if ($Script:GUIActions.SelectedP96Resolutions) {
        $ResolutionstoPopulate = $Script:GUIActions.SelectedP96Resolutions.Value

    }
    else {
        $DefaultP96Resolutions = (Get-InputFileCSV -CSV 'P96Resolutions').where({ $_.Selected -eq "TRUE" })
        $ResolutionstoPopulate = $DefaultP96Resolutions.Value

    }

    $P96Settings = Get-P96Settings -Resolutions $ResolutionstoPopulate -GlobalRefreshRate 60 -BaseDisplayID 0x50001000 -P96Version $P96Version
    $P96AlternateSettings = Get-P96Settings -Resolutions $ResolutionstoPopulate -GlobalRefreshRate 60 -BaseDisplayID 0x50001000 -P96Version $Alternate96Version

    Write-InformationMessage -Message "Exporting P96 Settings files"

    Export-P96Settings -P96Object $P96Settings -Path $P96SettingsPath
    Export-P96Settings -P96Object $P96AlternateSettings -Path $AlternativeP96SettingsPath 

    if ($Script:GUIActions.ScreenModeType -eq "RTG"){        
        Write-InformationMessage -Message "Setting Workbench screenmode to RTG"
        $ScreenModeDetailsRTG = $Script:GUIActions.AvailableScreenModesWB.where({ $Script:GUIActions.ScreenModetoUseWB -eq $_.FriendlyName })
        $ScreenModeDetailsNativeDefault = ($Script:GUIActions.AvailableScreenModesWB).Where({ $_.RTG -eq $false -and $_.Defaultmode -eq $true })  
        
        $Width = [int]$ScreenModeDetailsRTG.Width
        $Height = [int]$ScreenModeDetailsRTG.Height
        foreach ($Resolution in $P96Settings.Resolutions){
            if ($Resolution.Width -eq $Width -and $Resolution.Height -eq $height){
                $ModeIDRTG = "0x{0:X}" -f ([uint32]$Resolution.DisplayIDHex + 0x303)
                break
            }
        }
        if (-not $ModeIDRTG){
            Write-ErrorMessage "RTG Screenmode not found!"
        }
        
        $ModeIDUAE = "0x{0:X}" -f ((($Script:GUIActions.AvailableScreenModesWB).where({ $_.FriendlyName -eq $Script:GUIActions.ScreenModetoUseWB }).UAERTGMode).replace('$',''))
        $ModeIDNativeDefault = "0x{0:X}" -f ($ScreenModeDetailsNativeDefault.ModeID.replace('$',''))
        
        $ScreenModePrefsBytesRTG = Get-ScreenModePrefs -DisplayID $ModeIDRTG -Width $Width -Height $Height -Depth $Script:GUIActions.ScreenModeWBColourDepth 
        $ScreenModePrefsBytesNativeDefault = Get-ScreenModePrefs -DisplayID $ModeIDNativeDefault -Width $ScreenModeDetailsNativeDefault.Width -Height $ScreenModeDetailsNativeDefault.Height -Depth $ScreenModeDetailsNativeDefault.DefaultDepth     
        $ScreenModePrefsBytesUAE = Get-ScreenModePrefs -DisplayID $ModeIDUAE -Width $Width -Height $Height -Depth $Script:GUIActions.ScreenModeWBColourDepth 
        Copy-BytestoFile -Bytes $ScreenModePrefsBytesRTG -DestinationPath $ScreenModePrefsFileUser
        Copy-BytestoFile -Bytes $ScreenModePrefsBytesUAE -DestinationPath $ScreenModePrefsFileUAE
        Copy-BytestoFile -Bytes $ScreenModePrefsBytesNativeDefault -DestinationPath $ScreenModePrefsFile
  
    }

    elseif ($Script:GUIActions.ScreenModeType -eq "Native"){
        Write-InformationMessage -Message "Setting Workbench screenmode to Native"
        $ScreenModeDetailsNative = $Script:GUIActions.AvailableScreenModesWB.where({ $Script:GUIActions.ScreenModetoUseWB -eq $_.FriendlyName })
       
        $ModeIDNative = "0x{0:X}" -f  ($ScreenModeDetailsNative.ModeID).replace('$','')         

        $ScreenModePrefsBytesNative = Get-ScreenModePrefs -DisplayID $ModeIDNative -Width $ScreenModeDetailsNative.Width -Height $ScreenModeDetailsNative.Height -Depth $Script:GUIActions.ScreenModeWBColourDepth 
        Copy-BytestoFile -Bytes $ScreenModePrefsBytesNative -DestinationPath $ScreenModePrefsFileUser
    }
    else {
        Write-ErrorMessage -Message "Unexpected ScreenModeType: `"$($Script:GUIActions.ScreenModeType)`"!"
        exit
    }
              
    $ScreenModeChipset = Confirm-WBScreenModeRequirements

    Export-TextFile -Amiga -ExportFile $EnvarcScreenModeChipsetPath -DatatoExport $ScreenModeChipset 

}    
