function Get-IssuesPriortoRunningImage {
    param (
   
    )
    
    Remove-Variable -Name 'WPF_Window_Issues_*'
    
    $WPF_WindowIssues = Get-XAML -WPFPrefix 'WPF_Window_Issues_' -XMLFile '.\Assets\WPF\Window_IssuesFoundBeforeProcessing.xaml'  -ActionsPath '.\Assets\UIActions\IssueReporting\' -AddWPFVariables
    
    if ($Script:GUICurrentStatus.ProcessImageStatus -eq $false){
        $WPF_Window_Issues_Datagrid.ItemsSource  = $Script:GUICurrentStatus.IssuesFoundBeforeProcessing.DefaultView
        Set-WindowSizetoScreen -Window $WPF_WindowIssues # Shrinks the window to fit small screens. The content scrolls.
        $WPF_WindowIssues.ShowDialog() | out-null
    }
    
}

