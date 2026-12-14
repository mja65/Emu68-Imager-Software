function Write-Cmdlinetxt {
    param (
        $CmdlineTxt,
        $Source,
        $Destination,
        [Switch]$NoBuptest
        
    )
    
  
    Write-InformationMessage -Message "Preparing Cmdline.txt" 

    if ($NoBuptest){
        $UpdatedCmdlineTxt = Get-CmdlineTXT -CmdlineTXT $Source -NoBuptest                
    }
    else {
        $UpdatedCmdlineTxt = Get-CmdlineTXT -CmdlineTXT $Source
    }
    
    Export-TextFile -PC -DatatoExport $UpdatedConfig -ExportFile "$Destination" -AddLineFeeds

}