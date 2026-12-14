function Import-P96Settings {
    [CmdletBinding(DefaultParameterSetName = "Path")]
    [Alias("Parse-P96File")]
    param(
        [Parameter(Mandatory = $true, Position = 0, ParameterSetName = "Path")]
        [string]$Path,

        [Parameter(Mandatory = $true, ParameterSetName = "Bytes")]
        [byte[]]$Bytes
    )

    if ($PSCmdlet.ParameterSetName -eq "Path") {
        if (-not (Test-Path -LiteralPath $Path)) {
            throw "Picasso96 settings file not found: '$Path'"
        }
        $Bytes = [System.IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $Path).ProviderPath)
    }

    $len = $Bytes.Length
    if ($null -eq $Bytes -or $len -lt 12) {
        throw "Input data is too small to be a valid IFF P96S file."
    }

    # Fast header check (FORM .... P96S)
    if ($Bytes[0] -ne 0x46 -or $Bytes[1] -ne 0x4F -or $Bytes[2] -ne 0x52 -or $Bytes[3] -ne 0x4D -or
        $Bytes[8] -ne 0x50 -or $Bytes[9] -ne 0x39 -or $Bytes[10] -ne 0x36 -or $Bytes[11] -ne 0x53) {
        throw "Invalid Picasso96 settings file. Header is not FORM .... P96S."
    }

    $latin1 = [System.Text.Encoding]::GetEncoding("ISO-8859-1")
    $resolutions = [System.Collections.Generic.List[object]]::new()

    $settings = [PSCustomObject]@{
        PSTypeName     = "Picasso96.Settings"
        Annotation     = $null
        SettingsHeader = $null
        MonitorInfo    = $null
        BoardName      = $null
        Resolutions    = $resolutions
        ChunkOrder     = [System.Collections.Generic.List[string]]::new()
    }

    $offset = 12
    $currentResolution = $null

    while ($offset + 8 -le $len) {
        $c0 = [char]$Bytes[$offset]
        $c1 = [char]$Bytes[$offset + 1]
        $c2 = [char]$Bytes[$offset + 2]
        $c3 = [char]$Bytes[$offset + 3]
        $chunkName = "$c0$c1$c2$c3"

        if (-not $settings.ChunkOrder.Contains($chunkName) -or $chunkName -eq 'RSHD') {
            $settings.ChunkOrder.Add($chunkName)
        }

        $chunkLen = ([int]$Bytes[$offset + 4] -shl 24) -bor ([int]$Bytes[$offset + 5] -shl 16) -bor ([int]$Bytes[$offset + 6] -shl 8) -bor [int]$Bytes[$offset + 7]
        $ds = $offset + 8

        if ($c0 -eq 'S' -and $c1 -eq 'T' -and $c2 -eq 'H' -and $c3 -eq 'D') {
            # STHD (38 bytes)
            $bType = [uint32](([uint32]$Bytes[$ds] -shl 24) -bor ([uint32]$Bytes[$ds+1] -shl 16) -bor ([uint32]$Bytes[$ds+2] -shl 8) -bor [uint32]$Bytes[$ds+3])
            $lOrd  = [uint16](([uint16]$Bytes[$ds+4] -shl 8) -bor [uint16]$Bytes[$ds+5])
            $rawSel= ([int]$Bytes[$ds+6] -shl 8) -bor [int]$Bytes[$ds+7]
            $lSel  = if ($rawSel -ge 0x8000) { [int16]($rawSel - 0x10000) } else { [int16]$rawSel }

            # Fast null-terminated string extraction using Array.IndexOf (compatible with PS 5.1 & PS 7+)
            $nullIdx = [System.Array]::IndexOf($Bytes, [byte]0, $ds + 8, 30)
            $strLen = if ($nullIdx -ge 0) { $nullIdx - ($ds + 8) } else { 30 }
            $nameStr = if ($strLen -gt 0) { $latin1.GetString($Bytes, $ds + 8, $strLen) } else { "" }

            $settings.SettingsHeader = [PSCustomObject]@{
                PSTypeName    = "Picasso96.SettingsHeader"
                BoardType     = $bType
                LocalOrdering = $lOrd
                LastSelected  = $lSel
                Name          = $nameStr
            }
        }
        elseif ($c0 -eq 'R' -and $c1 -eq 'S' -and $c2 -eq 'H' -and $c3 -eq 'D') {
            # RSHD (36 bytes) - Resolution Header
            $did   = [uint32](([uint32]$Bytes[$ds] -shl 24) -bor ([uint32]$Bytes[$ds+1] -shl 16) -bor ([uint32]$Bytes[$ds+2] -shl 8) -bor [uint32]$Bytes[$ds+3])
            $w     = [uint16](([uint16]$Bytes[$ds+4] -shl 8) -bor [uint16]$Bytes[$ds+5])
            $h     = [uint16](([uint16]$Bytes[$ds+6] -shl 8) -bor [uint16]$Bytes[$ds+7])
            $rawAct= ([int]$Bytes[$ds+8] -shl 8) -bor [int]$Bytes[$ds+9]
            $act   = ($rawAct -ne 0)
            $rawSel= ([int]$Bytes[$ds+10] -shl 8) -bor [int]$Bytes[$ds+11]
            $lSel  = if ($rawSel -ge 0x8000) { [int16]($rawSel - 0x10000) } else { [int16]$rawSel }
            $flags = [uint16](([uint16]$Bytes[$ds+12] -shl 8) -bor [uint16]$Bytes[$ds+13])

            $nullIdx = [System.Array]::IndexOf($Bytes, [byte]0, $ds + 14, 22)
            $strLen = if ($nullIdx -ge 0) { $nullIdx - ($ds + 14) } else { 22 }
            $rName = if ($strLen -gt 0) { $latin1.GetString($Bytes, $ds + 14, $strLen) } else { "" }

            $currentResolution = [PSCustomObject]@{
                PSTypeName    = "Picasso96.Resolution"
                DisplayID     = $did
                DisplayIDHex  = ("0x{0:X8}" -f $did)
                Width         = $w
                Height        = $h
                Active        = $act
                RawActive     = $rawAct
                LastSelected  = $lSel
                Flags         = $flags
                Name          = $rName
                Modes         = [System.Collections.Generic.List[object]]::new()
            }
            $resolutions.Add($currentResolution)
        }
        elseif ($c0 -eq 'M' -and $c1 -eq 'I' -and $c2 -eq 'H' -and $c3 -eq 'D') {
            # MIHD (34 bytes) - ModeInfo Record
            $rawOc = ([int]$Bytes[$ds] -shl 8) -bor [int]$Bytes[$ds+1]
            $oc    = if ($rawOc -ge 0x8000) { [int16]($rawOc - 0x10000) } else { [int16]$rawOc }
            $rawAct= ([int]$Bytes[$ds+2] -shl 8) -bor [int]$Bytes[$ds+3]
            $act   = ($rawAct -ne 0)
            $w     = [uint16](([uint16]$Bytes[$ds+4] -shl 8) -bor [uint16]$Bytes[$ds+5])
            $h     = [uint16](([uint16]$Bytes[$ds+6] -shl 8) -bor [uint16]$Bytes[$ds+7])
            $depth = [byte]$Bytes[$ds+8]
            $flags = [byte]$Bytes[$ds+9]
            $htot  = [uint16](([uint16]$Bytes[$ds+10] -shl 8) -bor [uint16]$Bytes[$ds+11])
            $hblk  = [uint16](([uint16]$Bytes[$ds+12] -shl 8) -bor [uint16]$Bytes[$ds+13])
            $hsst  = [uint16](([uint16]$Bytes[$ds+14] -shl 8) -bor [uint16]$Bytes[$ds+15])
            $hssz  = [uint16](([uint16]$Bytes[$ds+16] -shl 8) -bor [uint16]$Bytes[$ds+17])
            $hskew = [byte]$Bytes[$ds+18]
            $heskew= [byte]$Bytes[$ds+19]
            $vtot  = [uint16](([uint16]$Bytes[$ds+20] -shl 8) -bor [uint16]$Bytes[$ds+21])
            $vblk  = [uint16](([uint16]$Bytes[$ds+22] -shl 8) -bor [uint16]$Bytes[$ds+23])
            $vsst  = [uint16](([uint16]$Bytes[$ds+24] -shl 8) -bor [uint16]$Bytes[$ds+25])
            $vssz  = [uint16](([uint16]$Bytes[$ds+26] -shl 8) -bor [uint16]$Bytes[$ds+27])
            $num   = [byte]$Bytes[$ds+28]
            $den   = [byte]$Bytes[$ds+29]
            $pclk  = [uint32](([uint32]$Bytes[$ds+30] -shl 24) -bor ([uint32]$Bytes[$ds+31] -shl 16) -bor ([uint32]$Bytes[$ds+32] -shl 8) -bor [uint32]$Bytes[$ds+33])

            $refreshHz = 0.0
            if ($htot -gt 0 -and $vtot -gt 0 -and $pclk -gt 0) {
                $refreshHz = [Math]::Round(($pclk / ([double]$htot * [double]$vtot)), 2)
            }

            $mode = [PSCustomObject]@{
                PSTypeName    = "Picasso96.ModeInfo"
                OpenCount     = $oc
                Active        = $act
                RawActive     = $rawAct
                Width         = $w
                Height        = $h
                Depth         = $depth
                Flags         = $flags
                HorTotal      = $htot
                HorBlankSize  = $hblk
                HorSyncStart  = $hsst
                HorSyncSize   = $hssz
                HorSyncSkew   = $hskew
                HorEnableSkew = $heskew
                VerTotal      = $vtot
                VerBlankSize  = $vblk
                VerSyncStart  = $vsst
                VerSyncSize   = $vssz
                Numerator     = $num
                Denominator   = $den
                PixelClock    = $pclk
                RefreshRateHz = $refreshHz
            }

            if ($null -ne $currentResolution) {
                $currentResolution.Modes.Add($mode)
            }
        }
        elseif ($c0 -eq 'B' -and $c1 -eq 'D' -and $c2 -eq 'N' -and $c3 -eq 'M') {
            # BDNM
            $maxLen = [Math]::Min(32, $chunkLen)
            $nullIdx = [System.Array]::IndexOf($Bytes, [byte]0, $ds, $maxLen)
            $strLen = if ($nullIdx -ge 0) { $nullIdx - $ds } else { $maxLen }
            $bName = if ($strLen -gt 0) { $latin1.GetString($Bytes, $ds, $strLen) } else { "" }
            $settings.BoardName = [PSCustomObject]@{
                PSTypeName   = "Picasso96.BoardName"
                Name         = $bName
            }
        }
        elseif ($c0 -eq 'M' -and $c1 -eq 'N' -and $c2 -eq 'T' -and $c3 -eq 'R') {
            # MNTR (48 bytes)
            $nullIdx = [System.Array]::IndexOf($Bytes, [byte]0, $ds, 32)
            $strLen = if ($nullIdx -ge 0) { $nullIdx - $ds } else { 32 }
            $mName = if ($strLen -gt 0) { $latin1.GetString($Bytes, $ds, $strLen) } else { "" }
            $hsMin = [uint32](([uint32]$Bytes[$ds+32] -shl 24) -bor ([uint32]$Bytes[$ds+33] -shl 16) -bor ([uint32]$Bytes[$ds+34] -shl 8) -bor [uint32]$Bytes[$ds+35])
            $hsMax = [uint32](([uint32]$Bytes[$ds+36] -shl 24) -bor ([uint32]$Bytes[$ds+37] -shl 16) -bor ([uint32]$Bytes[$ds+38] -shl 8) -bor [uint32]$Bytes[$ds+39])
            $vsMin = [uint16](([uint16]$Bytes[$ds+40] -shl 8) -bor [uint16]$Bytes[$ds+41])
            $vsMax = [uint16](([uint16]$Bytes[$ds+42] -shl 8) -bor [uint16]$Bytes[$ds+43])
            $mflags= [uint32](([uint32]$Bytes[$ds+44] -shl 24) -bor ([uint32]$Bytes[$ds+45] -shl 16) -bor ([uint32]$Bytes[$ds+46] -shl 8) -bor [uint32]$Bytes[$ds+47])

            $settings.MonitorInfo = [PSCustomObject]@{
                PSTypeName   = "Picasso96.MonitorInfo"
                Name         = $mName
                HSyncMin     = $hsMin
                HSyncMax     = $hsMax
                VSyncMin     = $vsMin
                VSyncMax     = $vsMax
                Flags        = $mflags
            }
        }
        elseif ($c0 -eq 'A' -and $c1 -eq 'N' -and $c2 -eq 'N' -and $c3 -eq 'O') {
            # ANNO (Amiga version comment, begins with null   byte per OS convention)
            $annoStr = $latin1.GetString($Bytes, $ds, $chunkLen).Trim([char]0)
            $settings.Annotation = [PSCustomObject]@{
                PSTypeName = "Picasso96.Annotation"
                Text       = $annoStr
            }
        }

        $offset += 8 + $chunkLen
        if ($chunkLen % 2 -ne 0) { $offset++ }
    }

    return $settings
}