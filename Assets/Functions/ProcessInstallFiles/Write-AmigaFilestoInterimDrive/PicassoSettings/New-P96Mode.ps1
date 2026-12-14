function New-P96Mode {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, Position = 0)]
        [int]$Width,

        [Parameter(Mandatory = $true, Position = 1)]
        [int]$Height,

        [Parameter(Mandatory = $false)]
        [int]$Depth = 8,

        [Parameter(Mandatory = $false)]
        [double]$RefreshRateHz = 60.0,

        [Parameter(Mandatory = $false)]
        [byte]$Flags = 0
    )

    $t = Get-P96Timings -Width $Width -Height $Height -RefreshRateHz $RefreshRateHz

    return [PSCustomObject]@{
        PSTypeName    = "Picasso96.ModeInfo"
        OpenCount     = [int16]0
        Active        = $true
        Width         = [uint16]$Width
        Height        = [uint16]$Height
        Depth         = [byte]$Depth
        Flags         = [byte]$Flags
        HorTotal      = $t.HorTotal
        HorBlankSize  = $t.HorBlankSize
        HorSyncStart  = $t.HorSyncStart
        HorSyncSize   = $t.HorSyncSize
        HorSyncSkew   = $t.HorSyncSkew
        HorEnableSkew = $t.HorEnableSkew
        VerTotal      = $t.VerTotal
        VerBlankSize  = $t.VerBlankSize
        VerSyncStart  = $t.VerSyncStart
        VerSyncSize   = $t.VerSyncSize
        Numerator     = [byte]0
        Denominator   = [byte]0
        PixelClock    = $t.PixelClock
        RefreshRateHz = $t.RefreshRateHz
    }
}