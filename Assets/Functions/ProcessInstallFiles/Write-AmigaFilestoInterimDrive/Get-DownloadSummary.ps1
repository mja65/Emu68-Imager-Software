function Get-DownloadSummary {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, ValueFromPipeline)]
        [PSCustomObject[]]$Results
    )

    process {
        foreach ($threadResult in $Results) {
            foreach ($fileResult in $threadResult.DownloadResults) {
                # Extract the last message or any errors for quick context
                $validationMessage = ($fileResult.DownloadDetails |Where-Object { $_.Type -eq 'ValidationMethod' }).Message -join '; '
                $errorMessages = ($fileResult.DownloadDetails | Where-Object { $_.Type -eq 'Error' }).Message -join '; '

                [PSCustomObject]@{
                    ThreadID         = $fileResult.Thread
                    FileName         = [System.IO.Path]::GetFileName($fileResult.SourceLocation)
                    DownloadFileFlag = $fileResult.DownloadFileFlag
                    Success          = $fileResult.DownloadSuccess
                    Duration         = $fileResult.ElapsedTime
                    Message          = if ($fileResult.DownloadSuccess -eq $true) { $validationMessage } else { $errorMessages }
                }
            }
        }
    }
}