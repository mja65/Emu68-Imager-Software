function Get-ZipObject {
    param (
        $Path,
        $Bytes,
        $Password
    )
        
    If ($Path){
        $FileBytes = [PowerShellZip.ZipDecryptor]::Open($Path,$Password)
    }
    elseif ($Bytes){
        $FileBytes = [PowerShellZip.ZipDecryptor]::Open($Bytes,$Password)
    }


    return $FileBytes
    
}
