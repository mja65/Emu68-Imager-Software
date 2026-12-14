# function Write-AmigaFilestoInterimDrive {
#     param (
#     )

#     Write-Emu68ImagerLog -Continue
    
#     $Script:Settings.CurrentTaskName = "Determining list of OS files, local install files, and files from internet to be installed"
#     Write-StartTaskMessage
    
#     $Script:Settings.TotalNumberofSubTasks = 3  
    
#     $Script:Settings.CurrentSubTaskNumber = 1
#     $Script:Settings.CurrentSubTaskName = "Performing cleanup (if applicable)"
#     Write-StartSubTaskMessage
        
#     # $Script:GUIActions.DeleteAllDownloadedFiles = $true
    
#     if ($Script:GUIActions.DeleteAllDownloadedFiles -eq $true){
#         $PathtoDelete = [System.IO.Path]::GetFullPath($($Script:Settings.WebPackagesDownloadLocation))
#         Write-informationMessage -Message "Deleting existing files in $PathtoDelete"
#         if (Test-Path $PathtoDelete) {
#             $DeletionErrors = Show-Spinner -Message "Deleting files process" -ScriptBlock {
#                 $PathtoDeletetoUse = Join-Path $using:PathtoDelete "\*"
#                 Remove-Item $PathtoDeletetoUse -Recurse -ErrorAction Continue 2>&1
#                }      
#         }
#     }
    
#     If ($DeletionErrors) {
#         Write-ErrorMessage "Unable to delete files!"
#         Write-InformationMessage $DeletionErrors
#         Exit
#     }

#     $Script:Settings.CurrentSubTaskNumber ++
#     $Script:Settings.CurrentSubTaskName = "Identifying files to be installed"
#     Write-StartSubTaskMessage

#     $ListofPackagestoInstall = $(if ($Script:GUIActions.InstallOSFiles -eq $false) { Get-PackageSources -Emu68 } else { Get-PackageSources }) | sort-object { $_.PackageName }      
#     $OSSources = Get-OSSources
#     $OSSources_AIA = $OSSources.where({$_.SourceType -eq "ArchiveinArchive"})
    
#     $ListofOSPackagestoInstall = $(if ($Script:GUIActions.InstallOSFiles -eq $true) {$OSSources}) | Select-Object SourceLocation, SourceType, ArchiveinArchiveName, ArchiveinArchivePassword, OutputLocation, CDParent -Unique
   
#     $ListofOSPackagestoInstall.ForEach({
#         $Line = $_
#         $Line.OutputLocation = $($Script:GUIActions.FoundInstallMediatoUse).Where({$_.ADF_Name -eq $Line.SourceLocation}).Path
#         $Line.ArchiveinArchiveName = $OSSources_AIA.Where({$_.SourceLocation -eq $Line.SourceLocation}).ArchiveinArchiveName 
#         $Line.ArchiveinArchivePassword =  $OSSources_AIA.Where({$_.SourceLocation -eq $Line.SourceLocation}).ArchiveinArchivePassword
#     })
       
#     $ListofOSPackagestoInstall = $ListofOSPackagestoInstall | Select-Object SourceLocation, 
#     @{
#         Name = 'SourceType'
#         Expression = { if ($_.SourceType -eq 'ArchiveInArchive') { 'Archive' } else { $_.SourceType } }
#     }, 
#     @{
#         Name = 'UseLhasa'
#         Expression = { if ($_.SourceType -in @('ArchiveInArchive', 'Archive'))  { 'TRUE - NOCHECK' } else {$null } }
#     }, CDParent, ArchiveinArchiveName, ArchiveinArchivePassword, OutputLocation -Unique
    
        
#     $Script:Settings.CurrentSubTaskNumber ++
#     $Script:Settings.CurrentSubTaskName = "Checking status of files already downloaded"
#     Write-StartSubTaskMessage

#     $PackagetoReport = $null
#     foreach ($Line in $ListofPackagestoInstall) {       
#         if ($Line.PackageName -ne $PackagetoReport) {
#             $PackagetoReport = $Line.PackageName            
#             Write-informationMessage -Message "Determining download details for Package(s): $PackagetoReport" -NewLineBefore           
#         }                            
#         if ($Line.SourceType -match "Web"){              
#             $FileExists = Test-Path -Path $Line.OutputLocation
#             $ArchiveTypeValid = (-not $FileExists) -or (Test-ArchiveFileType -Path $Line.OutputLocation)
#             if ($FileExists -and -not $ArchiveTypeValid) {
#                 Write-InformationMessage -Message "Previously downloaded file does not match its file extension and will be downloaded again: $($Line.OutputLocation)"
#             }
#             if ((-not $FileExists) -or ($Line.AlwaysDownload -eq $true) -or (-not $ArchiveTypeValid)){
#                 $Line.DownloadFileFlag = $true 

#             }            
#             elseif (($FileExists) -and ($Line.PerformHashCheck -eq $true)){
#                 $ValidHash = (Compare-FileHash -FiletoCheck $Line.OutputLocation -HashtoCheck $Line.Hash -RunParallel $false)
#                 if ($ValidHash -eq $true){
#                     $Line.DownloadFileFlag = $false   
#                 }
#                 else {
#                     $Line.DownloadFileFlag = $true  
#                 }
#             }
#             else {
#                 $Line.DownloadFileFlag = $false
#             }
#             if (($Line.DownloadFileFlag -eq $true) -and ($FileExists)) {
#                 Write-InformationMessage -Message "Deleting previously downloaded file $($line.SourceLocation) before re-downloading" -NewLineBefore
#                 Remove-Item -Path $Line.OutputLocation -Force -ErrorAction SilentlyContinue
#             }
#             If ($Line.DownloadFileFlag -eq $false){
#                 continue
#             }
 
#             switch ($Line.SourceType) {
#                 "Web - AminetSearch" {
#                     $Line.RevisedDownloadURL = (Find-LatestAminetPackage -PackagetoFind $Line.UpdatePackageSearchTerm -Exclusion $Line.UpdatePackageSearchExclusionTerm -DateNewerthan $Line.UpdatePackageSearchMinimumDate -Architecture 'm68k-amigaos') 
#                 }
#                 "Web - Github" {
#                     $Line.RevisedDownloadURL = Get-GithubRelease -GithubRepository $Line.URL -GithubReleaseType $Line.GithubReleaseType -Tag_Name $Line.GithubRelease -Name $Line.GithubName -GithubNameExclude $Line.GithubNameExclude -GithubSortTagPrefix $Line.GithubSortTagPrefix -GithubSortSemanticVersion $Line.GithubSortSemanticVersion -MinimumPublishedDate $Line.GithubMinimumPublishedDate                        
#                 }
#                 "Web - Github Emu68 Documentation" {
#                     $Line.RevisedDownloadURL = Get-GithubRelease -GithubRepository $Line.URL -GithubReleaseType $Line.GithubReleaseType -Tag_Name $Line.GithubRelease -Name $Line.GithubName -GithubNameExclude $Line.GithubNameExclude -GithubSortTagPrefix $Line.GithubSortTagPrefix -GithubSortSemanticVersion $Line.GithubSortSemanticVersion -MinimumPublishedDate $Line.GithubMinimumPublishedDate    
#                 }
#                 "Web - WHDLoadWrapper"{
#                     $Line.RevisedDownloadURL = (Find-WHDLoadWrapperURL -SearchCriteria 'WHDLoadWrapper' -ResultLimit '10') 
#                     If (-not ($Line.RevisedDownloadURL)){
#                         Write-InformationMessage -Message "Using backup location for WHDLoadWrapper"
#                         $Line.RevisedDownloadURL = $Line.BackupSourceLocation            
#                     }
#                 }
#                 Default{
#                     $Line.RevisedDownloadURL = $Line.URL
#                 }                
#             }                
#         }
#     }   
    
