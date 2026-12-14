function Check-Picasso96UserFiles {
        param (
            $Picasso96FilesPath
        )
    
        # $Picasso96FilesPath = "C:\Users\Matt\OneDrive\Documents\DiskPartitioner\UserFiles\ExistingApplications"
        
        $Picasso96Path = (Get-ChildItem -Path $Picasso96FilesPath -Recurse | Where-Object {$_.name -match "Picasso" -and [System.IO.Path]::GetExtension($_.name)-eq ".lha"} | Select-Object -First 1)
    
        If (-not ($Picasso96Path)){
            return $false
        }   

        $UserFiles = (Get-InputFileCSV "PackagestoInstall").Where({ $_.PackageName -eq "Picasso96 - Full" })
        $UserFiles_Local = $UserFiles.where({ $_.SourceType -eq "UserFiles - Local - Archive" })

        $archivePaths = New-Object 'System.Collections.Generic.HashSet[string]'([StringComparer]::OrdinalIgnoreCase)
        
        foreach ($path in ([AmigaLha.LhaEngine]::ReadHeaders($Picasso96Path.FullName, "_", "")).CleansedPath) {
            [void]$archivePaths.Add($path)
        }

        $MissingFiles = $false


        foreach ($file in $userFiles_Local) {
            $PathtoCheck = if ($file.SourcePathMangled) { $file.SourcePathMangled } else { $file.SourcePath }
            if (-not $archivePaths.Contains($PathtoCheck)) {
                #Write-host $PathtoCheck
                $MissingFiles = $true
                break
            }
        }
            
        If ($MissingFiles){
            return $false
        }
        else {
            $Result = [PSCustomObject]@{
                ArchiveName = $Picasso96Path.FullName
                SourcePath = $null
            }
                    
            return $result
        }

    }