function Get-ADFObject {
    param (
        $Path,
        $ReplacementCharacter = '_'
        )

        $ADFObject = New-Object AmigaAdf.UnAdfEngine
        $ADFObject.Load($Path, $ReplacementCharacter)
        return $ADFObject            

    }