#     # $ListofPackagestoInstall | Export-Csv -Path "test.txt" -delimiter ";" -NoTypeInformation
#     Write-TaskCompleteMessage
    
#     $Script:Settings.CurrentTaskName = "Downloading and extracting files"
#     Write-StartTaskMessage

#     if (-not (Test-Path -Path $Settings.WebPackagesDownloadLocation)){
#         $null = New-Item -Path $Settings.WebPackagesDownloadLocation -ItemType Directory -ErrorAction SilentlyContinue
#     } 
    
#     If ($Script:GUIActions.RunParallel -eq $true) {
#         $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
#         Get-PackagesfromInternetParallel -ListofOSPackages ($ListofOSPackagestoInstall.where({$_.SourceType -ne "CD"})) -ListofNonOSPackages $ListofPackagestoInstall
#         $stopwatch.Stop()  # Stop timer
#         $elapsed1 = $stopwatch.Elapsed
#         $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
#         Get-PackagesfromInternetParallel -ListofNonOSPackages $ListofPackagestoInstall
#         $stopwatch.Stop()  # Stop timer
#         $elapsed2 = $stopwatch.Elapsed
#     }
#     else {
#         $CombinedOSandPackages = ($ListofPackagestoInstall + $ListofOSPackagestoInstall.where({$_.SourceType -ne "CD"}))
#         Get-PackagesfromInternet -ListofPackagestoDownload $CombinedOSandPackages
        
#     }
        
#     $PackagesNotDownloaded = @("UserFiles - Local - Archive", "Local - Files - Cmdline.txt", "Local - Files - Config.txt", "Local - Archive", "UserFiles - Local - Files", "Local - Files")
#     $SkippedPackages = $ListofPackagestoInstall.where({$_.DownloadFileFlag -ne $true -and (-not ($_.SourceType -in $PackagesNotDownloaded ))})
        
#     If ($SkippedPackages) {
        
#         Write-InformationMessage -Message "The following files are already downloaded and were not re-downloaded:" -NewLineBefore -NewLineAfter
        
#         foreach ($Line in $SkippedPackages){
#             $NameofDL = (Split-Path $Line.OutputLocation -Leaf)
#             Write-InformationMessage -Message "$NameofDL already downloaded."        
#         }
#     }

#     Write-TaskCompleteMessage

#     $Script:Settings.CurrentTaskName = "Copying files to interim drive"
#     Write-StartTaskMessage

#     $Script:Settings.TotalNumberofSubTasks = 5  

#     $Script:Settings.CurrentSubTaskNumber = 1
#     $Script:Settings.CurrentSubTaskName = "Creating interim drive folders"
#     Write-StartSubTaskMessage

#     If ($Script:GUIActions.DiskType -eq "MBR"){
#         $CombinedSystemDataFAT32Partitions = (@($Script:GUICurrentStatus.GPTMBRPartitionsandBoundaries)).Partition.where({ 
#             $_.PartitionType -eq 'MBR' -and $_.PartitionSubType -eq 'FAT32' 
#         })
#     }

#     elseif ($Script:GUIActions.DiskType -eq "GPT"){
#         $CombinedSystemDataFAT32Partitions = (@($Script:GUICurrentStatus.GPTMBRPartitionsandBoundaries)).Partition.where({ 
#             $_.PartitionType -eq 'GPT' -and $_.PartitionSubType -eq 'System' 
#         }) + (@($Script:GUICurrentStatus.GPTMBRPartitionsandBoundaries)).Partition.where({ 
#             $_.PartitionType -eq 'GPT' -and $_.PartitionSubType -eq 'Data' 
#         })  
#     }

#     $CombinedSystemDataFAT32Partitions.ForEach({
#         $PathtoCreate = join-path $Script:Settings.InterimAmigaDrives $_.VolumeName
#         if (test-path $PathtoCreate -PathType Container){
#             $null = Remove-Item $PathtoCreate -Recurse -Force
#         } 
#         Write-InformationMessage "Creating temporary folder for: $($_.VolumeName)"           
#         $null = New-Item $PathtoCreate -ItemType Directory
#     })
                    

#     if ($Script:GUIActions.InstallOSFiles -eq $true){
#         if (-not ($Script:GUICurrentStatus.AmigaPartitionsandBoundaries)){
#             $Script:GUICurrentStatus.AmigaPartitionsandBoundaries = @(Get-AllGUIPartitionBoundaries -Amiga)
#         }  
#         $RDBPartitions = @($Script:GUICurrentStatus.AmigaPartitionsandBoundaries).Partition
#         $RDBPartitions.ForEach({
#             $VolumeNametoUse = if ($_.VolumeName -eq "Workbench") {"System"} else { $_.VolumeName }
#             $PathtoCreate = join-path $Script:Settings.InterimAmigaDrives $VolumeNametoUse
#             if (test-path $PathtoCreate -PathType Container){
#                 $null = Remove-Item $PathtoCreate -Recurse -Force
#             }   
#             Write-InformationMessage "Creating temporary folder for: $VolumeNametoUse"             
#             $null = New-Item $PathtoCreate -ItemType Directory
#         })       
#     }
    
#     $Script:Settings.CurrentSubTaskNumber ++
#     $Script:Settings.CurrentSubTaskName = "Identifying files to copy"
#     Write-StartSubTaskMessage
    
#     $ValidPackages = $ListofPackagestoInstall | ForEach-Object { ($_.PackageName -split ",").Trim() } | Select-Object -Unique
#     $PackageFilestoInstall = (Get-InputFileCSV -CSV "PackagestoInstall").where({ ($_.PackageName.Trim() -in $ValidPackages) -and (([string]::IsNullOrWhiteSpace($Line.Language)) -or  ($Line.Language -in $Script:GUIActions.Languages)) }) | Sort-Object -Property SourceLocation
    
#     If ($Script:GUIActions.InstallOSFiles -eq $true){
#         $ValidOSPackages = @((($OSSources | select-object PackageName).PackageName -split ",").Trim() | Select-Object  -Unique)
#         $OSFilestoInstall = (Get-InputFileCSV -CSV "OSFilestoInstall").where({ $_.PackageName -in $ValidOSPackages }) | Sort-Object -Property SourceLocation
#     }
#     else {
#         $OSFilestoInstall = $null
#     }
    
#     $CreatedDirectories = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)

#     $OSPathLookup = @{}

#     $($Script:GUIActions.FoundInstallMediatoUse).ForEach({
#         $OSPathLookup[$_.ADF_Name] = [PSCustomObject]@{
#             InstallMedia = $_.InstallMedia
#             FileName = [System.IO.Path]::GetFileNameWithoutExtension($_.Path)
#             FullPath = $_.Path
#         }   
#     })
    
#     $Script:Settings.CurrentSubTaskNumber ++
#     $Script:Settings.CurrentSubTaskName = "Copying OS files to interim drive"
#     Write-StartSubTaskMessage

#     if ($Script:GUIActions.KickstartVersiontoUse -eq 3.9) {
   
