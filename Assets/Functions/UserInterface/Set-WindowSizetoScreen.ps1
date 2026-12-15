function Set-WindowSizetoScreen {
    param (
        $Window
    )
    
    # If the screen is too small for the window (e.g. small screens or high display scaling), shrink the window to fit and centre it on the screen.
    # The window's content must be in a ScrollViewer so it can still be reached.
    $WorkArea = [System.Windows.SystemParameters]::WorkArea
    if (($Window.Width -gt $WorkArea.Width) -or ($Window.Height -gt $WorkArea.Height)){
        $Window.Width = [math]::Min($Window.Width, $WorkArea.Width)
        $Window.Height = [math]::Min($Window.Height, $WorkArea.Height)
        $Window.WindowStartupLocation = "Manual"
        $Window.Left = $WorkArea.Left + (($WorkArea.Width - $Window.Width) / 2)
        $Window.Top = $WorkArea.Top + (($WorkArea.Height - $Window.Height) / 2)
    }
}
