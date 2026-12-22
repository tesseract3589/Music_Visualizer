$ErrorActionPreference = 'Stop'
$framework = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
$metadata = "$env:WINDIR\System32\WinMetadata"
& "$framework\csc.exe" /nologo /optimize+ /target:exe /platform:anycpu `
    "/out:$PSScriptRoot\DecodeAudio.exe" `
    "/r:$framework\System.Runtime.dll" `
    "/r:$framework\System.Runtime.InteropServices.WindowsRuntime.dll" `
    "/r:$metadata\Windows.Foundation.winmd" `
    "/r:$metadata\Windows.Storage.winmd" `
    "/r:$metadata\Windows.Media.winmd" `
    "$PSScriptRoot\DecodeAudio.cs"
if ($LASTEXITCODE -ne 0) { throw 'DecodeAudio build failed.' }
