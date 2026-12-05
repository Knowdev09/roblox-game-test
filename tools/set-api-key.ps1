<#
Stores the Open Cloud API key as this GitHub repo's ROBLOX_API_KEY secret.
The key is read from hidden input and piped to `gh secret set`, so it never
shows on screen, in the terminal history, or on a command line.

Run it yourself in a terminal at the repo root (not through Claude):
    powershell -ExecutionPolicy Bypass -File tools/set-api-key.ps1
#>
$ErrorActionPreference = "Stop"

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
	throw "The GitHub CLI (gh) isn't on PATH. Install it, then open a new terminal."
}
gh auth status *> $null
if ($LASTEXITCODE -ne 0) {
	throw "Sign in to GitHub first with: gh auth login"
}

$secure = Read-Host -AsSecureString "Paste the Open Cloud API key (it stays hidden), then press Enter"
$key = [System.Net.NetworkCredential]::new("", $secure).Password
# A terminal in bracketed paste mode wraps pasted text in these invisible
# markers, and a hidden prompt keeps them as part of the input.
$key = ($key -replace "\e\[20[01]~", "").Trim()
if ($key.Length -eq 0) {
	throw "No key was entered, so nothing was stored."
}
if ($key -notmatch "^[\x21-\x7E]+$") {
	throw "The key contains spaces, line breaks, or hidden characters. Copy it again from the Creator Dashboard."
}

# Piping a string to a native command appends a line break that gh stores as part
# of the secret, so the key is written to gh's input directly instead.
$startInfo = [System.Diagnostics.ProcessStartInfo]::new("gh", "secret set ROBLOX_API_KEY")
$startInfo.RedirectStandardInput = $true
$startInfo.UseShellExecute = $false
$process = [System.Diagnostics.Process]::Start($startInfo)
$process.StandardInput.Write($key)
$process.StandardInput.Close()
$process.WaitForExit()
if ($process.ExitCode -ne 0) {
	throw "gh secret set failed, so the key wasn't stored."
}
Write-Host "Stored ROBLOX_API_KEY. GitHub only ever shows its name from now on."
