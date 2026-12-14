function Get-BackdropPrefs {
    param (
        $SourceBytes,
        [Switch]$BackdropTRUE,
        [Switch]$BackdropFALSE
    )
    
    # $SourcePath = "E:\Emulators\Amiga Files\Hard Drives\OS32\Prefs\Env-Archive\Sys\WBConfig.prefs"
    # $SourceBytes = [System.Byte[]][System.IO.File]::ReadAllBytes($SourcePath)
    
    if ($BackdropTRUE){
        $HexData = '01'
    }
    elseif ($BackdropFALSE){
        $HexData = '00'
    }

    $StartOffset = 51

    for ($i = 0; $i -lt $HexData.Length; $i += 2) {
        $HexPair = $HexData.Substring($i, 2)
        $CurrentOffset = $StartOffset + ($i / 2)
        [System.Byte]$NewByte = [System.Convert]::ToByte($HexPair, 16)
        $SourceBytes[$CurrentOffset] = $NewByte
    }
    
    return $SourceBytes 
        
}