#         Write-InformationMessage -Message "Extracting and copying files from .iso file"

#         $CDFileExtractionMap = [System.Collections.Generic.List[PSCustomObject]]::new()
#         #foreach ($Line in ($OSFilestoInstall.where({$_.SourcePath -eq "OS-Version3.9\Workbench3.5\Storage\DOSDrivers\PC0.info"})) ){
#         foreach ($Line in ($OSFilestoInstall) ){            
#             $InstallMediaType = $OSPathLookup[$Line.SourceLocation].InstallMedia
#             if ($InstallMediaType -eq "CD"){            
#                 $FullPath = $OSPathLookup[$Line.SourceLocation].FullPath
#                 $DestinationPath = join-pathMulti $Script:Settings.InterimAmigaDrives $Line.DrivetoInstall $Line.DestinationPath -UseFullPath 
#                 $CDFileExtractionMap.Add([PSCustomObject]@{
#                     FullPath = $FullPath 
#                     SourcePath = $Line.SourcePath 
#                     DestinationPath = $DestinationPath
#                 }) 
#             }
#             $DestinationFolder = [System.IO.Path]::GetDirectoryName($DestinationPath)
#             if (-not $CreatedDirectories.Contains($DestinationFolder)) {                
#                 $null = [System.IO.Directory]::CreateDirectory($DestinationFolder)
#                 $null = $CreatedDirectories.Add($DestinationFolder)            
#             }
#         }
    
#         $CDGroupedFiles = $CDFileExtractionMap | Group-Object -Property FullPath
    
#         foreach ($IsoGroup in $CDGroupedFiles) {
#             $IsoPath = $IsoGroup.Name
#             $GroupedFiles   = $IsoGroup.Group
        
#             [string[]]$SourcePathList = $GroupedFiles | ForEach-Object { [string]$_.SourcePath }
#             [string[]]$DestinationPathList   = $GroupedFiles | ForEach-Object { [string]$_.DestinationPath }
        
#             [ISOExtractor]::ExtractExplicitFiles($IsoPath, $SourcePathList, $DestinationPathList)
#         } 

#     }
#     else {

#         $ZFileNameCounter = 1
    
#         $ZFileStagingFolder = join-pathMulti $Script:Settings.TempFolder "ZFileStaging" -UseFullPath
    
#         If (Test-Path $ZFileStagingFolder){
#             $null = Remove-Item $ZFileStagingFolder -Recurse -Force
#         }
#         $null = New-Item $ZFileStagingFolder -ItemType Directory
        
#         $ZfileLookupTable = [System.Collections.Generic.List[PSCustomObject]]::new()

#     }    
   
#     #foreach ($Line in ($OSFilestoInstall.where({$_.DecompressFile -eq "True"})) ){

#     $SortedOSFiles = $OSFilestoInstall | Sort-Object -Property { $OSPathLookup[$_.SourceLocation].InstallOrder }

#     foreach ($Line in $SortedOSFiles){
#         $SourceInfo = $OSPathLookup[$Line.SourceLocation]
#         $InstallMediaType = $SourceInfo.InstallMedia
#         $InstallOrder = $SourceInfo.InstallOrder
#         if ($InstallMediaType -eq "CD") { continue }
#         $FileName = $SourceInfo.FileName
#         If ($InstallMediaType -eq "Archive"){
#             If ([string]::IsNullOrWhiteSpace($Line.SourcePathMangled)){
#                 $SourcePath = join-pathMulti $Script:Settings.WebPackagesDownloadLocation $FileName $Line.SourcePath -UseFullPath -ExtendedPrefix                                  
#             }
#             else {
#                 $SourcePath = join-pathMulti $Script:Settings.WebPackagesDownloadLocation $FileName $Line.SourcePathMangled -UseFullPath -ExtendedPrefix                 
#             }
#         }
#         elseif ($InstallMediaType -eq "Disk"){
#             If ([string]::IsNullOrWhiteSpace($Line.SourcePathMangled)){
#                 $SourcePath = join-pathMulti $Script:Settings.ADFTemporaryFiles $Line.SourceLocation $Line.SourcePath -UseFullPath -ExtendedPrefix  
#             }
#             else {
#                 $SourcePath = join-pathMulti $Script:Settings.ADFTemporaryFiles $Line.SourceLocation $Line.SourcePathMangled -UseFullPath -ExtendedPrefix  
#             }
#             #Write-Host "ADFTemporaryFilesPath is: $($Script:Settings.ADFTemporaryFiles) SourceLocation is: $($Line.SourceLocation) SourcePath is: $SourcePath "
#         }
#         $DestinationPath = join-pathMulti $Script:Settings.InterimAmigaDrives $Line.DrivetoInstall $Line.DestinationPath -UseFullPath -ExtendedPrefix
#         $DestinationFolder = [System.IO.Path]::GetDirectoryName($DestinationPath)
#         if (-not $CreatedDirectories.Contains($DestinationFolder)) {
#             $null = [System.IO.Directory]::CreateDirectory($DestinationFolder)
#             $null = $CreatedDirectories.Add($DestinationFolder)            
#         }
#         If ($Line.DecompressFile -eq "TRUE"){
#             $StagingFileName = "ZFile_$($ZFileNameCounter)"
#             $StagingZFileName = "$StagingFileName.Z"
#             $StagingDestinationPath = join-pathMulti $ZFileStagingFolder $StagingZFileName
#             $ExtractedZFileSourcePath = join-pathMulti $ZFileStagingFolder $StagingFileName
#             $ZfileLookupTable.Add([PSCustomObject]@{
#                 ExtractedZFileSourcePath = $ExtractedZFileSourcePath
#                 DestinationPath = $DestinationPath
#             })
#             Copy-FileEmu68Imager -SourcePath $SourcePath -DestinationPath $StagingDestinationPath -OriginalLinetoProcess $Line
#             $ZFileNameCounter ++
#         }
#         else {
#             #Write-host "SourcePath is: $SourcePath DestinationPath is: $DestinationPath"
#             Copy-FileEmu68Imager -SourcePath $SourcePath -DestinationPath $DestinationPath -OriginalLinetoProcess $Line
#         }
#         If ($Line.ProtectionBits){
#             $FileName = [System.IO.Path]::GetFileName($DestinationPath)
#             $ProtectionBits = $Line.ProtectionBits.ToUpperInvariant()
#             $H = if ($ProtectionBits.Contains('H')) { 'H' } else { '-' }
#             $S = if ($ProtectionBits.Contains('S')) { 'S' } else { '-' }
#             $P = if ($ProtectionBits.Contains('P')) { 'P' } else { '-' }
#             $A = if ($ProtectionBits.Contains('A')) { 'A' } else { '-' }
#             $R = if ($ProtectionBits.Contains('R')) { 'R' } else { '-' }
#             $W = if ($ProtectionBits.Contains('W')) { 'W' } else { '-' }
#             $E = if ($ProtectionBits.Contains('E')) { 'E' } else { '-' }
#             $D = if ($ProtectionBits.Contains('D')) { 'D' } else { '-' }
#             $ProtectionString = "$H$S$P$A$R$W$E$D"
#             $RawHex = Get-UAEFSDB -Flags $ProtectionString -AmigaName $FileName -NormalName $FileName -Comment ""
#             Write-informationMessage -Message "Updating protection bits for $Filename"                        
#             Update-UAEFSDB -Path $DestinationPath -UAEFSEntry $RawHex                              
#         }               
#     }
        
