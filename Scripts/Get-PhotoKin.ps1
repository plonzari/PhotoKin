[CmdletBinding()]
param(
    [string]$Destination = (Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Downloads')
)

$ErrorActionPreference = 'Stop'
$base = 'https://github.com/plonzari/PhotoKin/releases/latest/download'
$output = Join-Path $Destination 'PhotoKin.ipa'
if (Test-Path -LiteralPath $output) {
    throw "File already exists at $output. Move it or select another -Destination."
}

$temp = New-TemporaryFile
try {
    $checksum = (Invoke-WebRequest -UseBasicParsing -Uri "$base/PhotoKin.ipa.sha256").Content
    if ($checksum -is [byte[]]) {
        $checksum = [Text.Encoding]::ASCII.GetString($checksum)
    }
    if ($checksum.Trim() -notmatch '^([0-9a-f]{64})\s+PhotoKin\.ipa$') {
        throw 'Unexpected checksum file.'
    }
    $expected = $Matches[1]
    Invoke-WebRequest -UseBasicParsing -Uri "$base/PhotoKin.ipa" -OutFile $temp.FullName
    $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $temp.FullName).Hash
    if ($actual -ne $expected) {
        throw 'The downloaded IPA checksum differs. Retry if the latest release changed while downloading.'
    }
    New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    [IO.File]::Copy($temp.FullName, $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($output))
    Write-Output "Verified $output (SHA-256 $actual)"
} finally {
    Remove-Item -LiteralPath $temp.FullName
}
