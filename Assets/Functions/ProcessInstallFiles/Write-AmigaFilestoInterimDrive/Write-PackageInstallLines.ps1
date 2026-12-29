function Write-PackageInstallLines {
        param (
            $SourceLocationToProcess,
            $SourceType
        )

        if (-not($SourceLocationToProcess)){
            return
        }

        # $SourceLocationToProcess = "\\?\C:\Users\Matt\OneDrive\Documents\DiskPartitioner\UserFiles\ExistingApplications\Roadshow\Roadshow-1.15.lha"
        # $SourceType = "UserFiles - Local - Archive"

        $ListofFiles = $null

        $SourceLocationExtension = [System.IO.Path]::GetExtension($SourceLocationToProcess)
        $FullPath = $SourceLocationToProcess
        $FiletoReport = Split-Path -Path $FullPath -Leaf

        # Test-Path -Path $FullPath 

        If (($SourceType -ne "UserFiles - Local - Files") -and ($SourceLocationExtension -ne ".card")){
            if ($SourceLocationExtension -eq ".lha"){
                $Object = Get-LhaObject -Path $FullPath 
            }
            elseif ($SourceLocationExtension -eq ".zip"){
                $Object = Get-ZipObject -Path $FullPath
         
            }
            elseif ($SourceLocationExtension -eq ".lzx"){
                $Object = Get-LzxObject -Path $FullPath
            }
            else {
                Write-ErrorMessage -Message "Unexpected file: `"$SourceLocationtoprocess`" found"
                exit
            }
                 
        }

        Write-InformationMessage -Message "Processing install lines for $FiletoReport"

        $PackageLinestoProcess = $Script:GUICurrentStatus.ListofPackageFilestoInstall[$SourceLocationToProcess]
        $ListofFiles = $null

        If (($SourceLocationExtension -eq ".card") -or ($SourceType -eq  "UserFiles - Local - Files")){
            $UnwrappedLinestoProcess = foreach ($Line in $PackageLinestoProcess){
                $SingleLine = $Line.PSObject.Copy()
                $SingleLine.DestinationPath = Join-PathMulti $Script:Settings.InterimAmigaDrives $Line.DrivetoInstall $line.DestinationPath -UseFullPath -ExtendedPrefix  
                $SingleLine                                       
            }
        }
        else {
            
            $UnwrappedLinestoProcess = foreach ($Line in $PackageLinestoProcess) {
                if ($Line.SourcePath.Contains('*')) {
                    if (-not $ListofFiles) {
                        switch ($SourceLocationExtension) {
                            ".lha"  { $ListofFiles = @($Object.files.OriginalPath) }
                            ".zip"  { $ListofFiles = @($Object.Entries.Name) }
                            default {
                                Write-ErrorMessage -Message "Unexpected SourceExtension: $SourceLocationExtension"
                                return
                            }
                        }
                    }
                    foreach ($File in $ListofFiles) {
                        $CleansedFile = $File.Replace('/', '\')
                        if ($CleansedFile -like $Line.SourcePath) {
                            $ExpandedLine = $Line.PSObject.Copy()
                            $ExpandedLine.SourcePath = $CleansedFile
                            if ((Split-Path -Path $line.DestinationPath -Leaf).contains('*')){
                                $NewDestinationParent = Split-Path -Path $line.DestinationPath -parent
                                $NewDestinationFileName = split-path $CleansedFile -Leaf
                                $DestinationPathtoUse = Join-PathMulti $Script:Settings.InterimAmigaDrives $Line.DrivetoInstall $NewDestinationParent $NewDestinationFileName -UseFullPath -ExtendedPrefix  
                                $ExpandedLine.DestinationPath = $DestinationPathtoUse
                            }
                            else {
                                $ExpandedLine.DestinationPath = Join-PathMulti $Script:Settings.InterimAmigaDrives $Line.DrivetoInstall $Line.DestinationPath -UseFullPath -ExtendedPrefix  
                            }
                            $ExpandedLine
                        }
                    }
                }
                else {
                    $SingleLine = $Line.PSObject.Copy()
                    $SingleLine.DestinationPath = Join-PathMulti $Script:Settings.InterimAmigaDrives $Line.DrivetoInstall $line.DestinationPath -UseFullPath -ExtendedPrefix  
                    $SingleLine                    
                }
            }

        }

        foreach ($Line in $UnwrappedLinestoProcess){
            $UncompressedFileBytes = $null
            $DestinationFolder = split-path -path $line.DestinationPath -parent 
            Add-InstallDirectory -Folder $DestinationFolder

            if ($Line.SourceType -eq "UserFiles - Local - Files") {
                $SourcePathToUse = Join-PathMulti $FullPath $line.SourcePath
                $UncompressedFileBytes = [System.IO.File]::ReadAllBytes($SourcePathToUse)
            }
            elseif ($SourceLocationExtension -eq ".card") {
                $SourcePathToUse = Join-PathMulti $Script:Settings.WebPackagesDownloadLocation $line.SourcePath -UseFullPath -ExtendedPrefix
                $UncompressedFileBytes = [System.IO.File]::ReadAllBytes($SourcePathToUse)
            }
            else {
                if ($SourceLocationExtension -eq ".lzx"){
                    $UncompressedFileBytes = $Object.ExtractBytes($line.SourcePath)
                }
                elseif ($SourceLocationExtension -eq ".lha"){
                    $File = $Object[$line.SourcePath]
                    $UncompressedFileBytes = $File.ReadAllBytes()            
                }
                elseif ($SourceLocationExtension -eq ".zip"){
                    $SourcePathToUse = If ($line.ArchiveinArchiveName){ $line.ArchiveinArchiveName } else { $line.SourcePath }
                    $File = $Object.GetEntry($SourcePathToUse)
                    $UncompressedFileBytes = $File.GetBytes() 
                }
                else {
                    $UncompressedFileBytes = $null
                }
            }
            If ($line.ArchiveinArchiveName){
                $AiA_Extension = [System.IO.Path]::GetExtension($line.ArchiveinArchiveName)
                if ($AiA_Extension -eq ".lha"){
                    $AiA_Object = Get-LhaObject -Bytes $UncompressedFileBytes 
                    $AiA_File = $AiA_Object[$line.SourcePath]
                    $UncompressedFileBytes = $AiA_File.ReadAllBytes()   
                }
                else {
                    Write-ErrorMessage -Message "Unexpected Archive-in-Archive (Zip)!"
                    exit
                }
            }

            If ($line.SourceType -eq "Local - Files - Config.txt") {
                $Fat32RomPath = $Script:GUIActions.FoundKickstarttoUse.Where({$_.KickstartVersion}).Fat32Name
                $ConfigTxt = ([System.Text.Encoding]::UTF8.GetString($UncompressedFileBytes)).split("`n")  
                $ConfigTxtNoBupTest = Get-ConfigTXT -ConfigTxt $ConfigTxt -NoBuptest -KickstartRomPath $Fat32RomPath -CustomKickstartRomPath $Script:GUICurrentStatus.CustomKickstartROMPath
                if ($Script:GUIActions.EnableBupTest -eq $true -and $Script:GUIActions.Emu68VersionType -ne "Release") {
                    $ConfigTxtBupTest = Get-ConfigTXT -ConfigTxt $ConfigTxt -KickstartRomPath $Fat32RomPath -CustomKickstartRomPath $Script:GUICurrentStatus.CustomKickstartROMPath
                    Export-TextFile -PC -DatatoExport $ConfigTxtBupTest -ExportFile $line.DestinationPath -AddLineFeeds
                    Export-TextFile -PC -DatatoExport $ConfigTxtNoBupTest -ExportFile "$($line.DestinationPath).bak" -AddLineFeeds
                }                   
                else {                                  
                    $ConfigTxt = Get-ConfigTXT -ConfigTxt $ConfigTxt -NoBuptest -KickstartRomPath $Fat32RomPath -CustomKickstartRomPath $Script:GUICurrentStatus.CustomKickstartROMPath
                    Export-TextFile -PC -DatatoExport $ConfigTxt -ExportFile $line.DestinationPath -AddLineFeeds
                }                         
            }
            elseif ($line.SourceType -eq "Local - Files - Cmdline.txt") {
                $CmdlineTxt = ([System.Text.Encoding]::UTF8.GetString($UncompressedFileBytes)).split("`n")  
                $CmdlineNoBupTest = Get-CmdlineTXT -CmdlineTxt $CmdlineTxt                
                if ($Script:GUIActions.EnableBupTest -eq $true) {
                    $Cmdline = Get-CmdlineTXT -CmdlineTxt $CmdlineTxt -NoBuptest
                    Export-TextFile -PC -DatatoExport $Cmdline -ExportFile $line.DestinationPath -AddLineFeeds
                    Export-TextFile -PC -DatatoExport $CmdlineNoBupTest -ExportFile "$($line.DestinationPath).bak" -AddLineFeeds
                }
                else {
                    Export-TextFile -PC -DatatoExport $CmdlineNoBupTest -ExportFile $line.DestinationPath -AddLineFeeds
                }
            }
            elseif ($line.SourceType -eq "Local - Archive") { 
                Copy-BytestoFile -Bytes $UncompressedFileBytes -DestinationPath $line.DestinationPath
            }
            elseif ($line.SourceType -eq "UserFiles - Local - Files") { 
                Copy-BytestoFile -Bytes $UncompressedFileBytes -DestinationPath $line.DestinationPath
            }
            elseif ($line.SourceType -eq "UserFiles - Local - Archive") { 
                Copy-BytestoFile -Bytes $UncompressedFileBytes -DestinationPath $line.DestinationPath
            }            
            elseif ($SourceLocationExtension -eq ".card"){
                Copy-BytestoFile -Bytes $UncompressedFileBytes -DestinationPath $line.DestinationPath
            }
            elseif ($line.SourceType -eq "Local - Files") {
                Write-ErrorMessage -Message "Unexpected SourceType: $($line.SourceType) found!"
                exit                
            }
            elseif ($line.SourceType -eq "Web - Github Emu68 Documentation") {
                $FileExtension = [System.IO.Path]::GetExtension($line.SourcePath)
                if ($FileExtension  -eq ".png") {
                    Copy-BytestoFile -Bytes $UncompressedFileBytes -DestinationPath $line.DestinationPath
                }
                elseif ($FileExtension  -eq ".html") {
                    $DocumentationContent = ([System.Text.Encoding]::UTF8.GetString($UncompressedFileBytes)).split("`n")  
                    $RevisedDocumentationContent = Update-Emu68ImagerDocumentation -Emu68ImagerDocumentationContent $DocumentationContent -Emu68ImagerDocumentationPath $line.DestinationPath
                    Export-TextFile -PC -DatatoExport $RevisedDocumentationContent -ExportFile $($line.DestinationPath) -AddLineFeeds
                }
                else {
                    Write-ErrorMessage -Message "Unexpected file: `"$($line.sourcepath)`" found!"
                    exit
                }
            }
            elseif ($line.SourceType -in @("Web - Github","Web - Aminet","Web - AminetSearch","Web")) {          
                if ($line.ModifyInfoFile -eq $true){
                    $Script:GUICurrentStatus.AmigaIconstoModify.Add([PSCustomObject]@{
                        IconData = [AmigaIconKit.AmigaIconEngine]::ReadIcon($UncompressedFileBytes)
                        SourceLocation = $line.SourceLocation 
                        SourcePath = $line.SourcePath                    
                        DestinationPath = $line.DestinationPath
                    })  
                }    
                else {
                    Copy-BytestoFile -Bytes $UncompressedFileBytes -DestinationPath $line.DestinationPath
                }  
                #Write-Host "$($Line.SourcePath) $($line.DestinationPath)" 
            }
            else {
                Write-ErrorMessage -Message "Unexpected SourceType: $($line.SourceType) found!"
                exit
            }            
        }

    }