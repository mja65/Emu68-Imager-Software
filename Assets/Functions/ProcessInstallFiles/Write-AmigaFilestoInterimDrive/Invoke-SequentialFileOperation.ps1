function Invoke-SequentialFileOperation {
    param(
        [PSCustomObject]$JobResultPayload,
        $JobNumber,
        $TotalJobs
    )
    # Iterate through the download results returned inside this specific thread's job object
    foreach ($Line in $JobResultPayload.DownloadResults) {
        if ($Line.DownloadSuccess -eq $true) {
            Write-InformationMessage -Message "($JobNumber/$TotalJobs) Completed download of file: $($Line.SourceLocation)" -NewLineBefore 
            Write-PackageInstallLines -SourceLocationToProcess $Line.OutputLocation -SourceType $Line.SourceType             
        }
    }
}