#     If ($ZfileLookupTable){

#         Write-InformationMessage -Message ".Z Files detected! Extracting .Z Files to temporary folder" -NewLineBefore

#         $SevenZipFilePathFull = [System.IO.Path]::GetFullPath($Script:ExternalProgramSettings.SevenZipFilePath)
 
#         Push-Location -Path $ZFileStagingFolder
 
#         $OutputMessage = & $SevenZipFilePathFull "x" "*.z" "-y" 2>&1
 
#         Pop-location

#         Write-InformationMessage -Message "Copying extracted .Z Files to interim drive"

#         foreach ($ZFile in $ZfileLookupTable){
#             $SourcePath = $ZFile.ExtractedZFileSourcePath
#             $DestinationPath = $ZFile.DestinationPath
#             $DestinationFolder = [System.IO.Path]::GetDirectoryName($DestinationPath)
#             #Write-host "SourcePath is: $SourcePath DestinationPath is: $DestinationPath"
#             if (-not $CreatedDirectories.Contains($DestinationFolder)) {
#                 $null = [System.IO.Directory]::CreateDirectory($DestinationFolder)
#                 $null = $CreatedDirectories.Add($DestinationFolder)            
#             }
#             Copy-FileEmu68Imager -SourcePath $SourcePath -DestinationPath $DestinationPath -OriginalLinetoProcess $ZFile
#         }

#     }

#     $RomstoCopy = $Script:GUIActions.FoundKickstarttoUse.where({$_.Status -eq "Found"})
#     $MainKickstart = $RomstoCopy.where({ -not ([string]::IsNullOrWhiteSpace($_.KickstartVersion)) })
    
#     If ($Script:GUIActions.CreateCustomKickstart -eq $true){
#         $OutputFile = "$([System.IO.Path]::GetFileNameWithoutExtension($MainKickstart.Fat32Name))_custom2mbROM.rom"
#         $Script:GUICurrentStatus.CustomKickstartROMPath = Join-PathMulti $Script:Settings.InterimAmigaDrives "Emu68Boot" $OutputFile -UseFullPath
#         $Script:Settings.CurrentSubTaskNumber ++
#         $Script:Settings.CurrentSubTaskName = "Creating custom Kickstart ROM"
#         Write-StartSubTaskMessage
#         $CapitolineScript = Get-CustomAmigaKickstartScript -KickstartRom $MainKickstart
#         if ((Write-CustomAmigaKickstart -Script $CapitolineScript) -eq $true){ 
#             $null = rename-Item "$($Script:GUICurrentStatus.CustomKickstartROMPath).bin" "$($Script:GUICurrentStatus.CustomKickstartROMPath)"
#         }
#         else {
#             $Script:GUICurrentStatus.CustomKickstartROMPath = $null
#         }
#     }

#     $Script:Settings.CurrentSubTaskNumber ++
#     $Script:Settings.CurrentSubTaskName = "Copying Kickstart ROMS to FAT32 Interim Drive and Devs/Kickstarts"
#     Write-StartSubTaskMessage
    

#     foreach ($ROM in $RomstoCopy){
#         $SourcePath = $Rom.KickstartPath
#         if ($Rom.KickstartVersion){
#             $DestinationPath =  Join-PathMulti $Script:Settings.InterimAmigaDrives "Emu68Boot" $ROM.Fat32Name
#             $DestinationFolder = [System.IO.Path]::GetDirectoryName($DestinationPath)
#             # Write-debug $DestinationFolder 
#             if (-not $CreatedDirectories.Contains($DestinationFolder)) {
#                 $null = [System.IO.Directory]::CreateDirectory($DestinationFolder)
#                 $null = $CreatedDirectories.Add($DestinationFolder)            
#             }             
#             Copy-FileEmu68Imager -SourcePath $SourcePath -DestinationPath $DestinationPath -OriginalLinetoProcess $ROM
       
#         }
#         if (($Script:GUIActions.InstallOSFiles -eq $true) -and (-not [string]::IsNullOrWhiteSpace($ROM.WHDLoadName))){
#             $DestinationPath = Join-PathMulti $Script:Settings.InterimAmigaDrives "System" "Devs" "Kickstarts" $Rom.WhdLoadName
#             $DestinationFolder = [System.IO.Path]::GetDirectoryName($DestinationPath)
#             if (-not $CreatedDirectories.Contains($DestinationFolder)) {
#                 #Write-host $DestinationFolder
#                 $null = [System.IO.Directory]::CreateDirectory($DestinationFolder)
#                 $null = $CreatedDirectories.Add($DestinationFolder)            
#             }
#             #Write-host "SourcePath is: $SourcePath DestinationPath is: $DestinationPath"
#             Copy-FileEmu68Imager -SourcePath $SourcePath -DestinationPath $DestinationPath -OriginalLinetoProcess $ROM                 
#        }
#     }    

#     $Script:Settings.CurrentSubTaskNumber ++
#     $Script:Settings.CurrentSubTaskName = "Copying Package files to interim drive"
#     Write-StartSubTaskMessage
       
#     foreach ($line in $PackageFilestoInstall) {
#     #  foreach ($line in ($PackageFilestoInstall | Where-Object {$_.SourceType -in @('Web - Github Emu68 Documentation')})  ) {
#     #foreach ($line in ($PackageFilestoInstall.Where({($_.PackageName -eq "Roadshow - Full")}))) {
#         If ($Line.PackageName -eq "Roadshow - Full"){
#             $ExtractedFileFolder = [System.IO.Path]::GetFileNameWithoutExtension($Script:GUICurrentStatus.RoadshowUserFiles.ArchiveName) 
#         }
#         else {
#             $ExtractedFileFolder = [System.IO.Path]::GetFileNameWithoutExtension($Line.SourceLocation) 
#         }
#         $SourcePathToUse = if ([string]::IsNullOrWhiteSpace($line.SourcePathMangled)) { $line.SourcePath } else { $line.SourcePathMangled }
#         Switch ($line.SourceType) {
#             { $_ -in 'Local - Files' } {
#                 $BaseFolder = $Script:Settings.LocationofAmigaFiles
#             }
#             { $_ -in 'Local - Files - Config.txt', 'Local - Files - Cmdline.txt' } {
#                 $BaseFolder = $Script:Settings.Emu68ImagerSupportingFiles
#             }            
#             { $_ -in "UserFiles - Local - Files"} {
#                 If ($_.PackageName -eq "Miami - Full"){
#                     $BaseFolder = $Script:GUICurrentStatus.MiamiUserFiles
#                 }
#                 else {
#                     Write-ErrorMessage -Message "Not Built!"
#                 }
#             }
#             {$_ -eq 'Web - Github'}{
#                 if ([System.IO.Path]::GetExtension($Line.SourceLocation) -notin @('.lha','.zip','.lzx')){
#                     $BaseFolder = $Script:Settings.WebPackagesDownloadLocation
#                 }
#                 else {
#                     $BaseFolder = join-path $Script:Settings.WebPackagesDownloadLocation $ExtractedFileFolder
#                 }
#             }
#             default {

#                 $BaseFolder = join-path $Script:Settings.WebPackagesDownloadLocation $ExtractedFileFolder
#             }
#         }
                                      
