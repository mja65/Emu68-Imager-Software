function Update-Emu68ImagerDocumentation {
    param (
        $Emu68ImagerDocumentationContent,
        $Emu68ImagerDocumentationPath
    )

    # The first page is in Docs, the others are in Docs\html and all the images are in Docs\images
    if (([System.IO.Path]::GetFileName($Emu68ImagerDocumentationPath)) -eq "Emu68-Imager.html"){
        $PagePath = './html/'
        $ImagePath = './images/'
    }
    else {
        $PagePath = './'
        $ImagePath = '../images/'
    }

    $RevisedURLContent = foreach ($Line in $Emu68ImagerDocumentationContent){
        if ((([System.IO.Path]::GetFileName($Emu68ImagerDocumentationPath)) -eq "Emu68-Imager.html") -or (([System.IO.Path]::GetFileName($Emu68ImagerDocumentationPath)) -eq "index.html")) {
            $Line = $Line -replace '<a href="/Emu68-Imager/', '<a href="./html/'
            $Line = $Line -replace '<a href="https://mja65.github.io/Emu68-Imager/', '<a href="./index.html'
            $Line = $Line -replace '<img src="/Emu68-Imager/images' , '<img src="./images'                        
        }
        else{
            $Line = $Line -replace '<a href="/Emu68-Imager/', '<a href="../html/'
            $Line = $Line -replace '<a href="https://mja65.github.io/Emu68-Imager/', '<a href="../index.html'
            $Line = $Line -replace '<img src="/Emu68-Imager/images' , '<img src="../images'
        }
        $Line = $Line -replace 'href="([^":/]+)\.(md|html)(["#])', "href=`"$PagePath`$1.html`$3"
        $Line = $Line -replace 'src="images/(Version2/)?', "src=`"$ImagePath"
        $Line
    }

    return $RevisedURLContent

}
                             