function Compare-FileHash {
    param (
        $FiletoCheck,
        $HashtoCheck,
        $RunParallel
    )

    If ($RunParallel -eq $false){
        Write-InformationMessage -Message "Checking hash for file: $FiletoCheck"
    }
    
    $HashChecked = Get-FileHash $FiletoCheck -Algorithm MD5
    $HashtoReport = $HashChecked.Hash
    
    if ($HashChecked.Hash -eq $HashtoCheck) {
        return
    } 
    else{ 
        return "Hash mismatch! Hash expected was: $HashtoCheck. Hash found was: $HashtoReport"
    }

}