#         $ItemstoCopy = @()
#         if ($SourcePathToUse.Contains('*')) {
#             $CombinedWildcard = join-pathMulti $BaseFolder $SourcePathToUse
#             $Matches = @(Get-ChildItem -Path $CombinedWildcard -ErrorAction SilentlyContinue)
#             foreach ($match in $Matches) {
#                 $ItemstoCopy += [PSCustomObject]@{
#                     Source      = $match.FullName
#                     ProtectionBits = $Line.ProtectionBits
#                     Destination = if ($line.DestinationPath.Contains('*')) {
#                                     Join-pathMulti $Script:Settings.InterimAmigaDrives $line.DrivetoInstall $line.LocationtoInstall $match.name -UseFullPath -ExtendedPrefix 
#                                 }
#                                 else {
#                                     Join-pathMulti $Script:Settings.InterimAmigaDrives $line.DrivetoInstall $Line.DestinationPath -UseFullPath -ExtendedPrefix                                    
#                                 }
#                 }
#             }
#         }
#         else {
#             If ($Line.ArchiveinArchiveName){
#                 $SourcePath =  join-pathMulti $BaseFolder "AiA" $SourcePathToUse  -UseFullPath -ExtendedPrefix   
#             }
#             else {
#                 $SourcePath =  join-pathMulti $BaseFolder $SourcePathToUse -UseFullPath -ExtendedPrefix   
#             }
#             $ItemstoCopy += [PSCustomObject]@{
#                 Source  = $SourcePath 
#                 ProtectionBits = $Line.ProtectionBits
#                 Destination = Join-pathMulti $Script:Settings.InterimAmigaDrives $Line.DrivetoInstall $Line.DestinationPath -UseFullPath -ExtendedPrefix   
#             }
#         }
        
#         foreach ($Item in $ItemstoCopy ) {
#             #Write-host "SourcePath is: $($Item.Source) DestinationPath is: $($Item.Destination)"
#             $DestinationFolder = [System.IO.Path]::GetDirectoryName($Item.Destination)
#             if (-not $CreatedDirectories.Contains($DestinationFolder)) {
#                 #Write-Host $DestinationFolder
#                 $null = [System.IO.Directory]::CreateDirectory($DestinationFolder)
#                 $null = $CreatedDirectories.Add($DestinationFolder)            
#             }

#             switch ($Line.SourceType) {
#                 'Local - Files - Config.txt'{
#                     Write-InformationMessage -Message "Preparing Config.txt" 
#                     $Fat32RomPath = $Script:GUIActions.FoundKickstarttoUse.Where({$_.KickstartVersion}).Fat32Name
#                     if ($Script:GUIActions.EnableBupTest -eq $true -and $Script:GUIActions.Emu68VersionType -ne "Release"){
#                         $UpdatedConfig = Get-ConfigTXT -PathtoConfigTXT $Item.Source -KickstartRomPath $Fat32RomPath -CustomKickstartRomPath $Script:GUICurrentStatus.CustomKickstartROMPath
#                         $UpdatedConfigNoBUPTEST = Get-ConfigTXT -PathtoConfigTXT $Item.Source -NoBuptest -KickstartRomPath $Fat32RomPath -CustomKickstartRomPath $Script:GUICurrentStatus.CustomKickstartROMPath
#                         Export-TextFile -PC -DatatoExport $UpdatedConfigNoBUPTEST -ExportFile "$($Item.Destination).BAK" -AddLineFeeds
#                     }                   
#                     else {
#                         $UpdatedConfig = Get-ConfigTXT -PathtoConfigTXT $Item.Source -NoBuptest -KickstartRomPath $Fat32RomPath
#                         #$UpdatedConfig = Get-ConfigTXT "C:\Users\Matt\OneDrive\Documents\DiskPartitioner\Assets\AmigaFiles\EMU68Boot\config11.txt" -NoBuptest
#                     }
#                     Export-TextFile -PC -DatatoExport $UpdatedConfig -ExportFile $Item.Destination -AddLineFeeds
#                     # Export-TextFile -PC -DatatoExport $UpdatedConfig -ExportFile "C:\Users\Matt\OneDrive\Documents\DiskPartitioner\Temp\InterimAmigaDrives\EMU68BOOT\config2.txt" -AddLineFeeds
#                 }
#                 'Local - Files - Cmdline.txt'{
#                     Write-InformationMessage -Message "Preparing Cmdline.txt" 
#                     if ($Script:GUIActions.EnableBupTest -eq $true){
#                         Update-CmdlineTXT -PathtoCmdlineTXT $Item.Source -PathtoExportedCmdlineTXT $Item.Destination
#                         Update-CmdlineTXT -PathtoCmdlineTXT $Item.Source -PathtoExportedCmdlineTXT "$($Item.Destination).BAK" -NoBuptest                
#                     }
#                     else {
#                         Update-CmdlineTXT -PathtoCmdlineTXT $Item.Source -PathtoExportedCmdlineTXT $Item.Destination -NoBuptest   
#                     }
#                 }
#                 'Web - Github Emu68 Documentation'{
#                     Copy-FileEmu68Imager -SourcePath $Item.Source -DestinationPath $Item.Destination -OriginalLinetoProcess $Item
#                     if ([System.IO.Path]::GetExtension($Item.Destination) -eq ".html"){
#                         Update-Emu68ImagerDocumentation -Emu68ImagerDocumentationPath $Item.Destination                   
#                     }
#                 }
#                 default {
#                     Copy-FileEmu68Imager -SourcePath $Item.Source -DestinationPath $Item.Destination -OriginalLinetoProcess $Item
#                     If ($Item.ProtectionBits){
#                         $FileName = [System.IO.Path]::GetFileName($Item.Destination)
#                         $ProtectionBits = $Item.ProtectionBits.ToUpperInvariant()
#                         $H = if ($ProtectionBits.Contains('H')) { 'H' } else { '-' }
#                         $S = if ($ProtectionBits.Contains('S')) { 'S' } else { '-' }
#                         $P = if ($ProtectionBits.Contains('P')) { 'P' } else { '-' }
#                         $A = if ($ProtectionBits.Contains('A')) { 'A' } else { '-' }
#                         $R = if ($ProtectionBits.Contains('R')) { 'R' } else { '-' }
#                         $W = if ($ProtectionBits.Contains('W')) { 'W' } else { '-' }
#                         $E = if ($ProtectionBits.Contains('E')) { 'E' } else { '-' }
#                         $D = if ($ProtectionBits.Contains('D')) { 'D' } else { '-' }
#                         $ProtectionString = "$H$S$P$A$R$W$E$D"
#                         $RawHex = Get-UAEFSDB -Flags $ProtectionString -AmigaName $FileName -NormalName $FileName -Comment ""
#                         Write-informationMessage -Message "Updating protection bits for $Filename"                        
#                         Update-UAEFSDB -Path $Item.Destination -UAEFSEntry $RawHex                              
#                     }                
#                 }
#             }
            
#         }
#     }
                     
#     Write-TaskCompleteMessage

#     if ($Script:GUIActions.InstallOSFiles -eq $false) {
#         return
#     }
 
            
#     $Script:Settings.CurrentTaskName = "Peforming additional installation steps"
#     Write-StartTaskMessage
    
#     $Script:Settings.TotalNumberofSubTasks = 5
        
#     $Script:Settings.CurrentSubTaskNumber = 1
#     $Script:Settings.CurrentSubTaskName = "Modifying scripts"
#     Write-StartSubTaskMessage
        
#     $ListofScriptstoChange = (Get-InputFileCSV -CSV "ScriptModify").where({ $_.PackageName.Trim() -in ($ValidPackages + $ValidOSPackages) }) | Sort-Object -Property InstallOrder
    
