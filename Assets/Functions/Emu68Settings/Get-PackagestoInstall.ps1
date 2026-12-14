function Get-PackagestoInstall {
    param (
        [Switch]$Emu68Only
    )
    
    if ($Script:GUICurrentStatus.AvailablePackagesNeedingGeneration -eq "TRUE"){
        Get-SelectablePackages
        $Script:GUICurrentStatus.AvailablePackagesNeedingGeneration = "FALSE"
    }
    elseif ($Script:GUICurrentStatus.AvailablePackagesNeedingGeneration -eq "KeepInstallPaths"){
        Get-SelectablePackages -KeepInstallStatus
        $Script:GUICurrentStatus.AvailablePackagesNeedingGeneration = "FALSE"
    }
      

    $PackageStatus = @{}
 
    If ($Emu68Only) {
        
        $AdditionalPackagesList = @(
            (Get-ConfigurablePackages -Emu68Packages).where({
                $_.Contains("Core Files") -or $_.Contains("Emu68 Cmdline") -or $_.Contains("Emu68 ConfigTXT")
            })
        )

        $PackagesList = (Get-InputFileCSV -CSV 'Packages').Where({ $_.PackageName -in $AdditionalPackagesList })
        
    }
    
    else {
        
        $AllowedTypes = @("Mandatory Package", "Selectable Package - DefaultInstall","Selectable Package")
        $AdditionalPackagesList = @()
        $AdditionalPackagesList += Get-ConfigurablePackages -Emu68Packages
        $AdditionalPackagesList += Get-ConfigurablePackages -USBStackPackages
        $AdditionalPackagesList += Get-ConfigurablePackages -GenetPackages
        $AdditionalPackagesList += Get-ConfigurablePackages -PoseidonPackages
        $AdditionalPackagesList += Get-ConfigurablePackages -NetworkStackPackages
        $AdditionalPackagesList += Get-ConfigurablePackages -MUIPackages 
        $AdditionalPackagesList += Get-ConfigurablePackages -AHIPackages 
        $AdditionalPackagesList += Get-ConfigurablePackages -DiskTypePackages 
        $AdditionalPackagesList += Get-ConfigurablePackages -RTG
        $PackagesList = (Get-InputFileCSV -CSV 'Packages').Where({ (($_.PackageName -in $AdditionalPackagesList) -or ($_.PackageType -in $AllowedTypes)) })
        
        $OSInstall = [PSCustomObject]@{
            PackageType = "Mandatory Package"
            PackagetoRemove = $null
            PackageName  = "OS Install"
            PackageNameFriendlyName = $null
            PackageNameGroup = $null
            PackageNameDescription = $null
            PackageURL = $null
            PackageAuthor = $null
            UserDefinableInstallPath = $false
            PackageDefaultDrive = $null
            PackageDefaultPath = $null
        }
        
        $PackagesList += $OSInstall 
        
    }
    
    $PackagesList.foreach({
        $IsSelected = ($_.PackageType -in @("Mandatory Package","Emu68","RTG","Genet","MUI","AHI","NetworkStack","Poseidon","USB Stack","UserFile","DiskType"))
        $PackageStatus[$_.PackageName] = [PSCustomObject]@{    
            PackageType = $_.PackageType 
            PackageSelected = $IsSelected
        }                
    }) 

    if (-not $Emu68Only){
        $Script:GUIActions.AvailablePackages.DefaultView | ForEach-Object {
            if ($PackageStatus[$_.PackageName] -and $_.PackageNameUserSelected -eq $true) {
                $PackageStatus[$_.PackageName].PackageSelected = $true      
            }
        }
    }

    return $PackageStatus

}

