Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
appFolder = fso.GetParentFolderName(WScript.ScriptFullName)
appScript = fso.BuildPath(appFolder, "AnkiVocabTray.ps1")
launcherScript = fso.BuildPath(appFolder, "Launch Anki Vocab Tray.ps1")
powershellPath = shell.ExpandEnvironmentStrings("%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe")
quote = Chr(34)

If Not fso.FileExists(appScript) Or Not fso.FileExists(launcherScript) Then
    MsgBox "The application files are incomplete. Extract the entire portable ZIP before starting the app.", vbCritical, "Anki Vocab Tray"
    WScript.Quit 1
End If

If Not fso.FileExists(powershellPath) Then
    MsgBox "Windows PowerShell could not be found: " & powershellPath, vbCritical, "Anki Vocab Tray"
    WScript.Quit 1
End If

command = quote & powershellPath & quote & " -NoLogo -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File " & quote & launcherScript & quote & " -AppScript " & quote & appScript & quote
On Error Resume Next
shell.Run command, 0, False
If Err.Number <> 0 Then
    MsgBox "Could not launch Anki Vocab Tray." & vbCrLf & "" & Err.Description, vbCritical, "Anki Vocab Tray"
    Err.Clear
End If
