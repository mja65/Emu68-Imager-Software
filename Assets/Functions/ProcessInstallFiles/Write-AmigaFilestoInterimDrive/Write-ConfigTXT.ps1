function Write-ConfigTXT {
    param (

    $ConfigTxt,
    $Destination,
    [Switch]$NoBuptest
    )
     
    Write-InformationMessage -Message "Preparing Config.txt" 

    $Fat32RomPath = $Script:GUIActions.FoundKickstarttoUse.Where({$_.KickstartVersion}).Fat32Name
    if ($NoBuptest){
        $UpdatedConfig = Get-ConfigTXT -ConfigTXT $ConfigTxt -NoBuptest -KickstartRomPath $Fat32RomPath -CustomKickstartRomPath $Script:GUICurrentStatus.CustomKickstartROMPath

    }
    else {
        $UpdatedConfig = Get-ConfigTXT -ConfigTXT $ConfigTxt -KickstartRomPath $Fat32RomPath -CustomKickstartRomPath $Script:GUICurrentStatus.CustomKickstartROMPath
    }
    
    Export-TextFile -PC -DatatoExport $UpdatedConfig -ExportFile "$Destination" -AddLineFeeds

    return

}
