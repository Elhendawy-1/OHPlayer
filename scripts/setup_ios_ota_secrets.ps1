param(
  [Parameter(Mandatory = $true)]
  [string]$P12Path,

  [Parameter(Mandatory = $true)]
  [string]$P12Password,

  [Parameter(Mandatory = $true)]
  [string]$ProfilePath,

  [string]$Repo = "Elhendawy-1/OHPlayer",

  [string]$Tag = ""
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $P12Path)) {
  throw "Certificate file not found: $P12Path"
}
if (-not (Test-Path -LiteralPath $ProfilePath)) {
  throw "Provisioning profile not found: $ProfilePath"
}

gh auth status | Out-Null

$p12Base64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $P12Path)))
$profileBase64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $ProfilePath)))

$p12Base64 | gh secret set IOS_P12_BASE64 -R $Repo
$P12Password | gh secret set IOS_P12_PASSWORD -R $Repo
$profileBase64 | gh secret set IOS_PROVISION_PROFILE_BASE64 -R $Repo

Write-Host "Uploaded IOS_P12_BASE64, IOS_P12_PASSWORD, and IOS_PROVISION_PROFILE_BASE64 to $Repo."

if ($Tag -ne "") {
  git tag -a $Tag -m "OH Player $Tag (with signed iOS OTA)"
  git push origin $Tag
  Write-Host "Pushed tag $Tag — GitHub Actions will now build OHPlayer-iOS-signed.ipa and enable Safari OTA automatically."
}
