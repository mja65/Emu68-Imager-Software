function Get-LzxObject {
    param (
        $Path,
        $ReplacementCharacter = '_'
    )
    
    # $Path = "C:\Users\Matt\OneDrive\Documents\DiskPartitioner\Temp\WebPackagesDownload\DOpus417pre21.lzx"
    
    $FileBytes = [AmigaLzx.LzxEngine]::Open($Path, $ReplacementCharacter)
    return $FileBytes
}
    


