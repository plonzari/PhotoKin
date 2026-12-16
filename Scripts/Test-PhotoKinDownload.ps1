$ErrorActionPreference = 'Stop'
$root = Join-Path ([System.IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$fixture = New-Item -ItemType Directory -Path $root
$hash = '039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81'
function Invoke-RestMethod($Uri) {
    if ($Uri.EndsWith('build.json')) {
        return @{ build = '23'; attempt = '1'; version = '1.0.0'; commit = 'fixture'; sha256 = $hash }
    }
    return [pscustomobject]@{
        prerelease = $true
        draft = $false
        tag_name = 'experimental-23-1'
        assets = @([pscustomobject]@{ name = 'PhotoKin-unsigned.ipa' }, [pscustomobject]@{ name = 'PhotoKin-unsigned.ipa.sha256' })
    }
}
function Invoke-WebRequest([switch]$UseBasicParsing, $Uri, $OutFile) {
    if ($OutFile) {
        [IO.File]::WriteAllBytes($OutFile, [byte[]](1, 2, 3))
    } else {
        $filename = [IO.Path]::GetFileNameWithoutExtension($Uri)
        if ($wrong) { $filename = 'PhotoKin.ipa' }
        return @{ Content = "$hash  $filename" }
    }
}
$script = Join-Path $PSScriptRoot 'Get-PhotoKin.ps1'
try {
    $wrong = $true
    try {
        & $script -Destination $root -Experimental
        throw 'Accepted wrong checksum filename'
    } catch {
        if ($_.Exception.Message -ne 'Unexpected checksum file.') { throw }
    }
    $wrong = $false
    & $script -Destination $root -Tag experimental-23-1
    & $script -Destination $root
    try {
        & $script -Destination $root
        throw 'Allowed overwrite'
    } catch {
        if ($_.Exception.Message -notlike 'File already exists*') { throw }
    }
} finally {
    foreach ($file in 'PhotoKin.ipa', 'PhotoKin-unsigned.ipa') {
        $path = Join-Path $fixture.FullName $file
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path }
    }
    Remove-Item -LiteralPath $fixture.FullName
}
