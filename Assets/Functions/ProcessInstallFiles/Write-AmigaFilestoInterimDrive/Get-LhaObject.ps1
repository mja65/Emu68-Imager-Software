function Get-LhaObject {
    param (
        $Path,
        $Bytes,
        $ReplacementCharacter = '_'
        )

        If ($Path){
            $Object = [AmigaLha.LhaEngine]::OpenArchive($Path, $ReplacementCharacter, $false)
        }
        elseif ($Bytes){
            $Object = [AmigaLha.LhaEngine]::OpenArchive($Bytes, $ReplacementCharacter, $false)            
        }

        return $Object
        
    }
