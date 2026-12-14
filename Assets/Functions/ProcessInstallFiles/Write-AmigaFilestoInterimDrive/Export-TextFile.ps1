function Export-TextFile {
    param (
        [switch]$Amiga,
        [switch]$PC,
        $ExportFile,
        $DatatoExport,
        [switch]$AddLineFeeds
    )
    
    $EncodingMessage = if ($Amiga) { " with Amiga (iso-8859-1) encoding" } elseif ($PC) { " with PC (UTF-8) encoding" } 
    $LineFeedMessage = if ("AddLineFeeds") { " and added line feeds (LF)" } else { $null }
 
    Write-InformationMessage -Message "Exporting file $($ExportFile)$($EncodingMessage)$($LineFeedMessage)."

    if ($AddLineFeeds){
        $DatatoExportRevised = $DataToExport.Replace("`r", "")
        $ContentToExport = $DatatoExportRevised -join "`n"
    }
    else {
        $ContentToExport = $DatatoExport        
    }
    
    If ($Amiga){
        $Encoding = [System.Text.Encoding]::GetEncoding('iso-8859-1')
    }
    elseif ($PC){
        $Encoding = New-Object System.Text.UTF8Encoding($false)        
    }
   
    if ($Script:GUICurrentStatus.FilesInstalledOnImage.Contains($ExportFile)){
        Write-WarningMessage -Message "$ExportFile already exists! File will be overwritten."
    }
    else {
        $null = $Script:GUICurrentStatus.FilesInstalledOnImage.Add($ExportFile)            
    }
        
    [System.IO.File]::WriteAllText($ExportFile,$ContentToExport,$Encoding)

}