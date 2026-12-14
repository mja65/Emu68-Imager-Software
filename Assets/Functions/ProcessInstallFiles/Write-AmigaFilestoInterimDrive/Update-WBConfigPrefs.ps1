function Update-WBConfigPrefs {
    param (    
    )
    
    $Script:GUICurrentStatus.ListofOSFilestoInstall.where({  (Split-Path -path $_.SourcePath -leaf) -eq "wbconfig.prefs" })

    $WBConfigPrefsFile = join-pathMulti $Script:Settings.InterimAmigaDrives "System" "Prefs" "Env-Archive" "Sys" "WBConfig.prefs"
    $WBConfigPrefsFileBackup = "$WBConfigPrefsFile.BAK"
    $null = Copy-Item -Path $WBConfigPrefsFile -Destination $WBConfigPrefsFileBackup 
    
    if ($Script:GUIActions.WorkbenchBackDropEnabled -eq $true) {
        $WBConfigPrefsToWrite = Get-BackdropPrefs -SourcePath $WBConfigPrefsFileBackup -BackdropTRUE 
    } 
    elseif ($Script:GUIActions.WorkbenchBackDropEnabled -eq $false){
        $WBConfigPrefsToWrite = Get-BackdropPrefs -SourcePath $WBConfigPrefsFileBackup -BackdropFALSE
    }
    Copy-BytestoFile -Bytes $WBConfigPrefstoWrite -DestinationPath $WBConfigPrefsFile
}