#     $ListofScriptstoChange | ForEach-Object { 
#         $ScripttoModifyPath = Join-PathMulti $Script:Settings.InterimAmigaDrives "System" $_.ModifyScript
#         if (-not (Test-Path $ScripttoModifyPath)){
#             [System.IO.File]::WriteAllText($ScripttoModifyPath,'',[System.Text.Encoding]::GetEncoding('iso-8859-1'))
#         }
#         $ScriptPathtoChanges = join-pathMulti $Script:Settings.Emu68ImagerSupportingFiles "System" $_.ScriptPathtoChanges 
#         if ($_.ScriptArexxFlag -eq 'True'){
#             Update-AmigaScripts -ScripttoModifyPath $ScripttoModifyPath `
#                                 -ScriptPathtoChanges $ScriptPathtoChanges `
#                                 -ScriptEditStartPoint $_.ScriptEditStartPoint `
#                                 -ScriptEditEndPoint $_.ScriptEditEndPoint `
#                                 -NameofChange $_.ScriptNameofChange `
#                                 -Action $_.ModifyScriptAction `
#                                 -AREXXFlag
#         }
#         else {
#             Update-AmigaScripts -ScripttoModifyPath $ScripttoModifyPath `
#                                 -ScriptPathtoChanges $ScriptPathtoChanges `
#                                 -ScriptEditStartPoint $_.ScriptEditStartPoint `
#                                 -ScriptEditEndPoint $_.ScriptEditEndPoint `
#                                 -NameofChange $_.ScriptNameofChange `
#                                 -Action $_.ModifyScriptAction
#         }
#     }
  
#     $Script:Settings.CurrentSubTaskNumber ++
#     $Script:Settings.CurrentSubTaskName = "Modifying file paths for scripts"
#     Write-StartSubTaskMessage

#     $ListofScriptstoModifyFilePath =  @(Get-InputFileCSV -CSV "FileContentsModifyPath").where({ $_.PackageName.Trim() -in ($ValidPackages + $ValidOSPackages) })
    
#     $ListofScriptstoModifyFilePath | ForEach-Object {
#         if ($_.SourceType -eq "Local - Files"){
#             $File = Join-PathMulti $Script:Settings.Emu68ImagerSupportingFiles $_.SourcePath -UseFullPath
#         }
#         else {
#             Write-ErrorMessage "Not built!"
#             Exit
#         }
#         $DestinationPath =  join-pathMulti $Script:Settings.InterimAmigaDrives $_.RevisedDrive $_.DestinationPath -UseFullPath
#         $DestinationFolder = split-path -Path $DestinationPath -Parent
#         $Drive = if ($_.RevisedDrive -eq "System") { "SYS:" } else { "$($_.RevisedDrive):" }
#         $RevisedPath = $_.RevisedPath.replace("\","/").TrimEnd('/\')
#         $FullPath = if ([string]::IsNullOrWhiteSpace($RevisedPath)) { $Drive } else { "$Drive$RevisedPath" }
#         $RevisedContent = Update-FileWithInstallPath -File $File -RevisedPath  $FullPath 
         
        
#         if (-not (Test-Path -path $DestinationFolder -PathType Container)) {
#             $null = New-Item -Path $DestinationFolder -ItemType Directory -Force
#         } 
#         Export-TextFile -Amiga -ExportFile $DestinationPath -DatatoExport $RevisedContent -AddLineFeeds         
#     }
    
#     $Script:Settings.CurrentSubTaskNumber ++
#     $Script:Settings.CurrentSubTaskName = "Modifying icons and infotypes"
#     Write-StartSubTaskMessage

#     $IconTasks = [System.Collections.Generic.List[PSCustomObject]]::new()
#     $RDBPartitions = @($Script:GUICurrentStatus.AmigaPartitionsandBoundaries).Partition
#     $IconTempDestinationPath = Join-PathMulti $Script:Settings.TempFolder "IconFiles" -UseFullPath
    
#     foreach ($Drive in $CombinedSystemDataFAT32Partitions) {
#         $IconTasks.Add([PSCustomObject]@{
#             InfoFileType     = "Disk"
#             DiskType         = $Script:GUIActions.DiskType
#             IconType         = $Drive.PartitionSubType
#             VolumeName       = $Drive.VolumeName
#             DestinationPath  = Join-PathMulti $Script:Settings.InterimAmigaDrives $Drive.VolumeName "disk.info" -UseFullPath
#         })
#     }
#     $IconTasks.Add([PSCustomObject]@{
#         InfoFileType     = "Drawer"
#         DiskType         = "Amiga"
#         IconType         = "NewFolder"
#         DestinationPath  = Join-PathMulti $IconTempDestinationPath "NewFolder.info"
#     })
#     foreach ($Drive in $RDBPartitions) {
#         $VolumeName = if ($Drive.DefaultAmigaWorkbenchPartition) { "System" } else { $Drive.VolumeName }
#         $IconTasks.Add([PSCustomObject]@{
#             InfoFileType     = "Disk"
#             DiskType         = "Amiga"
#             IconType         = if ($Drive.DefaultAmigaWorkbenchPartition) { "System" } else { "Work" }
#             VolumeName       = $VolumeName
#             DestinationPath  = Join-PathMulti $Script:Settings.InterimAmigaDrives $VolumeName "disk.info" -UseFullPath
#         })
#     }

#     $CDFileExtractionMap = [System.Collections.Generic.List[PSCustomObject]]::new()
    
#     $IconFileDetails = (Get-InputFileCSV -CSV 'DiskIcons')

#     if (Test-Path -Path $IconTempDestinationPath -PathType Container) {
#         Remove-Item -Path $IconTempDestinationPath -Force -Recurse -ErrorAction SilentlyContinue
#     }
#     $null = New-Item $IconTempDestinationPath -ItemType Directory -Force

#     Write-InformationMessage -Message "Copying disk icons to drives"

#     foreach ($Task in $IconTasks) {
#         $IconFileDetail = $IconFileDetails.where({ 
#             ($_.DiskType -split '\s*,\s*') -contains $Task.DiskType -and 
#             ($_.IconType -split '\s*,\s*') -contains $Task.IconType 
#         })
#         if ($Task.InstallMediaType -eq 'CD') {
#             $SourcePathtoUse = $IconFileDetail.FilesToInstall
#         } else {
#             $SourcePathtoUse = Join-PathMulti $Script:Settings.ADFTemporaryFiles $IconFileDetail.IconSource $IconFileDetail.FilesToInstall -UseFullPath
#         }
#         #Write-Host "SourcePath is: $SourcePathtoUse DestinationPath is: $($Task.DestinationPath)"
#         if ($Task.InstallMediaType -eq 'CD') {
#             $CDFileExtractionMap.Add([PSCustomObject]@{
#                 FullPath = $IconsPathHash[$_.IconType].InstallMediaPath
#                 SourcePath = $SourcePathtoUse
#                 DestinationPath = $Task.DestinationPath
#             })          
#         }
#         else {
#             Copy-FileEmu68Imager -SourcePath $SourcePathtoUse -DestinationPath $Task.DestinationPath 
#         }
#     }
            
