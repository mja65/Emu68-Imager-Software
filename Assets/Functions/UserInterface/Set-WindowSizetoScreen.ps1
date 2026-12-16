function Set-WindowSizetoScreen {
    param (
        $Window
    )
    
    # Once the window has opened, make sure it fits on the screen (monitor) it opened on. Windows that already fit are not changed.
    # - If the screen is too small for the window (e.g. small screens or high display scaling), shrink the window to fit and centre it.
    #   The window's content must be in a ScrollViewer so it can still be reached.
    # - If part of the window is off the screen (some windows open at a fixed position, or where Windows chooses), move it back on.
    # This is done when the window has opened, because with more than one monitor Windows can open it on any of them.
    $Window.Add_Loaded({
        # Work area (screen minus taskbar) of the monitor the window is on, converted to WPF units
        $Screen = [System.Windows.Forms.Screen]::FromHandle((New-Object System.Windows.Interop.WindowInteropHelper($this)).Handle)
        $FromDevice = [System.Windows.PresentationSource]::FromVisual($this).CompositionTarget.TransformFromDevice
        $TopLeft = $FromDevice.Transform([System.Windows.Point]::new($Screen.WorkingArea.Left, $Screen.WorkingArea.Top))
        $BottomRight = $FromDevice.Transform([System.Windows.Point]::new($Screen.WorkingArea.Right, $Screen.WorkingArea.Bottom))
        $WorkArea = [System.Windows.Rect]::new($TopLeft, $BottomRight)

        $Width = $this.ActualWidth
        $Height = $this.ActualHeight
        if (($Width -gt $WorkArea.Width) -or ($Height -gt $WorkArea.Height)){
            $Width = [math]::Min($Width, $WorkArea.Width)
            $Height = [math]::Min($Height, $WorkArea.Height)
            $this.Width = $Width
            $this.Height = $Height
            $this.Left = $WorkArea.Left + (($WorkArea.Width - $Width) / 2)
            $this.Top = $WorkArea.Top + (($WorkArea.Height - $Height) / 2)
        }
        if ($this.Left + $Width -gt $WorkArea.Right){
            $this.Left = $WorkArea.Right - $Width
        }
        if ($this.Top + $Height -gt $WorkArea.Bottom){
            $this.Top = $WorkArea.Bottom - $Height
        }
        if ($this.Left -lt $WorkArea.Left){
            $this.Left = $WorkArea.Left
        }
        if ($this.Top -lt $WorkArea.Top){
            $this.Top = $WorkArea.Top
        }
    })
}