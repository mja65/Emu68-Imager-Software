function Get-SupportingFiles {
    param (

    )
    
    $SourceLocationToProcess = 'SupportingFiles.zip'
    $FullPath = Join-PathMulti $Script:Settings.WebPackagesDownloadLocation $SourceLocationToProcess -UseFullPath -ExtendedPrefix
    $Object = Get-ZipObject -Path $FullPath
    return $Object
        
}
        