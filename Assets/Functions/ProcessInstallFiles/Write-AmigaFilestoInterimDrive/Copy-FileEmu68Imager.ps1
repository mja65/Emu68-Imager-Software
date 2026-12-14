Function Copy-FileEmu68Imager {
    param(
        $SourcePath,
        $DestinationPath,
        $OriginalLinetoProcess
    )

    if ($Script:GUICurrentStatus.FilesInstalledOnImage.Contains($DestinationPath)){
        Write-WarningMessage -Message "$DestinationPath already exists! File will be overwritten."
    }
    else {
        $null = $Script:GUICurrentStatus.FilesInstalledOnImage.Add($DestinationPath)            
    }
        
    try {
            [System.IO.File]::Copy($SourcePath, $DestinationPath, $true)
        }
        catch [System.UnauthorizedAccessException] {
            if ([System.IO.File]::Exists($DestinationPath)) {
                [System.IO.File]::SetAttributes($DestinationPath, [System.IO.FileAttributes]::Normal)
                [System.IO.File]::Copy($SourcePath, $DestinationPath, $true)
            }
            else {
                throw $_
            }
        }
        catch {
            Write-ErrorMessage -Message "Error copying file! SourcePath is: [$SourcePath] Destination is: [$DestinationPath]"
            Write-ErrorMessage -Message "Original Line to Process was:"
            Write-ErrorMessage -Message $OriginalLinetoProcess
            throw $_
        }

}