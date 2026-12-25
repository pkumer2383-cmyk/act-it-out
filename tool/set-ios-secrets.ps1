# set-ios-secrets.ps1
# Sets the 7 iOS signing secrets on BOTH app repos (Act It Out and Founder) in one run.
# Run it in PowerShell on the PC:  powershell -ExecutionPolicy Bypass -File .\set-ios-secrets.ps1
# Needs: the GitHub CLI signed in to pkumer2383-cmyk (check with: gh auth status)
#        and the original files: the Apple Distribution .p12, the App Store Connect API key (AuthKey_XXXX.p8),
#        and the two new profiles downloaded from developer.apple.com.
# Nothing is printed or saved: values go straight from your files to GitHub.

$ErrorActionPreference = "Stop"
$actItOut = "pkumer2383-cmyk/act-it-out"
$founder  = "pkumer2383-cmyk/founder-app"
$teamId   = "9248554UG3"
$roots    = @("$HOME\Downloads", "$HOME\Desktop", "$HOME\Documents", "D:\Forge")

function Find-One([string]$pattern, [string]$label) {
  $hits = @(foreach ($r in $roots) {
    if (Test-Path $r) { Get-ChildItem -Path $r -Filter $pattern -Recurse -Depth 5 -File -ErrorAction SilentlyContinue }
  }) | Sort-Object FullName -Unique
  if ($hits.Count -eq 0) { return (Read-Host "Couldn't find $label. Paste its full path") }
  Write-Host "`n${label}:"
  for ($i = 0; $i -lt $hits.Count; $i++) { Write-Host ("  {0}) {1}" -f ($i + 1), $hits[$i].FullName) }
  $pick = Read-Host "Pick a number (or paste a path)"
  if ($pick -match '^\d+$') { return $hits[[int]$pick - 1].FullName } else { return $pick.Trim('"') }
}
function B64([string]$path) { [Convert]::ToBase64String([IO.File]::ReadAllBytes($path)) }
function Put([string]$repo, [string]$name, [string]$value) {
  gh secret set $name --repo $repo --body $value | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "Setting $name on $repo failed" }
  Write-Host "  set $name on $repo"
}

gh auth status | Out-Null
if ($LASTEXITCODE -ne 0) { throw "Sign in first: gh auth login" }

$p12        = Find-One "*.p12" "Apple Distribution certificate (.p12, the one Between Us uses)"
$p8         = Find-One "AuthKey_*.p8" "App Store Connect API key (AuthKey_XXXX.p8)"
$aioProfile = Find-One "Act_It_Out_App_Store*.mobileprovision" "Act It Out App Store profile"
$fProfile   = Find-One "Founder_App_Store*.mobileprovision" "Founder App Store profile"

$keyId = [IO.Path]::GetFileNameWithoutExtension($p8) -replace '^AuthKey_', ''
Write-Host "`nAPI key ID from the file name: $keyId"
$issuer = Read-Host "Issuer ID (App Store Connect > Users and Access > Integrations > App Store Connect API, above the keys)"
$sec = Read-Host "Password for the .p12 file" -AsSecureString
$pw = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))

$shared = [ordered]@{
  APPLE_TEAM_ID                    = $teamId
  IOS_DISTRIBUTION_P12_BASE64      = (B64 $p12)
  IOS_DISTRIBUTION_P12_PASSWORD    = $pw
  APP_STORE_CONNECT_API_KEY_ID     = $keyId
  APP_STORE_CONNECT_ISSUER_ID      = $issuer.Trim()
  APP_STORE_CONNECT_API_KEY_BASE64 = (B64 $p8)
}
foreach ($repo in @($actItOut, $founder)) {
  Write-Host "`n$repo"
  foreach ($k in $shared.Keys) { Put $repo $k $shared[$k] }
}
Put $actItOut "IOS_PROVISIONING_PROFILE_BASE64" (B64 $aioProfile)
Put $founder  "IOS_PROVISIONING_PROFILE_BASE64" (B64 $fProfile)
$pw = $null

Write-Host "`nCheck: each repo should list 7 secrets."
gh secret list --repo $actItOut
gh secret list --repo $founder
