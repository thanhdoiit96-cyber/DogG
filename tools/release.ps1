# Run in Windows PowerShell as the same Windows user for each release.
[CmdletBinding()]
param([switch]$InitKey, [switch]$Deploy, [string]$Godot="godot")
$ErrorActionPreference="Stop"
$root=Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root
Add-Type -AssemblyName System.Security
$keyDir=Join-Path $env:LOCALAPPDATA "RedMesaPublisher"
$secret=Join-Path $keyDir "release.dpapi"
$public=Join-Path $root "update_key.pem"
$rsa=New-Object System.Security.Cryptography.RSACryptoServiceProvider(3072, (New-Object System.Security.Cryptography.CspParameters(24)))
$rsa.PersistKeyInCsp=$false
$scope=[Security.Cryptography.DataProtectionScope]::CurrentUser
if ($InitKey) {
    if ((Test-Path -LiteralPath $public) -or (Test-Path -LiteralPath $secret)) {throw "Signing key already exists"}
    [IO.Directory]::CreateDirectory($keyDir) | Out-Null
    $protected=[Security.Cryptography.ProtectedData]::Protect($rsa.ExportCspBlob($true),$null,$scope)
    [IO.File]::WriteAllBytes($secret,$protected)
} else {
    $raw=[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($secret),$null,$scope)
    $rsa.ImportCspBlob($raw)
    [Array]::Clear($raw,0,$raw.Length)
}
function Format-Base64Url($bytes) {
    return [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+','-').Replace('/','_')
}
$pub=$rsa.ExportParameters($false)
$pem=node -e "const [n,e]=process.argv.slice(1);console.log(require('node:crypto').createPublicKey({key:{kty:'RSA',n,e},format:'jwk'}).export({type:'spki',format:'pem'}))" (Format-Base64Url $pub.Modulus) (Format-Base64Url $pub.Exponent)
if ($LASTEXITCODE -ne 0) {throw "Cannot export public key"}
$keyText=($pem -join [char]10).Trim()
if ($InitKey) {
    [IO.File]::WriteAllText($public,$keyText+[char]10,[Text.Encoding]::ASCII)
    Write-Host "Initialized Windows user signing key and update_key.pem"
    return
}
if ([IO.File]::ReadAllText($public).Replace([string][char]13,"").Trim() -cne $keyText) {throw "Signing key mismatch"}

$version=[int](Get-Content release.txt -Raw)
if ($version -lt 10000) {throw "Invalid build"}
$staging=Join-Path $root "build\updates"
[IO.Directory]::CreateDirectory($staging) | Out-Null
$tmp=Join-Path $root "build\client.pck"
& $Godot --headless --path . --export-pack Windows $tmp
if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $tmp)) {throw "PCK export failed"}
$hash=(Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash.ToLowerInvariant()
$size=(Get-Item -LiteralPath $tmp).Length
if ($size -gt 24MB) {throw "PCK exceeds client download limit"}
$payload=@{channel="windows-g47-1";build=$version;size=$size;sha256=$hash} | ConvertTo-Json -Compress
$bytes=[Text.Encoding]::UTF8.GetBytes($payload)
$signature=$rsa.SignData($bytes,"SHA256")
$rsa.Dispose()
$json=@{payload=$payload;signature=[Convert]::ToBase64String($signature)} | ConvertTo-Json -Compress
[IO.File]::WriteAllText((Join-Path $staging 'latest.json'),$json,[Text.Encoding]::ASCII)
Copy-Item -LiteralPath $tmp -Destination (Join-Path $staging "$hash.pck") -Force
Remove-Item -LiteralPath $tmp
[IO.File]::WriteAllText((Join-Path $staging '_headers'),"/latest.json"+[char]10+"  Cache-Control: no-store"+[char]10,[Text.Encoding]::ASCII)
# Publish only the current content hash. Rechecking latest.json recovers a stale download.
Get-ChildItem -LiteralPath $staging -File | Where-Object {$_.Name -match '^[0-9a-f]{64}\.pck$' -and $_.BaseName -ne $hash} | Remove-Item -Force
if ((Get-ChildItem -LiteralPath $staging -Force | Where-Object {$_.Name -notin @("latest.json","_headers","$hash.pck")})) {throw "Unexpected files in staging directory"}
Write-Host "Signed build $version ($size bytes): $hash"
if ($Deploy) {
    Set-Location -LiteralPath (Join-Path $root "server")
    $env:NODE_USE_SYSTEM_CA="1"
    $env:WRANGLER_SEND_METRICS="false"
    & .\node_modules\.bin\wrangler.cmd deploy --config updates.toml
    if ($LASTEXITCODE -ne 0) {throw "Deployment failed"}
}
