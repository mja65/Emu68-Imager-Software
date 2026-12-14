function Export-P96Settings {
    param(
        [PSCustomObject]$P96Object,
        [string]$Path,
        [switch]$AsBytes
    )

    # $P96Object = $P96Settings
    # $Path = "\\?\C:\Users\Matt\OneDrive\Documents\DiskPartitioner\Temp\InterimAmigaDrives\System\Devs\Picasso96Settings"

    $latin1 = [System.Text.Encoding]::GetEncoding("ISO-8859-1")

    function Write-U32([System.IO.Stream]$s, [uint32]$val) {
        $s.WriteByte([byte](($val -shr 24) -band 0xFF))
        $s.WriteByte([byte](($val -shr 16) -band 0xFF))
        $s.WriteByte([byte](($val -shr 8) -band 0xFF))
        $s.WriteByte([byte]($val -band 0xFF))
    }
    function Write-U16([System.IO.Stream]$s, [uint16]$val) {
        $s.WriteByte([byte](($val -shr 8) -band 0xFF))
        $s.WriteByte([byte]($val -band 0xFF))
    }
    function Write-I16([System.IO.Stream]$s, [int]$val) {
        $s.WriteByte([byte](($val -shr 8) -band 0xFF))
        $s.WriteByte([byte]($val -band 0xFF))
    }
    function Write-PaddedString([System.IO.Stream]$s, [string]$str, [int]$fixedLen) {
        $b = if (-not [string]::IsNullOrEmpty($str)) { $latin1.GetBytes($str) } else { [byte[]]@() }
        $copyLen = [Math]::Min($b.Length, $fixedLen)
        if ($copyLen -gt 0) {
            $s.Write($b, 0, $copyLen)
        }
        for ($i = $copyLen; $i -lt $fixedLen; $i++) {
            $s.WriteByte(0)
        }
    }

    # Build chunks in memory
    $bodyMs = [System.IO.MemoryStream]::new()

    # 1. ANNO
    if ($P96Object.Annotation) {
        $aBytes = $(
            $annoText = if ($P96Object.Annotation -is [string]) { $P96Object.Annotation } else { [string]$P96Object.Annotation.Text }
            if (-not [string]::IsNullOrEmpty($annoText)) {
                $needsLeadingNull = (-not $annoText.StartsWith([char]0)) -and $annoText.StartsWith('$VER:')
                $fullStr = if ($needsLeadingNull) { [char]0 + $annoText } else { $annoText }
                $latin1.GetBytes($fullStr)
            } 
            else {
                $null
            })
        
        if ($aBytes -and $aBytes.Length -gt 0) {
            $bodyMs.Write([byte[]]@(0x41, 0x4E, 0x4E, 0x4F), 0, 4) # 'ANNO'
            Write-U32 $bodyMs $aBytes.Length
            $bodyMs.Write($aBytes, 0, $aBytes.Length)
            if ($aBytes.Length % 2 -ne 0) { $bodyMs.WriteByte(0) }
        }
    }

    # 2. STHD
    if ($P96Object.SettingsHeader) {
        $sh = $P96Object.SettingsHeader
        $bodyMs.Write([byte[]]@(0x53, 0x54, 0x48, 0x44), 0, 4) # 'STHD'
        Write-U32 $bodyMs 38
        Write-U32 $bodyMs ([uint32]$sh.BoardType)
        Write-U16 $bodyMs ([uint16]$sh.LocalOrdering)
        Write-I16 $bodyMs ([int]$sh.LastSelected)
        Write-PaddedString $bodyMs $sh.Name 30
    }

    # 3 & 4. MNTR and BDNM chunk ordering
    # In MoniTool (and settings files with monitor specs), MNTR comes before BDNM.
    # If ChunkOrder explicitly contains BDNM before MNTR, preserve that;
    # otherwise default to canonical MoniTool order: MNTR before BDNM.
    $writeBDNM = {
        if ($P96Object.BoardName) {
            $bn = $P96Object.BoardName
            $bnStr = if ($bn -is [string]) { $bn } else { [string]$bn.Name }
            $bodyMs.Write([byte[]]@(0x42, 0x44, 0x4E, 0x4D), 0, 4) # 'BDNM'
            Write-U32 $bodyMs 32
            Write-PaddedString $bodyMs $bnStr 32
        }
    }

    $writeMNTR = {
        if ($P96Object.MonitorInfo) {
            $mi = $P96Object.MonitorInfo
            $bodyMs.Write([byte[]]@(0x4D, 0x4E, 0x54, 0x52), 0, 4) # 'MNTR'
            Write-U32 $bodyMs 48
            Write-PaddedString $bodyMs $mi.Name 32
            Write-U32 $bodyMs ([uint32]$mi.HSyncMin)
            Write-U32 $bodyMs ([uint32]$mi.HSyncMax)
            Write-U16 $bodyMs ([uint16]$mi.VSyncMin)
            Write-U16 $bodyMs ([uint16]$mi.VSyncMax)
            Write-U32 $bodyMs ([uint32]$mi.Flags)
        }
    }

    $writeMntrFirst = $true
    if ($P96Object.ChunkOrder) {
        $bdnmPos = $P96Object.ChunkOrder.IndexOf('BDNM')
        $mntrPos = $P96Object.ChunkOrder.IndexOf('MNTR')
        if ($bdnmPos -ge 0 -and $mntrPos -ge 0 -and $bdnmPos -lt $mntrPos) {
            $writeMntrFirst = $false
        }
    }

    if ($writeMntrFirst) {
        & $writeMNTR
        & $writeBDNM
    } else {
        & $writeBDNM
        & $writeMNTR
    }

    # 5. RSHD and MIHD
    if ($P96Object.Resolutions) {
        foreach ($res in $P96Object.Resolutions) {
            $bodyMs.Write([byte[]]@(0x52, 0x53, 0x48, 0x44), 0, 4) # 'RSHD'
            Write-U32 $bodyMs 36
            Write-U32 $bodyMs ([uint32]$res.DisplayID)
            Write-U16 $bodyMs ([uint16]$res.Width)
            Write-U16 $bodyMs ([uint16]$res.Height)
            $rActVal = if ($null -ne $res.RawActive -and (($res.RawActive -ne 0) -eq [bool]$res.Active)) {
                [int]$res.RawActive
            } else {
                if ($res.Active) { -1 } else { 0 }
            }
            Write-I16 $bodyMs $rActVal
            Write-I16 $bodyMs ([int]$res.LastSelected)
            Write-U16 $bodyMs ([uint16]$res.Flags)
            Write-PaddedString $bodyMs $res.Name 22

            if ($res.Modes) {
                foreach ($m in $res.Modes) {
                    $bodyMs.Write([byte[]]@(0x4D, 0x49, 0x48, 0x44), 0, 4) # 'MIHD'
                    Write-U32 $bodyMs 34
                    Write-I16 $bodyMs ([int]$m.OpenCount)
                    $mActVal = if ($null -ne $m.RawActive -and (($m.RawActive -ne 0) -eq [bool]$m.Active)) {
                        [int]$m.RawActive
                    } else {
                        if ($m.Active) { -1 } else { 0 }
                    }
                    Write-I16 $bodyMs $mActVal
                    Write-U16 $bodyMs ([uint16]$m.Width)
                    Write-U16 $bodyMs ([uint16]$m.Height)
                    $bodyMs.WriteByte([byte]$m.Depth)
                    $bodyMs.WriteByte([byte]$m.Flags)
                    Write-U16 $bodyMs ([uint16]$m.HorTotal)
                    Write-U16 $bodyMs ([uint16]$m.HorBlankSize)
                    Write-U16 $bodyMs ([uint16]$m.HorSyncStart)
                    Write-U16 $bodyMs ([uint16]$m.HorSyncSize)
                    $bodyMs.WriteByte([byte]$m.HorSyncSkew)
                    $bodyMs.WriteByte([byte]$m.HorEnableSkew)
                    Write-U16 $bodyMs ([uint16]$m.VerTotal)
                    Write-U16 $bodyMs ([uint16]$m.VerBlankSize)
                    Write-U16 $bodyMs ([uint16]$m.VerSyncStart)
                    Write-U16 $bodyMs ([uint16]$m.VerSyncSize)
                    $bodyMs.WriteByte([byte]$m.Numerator)
                    $bodyMs.WriteByte([byte]$m.Denominator)
                    Write-U32 $bodyMs ([uint32]$m.PixelClock)
                }
            }
        }
    }

    $bodyBytes = $bodyMs.ToArray()
    $bodyMs.Close()

    # Create FORM <Len> P96S
    $formLen = [uint32]($bodyBytes.Length + 4)
    $finalMs = [System.IO.MemoryStream]::new($bodyBytes.Length + 12)
    $finalMs.Write([byte[]]@(0x46, 0x4F, 0x52, 0x4D), 0, 4) # 'FORM'
    Write-U32 $finalMs $formLen
    $finalMs.Write([byte[]]@(0x50, 0x39, 0x36, 0x53), 0, 4) # 'P96S'
    $finalMs.Write($bodyBytes, 0, $bodyBytes.Length)

    $finalBytes = $finalMs.ToArray()
    $finalMs.Close()

    if (-not [string]::IsNullOrEmpty($Path)) {
        Copy-BytestoFile -Bytes $finalBytes -DestinationPath $path
    }

    if ($AsBytes -or [string]::IsNullOrEmpty($Path)) {
        return ,$finalBytes
    }
}