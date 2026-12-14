function Initialize-GPTMBRDisk {
    param (
    
    )

    $GPTMBRDisk = [System.Collections.Generic.List[PSCustomObject]]::New()

    $HSTOutputPath = if ($Script:GUIActions.OutputType -eq "Image") { "`"$($Script:GUIActions.OutputPath)`""} else { $Script:GUIActions.OutputPath }
    $MessagetoWrite = if ($Script:GUIActions.OutputType -eq "Image") { "Adding command to initialise disk for disk image file at path: $($Script:GUIActions.OutputPath)"} else {"Adding command to initialise disk for disk at path: $($Script:GUIActions.OutputPath)"}
   
    Write-InformationMessage -Message $MessagetoWrite 
   
    $GPTMBRDisk.Add([PSCustomObject]@{
        Command = "$($($Script:GUIActions.Disktype).ToLowerInvariant()) init $HSTOutputPath"    
    }) 

    return $GPTMBRDisk

}
