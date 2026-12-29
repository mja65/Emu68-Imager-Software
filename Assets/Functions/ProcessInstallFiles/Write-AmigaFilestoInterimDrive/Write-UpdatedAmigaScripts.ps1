function Write-UpdatedAmigaScripts {
    param (
    )
          
    $ListofScriptstoChange_Ordered = $Script:GUICurrentStatus.ListofScriptstoChange | Sort-Object -Property ModifyScript, ModifyScriptAction, InstallOrder, ScriptEditStartPoint, ScriptEditEndPoint

    $ListofScriptstoChange_Summarised = [System.Collections.Generic.List[PSCustomObject]]::New()
    $ScriptChange = $null
    
    $CurrentScriptKey = $null
    $ModifyScriptAction = $null
    $ScriptEditStartPoint = $null
    $ScriptEditEndPoint = $null

    foreach ($line in $ListofScriptstoChange_Ordered){
        $KeytoCheck = "$($line.ModifyScript);$($line.ModifyScriptAction);$($line.ScriptEditStartPoint);$($line.ScriptEditEndPoint)"
        if (-not ($CurrentScriptKey -eq $KeytoCheck)){
            If ($ScriptChange){
                If ($ScriptChange.ModifyScriptAction -ne "Remove"){
                    if ($ScriptChange.ScriptArexxFlag -eq $true){
                        $ScriptChange.Text.Add("/*")
                        $ScriptChange.Text.Add("Lines added by Emu68 Imager v$([string]$Script:Settings.Version) - END")
                        $ScriptChange.Text.Add("*/")
                    }
                    else {
                        $ScriptChange.Text.Add(";Lines added by Emu68 Imager v$([string]$Script:Settings.Version) - END")
                    }
                }                                    
                $ListofScriptstoChange_Summarised.Add($ScriptChange)
            }
            $ScriptChange = [PSCustomObject]@{
                ModifyScript = $line.ModifyScript
                ModifyScriptAction = $line.ModifyScriptAction
                ScriptEditStartPoint = $line.ScriptEditStartPoint 
                ScriptEditEndPoint = $line.ScriptEditEndPoint
                ScriptArexxFlag = $line.ScriptArexxFlag
                Text = [System.Collections.Generic.List[string]]::New()                   
            }
            If ($line.ModifyScriptAction -ne "Remove"){
                if ($line.ScriptArexxFlag -eq $true){
                    $ScriptChange.Text.Add("/*")
                    $ScriptChange.Text.Add("Lines added by Emu68 Imager v$([string]$Script:Settings.Version) - BEGIN")                        
                    $ScriptChange.Text.Add("*/")                
                }
                else {
                    $ScriptChange.Text.Add(";Lines added by Emu68 Imager v$([string]$Script:Settings.Version) - BEGIN")
                } 
            }
            $CurrentScriptKey = $KeytoCheck       
        }
        If ($line.ModifyScriptAction -ne "Remove"){ 
            $ModifiedScriptPath = join-pathMulti "AmigaFiles\System" $line.ScriptPathtoChanges    
            $ModifiedScriptContentBytes = $Script:GUICurrentStatus.SupportingFiles.GetEntry($ModifiedScriptPath).GetBytes()
            $ModifiedScriptContentString = [System.Text.Encoding]::UTF8.GetString($ModifiedScriptContentBytes)  
            $ScriptChange.Text.AddRange($ModifiedScriptContentString.Split("`n"))          
        }
    }            

    If ($ScriptChange){
        If ($ScriptChange.ModifyScriptAction -ne "Remove"){
            if ($ScriptChange.ScriptArexxFlag -eq $true){
                    $ScriptChange.Text.Add("/*")
                    $ScriptChange.Text.Add("Lines added by Emu68 Imager v$([string]$Script:Settings.Version) - END")                        
                    $ScriptChange.Text.Add("*/")                             
            }
            else {
                $ScriptChange.Text.Add(";Lines added by Emu68 Imager v$([string]$Script:Settings.Version) - END")
            }
        }
        $ListofScriptstoChange_Summarised.Add($ScriptChange)
    }
    
    $ScripttoProcess = $null          
    $ScriptDetails = $null
    $UpdatedScripts = [System.Collections.Generic.List[PSCustomObject]]::New()
    
    ForEach ($line in $ListofScriptstoChange_Summarised ){
        If ($ScripttoProcess -ne $line.ModifyScript){
            Write-InformationMessage "Processing script $($line.ModifyScript)" -NewLineBefore
            If ($ScriptDetails){
                $UpdatedScripts.Add($ScriptDetails)
            }
            $ScriptDetails = [PSCustomObject]@{
                ScriptName = $line.ModifyScript
                TextLines = [System.Collections.Generic.List[string]]::New()
                NewScriptFlag = $true
            }   
            $ExistingScriptContent = $Script:GUICurrentStatus.AmigaScriptstoModify.Where({$line.ModifyScript -eq $_.ScriptSource  })                
            If ($ExistingScriptContent){
                $ScriptDetails.TextLines.AddRange($ExistingScriptContent.Text.split("`n"))
                $ScriptDetails.NewScriptFlag = $false
            } 
            else {
                if ($line.ScriptArexxFlag -ne $true) {
                    $ScriptDetails.TextLines.Add(";Script created by Emu68 Imager v$([string]$Script:Settings.Version)")
                }
                else {
                    $ScriptDetails.TextLines.Add("/*")
                    $ScriptDetails.TextLines.Add("Script created by Emu68 Imager v$([string]$Script:Settings.Version)")                        
                    $ScriptDetails.TextLines.Add("*/")                          
                } 
            }                                                           
            $ScripttoProcess = $line.ModifyScript
        }
    
        $CurrentScriptContent = $ScriptDetails.TextLines
        if ($Line.ModifyScriptAction -eq "Add"){
            Write-InformationMessage -Message "Appending content"
            $ScriptDetails.TextLines.AddRange($line.text)
        }
        elseif ($Line.ModifyScriptAction -eq  'InjectBefore') {
            $RevisedScriptContent = [System.Collections.Generic.List[string]]::New()
            foreach ($Existingline in $CurrentScriptContent){                             
                if ($Existingline -eq $line.ScriptEditStartPoint){
                    Write-InformationMessage "Adding content before: `"$($line.ScriptEditStartPoint)`""
                    $RevisedScriptContent.AddRange($line.text)
                    $RevisedScriptContent.Add($ExistingLine)
                }
                else {
                    $RevisedScriptContent.Add($ExistingLine)
                }
            }
            $ScriptDetails.TextLines = $RevisedScriptContent
        }
        elseif ($Line.ModifyScriptAction -eq  'InjectAfter') {
            $RevisedScriptContent = [System.Collections.Generic.List[string]]::New()
            foreach ($Existingline in $CurrentScriptContent){                             
                if ($Existingline -eq $line.ScriptEditStartPoint){
                    $RevisedScriptContent.Add($ExistingLine)
                    Write-InformationMessage "Adding content after: `"$($line.ScriptEditStartPoint)`""
                    $RevisedScriptContent.AddRange($line.text)
                }
                else {
                    $RevisedScriptContent.Add($ExistingLine)
                }
            }
            $ScriptDetails.TextLines = $RevisedScriptContent                
        }
        elseif ($Line.ModifyScriptAction -eq  'Remove') {
            $RemoveFlag = $false
            $RevisedScriptContent = [System.Collections.Generic.List[string]]::New()
            foreach ($Existingline in $CurrentScriptContent){
                if ($Existingline.contains($line.ScriptEditStartPoint)){
                    Write-InformationMessage "Removing content after: `"$($line.ScriptEditStartPoint)`" (inclusive)"
                    $RemoveFlag = $true
                }
                if ($Existingline.contains($line.ScriptEditEndPoint)){
                    Write-InformationMessage "Removing content before: `"$($line.ScriptEditEndPoint)`" (inclusive)"
                    if ($line.ScriptArexxFlag -ne $true) {
                        $RevisedScriptContent.Add("; Lines removed by Emu68 Imager v$([string]$Script:Settings.Version)")    
                    }
                    else {
                        $RevisedScriptContent.Add("/*")
                        $RevisedScriptContent.Add("Lines removed by Emu68 Imager v$([string]$Script:Settings.Version)")                        
                        $RevisedScriptContent.Add("*/")                                                      
                    }
                    $RemoveFlag = $false
                }
                else {
                    if ($RemoveFlag -eq $false){
                        $RevisedScriptContent.Add($ExistingLine)
                    }
                }
            }
            $ScriptDetails.TextLines = $RevisedScriptContent
        }

    }
    
    If ($ScriptDetails){
        $UpdatedScripts.Add($ScriptDetails)
    }   

    Write-InformationMessage -Message "Exporting modified scripts" -NewLineBefore

    Foreach ($script in $UpdatedScripts){
        $DestinationPath = join-pathMulti $Script:Settings.InterimAmigaDrives "System" $script.Scriptname -UseFullPath -ExtendedPrefix
        Export-TextFile -Amiga -DatatoExport $Script.TextLines -ExportFile $DestinationPath -AddLineFeeds
    }
    
    Write-InformationMessage -Message "Updating script(s) for correct install path" -NewLineBefore

    foreach ($Script in $Script:GUICurrentStatus.ListofScriptstoModifyFilePath){
        $DestinationPath = join-pathMulti $Script:Settings.InterimAmigaDrives "System" $script.DestinationPath -UseFullPath -ExtendedPrefix
        $RevisedScript = Get-ModifyFilePathScript -ModifyFilePathScriptDetails $Script
        Export-TextFile -Amiga -AddLineFeeds -DatatoExport $RevisedScript -ExportFile $DestinationPath
    }

}
            