#     if ($CDFileExtractionMap) {
#         $CDGroupedFiles = $CDFileExtractionMap | Group-Object -Property FullPath
#         foreach ($IsoGroup in $CDGroupedFiles) {
#             $IsoPath = $IsoGroup.Name
#             $GroupedFiles   = $IsoGroup.Group
#             [string[]]$SourcePathList = $GroupedFiles | ForEach-Object { [string]$_.SourcePath }
#             [string[]]$DestinationPathList   = $GroupedFiles | ForEach-Object { [string]$_.DestinationPath }
#             [ISOExtractor]::ExtractExplicitFiles($IsoPath, $SourcePathList, $DestinationPathList)
#         }
#     }
    
#     foreach ($Task in $IconTasks) {
#         $icon = [AmigaIconKit.AmigaIconEngine]::ReadIcon($Task.DestinationPath)
#         if ($icon.IconType -ne $Task.InfoFileType){
#             $Type = If ($Task.VolumeName) { "$($Task.DiskType) - $($Task.VolumeName)" } else { "NewFolder icon"  }
#             Write-InformationMessage -Message "Changing icon type for $Type"
#             $icon.IconType = $Task.InfoFileType
#             [AmigaIconKit.AmigaIconEngine]::SaveIcon($icon, $Task.DestinationPath)
#         }
#     }
    
#     $InfoFilestoAdjust = @(Get-InputFileCSV 'InfoFiles').where({  $_.PackageName.Trim() -in ($ValidPackages + $ValidOSPackages) }) 

#     Write-InformationMessage -Message "Adjusting Tooltypes"

#     foreach ($InfoFileLine in $InfoFilestoAdjust){
#         $PathtoIcon = Join-PathMulti $Script:Settings.InterimAmigaDrives $InfoFileLine.DrivetoInstall $InfoFileLine.DestinationPath -UseFullPath
#         $icon = [AmigaIconKit.AmigaIconEngine]::ReadIcon($PathtoIcon)
#         if ($InfoFileLine.ModifyInfoFileType -ne "FALSE"){
#             $icon.IconType = $InfoFileLine.ModifyInfoFileType
#         }
#         $NewOrModifiedToolTypesPath = join-pathMulti $Script:Settings.Emu68ImagerSupportingFiles $InfoFileLine.PathtoRevisedToolTypeInfo -UseFullPath 
#         $NewOrModifiedToolTypes = Import-Csv $NewOrModifiedToolTypesPath -Delimiter ';'
#         if ($InfoFileLine.ModifyInfoFileTooltype -eq "Replace"){
#             $icon.ToolTypes = $NewOrModifiedToolTypes.NewValue
#         }
#         elseif ($InfoFileLine.ModifyInfoFileTooltype -eq "Modify"){
#             $HashTableforOldandNewToolTypes = @{} # Clear Hash
#             foreach ($ModifiedToolType in $NewOrModifiedToolTypes){
#                 if ($ModifiedToolType.OldValue -ne ""){
#                     $HashTableforOldandNewToolTypes.Add($ModifiedToolType.OldValue,$ModifiedToolType.NewValue) 
#                 }
#             }
#             Foreach ($Line in $icon.ToolTypes)  {
#                if ($HashTableforOldandNewToolTypes[$Line]){
#                    $line =  ($HashTableforOldandNewToolTypes[$Line])
#                 }                
#             }
#         }
#         [AmigaIconKit.AmigaIconEngine]::SaveIcon($icon,$PathtoIcon)
#     } 
            

#     Write-InformationMessage -Message "Creating IconClean OneTimeRun script"

#     $RDBPartitions = @($Script:GUICurrentStatus.AmigaPartitionsandBoundaries).Partition
#     $IconCleanScript = @()
#     $DestinationPath = join-pathMulti $Script:Settings.InterimAmigaDrives "System" "S" "OneTimeRunWB" "IconClean"
    
    
#     $RDBPartitions.ForEach({
#         $VolumeNametoUse = if ($_.VolumeName -eq "Workbench") {"Sys"} else { $_.VolumeName }
#         #$IconCleanScript += "C:iconclean $($VolumeNametoUse): -r sort name RESIZE CENTRE >$($VolumeNametoUse):Log.txt"
#         $IconCleanScript += "C:iconclean $($VolumeNametoUse): -r sort name RESIZE CENTRE QUIET" 
#     })    
    
#     $IconCleanScript += "c:iconpos >NIL: Sys:WBStartup/Disabled.info XPOS=13 YPOS=222 DWIDTH=244 DHEIGHT=235"
#     $IconCleanScript += "C:iconclean SYS:WBSstartup/Disabled -r sort name CENTRE QUIET"
#     $IconCleanScript += "c:iconpos >NIL: Sys:WBStartup.info XPOS=13 YPOS=222 DWIDTH=244 DHEIGHT=235"
#     Export-TextFile -Amiga -ExportFile $DestinationPath -DatatoExport $IconCleanScript -AddLineFeeds  

#     $Script:Settings.CurrentSubTaskNumber ++
#     $Script:Settings.CurrentSubTaskName = "Setting Workbench environment"
#     Write-StartSubTaskMessage

#     Write-InformationMessage  "Setting WBConfig.prefs"

#     $WBConfigPrefsFile = join-pathMulti $Script:Settings.InterimAmigaDrives "System" "Prefs" "Env-Archive" "Sys" "WBConfig.prefs"
#     $WBConfigPrefsFileBackup = "$WBConfigPrefsFile.BAK"
#     $null = Copy-Item -Path $WBConfigPrefsFile -Destination $WBConfigPrefsFileBackup 

#     if ($Script:GUIActions.WorkbenchBackDropEnabled -eq $true) {
#         $WBConfigPrefsToWrite = Get-BackdropPrefs -SourcePath $WBConfigPrefsFileBackup -BackdropTRUE 
#     } 
#     elseif ($Script:GUIActions.WorkbenchBackDropEnabled -eq $false){
#         $WBConfigPrefsToWrite = Get-BackdropPrefs -SourcePath $WBConfigPrefsFileBackup -BackdropFALSE
#     }
#     [System.IO.File]::WriteAllBytes($WBConfigPrefsFile, $WBConfigPrefsToWrite)

#     Write-InformationMessage -Message "Generating P96 Settings"
    
#     $P96SettingsPath = Join-PathMulti $Script:Settings.InterimAmigaDrives "System" "Devs" "Picasso96Settings" -UseFullPath
    
#     If ($Script:GUICurrentStatus.Picasso96UserFiles){
#         $P96Version = "3.x" 
#         $Alternate96Version = "2.x"
#         $AlternativeP96SettingsPath = "$($P96SettingsPath)_P96v3"         
#     }
#     else {
#         $P96Version = "2.x" 
#         $Alternate96Version = "3.x"
#         $AlternativeP96SettingsPath = "$($P96SettingsPath)_P96v2"      
#     }
    
#     if ($Script:GUIActions.SelectedP96Resolutions) {
#         $ResolutionstoPopulate = $Script:GUIActions.SelectedP96Resolutions.Value

#     }
#     else {
#         $DefaultP96Resolutions = (Get-InputFileCSV -CSV 'P96Resolutions').where({ $_.Selected -eq "TRUE" })
#         $ResolutionstoPopulate = $DefaultP96Resolutions.Value

#     }

#     $P96Settings = Get-P96Settings -Resolutions $ResolutionstoPopulate -GlobalRefreshRate 60 -BaseDisplayID 0x50001000 -P96Version $P96Version
#     $P96AlternateSettings = Get-P96Settings -Resolutions $ResolutionstoPopulate -GlobalRefreshRate 60 -BaseDisplayID 0x50001000 -P96Version $Alternate96Version

