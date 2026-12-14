function Get-ScreenModePrefs {
    param(
        [uint32]$DisplayID = 0x00020000, # Default DisplayID (e.g., standard PAL/NTSC or mode ID)
        [uint16]$Width = 640,
        [uint16]$Height = 256,
        [uint16]$Depth = 2,
        [uint16]$Control = 0 # Bit 0: Autoscroll
    )

    function Get-BigEndianBytes32([uint32]$val) {
        $b = [BitConverter]::GetBytes($val)
        if ([BitConverter]::IsLittleEndian) { [Array]::Reverse($b) }
        return $b
    }

    function Get-BigEndianBytes16([uint16]$val) {
        $b = [BitConverter]::GetBytes($val)
        if ([BitConverter]::IsLittleEndian) { [Array]::Reverse($b) }
        return $b
    }

    $IFFHeader = [System.Collections.Generic.List[byte]]::new()
    # FORM magic (4 bytes)
    $IFFHeader.AddRange([byte[]][System.Text.Encoding]::ASCII.GetBytes("FORM"))
    # File Length (4 bytes, Big-Endian)
    # Total file size is 48 bytes. File length field equals total size minus 8 bytes = 40 (0x00000028).
    $IFFHeader.AddRange([byte[]](Get-BigEndianBytes32 40))
    # Form Type 'PREF' (4 bytes)
    $IFFHeader.AddRange([byte[]][System.Text.Encoding]::ASCII.GetBytes("PREF"))
    
    $SCRMChunk = [System.Collections.Generic.List[byte]]::new()
    $SCRMChunk.AddRange([byte[]][System.Text.Encoding]::ASCII.GetBytes("SCRM"))
    # Chunk Length (4 bytes, Big-Endian) - Payload is exactly 28 bytes
    $SCRMChunk.AddRange([byte[]](Get-BigEndianBytes32 28))

    $Payload = [System.Collections.Generic.List[byte]]::new()
    # --- Payload Structure (ScreenModePrefs: 28 bytes) ---
    # sm_Reserved[4] (16 bytes / sixteen zero bytes)
    $Payload.AddRange([byte[]]::new(16))
    
    # sm_DisplayID (4 bytes, ULONG)
    $Payload.AddRange([byte[]](Get-BigEndianBytes32 $DisplayID))
    # sm_Width (2 bytes, UWORD)
    $Payload.AddRange([byte[]](Get-BigEndianBytes16 $Width))
    # sm_Height (2 bytes, UWORD)
    $Payload.AddRange([byte[]](Get-BigEndianBytes16 $Height))
    # sm_Depth (2 bytes, UWORD)
    $Payload.AddRange([byte[]](Get-BigEndianBytes16 $Depth))
    # sm_Control (2 bytes, UWORD)
    $Payload.AddRange([byte[]](Get-BigEndianBytes16 $Control))

    $Combined = [byte[]]$IFFHeader.ToArray() + [byte[]]$SCRMChunk.ToArray() + [byte[]]$Payload.ToArray()
    return $Combined

}