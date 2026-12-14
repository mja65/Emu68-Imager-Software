function Write-WirelessPrefs {
    param (
      
    )
    
    if ((-not [string]::IsNullOrWhiteSpace($Script:GUIActions.WifiPassword)) -and (-not [string]::IsNullOrWhiteSpace($Script:GUIActions.SSID))){
        $WirelessPrefs = (Get-WirelessPrefs -SSID $Script:GUIActions.SSID -WifiPassword $Script:GUIActions.WifiPassword)
        $ExportFileDestination = Join-pathMulti $Script:Settings.InterimAmigaDrives "System" "Prefs" "Env-Archive" "Sys" "wireless.prefs" -UseFullPath -ExtendedPrefix
        Export-TextFile -Amiga -DatatoExport $WirelessPrefs -AddLineFeeds -ExportFile $ExportFileDestination
    }

}


