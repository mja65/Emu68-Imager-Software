function Get-P96Timings {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, Position = 0)]
        [int]$Width,

        [Parameter(Mandatory = $true, Position = 1)]
        [int]$Height,

        [Parameter(Mandatory = $false)]
        [double]$RefreshRateHz = 60.0
    )

    # Horizontal timings must be multiples of 8 in Picasso96 hardware drivers
    $hFrontPorch = [Math]::Max(16, [int]([Math]::Round(($Width * 0.04) / 8.0) * 8))
    $hSyncWidth  = [Math]::Max(32, [int]([Math]::Round(($Width * 0.08) / 8.0) * 8))
    $hBackPorch  = [Math]::Max(48, [int]([Math]::Round(($Width * 0.12) / 8.0) * 8))
    $hBlankSize  = $hFrontPorch + $hSyncWidth + $hBackPorch
    $hTotal      = $Width + $hBlankSize

    # Vertical timings
    $vFrontPorch = 3
    $vSyncWidth  = 4
    $vBackPorch  = 20
    $vBlankSize  = $vFrontPorch + $vSyncWidth + $vBackPorch
    $vTotal      = $Height + $vBlankSize

    # Pixel Clock in Hz = HorTotal * VerTotal * RefreshRate
    $pixelClock = [uint32][Math]::Round($hTotal * $vTotal * $RefreshRateHz)
    $actualRefresh = [Math]::Round(($pixelClock / ([double]$hTotal * [double]$vTotal)), 2)

    return [PSCustomObject]@{
        HorTotal      = [uint16]$hTotal
        HorBlankSize  = [uint16]$hBlankSize
        HorSyncStart  = [uint16]$hFrontPorch
        HorSyncSize   = [uint16]$hSyncWidth
        HorSyncSkew   = [byte]0
        HorEnableSkew = [byte]0
        VerTotal      = [uint16]$vTotal
        VerBlankSize  = [uint16]$vBlankSize
        VerSyncStart  = [uint16]$vFrontPorch
        VerSyncSize   = [uint16]$vSyncWidth
        PixelClock    = [uint32]$pixelClock
        RefreshRateHz = $actualRefresh
    }
}