function Write-OSInstallLines {
    param (
    
    )
    

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

    $CurrentSourceLocation = $null

    $Script:GUICurrentStatus.FilesInstalledOnImage.Clear()

    If ($Script:GUICurrentStatus.AmigaScriptstoModify){
        $Script:GUICurrentStatus.AmigaScriptstoModify.Clear()
    }
     
    If ($Script:GUICurrentStatus.AmigaDefaultIcons){
        $Script:GUICurrentStatus.AmigaDefaultIcons.Clear()
    }

    if ($Script:GUICurrentStatus.AmigaIconstoModify){
        $Script:GUICurrentStatus.AmigaIconstoModify.Clear()
    }
   # $Script:GUICurrentStatus.ListofOSFilestoInstall.Where({ $_.ModifyInfoFile -eq $true })

    Foreach ( $Line in $Script:GUICurrentStatus.ListofOSFilestoInstall ){   
        if ($Line.SourceLocation -ne $CurrentSourceLocation){
            $AiA_FileBytes = $null
            $AIA_Object = $null
            $ADFObject = $null
            $ADFFiles = $null
            $ListofFiles = @{}
            $CurrentSourceLocation = $Line.SourceLocation           
            $InstallMediaName = Split-Path $Line.SourceLocation -Leaf
            Write-InformationMessage "Opening: $InstallMediaName" -NewLineBefore
            If ($line.InstallMedia -eq "CD"){                    
                $CDFileExtractionMap = [System.Collections.Generic.List[PSCustomObject]]::new()
                $CDPath = $line.FullPath
            }
            elseif ($line.InstallMedia -eq "Archive"){
                $ArchiveObject = Get-LhaObject -Path $Line.FullPath                
                if ($Line.ArchiveinArchiveName){
                    $AiA_FileBytes = ($ArchiveObject[$Line.ArchiveinArchiveName]).ReadAllBytes()
                    $AIA_Object = Get-ZipObject -Bytes $AiA_FileBytes -Password $line.ArchiveinArchivePassword  
                }
            }                                   
            elseif ($Line.InstallMedia -eq "Disk"){
                $ADFObject = Get-ADFObject -Path $Line.FullPath
                $ADFFiles = $ADFObject.GetAllEntries($false)                    
                $ADFFiles | ForEach-Object {
                    $ListofFiles[$_.RelativeWindowsPathUnSanitised] = [PSCustomObject]@{
                        Data = $_
                    }
                }
            }
            Write-InformationMessage -Message "Processing: Install Lines"
        }
        if ([string]::IsNullOrWhiteSpace($Line.DestinationPath)){
            $DestinationPath = $null
            $DestinationFolder = $null    
        }
        else {
            $DestinationPath = join-pathMulti $Script:Settings.InterimAmigaDrives $Line.DrivetoInstall $Line.DestinationPath -UseFullPath -ExtendedPrefix
            $DestinationFolder = [System.IO.Path]::GetDirectoryName($DestinationPath)
            Add-InstallDirectory -Folder $DestinationFolder 
        }
        if ($line.InstallMedia -eq "Archive"){
            $SourcePathToUse = $line.SourcePath.replace("\", "/")
            If ($SourcePathToUse.Substring(0,4) -eq "AiA/"){
                $SourcePathToUse = $SourcePathToUse.replace("AiA/", "")                
                $File = $AIA_Object.GetEntry($SourcePathToUse)
                $UncompressedFileBytes = $File.GetBytes()                        
            }
            else {
                $File = $ArchiveObject[$Line.SourcePath]
                $UncompressedFileBytes = $File.ReadAllBytes()                                     
            }
        }
        elseif ($line.InstallMedia -eq "Disk"){
            $FileData = ($ListofFiles[$line.SourcePath.Replace('/','\')]).Data
            If ($Line.DecompressFile -eq $true){
                $CompressedFileBytes = $ADFObject.ReadFileContentByPath($FileData.AmigaPath)
                $UncompressedFileBytes = [PowerShellZip.UnixCompressZ]::Decompress($CompressedFileBytes)
            }
            else {
                $UncompressedFileBytes = $ADFObject.ReadFileContentByPath($FileData.AmigaPath)
            }
        }
        elseif ($line.InstallMedia -eq "CD"){
            $CDFileExtractionMap.Add([PSCustomObject]@{
                OSPrefsFile = $line.OSPrefsFile
                DefaultIcons = $line.DefaultIcons
                ModifyInfoFile = $line.ModifyInfoFile
                SourceLocation = $Line.SourceLocation 
                ScriptModifyFile = $line.ScriptModifyFile
                ScriptSource = $Line.DestinationPath
                SourcePath = $Line.SourcePath 
                DestinationPath = $DestinationPath
            }) 
        }
        else {
            Write-ErrorMessage "Unexpected InstallMedia: $($line.installmedia)"
            exit
        }        

        If ($Line.ProtectionBits){
            $FileName = [System.IO.Path]::GetFileName($DestinationPath)
            $ProtectionBits = $Line.ProtectionBits.ToUpperInvariant()
            $H = if ($ProtectionBits.Contains('H')) { 'H' } else { '-' }
            $S = if ($ProtectionBits.Contains('S')) { 'S' } else { '-' }
            $P = if ($ProtectionBits.Contains('P')) { 'P' } else { '-' }
            $A = if ($ProtectionBits.Contains('A')) { 'A' } else { '-' }
            $R = if ($ProtectionBits.Contains('R')) { 'R' } else { '-' }
            $W = if ($ProtectionBits.Contains('W')) { 'W' } else { '-' }
            $E = if ($ProtectionBits.Contains('E')) { 'E' } else { '-' }
            $D = if ($ProtectionBits.Contains('D')) { 'D' } else { '-' }
            $ProtectionString = "$H$S$P$A$R$W$E$D"
            $RawHex = Get-UAEFSDB -Flags $ProtectionString -AmigaName $FileName -NormalName $FileName -Comment ""
            Write-informationMessage -Message "Updating protection bits for $Filename"                        
            Update-UAEFSDB -Path $DestinationPath -UAEFSEntry $RawHex                            
        }

        if ($line.InstallMedia -ne "CD"){
            if ($line.ScriptModifyFile -eq $true){
                Write-InformationMessage -Message "Found script $($line.DestinationPath) to be modified"
                $Script:GUICurrentStatus.AmigaScriptstoModify.Add([PSCustomObject]@{               
                    ScriptSource = $Line.DestinationPath
                    DestinationPath = $DestinationPath 
                    Bytes = $UncompressedFileBytes
                    Text =  [System.Text.Encoding]::GetEncoding('iso-8859-1').GetString($UncompressedFileBytes) 
                })
            } 
            elseif ($line.DefaultIcons -eq $true){
                Write-InformationMessage "Found .info file `"$($Line.SourcePath)`" to be used as default icon"
                $Script:GUICurrentStatus.AmigaDefaultIcons.Add([PSCustomObject]@{
                    IconData = [AmigaIconKit.AmigaIconEngine]::ReadIcon($UncompressedFileBytes)
                    SourceLocation = $line.SourceLocation 
                    SourcePath = $line.SourcePath
                })
                if ($DestinationPath){
                    Copy-BytestoFile -Bytes $UncompressedFileBytes -DestinationPath $DestinationPath
                }
            }
            elseif ($Line.ModifyInfoFile -eq $true){
                Write-InformationMessage "Found .info file `"$($Line.SourcePath)`" to be modified"
                $Script:GUICurrentStatus.AmigaIconstoModify.Add([PSCustomObject]@{
                    IconData = [AmigaIconKit.AmigaIconEngine]::ReadIcon($UncompressedFileBytes)
                    SourceLocation = $line.SourceLocation 
                    SourcePath = $line.SourcePath                    
                    DestinationPath = $DestinationPath
                })
            } 
            elseif ($Line.OSPrefsFile -eq "WBPrefs"){
                if ($Script:GUIActions.WorkbenchBackDropEnabled -eq $true) {
                    Write-InformationMessage -Message "Found WBconfig.prefs file. Modifying to enable backdrop"
                    $WBConfigPrefsToWrite = Get-BackdropPrefs -SourceBytes $UncompressedFileBytes -BackdropTRUE 
                } 
                elseif ($Script:GUIActions.WorkbenchBackDropEnabled -eq $false){
                    Write-InformationMessage -Message "Found WBconfig.prefs file. Modifying to disable backdrop"
                    $WBConfigPrefsToWrite = Get-BackdropPrefs -SourceBytes $UncompressedFileBytes -BackdropFALSE
                }
                Copy-BytestoFile -Bytes $WBConfigPrefsToWrite -DestinationPath $DestinationPath      
            }                                   
            else {
               Copy-BytestoFile -Bytes $UncompressedFileBytes -DestinationPath $DestinationPath            
            }                    
        }
    }    
                   
    # $CDFileExtractionMap.where({ $_.ModifyInfoFile -eq $true })

    # $CDFileExtractionMap.where({ $_.SourcePath -eq "OS-Version3.9\Workbench3.5\Storage\DOSDrivers\PC0.info"})
    # $ExtractionMapLookup["OS-Version3.9\Workbench3.5\Storage\DOSDrivers\PC0.info"]

    if ($CDFileExtractionMap){
        Write-InformationMessage -Message "Extracting files from ISO image" -NewLineBefore
        $ExtractionMapLookup = $CDFileExtractionMap | Group-Object -Property SourcePath -AsHashTable -AsString    
        $FileData = [ISOExtractor]::GetBatch($CDPath,$CDFileExtractionMap.SourcePath)
        Foreach ($item in $FileData.items) {
            $UncompressedFileBytes = $item.Bytes
            $LookupEntries = $ExtractionMapLookup[$item.Path]
            Foreach ($Line in $LookupEntries){
                $DestinationPath = $Line.DestinationPath
                If ($Line.ScriptModifyFile -eq $true){
                     Write-InformationMessage -Message "Found script $DestinationPath to be modified"
                    $Script:GUICurrentStatus.AmigaScriptstoModify.Add([PSCustomObject]@{               
                        ScriptSource = $Line.ScriptSource
                        DestinationPath = $DestinationPath 
                        Bytes = $UncompressedFileBytes
                        Text = [System.Text.Encoding]::GetEncoding('iso-8859-1').GetString($UncompressedFileBytes)           
                    })
                }
                else {
                    if ($Line.DefaultIcons -eq "TRUE"){
                        Write-InformationMessage "Found .info file `"$($Line.SourcePath)`" to be used as default icon"
                        $Script:GUICurrentStatus.AmigaDefaultIcons.Add([PSCustomObject]@{
                            IconData = [AmigaIconKit.AmigaIconEngine]::ReadIcon($UncompressedFileBytes)
                            SourceLocation = $Line.SourceLocation 
                            SourcePath = $Line.SourcePath
                        })  
                        if ($DestinationPath){
                            Copy-BytestoFile -Bytes $UncompressedFileBytes -DestinationPath $DestinationPath
                        }                                                      
                    }
                    elseif ($Line.ModifyInfoFile -eq "TRUE"){
                        Write-InformationMessage "Found .info file `"$($Line.SourcePath)`" to be modified"                        
                        $Script:GUICurrentStatus.AmigaIconstoModify.Add([PSCustomObject]@{
                            IconData = [AmigaIconKit.AmigaIconEngine]::ReadIcon($UncompressedFileBytes)
                            SourceLocation = $line.SourceLocation 
                            SourcePath = $line.SourcePath                    
                            DestinationPath = $DestinationPath
                        })                    
                    }
                    elseif ($Line.OSPrefsFile -eq "WBPrefs"){
                        if ($Script:GUIActions.WorkbenchBackDropEnabled -eq $true) {
                            Write-InformationMessage -Message "Found WBconfig.prefs file. Modifying to enable backdrop"
                            $WBConfigPrefsToWrite = Get-BackdropPrefs -SourceBytes $UncompressedFileBytes -BackdropTRUE 
                        } 
                        elseif ($Script:GUIActions.WorkbenchBackDropEnabled -eq $false){
                            Write-InformationMessage -Message "Found WBconfig.prefs file. Modifying to disable backdrop"
                            $WBConfigPrefsToWrite = Get-BackdropPrefs -SourceBytes $UncompressedFileBytes -BackdropFALSE
                        }
                        Copy-BytestoFile -Bytes $WBConfigPrefsToWrite -DestinationPath $DestinationPath      
                    }
                    else {
                        Copy-BytestoFile -Bytes $UncompressedFileBytes -DestinationPath $DestinationPath                    
                    }
                }

            }

        }
    }

    $stopwatch.Stop()  # Stop timer
    $Elapsed = $stopwatch.Elapsed
    
    $TotalTime = [Math]::Round($Elapsed.TotalSeconds,2)
    
    Write-InformationMessage -Message "Total time to process OS files was $TotalTime seconds." -NewLineBefore 
    
}      
