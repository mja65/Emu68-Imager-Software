function Get-ModifyFilePathScript {
    param (

    $ModifyFilePathScriptDetails
   
    )
    
    # $ModifyFilePathScriptDetails =  @(Get-InputFileCSV -CSV "FileContentsModifyPath")
    # $Script:GUICurrentStatus.SupportingFiles = $Object 
    
    if ($ModifyFilePathScriptDetails.SourceType -eq "Local - Files"){
        $FilePath = Join-PathMulti "AmigaFiles" $ModifyFilePathScriptDetails.SourcePath
        $Drive = if ($ModifyFilePathScriptDetails.RevisedDrive -eq "System") { "SYS:" } else { "$($ModifyFilePathScriptDetails.RevisedDrive):" }
        $RevisedPath = $ModifyFilePathScriptDetails.RevisedPath.replace("\","/").TrimEnd('/\')
        $RevisedFullPath = if ([string]::IsNullOrWhiteSpace($RevisedPath)) { $Drive } else { "$Drive$RevisedPath" }        
        $File = $Script:GUICurrentStatus.SupportingFiles.GetEntry($FilePath)
        $UncompressedFileBytes = $File.GetBytes() 
        $ExistingScript = ([System.Text.Encoding]::UTF8.GetString($UncompressedFileBytes)).split("`n")  
        $NewScript = foreach ($line in $ExistingScript) {$line.replace("[PATH]", "$RevisedFullPath/") }
    }
    else {
        Write-ErrorMessage "Not built!"
        Exit
    }

    return $NewScript

}