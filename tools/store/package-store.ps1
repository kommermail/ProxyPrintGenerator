# package-store.ps1
# Builds the Microsoft Store package: release\ProxyPrintGenerator-<version>.msix.
# Upload it in Partner Center; the Store signs it, so no certificate is needed.
#
#   powershell -ExecutionPolicy Bypass -File tools\store\package-store.ps1             build the .msix for the Store
#   powershell -ExecutionPolicy Bypass -File tools\store\package-store.ps1 -TestSign   also sign it with a test certificate,
#                                                                                       to install and try it on this PC
#
# The app's Store identity comes from tools\store\store.json (see STORE.md).
# The version is the csproj <Version> with .0 added (the Store wants x.y.z.0).
# Nothing is downloaded except Microsoft's packaging tools, from NuGet, once.

param([switch] $TestSign)

$ErrorActionPreference = 'Stop'
$store = $PSScriptRoot
$root = Split-Path -Parent (Split-Path -Parent $store)
$version = ([xml](Get-Content "$root\ProxyPrintGenerator.csproj")).Project.PropertyGroup.Version | Select-Object -First 1
$identity = Get-Content "$store\store.json" -Raw | ConvertFrom-Json
$work = Join-Path $root "..\release\store"
$msix = Join-Path $root "..\release\ProxyPrintGenerator-$version.msix"

# 1. Microsoft's packaging tools (MakeAppx, SignTool), from NuGet.
dotnet restore "$store\sdktools.proj" --verbosity quiet
if ($LASTEXITCODE -ne 0) { throw "Couldn't get the Windows SDK build tools from NuGet" }
$nuget = if ($env:NUGET_PACKAGES) { $env:NUGET_PACKAGES } else { Join-Path $env:USERPROFILE '.nuget\packages' }
$makeappx = Get-ChildItem "$nuget\microsoft.windows.sdk.buildtools" -Recurse -Filter makeappx.exe |
    Where-Object { $_.Directory.Name -eq 'x64' } | Select-Object -First 1
$signtool = Get-ChildItem "$nuget\microsoft.windows.sdk.buildtools" -Recurse -Filter signtool.exe |
    Where-Object { $_.Directory.Name -eq 'x64' } | Select-Object -First 1
if (-not $makeappx) { throw "MakeAppx wasn't in the build tools package" }

# 2. The app as a folder (not one single file: the Store installs a
#    folder, and the GitHub updater only works on the single file build).
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
$app = Join-Path $work 'app'
dotnet publish "$root\ProxyPrintGenerator.csproj" -c Release -r win-x64 --self-contained true -p:DebugType=none -o $app
if ($LASTEXITCODE -ne 0) { throw "dotnet publish failed" }

# 3. Tile and Store logos, drawn from the app icon.
Add-Type -AssemblyName System.Drawing
$icon = [System.Drawing.Image]::FromFile("$root\Assets\Images\icon-256.png")
function New-Logo([string] $name, [int] $w, [int] $h, [double] $fill) {
    $bmp = New-Object System.Drawing.Bitmap $w, $h
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.Clear([System.Drawing.Color]::Transparent)
    $side = [int]([Math]::Min($w, $h) * $fill)
    $g.DrawImage($icon, [int](($w - $side) / 2), [int](($h - $side) / 2), $side, $side)
    $g.Dispose()
    New-Item -ItemType Directory -Force (Join-Path $app 'Images') | Out-Null
    $bmp.Save((Join-Path $app "Images\$name"), [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}
New-Logo 'StoreLogo.png' 50 50 1.0
New-Logo 'Square44x44Logo.png' 44 44 1.0
New-Logo 'Square150x150Logo.png' 150 150 0.8
New-Logo 'Wide310x150Logo.png' 310 150 0.8
$icon.Dispose()

# 4. The manifest, filled in.
$manifest = (Get-Content "$store\AppxManifest.template.xml" -Raw).
    Replace('{{Name}}', $identity.Name).
    Replace('{{Publisher}}', [Security.SecurityElement]::Escape($identity.Publisher)).
    Replace('{{PublisherDisplayName}}', [Security.SecurityElement]::Escape($identity.PublisherDisplayName)).
    Replace('{{Version}}', "$version.0")
[IO.File]::WriteAllText((Join-Path $app 'AppxManifest.xml'), $manifest, (New-Object Text.UTF8Encoding $false))

# 5. Pack it.
if (Test-Path $msix) { Remove-Item $msix }
$packLog = & $makeappx.FullName pack /d $app /p $msix /o
if ($LASTEXITCODE -ne 0) { $packLog | Write-Host; throw "MakeAppx failed" }
$msix = (Resolve-Path $msix).Path
Write-Host "Built $msix"
Write-Host ("SHA-256 " + (Get-FileHash $msix -Algorithm SHA256).Hash.ToLowerInvariant())

# 6. Optional: sign with a test certificate whose name matches the
#    manifest's Publisher, so it installs on this PC.
if ($TestSign) {
    if (-not $signtool) { throw "SignTool wasn't in the build tools package" }
    $subject = $identity.Publisher
    $cert = Get-ChildItem Cert:\CurrentUser\My | Where-Object { $_.Subject -eq $subject -and $_.NotAfter -gt (Get-Date) } | Select-Object -First 1
    if (-not $cert) {
        $cert = New-SelfSignedCertificate -Type Custom -Subject $subject -KeyUsage DigitalSignature `
            -FriendlyName 'ProxyPrintGenerator test signing' -CertStoreLocation Cert:\CurrentUser\My `
            -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')
    }
    $cer = Join-Path $work 'test-certificate.cer'
    Export-Certificate -Cert $cert -FilePath $cer | Out-Null
    & $signtool.FullName sign /fd SHA256 /sha1 $cert.Thumbprint /s My $msix
    if ($LASTEXITCODE -ne 0) { throw "SignTool failed" }
    Write-Host ""
    Write-Host "Signed with a test certificate. To install it on this PC, once, in an administrator PowerShell:"
    Write-Host "  Import-Certificate -FilePath '$((Resolve-Path $cer).Path)' -CertStoreLocation Cert:\LocalMachine\TrustedPeople"
    Write-Host "Then (any PowerShell):"
    Write-Host "  Add-AppxPackage '$((Resolve-Path $msix).Path)'"
}
