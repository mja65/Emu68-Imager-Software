function Get-GUIPartitionOriginInWindow {
    param (
        $Element
    )

    # Returns the top left corner of the element relative to the main window's root grid ($WPF_Window_Main), in WPF units.
    # This is the same reference point Get-MouseCoordinatesRelativetoWindow uses for the mouse.
    # Returns $null if the element is not currently laid out (e.g. its page is not shown).

    try {
        if (-not $Element.IsVisible){
            return $null
        }
        return $Element.TransformToAncestor($WPF_Window_Main).Transform([System.Windows.Point]::new(0,0))
    }
    catch {
        return $null
    }

}
