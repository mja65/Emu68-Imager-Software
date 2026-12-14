function Get-AmigaGithubReleases {
    param (

    )
    
    try {
        $RawTSV = Invoke-RestMethod -Uri $Script:Settings.GithubReleaseCSVURL -UseBasicParsing -ErrorAction Stop    
    }
    catch {
        Write-ErrorMessage -Message "Cannot download list of Github files. Cannot Continue"
    }
    
    return $RawTSV | ConvertFrom-Csv -Delimiter ';'
    
}