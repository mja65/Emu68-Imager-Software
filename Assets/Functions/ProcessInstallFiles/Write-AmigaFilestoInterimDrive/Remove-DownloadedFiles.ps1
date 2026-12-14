function Remove-DownloadedFiles {
    param (
       
    )
    if ($Script:GUIActions.DeleteAllDownloadedFiles -eq $true){
        $PathtoDelete = [System.IO.Path]::GetFullPath($($Script:Settings.WebPackagesDownloadLocation))
        Write-informationMessage -Message "Deleting existing files in $PathtoDelete"
        if (Test-Path $PathtoDelete) {
            $DeletionErrors = Show-Spinner -Message "Deleting files" -ScriptBlock {
                $PathtoDeletetoUse = Join-Path $using:PathtoDelete "\*"
                Remove-Item $PathtoDeletetoUse -Recurse -ErrorAction Continue 2>&1
            }      
        }
    }
    
    If ($DeletionErrors) {
        Write-ErrorMessage "Unable to delete files!"
        Write-InformationMessage $DeletionErrors
        Exit
    }
     
}