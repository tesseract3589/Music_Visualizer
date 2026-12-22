# Rebuild the standalone Windows x64 helper from pinned upstream sources.
$ErrorActionPreference = 'Stop'
$build = (New-Item -ItemType Directory -Force -Path "$PSScriptRoot\..\..\.godot\opus-build").FullName

function Get-OpusDependency([string]$url, [string]$sha256) {
    $name = ([uri]$url).Segments[-1]
    if (!(Test-Path -LiteralPath $name)) {
        curl.exe -fsSL --proto '=https' --proto-redir '=https' --retry 2 -o $name $url
        if ($LASTEXITCODE) { throw "Download failed: $name" }
    }
    if ((Get-FileHash -LiteralPath $name -Algorithm SHA256).Hash -ne $sha256) {
        throw "Checksum mismatch: $name"
    }
    tar.exe -xf $name
    if ($LASTEXITCODE) { throw "Extraction failed: $name" }
}

Push-Location $build
try {
    Get-OpusDependency 'https://downloads.xiph.org/releases/ogg/libogg-1.3.6.tar.gz' '83e6704730683d004d20e21b8f7f55dcb3383cdf84c0daedf30bde175f774638'
    Get-OpusDependency 'https://downloads.xiph.org/releases/opus/opus-1.6.1.tar.gz' '6ffcb593207be92584df15b32466ed64bbec99109f007c82205f0194572411a1'
    Get-OpusDependency 'https://downloads.xiph.org/releases/opus/opusfile-0.12.tar.gz' '118d8601c12dd6a44f52423e68ca9083cc9f2bfe72da7a8c1acb22a80ae3550b'
    Get-OpusDependency 'https://ziglang.org/download/0.14.1/zig-x86_64-windows-0.14.1.zip' '554f5378228923ffd558eac35e21af020c73789d87afeabf4bfd16f2e6feed2c'

    $ogg = 'libogg-1.3.6'
    $opus = 'opus-1.6.1'
    $file = 'opusfile-0.12'
    $sources = @("$PSScriptRoot\DecodeOpus.c", "$ogg/src/bitwise.c", "$ogg/src/framing.c",
        "$file/src/info.c", "$file/src/internal.c", "$file/src/opusfile.c", "$file/src/stream.c")
    # Use upstream's portable floating-point source lists, without CPU-specific encoders.
    foreach ($part in 'opus', 'silk', 'celt') {
        $makefile = (Get-Content -Raw "$opus/$($part)_sources.mk") -replace '\\\r?\n', ' '
        foreach ($line in $makefile.Split([char]10)) {
            if ($line -match '^\w+?_SOURCES(?:_FLOAT)?\s*=\s*(.+)') {
                foreach ($source in $Matches[1].Trim() -split '\s+') { $sources += "$opus/$source" }
            }
        }
    }
    $flags = @('cc', '-target', 'x86_64-windows-gnu', '-O2', '-s', '-municode',
        '-ffunction-sections', '-fdata-sections', '-DOPUS_BUILD', '-DVAR_ARRAYS',
        '-DHAVE_LRINT', '-DHAVE_LRINTF', "-I$ogg/include", "-I$file/include", "-I$opus/include",
        "-I$opus", "-I$opus/celt", "-I$opus/silk", "-I$opus/silk/float")
    & '.\zig-x86_64-windows-0.14.1\zig.exe' @flags @sources -o DecodeOpus.exe
    if ($LASTEXITCODE) { throw "DecodeOpus build failed ($LASTEXITCODE)." }
    Copy-Item -LiteralPath 'DecodeOpus.exe' -Destination "$PSScriptRoot\DecodeOpus.exe"
    $notices = foreach ($lib in $ogg, $opus, $file) {
        $lib
        Get-Content -Encoding UTF8 "$lib/COPYING"
        ''
    }
    Set-Content -LiteralPath "$PSScriptRoot\Opus-LICENSE.txt" -Value $notices -Encoding UTF8
} finally {
    Pop-Location
}
