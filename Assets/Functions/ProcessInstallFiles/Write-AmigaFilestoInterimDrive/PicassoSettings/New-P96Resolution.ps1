function New-P96Resolution {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, Position = 0)]
        [int]$Width,

        [Parameter(Mandatory = $true, Position = 1)]
        [int]$Height,

        [Parameter(Mandatory = $false)]
        [double]$RefreshRateHz = 60.0,

        [Parameter(Mandatory = $false)]
        [int[]]$Depths = @(8, 16, 24, 32),

        [Parameter(Mandatory = $false)]
        [uint32]$DisplayID = 0,

        [Parameter(Mandatory = $false)]
        [string]$Name = ""
    )

    if ($DisplayID -eq 0) {
        # Default Amiga P96 DisplayID formula: 0x50001000 base
        $DisplayID = 0x50001000
    }
    if ([string]::IsNullOrEmpty($Name)) {
        $Name = "Custom:${Width}x${Height}"
    }

    $modes = [System.Collections.Generic.List[object]]::new()
    foreach ($d in $Depths) {
        $modes.Add((New-P96Mode -Width $Width -Height $Height -Depth $d -RefreshRateHz $RefreshRateHz))
    }

    return [PSCustomObject]@{
        PSTypeName   = "Picasso96.Resolution"
        DisplayID    = [uint32]$DisplayID
        DisplayIDHex = ("0x{0:X8}" -f $DisplayID)
        Width        = [uint16]$Width
        Height       = [uint16]$Height
        Active       = $true
        LastSelected = [int16]0
        Flags        = [uint16]$global:P96_RES_FLAGS.PUBLIC
        Name         = $Name
        Modes        = $modes
    }
}