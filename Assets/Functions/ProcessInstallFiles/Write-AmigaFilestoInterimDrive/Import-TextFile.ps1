function Import-TextFile {
    param (
        $ImportFileBytes,
        $SystemType,
        [Switch]$LineFeeds
    )

    # Decode bytes based on target system type
    if ($SystemType -eq 'PC'){
        $Data = ([System.Text.Encoding]::UTF8.GetString($ImportFileBytes)) -split "`n"
    }
    elseif ($SystemType -eq 'Amiga'){
        $Data = ([System.Text.Encoding]::GetEncoding('iso-8859-1').GetString($ImportFileBytes)) -split "`n"
    }
    
    # Process line feeds if requested
    if ($LineFeeds){
        $DataRevised = New-Object System.Collections.Generic.List[System.Object]
        foreach ($Line in $Data){
            $DataRevised.Add("$line`n")
        }
        return $DataRevised
    }
    
    return $Data
}
