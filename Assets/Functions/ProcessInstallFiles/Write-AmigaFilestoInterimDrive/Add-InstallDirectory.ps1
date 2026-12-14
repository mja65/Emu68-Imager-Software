function Add-InstallDirectory {
    param (
        $Folder
    )

    if (-not $Script:GUICurrentStatus.CreatedDirectoriesonImage.Contains($Folder)) {       
        $null = [System.IO.Directory]::CreateDirectory($Folder)
        $null = $Script:GUICurrentStatus.CreatedDirectoriesonImage.Add($Folder)            
    }
}   