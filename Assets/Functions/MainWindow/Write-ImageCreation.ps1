function Write-ImageCreation {
    param (
  
   )
   
   if ($Script:GUICurrentStatus.SupportingFiles) {
      Remove-ZipArchive -ParentObject $Script:GUICurrentStatus -PropertyName 'SupportingFiles'
      $Script:GUICurrentStatus.SupportingFiles = [System.Collections.Generic.List[PSObject]]::new()
   }
       
   if ($Script:GUIActions.RunParallel -eq $true){
      $Script:Settings.TotalNumberofTasks = 13
   }
   else {
      $Script:Settings.TotalNumberofTasks = 15
   }
   
   If ($Script:GUIActions.InstallOSFiles -eq $false){
      $Script:Settings.TotalNumberofTasks -= 6
   }
    
   $Script:Settings.CurrentTaskNumber = 1
   
   if ($Script:GUICurrentStatus.RunMode -eq 'CommandLine'){
      get-process -id $Pid | set-windowstate -State SHOWDEFAULT -SuppressErrors
   }

   $Script:GUICurrentStatus.StartTimeForRunningInstall = (Get-Date -Format HH:mm:ss)
     
   write-informationMessage -Message "Started processing at: $($Script:GUICurrentStatus.StartTimeForRunningInstall)"

   Write-Emu68ImagerLog -Continue
    
   $Script:GUICurrentStatus.CreatedDirectoriesonImage.Clear()

   $Script:Settings.CurrentTaskName = "Identifying requirements for install"
   Write-StartTaskMessage
    
   Get-InstallRequirements

   Write-TaskCompleteMessage

   $Script:Settings.CurrentTaskName = "Performing cleanup of old files (if applicable)"
   Write-StartTaskMessage

   Remove-DownloadedFiles
    
   Write-TaskCompleteMessage
    
   $Script:Settings.CurrentTaskName = "Creating interim drive folders"
   Write-StartTaskMessage

   Add-InterimDriveFolders   

   Write-TaskCompleteMessage
        
   $Script:Settings.CurrentTaskName = "Determining list of files from internet to be installed"
   Write-StartTaskMessage
    
   Update-PackageDownloadDetails  
    
   Write-TaskCompleteMessage
    
   $Script:Settings.CurrentTaskName = "Downloading and extracting files"
   Write-StartTaskMessage
      
   if (-not (Test-Path -Path $Settings.WebPackagesDownloadLocation)){
      $null = New-Item -Path $Settings.WebPackagesDownloadLocation -ItemType Directory -ErrorAction SilentlyContinue
   } 

   If ($Script:GUIActions.RunParallel -eq $true) {
      Write-InformationMessage -Message "Getting Packages from Internet (Parallel)"
      Get-PackagesfromInternetParallel

      $Script:GUICurrentStatus.SupportingFiles = Get-SupportingFiles

      Write-TaskCompleteMessage
   }
   else {
      Write-InformationMessage -Message "Getting Packages from Internet (Sequential)"      
        
      Get-PackagesfromInternet

      $Script:GUICurrentStatus.SupportingFiles = Get-SupportingFiles

      Write-TaskCompleteMessage
      
      $Script:Settings.CurrentTaskName = "Writing OS files"
      Write-StartTaskMessage      
      
      Write-OSInstallLines
      Write-FoldersandIcons

      Write-TaskCompleteMessage

      $Script:Settings.CurrentTaskName = "Writing Package files"
      Write-StartTaskMessage   

      $Script:GUICurrentStatus.ListofPackagestoDownload | ForEach-Object {
         Write-PackageInstallLines -SourceLocationToProcess $_.OutputLocation -SourceType $_.SourceType
      }
  
      $Script:GUICurrentStatus.ListofPackagesLocal | ForEach-Object {
         Write-PackageInstallLines -SourceLocationToProcess $_.SourceLocation -SourceType $_.SourceType
      }

      Write-TaskCompleteMessage

   }

   if ($Script:GUIActions.InstallOSFiles -eq $true) {

      $Script:Settings.CurrentTaskName = "Updating .info files"
      Write-StartTaskMessage
      
      Update-Infofiles  
   
      Write-TaskCompleteMessage
      
      $Script:Settings.CurrentTaskName = "Generating Screenmodes"
      Write-StartTaskMessage
   
      Write-ScreenModes
   
      Write-TaskCompleteMessage
      
      $Script:Settings.CurrentTaskName = "Updating Amiga scripts"
      Write-StartTaskMessage
      
      Write-UpdatedAmigaScripts
   
      Write-TaskCompleteMessage
   
      $Script:Settings.CurrentTaskName = "Creating Wireless.prefs"
      Write-StartTaskMessage
      
      Write-WirelessPrefs
   
      Write-TaskCompleteMessage
   
      $Script:Settings.CurrentTaskName = "Creating IconClean Script"
      Write-StartTaskMessage
      
      Write-IconCleanScript
   
      Write-TaskCompleteMessage
         
      $Script:Settings.CurrentTaskName = "Copying Kickstart ROMS to FAT32 Interim Drive and Devs/Kickstarts"
      Write-StartTaskMessage
      
      Write-KickstartRoms 
   
      Write-TaskCompleteMessage

   }
   
   $Script:Settings.CurrentTaskName = "Preparing  commands for setting up image or disk"
   Write-StartTaskMessage
   
   $HSTImagerCommandstoProcess = [System.Collections.Generic.List[PSCustomObject]]::New()
   
   $HSTImagerCommandstoProcess.Add( (Get-NewDiskorImageCommands) )
   $HSTImagerCommandstoProcess.Add( (Initialize-GPTMBRDisk) )
   $HSTImagerCommandstoProcess.Add( (Get-DiskStructurestoGPTMBRDiskorImageCommands) )
   $HSTImagerCommandstoProcess.Add( (Get-CopyFilestoDiskCommands) ) 
 
   Write-TaskCompleteMessage 

   $Script:Settings.CurrentTaskName = "Processing Commands to set up Disk and copy files"
   Write-StartTaskMessage

   Write-InformationMessage -Message "Running HST Imager. Note this step could take time depending on the size of your disk and/or if you have imported files" -NewLineAfter

   Start-HSTCommands -HSTScript $HSTImagerCommandstoProcess -ReportTime

   Write-TaskCompleteMessage 

   $Script:GUICurrentStatus.EndTimeForRunningInstall = (Get-Date -Format HH:mm:ss)
   $ElapsedTime = (New-TimeSpan -Start $Script:GUICurrentStatus.StartTimeForRunningInstall -end $Script:GUICurrentStatus.EndTimeForRunningInstall).TotalSeconds
   
   Write-InformationMessage -message "Started at: $($Script:GUICurrentStatus.StartTimeForRunningInstall) Finished at: $($Script:GUICurrentStatus.EndTimeForRunningInstall). Total time to run (in seconds) was: $ElapsedTime" -NewLineBefore
   Write-InformationMessage -message "The tool has finished running. A log file is stored in the log subfolder (`"$([System.IO.Path]::GetFullPath($Script:Settings.LogLocation))`")."

}