#     Export-P96Settings -P96Object $P96Settings -Path $P96SettingsPath
#     Export-P96Settings -P96Object $P96AlternateSettings -Path $AlternativeP96SettingsPath 

#     write-informationMessage -Message "Setting ScreenMode.prefs"
    
#     $ScreenModePrefsFile = join-pathMulti $Script:Settings.InterimAmigaDrives "System" "Prefs" "Env-Archive" "Sys" "ScreenMode.prefs" -UseFullPath
#     $ScreenModePrefsFileUser = "$ScreenModePrefsFile.User"

#     $null = Copy-Item -Path $ScreenModePrefsFile -Destination $ScreenModePrefsFileUser
    
#     if ($Script:GUIActions.ScreenModeType -eq "RTG"){
#         if ($Script:GUIActions.ScreenModetoUseWB.replace("VideoCore:","") -match '^(?<Width>\d+)x(?<Height>\d+)') {
#             $Width = [int]$Matches.Width
#             $Height = [int]$Matches.Height
#         }       
#         $ModeIDRTG = "{0:X}" -f (($P96Settings.Resolutions.Where({ $_.Width -eq $Width -and $_.Height -eq $Height })).DisplayID + 3)
#         $ScreenModePrefsToWrite = Get-ScreenModePrefs -SourcePath $ScreenModePrefsFile -ScreenMode $ModeIDRTG -ColourDepth $Script:GUIActions.ScreenModeWBColourDepth 
#         [System.IO.File]::WriteAllBytes($ScreenModePrefsFileUser, $ScreenModePrefsToWrite)           
#         $UAEScreenmodetoUse = $Script:GUIActions.AvailableScreenModesWB.where({ $_.FriendlyName -eq $Script:GUIActions.ScreenModetoUseWB }).UAERTGMode
#         $ScreenModePrefsFileUAE = "$ScreenModePrefsFile.UAE"
#         $null = Copy-Item -Path $ScreenModePrefsFile -Destination $ScreenModePrefsFileUAE
#         $ScreenModePrefsToWrite = Get-ScreenModePrefs -SourcePath $ScreenModePrefsFileUAE -ModeID $UAEScreenmodetoUse -ColourDepth $Script:GUIActions.ScreenModeWBColourDepth 
#         [System.IO.File]::WriteAllBytes($ScreenModePrefsFileUAE, $ScreenModePrefsToWrite)            
#     }
#     else {
#         $ScreenModePrefsToWrite = Get-ScreenModePrefs -SourcePath $ScreenModePrefsFile -ScreenMode $Script:GUIActions.ScreenModetoUseWB -ColourDepth $Script:GUIActions.ScreenModeWBColourDepth 
#         [System.IO.File]::WriteAllBytes($ScreenModePrefsFileUser, $ScreenModePrefsToWrite)        
#     }
    
#     $EnvarcScreenModeChipsetPath = join-pathMulti $Script:Settings.InterimAmigaDrives "System" "Prefs" "Env-Archive" "ScreenModeChipset"
#     $ScreenModeChipset = Check-WBScreenMode

#     [System.IO.File]::WriteAllText($EnvarcScreenModeChipsetPath,$ScreenModeChipset,[System.Text.Encoding]::GetEncoding('iso-8859-1'))

#     if ($ScreenModeChipset -eq "RTG"){
#         $null = Copy-Item -Path $ScreenModePrefsFile "$ScreenModePrefsFile.Native"
#     }

#     if ((-not [string]::IsNullOrWhiteSpace($Script:GUIActions.WifiPassword)) -and (-not [string]::IsNullOrWhiteSpace($Script:GUIActions.SSID))){
#         $Script:Settings.CurrentSubTaskNumber ++
#         $Script:Settings.CurrentSubTaskName = "Creating Wifi Prefs"
#         Write-StartSubTaskMessage

#         $WirelessPrefs = (Get-WirelessPrefs -SSID $Script:GUIActions.SSID -WifiPassword $Script:GUIActions.WifiPassword)
#         $ExportFileDestination = Join-pathMulti $Script:Settings.InterimAmigaDrives "System" "Prefs" "Env-Archive" "Sys" "wireless.prefs"

#         Export-TextFile -Amiga -DatatoExport $WirelessPrefs -AddLineFeeds -ExportFile $ExportFileDestination
#     }

#     $Script:Settings.CurrentSubTaskNumber ++
#     $Script:Settings.CurrentSubTaskName = "Creating new folders and/or adding .info files where needed"
#     Write-StartSubTaskMessage
    
#     $AdditionalPackagesforFolders = ((Get-InputFileCSV -CSV "Packages").where({ $_.PackageType -eq "Mandatory Package" })).PackageName 

#     $FolderstoAdd = ((Get-InputFileCSV "FolderstoAdd").where({$_.PackageName.Trim() -in ($ValidPackages + $ValidOSPackages + $AdditionalPackagesforFolders) }) | Select-Object DrivetoInstall,LocationtoInstall,CreateInfoFile)
#     $FolderstoAdd += (Get-NewInstallPathFolders | Select-Object DrivetoInstall,LocationtoInstall,CreateInfoFile)
#     $FolderstoAdd = $FolderstoAdd | Select-object DrivetoInstall, LocationtoInstall, CreateInfoFile -unique 

#     Foreach ($Folder in $FolderstoAdd){
#         $DestinationFolder = Join-PathMulti $Script:Settings.InterimAmigaDrives $Folder.DrivetoInstall $Folder.LocationtoInstall
#         if (-not (Test-Path $DestinationFolder -PathType Container)){
#             $null = New-Item $DestinationFolder -ItemType Directory -Force
#         }
#         if ($Folder.CreateInfoFile -eq $true){
#             $DestinationPath = "$DestinationFolder.info"
#             if (-not (Test-Path $DestinationPath)){
#                 $SourcePath = Join-PathMulti $Script:Settings.TempFolder "IconFiles" "NewFolder.info"
#                 Copy-FileEmu68Imager -SourcePath $SourcePath -DestinationPath $DestinationPath -OriginalLinetoProcess $Folder  
#             }
#         }

#     } 
      
#     Write-TaskCompleteMessage 
#     $Script:Settings.CurrentTaskName = "Moving WBStartup files for first boot"
#     Write-StartTaskMessage
#     $WBStartupPath = join-pathMulti $Script:Settings.InterimAmigaDrives "System" "WBStartup"
#     $FilestoMove = Get-ChildItem -Path $WBStartupPath
#     $FilestoMoveDestination = join-path $WBStartupPath "Disabled"
    
#     if (-not (test-path $FilestoMoveDestination -PathType Container)){
#         $null = New-Item -path $FilestoMoveDestination -ItemType Directory 
#     } 
    
#     if (-not (test-path "$FilestoMoveDestination.info")){
#         $SourcePath = Join-PathMulti $Script:Settings.TempFolder "IconFiles" "NewFolder.info"
#         $null = Copy-Item $SourcePath "$FilestoMoveDestination.info"    

#     }

#     $FilestoMove |  Where-Object {$_.Name -ne 'Disabled' -and $_.Name -ne 'OnetimeRunWB.info' -and $_.Name -ne 'OnetimeRunWB'}  |  ForEach-Object {
#         $null = move-item -Path $_.FullName -Destination $FilestoMoveDestination -Force 
#     }
    
#     Write-TaskCompleteMessage
      
# } 