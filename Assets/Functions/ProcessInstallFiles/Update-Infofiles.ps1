 function Update-Infofiles {
    param (

    )

    # $InfoFilestoAdjust = @(Get-InputFileCSV 'InfoFiles').where({  $_.PackageName.Trim() -in ($ValidPackages + $ValidOSPackages) }) 

   $InfoFilestoAdjustLookup = $Script:GUICurrentStatus.ListofInfoFilestoChange | ForEach-Object {
       [PSCustomObject]@{
           DestinationPath = Join-PathMulti $Script:Settings.InterimAmigaDrives $_.DrivetoInstall $_.DestinationPath -UseFullPath -ExtendedPrefix                             
           UseCustomInstallPath = $_.UseCustomInstallPath
           ModifyInfoFileType = $_.ModifyInfoFileType
           ModifyInfoFileTooltype = $_.ModifyInfoFileTooltype
           PathtoRevisedToolTypeInfo = $_.PathtoRevisedToolTypeInfo
        }
    } | Group-Object -Property DestinationPath -AsHashTable -AsString

    foreach ($Line in $Script:GUICurrentStatus.AmigaIconstoModify){
        $icon = $Line.icondata
        $InfoFileAdjustmentDetails = $InfoFilestoAdjustLookup[$line.DestinationPath]
        $PathtoRevisedToolType = join-pathMulti "AmigaFiles" $InfoFileAdjustmentDetails.PathtoRevisedToolTypeInfo
        $file = $Script:GUICurrentStatus.SupportingFiles.GetEntry($PathtoRevisedToolType)
        $UncompressedFileBytes = $File.GetBytes()  
        $RevisedToolTypeInformationString = Import-TextFile -ImportFileBytes $UncompressedFileBytes -SystemType "PC"
        $RevisedToolTypes = foreach ($row in $RevisedToolTypeInformationString) {
            if ([string]::IsNullOrWhiteSpace($row)) { continue }
            if ($row -eq "OldValue;NewValue") { continue }
            $Fields = $row.Split(';')
            $OldValue = $Fields[0]
            $NewValue = $Fields[1]
            [PSCustomObject]@{
                OldValue = $OldValue
                NewValue = $NewValue
            }
        }
        if ($InfoFileAdjustmentDetails.ModifyInfoFileType -ne "FALSE"){
            $icon.IconType = $InfoFileAdjustmentDetails.ModifyInfoFileType
        }
        if ($InfoFileAdjustmentDetails.ModifyInfoFileTooltype -eq "Replace"){
            $icon.ToolTypes.Clear()
            foreach ($Tooltype in $RevisedToolTypes){
                $icon.ToolTypes.add($Tooltype.NewValue)
            } 
        }
        elseif ($InfoFileAdjustmentDetails.ModifyInfoFileTooltype -eq "Modify"){
            $HashTableforOldandNewToolTypes = @{} # Clear Hash
            foreach ($ModifiedToolType in $RevisedToolTypes){
                if ($ModifiedToolType.OldValue -ne ""){
                    $HashTableforOldandNewToolTypes.Add($ModifiedToolType.OldValue,$ModifiedToolType.NewValue) 
                }
            }
            for ($i = 0; $i -lt $icon.ToolTypes.Count; $i++) {
                if ($HashTableforOldandNewToolTypes[$icon.ToolTypes[$i]]){
                    $icon.ToolTypes[$i] = $HashTableforOldandNewToolTypes[$icon.ToolTypes[$i]]
                }
            }
                
        }
        if ($Script:GUICurrentStatus.FilesInstalledOnImage.Contains($line.DestinationPath)){
            Write-WarningMessage -Message "$($line.DestinationPath) already exists! File will be overwritten."
        }
        else {
            $null = $Script:GUICurrentStatus.FilesInstalledOnImage.Add($line.DestinationPath)            
        } 
        [AmigaIconKit.AmigaIconEngine]::SaveIcon($icon,$line.DestinationPath)

    }
        
}
