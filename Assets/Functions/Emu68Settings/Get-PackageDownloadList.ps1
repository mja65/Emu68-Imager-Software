function Get-PackageDownloadList {
    param (        
      $ValidPackages
    )
    
    $SourceTypesforDownload = @('Web - Aminet', 'Web - Github', 'Web', 'Web - AminetSearch','Web - Github Emu68 Documentation',"Web - WHDLoadWrapper")

    $PackageSourcesforDL =  (Get-InputFileCSV -CSV 'PackageSources').where({ 
        $ValidPackages[$_.PackageName].PackageSelected -eq $true -and $_.SourceType -in $SourceTypesforDownload
    })

    $TotalSources = (
        $(foreach ($Source in $PackageSourcesforDL){
            [PSCustomObject]@{
                PackageName = $Source.PackageName
                SourceType = $Source.SourceType
                SourceLocation = $Source.SourceLocation
                OutputLocation = Join-PathMulti $Script:Settings.WebPackagesDownloadLocation $Source.SourceLocation -UseFullPath -ExtendedPrefix
                URL = $Source.URL
                AlwaysDownload = $Source.AlwaysDownload
                GithubReleaseType = $Source.GithubReleaseType
                GithubName = $Source.GithubName
                GithubNameExclude = $Source.GithubNameExclude
                GithubSortTagPrefix = $Source.GithubSortTagPrefix
                GithubSortSemanticVersion = $Source.GithubSortSemanticVersion
                GithubMinimumPublishedDate =  If ([string]::IsNullOrWhiteSpace($Source.GithubMinimumPublishedDate)) { $null } else { ([datetime]::FromOADate($Source.GithubMinimumPublishedDate)).ToString('yyyy-MM-dd') }
                GithubRelease = $Source.GithubRelease
                UpdatePackageSearchTerm = $Source.UpdatePackageSearchTerm
                UpdatePackageSearchResultLimit = $Source.UpdatePackageSearchResultLimit
                UpdatePackageSearchExclusionTerm = $Source.UpdatePackageSearchExclusionTerm
                UpdatePackageSearchMinimumDate = $Source.UpdatePackageSearchMinimumDate
                BackupURL = $Source.BackupURL
                PerformHashCheck = [bool]::Parse($Source.PerformHashCheck)
                Hash = $Source.Hash
                ArchiveinArchiveName = $Source.ArchiveinArchiveName
                DownloadFileFlag = $null
                RevisedDownloadURL = $null
            }
        })
    )

    $ListofFieldstoGroup = $TotalSources[0].psobject.Properties.Name | Where-Object { $_ -notin 'PackageName', 'ArchiveinArchiveName' }
    
    $TotalSourcesGrouped = $TotalSources | Group-Object -Property $ListofFieldstoGroup | ForEach-Object {
        $mergedObject = $_.Group[0].psobject.Copy()
        $mergedObject.PackageName = $_.Group.PackageName -join ', '
        $mergedObject.ArchiveinArchiveName = ($_.Group.ArchiveinArchiveName | Where-Object { $_ }) -join ', '
        $mergedObject
    }

    return $TotalSourcesGrouped    
    
}
