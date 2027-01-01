function Confirm-UserFiles {
    param (
        $FilesPath,
        [switch]$Roadshow,
        [switch]$Miami,
        [switch]$Picasso96
    )

    # $FilesPath = "\\?\$([System.IO.Path]::GetFullPath($Script:Settings.MiamiFilesLocation))"
    # $Roadshow = $false
    # $Picasso96 = $false
    # $Miami = $false
    
    # $Roadshow = $true
    # $Picasso96 = $true
    # $Miami = $true
        
    $Result = [PSCustomObject]@{
        Package = $(if ($Roadshow) { "Roadshow - Full"} elseif ($Picasso96) { "Picasso96 - Full" } elseif ($Miami) { "Miami - Full" })
        SourceLocation = $null
        SourceType = $null
    }
        
    if ($Miami){
         $MiamiUserFiles = Get-ChildItem -LiteralPath $FilesPath -File -Recurse -ErrorAction SilentlyContinue
        $ListofFilestoFind = @(
            [PSCustomObject]@{Name="MIAMI.KEY1"; SizeBytes=2048}
            [PSCustomObject]@{Name="MIAMI.KEY2"; SizeBytes=2048}
            [PSCustomObject]@{Name="MIAMIDX.KEY"; SizeBytes=4096}
    
        )
        $GroupedFiles = $MiamiUserFiles | Group-Object -Property DirectoryName
        $MatchingFolder = $null       
        $MatchingFolder = foreach ($group in $GroupedFiles) {
            $dirFiles = $group.Group
            $allFound = $true
            foreach ($target in $ListofFilestoFind) {
                $match = $dirFiles | Where-Object { 
                    $_.Name -eq $target.Name -and $_.Length -eq $target.SizeBytes 
                }
                if (-not $match) {
                    $allFound = $false
                    break
                }
            }
            if ($allFound) {
                $group.Name
                break
            }
        }

        If (-not $MatchingFolder){
            return
        }

        $Result.SourceLocation = $MatchingFolder
        $Result.SourceType = "UserFiles - Local - Files"
        return $Result

    }

    $FilestoCheck  = Get-ChildItem -LiteralPath $FilesPath -Recurse -File -ErrorAction SilentlyContinue | Where-Object {
        if ($Roadshow) {
            $_.Name -match "Roadshow-1\." -and $_.Extension -eq ".lha"
        }
        elseif ($Picasso96) {
            $_.Name -match "Picasso" -and $_.Extension -eq ".lha"
        } 
        else {
            $false
        } 
    }  
    
    if (-not ($FilestoCheck)){
        return
    }

    If ($Picasso96){
        $P96UserFiles = (Get-InputFileCSV "PackagestoInstall").Where({ $_.PackageName -eq "Picasso96 - Full" -and  $_.SourceType -eq "UserFiles - Local - Archive" })
        if (-not $P96UserFiles){
            return # No full Picasso96 for this version of Workbench
        }
    }

    $LHAObject = $null
    
    Foreach ($File in $FilestoCheck){
        $LHAObject = Get-LhaObject -Path $File.FullName
        if ($Roadshow){
            $IsResult = $LHAObject.files.where({ $_.CleansedPath -match "Workbench\\Libs\\020\\bsdsocket\.library" })
            if ($IsResult){
                $Result.SourceLocation = $LHAObject.ArchivePath
                $Result.SourceType = "UserFiles - Local - Archive"
                return $Result
            }
        }
        elseif ($Picasso96){
            $ListofFiles = $LHAObject.Files.OriginalPath
            $MissingFiles = $false
            foreach ($file in $P96UserFiles) {
                $FiletoCheck = $File.SourcePath.replace('\','/')
                if ($FiletoCheck -notin $ListofFiles){
                    #Write-host "Could not find: $FiletoCheck"
                    $MissingFiles = $true
                    break
                } 
            }
            If ($MissingFiles -eq $false){
                $Result.SourceLocation = $LHAObject.ArchivePath
                $Result.SourceType = "Userfiles - Archive"
                return $Result
            }
        }
    }
                          
    return             
}