[CmdletBinding()]
param(
    [switch]$Experimental,
    [ValidatePattern('^experimental-[0-9]+-[0-9]+$')]
    [string]$Tag,
    [string]$Destination = (Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Downloads')
)

$ErrorActionPreference = 'Stop'
$base = 'https://github.com/plonzari/PhotoKin/releases/latest/download'
$name = 'PhotoKin.ipa'
if ($Tag) { $Experimental = $true }
if ($Experimental) {
    $releases = Invoke-RestMethod -Uri 'https://api.github.com/repos/plonzari/PhotoKin/releases?per_page=100'
    $candidate = $releases | Where-Object {
        (!$Tag -or $_.tag_name -ceq $Tag) -and $_.prerelease -and !$_.draft -and $_.tag_name -match '^experimental-[0-9]+-[0-9]+$' -and
        $_.assets.name -contains 'PhotoKin-unsigned.ipa' -and $_.assets.name -contains 'PhotoKin-unsigned.ipa.sha256'
    } | Sort-Object -Descending -Property { [long]($_.tag_name.Split('-')[1]) }, { [long]($_.tag_name.Split('-')[2]) } | Select-Object -First 1
    if (!$candidate) { throw 'No archived experimental build found.' }
    $base = "https://github.com/plonzari/PhotoKin/releases/download/$($candidate.tag_name)"
    $name = 'PhotoKin-unsigned.ipa'
    $manifest = Invoke-RestMethod -Uri "$base/build.json"
    if ("experimental-$($manifest.build)-$($manifest.attempt)" -ne $candidate.tag_name) {
        throw 'Unexpected build metadata.'
    }
    Write-Output "Experimental $($manifest.version) build $($manifest.build), commit $($manifest.commit)"
}
$output = Join-Path $Destination $name
if (Test-Path -LiteralPath $output) {
    throw "File already exists at $output. Move it or select another -Destination."
}

$temp = New-TemporaryFile
try {
    $checksum = (Invoke-WebRequest -UseBasicParsing -Uri "$base/$name.sha256").Content
    if ($checksum -is [byte[]]) {
        $checksum = [Text.Encoding]::ASCII.GetString($checksum)
    }
    $pattern = '^([0-9a-fA-F]{64})\s+' + [regex]::Escape($name) + '$'
    if ($checksum.Trim() -cnotmatch $pattern) {
        throw 'Unexpected checksum file.'
    }
    $expected = $Matches[1]
    Invoke-WebRequest -UseBasicParsing -Uri "$base/$name" -OutFile $temp.FullName
    $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $temp.FullName).Hash
    if ($Experimental -and $actual -ne $manifest.sha256) { throw 'Manifest checksum mismatch.' }
    if ($actual -ne $expected) {
        throw 'The downloaded IPA checksum differs. Retry if the latest release changed while downloading.'
    }
    New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    [IO.File]::Copy($temp.FullName, $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($output))
    Write-Output "Verified $output (SHA-256 $actual)"
} finally {
    Remove-Item -LiteralPath $temp.FullName
}
