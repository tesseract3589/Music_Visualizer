$ErrorActionPreference = 'Stop'
$framework = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
& "$framework\csc.exe" /nologo /optimize+ /target:winexe /platform:anycpu `
    "/out:$PSScriptRoot\DecodeImage.exe" `
    "/r:$framework\System.Xaml.dll" `
    "/r:$framework\WPF\WindowsBase.dll" `
    "/r:$framework\WPF\PresentationCore.dll" `
    "$PSScriptRoot\DecodeImage.cs"
if ($LASTEXITCODE -ne 0) { throw 'DecodeImage build failed.' }
