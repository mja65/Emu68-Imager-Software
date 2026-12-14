function Write-CustomAmigaKickstart {
    param (
        $Script
    )

    # $Script = $CapitolineScript

    Write-InformationMessage "Installing Capitoline if not already installed"
    if (-not (Get-StartupFiles -InstallTime "ProcessImage")){
        Write-WarningMessage -Message "Unable to install Capitoline! Reverting to standard Amiga kickstart ROM"
        return $false
    }
   
    $ProgramFullPath = Join-PathMulti $Script:ExternalProgramSettings.CapCLIPath "capcli.exe" -UseFullPath -ExtendedPrefix
    $ProgramPath =  [System.IO.Path]::GetFullPath($Script:ExternalProgramSettings.CapCLIPath)

    Show-Spinner -Message "Writing custom Rom" -ScriptBlock {
        Push-Location $using:ProgramPath
        $Output = $using:Script | & $using:ProgramFullPath
        Pop-Location 
    }    
       
    return $true

}
