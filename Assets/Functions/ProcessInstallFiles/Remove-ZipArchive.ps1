function Remove-ZipArchive {
    param (
        [Parameter(Mandatory)]
        $ParentObject,

        [Parameter(Mandatory)]
        [string]$PropertyName
    )

    $prop = $ParentObject.PSObject.Properties[$PropertyName]
    if ($null -ne $prop -and $null -ne $prop.Value) {
        $obj = $prop.Value

        foreach ($childProp in $obj.PSObject.Properties) {
            if ($childProp.Value -is [System.IDisposable]) {
                $childProp.Value.Dispose()
            }
        }

        if ($obj -is [System.IDisposable]) {
            $obj.Dispose()
        }

        $prop.Value = $null
        Remove-Variable -Name obj -ErrorAction SilentlyContinue
    }

    # [GC]::Collect()
    # [GC]::WaitForPendingFinalizers()
    # [GC]::Collect()
}