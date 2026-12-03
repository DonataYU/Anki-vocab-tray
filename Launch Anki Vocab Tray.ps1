param(
    [Parameter(Mandatory = $true)]
    [string]$AppScript
)

$ErrorActionPreference = 'Stop'
$appDataPath = Join-Path $env:LOCALAPPDATA 'AnkiVocabTray'
$startupLog = Join-Path $appDataPath 'startup-errors.log'

try {
    if (-not (Test-Path -LiteralPath $AppScript -PathType Leaf)) {
        throw "Application script was not found: $AppScript"
    }
    & $AppScript
} catch {
    $message = $_ | Out-String
    try {
        if (-not (Test-Path -LiteralPath $appDataPath)) {
            [void](New-Item -ItemType Directory -Path $appDataPath -Force)
        }
        Add-Content -LiteralPath $startupLog -Value "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $message"
    } catch { }
    try {
        Add-Type -AssemblyName System.Windows.Forms
        [void][System.Windows.Forms.MessageBox]::Show(
            "Anki Vocab Tray could not start.`r`n`r`n$message`r`nDetails: $startupLog",
            'Anki Vocab Tray startup error',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        )
    } catch { }
}
