function Get-MouseCoordinatesRelativetoWindow {
    param (


    )

    # Mouse position is taken from WPF, relative to the main window's root grid ($WPF_Window_Main), in WPF units.
    # This is correct at any display scaling, window size, border style or scroll position.
    # Get-AllGUIPartitionBoundaries measures the partitions relative to the same element.

    $GUICoordinates = [PSCustomObject]@{
        MousePositionX = $null
        MousePositionY = $null
        MousePositionRelativetoWindowX = $null
        MousePositionRelativetoWindowY = $null
        MouseButtons = $null
    }

    $MousePosition = [System.Windows.Input.Mouse]::GetPosition($WPF_Window_Main)

    $GUICoordinates.MousePositionX =  $MousePosition.X # Kept for compatibility (only used in a commented out debug line)
    $GUICoordinates.MousePositionY =  $MousePosition.Y
    $GUICoordinates.MousePositionRelativetoWindowX =  $MousePosition.X
    $GUICoordinates.MousePositionRelativetoWindowY =  $MousePosition.Y
    $GUICoordinates.MouseButtons = ([System.Windows.Forms.UserControl]::MouseButtons)
    return $GUICoordinates
}
