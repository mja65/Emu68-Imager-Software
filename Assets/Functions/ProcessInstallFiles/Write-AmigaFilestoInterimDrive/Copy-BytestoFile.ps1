function Copy-BytestoFile {
    param (
        $Bytes,    
        $DestinationPath        
    )
    
    if ($Script:GUICurrentStatus.FilesInstalledOnImage.Contains($DestinationPath)){
        Write-WarningMessage -Message "$DestinationPath already exists! File will be overwritten. Note, this is expected for locale files"
    }
    else {
        $null = $Script:GUICurrentStatus.FilesInstalledOnImage.Add($DestinationPath)            
    }
    [System.IO.File]::WriteAllBytes($DestinationPath,$Bytes)
    
}