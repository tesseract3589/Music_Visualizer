param(
    [string[]] $Category,
    [ValidateSet('both', 'default', 'compatibility', 'mobile', 'all')]
    [string] $Renderer = 'both',
    [string] $Godot = $env:GODOT,
    [switch] $List
)

# Leave categories independent so UI changes do not start decoders or GPU tests.
$groups = [ordered]@{
    ui          = @('visualizer', 'messages', 'localization', 'mobile')
    settings    = @('scene_presets', 'session')
    piano       = @('piano_render', 'impact_light')
    bars        = @('frequency_bars', 'artwork', 'bar_render')
    flow        = @('noise_flow')
    audio       = @('audio_formats')
    midi        = @('midi')
    sync        = @('auto_sync')
    performance = @('benchmark_piano_drop')
}
if ($List -or !$Category) {
    foreach ($name in $groups.Keys) { Write-Output "$name  $($groups[$name] -join ', ')" }
    return
}

$selected = foreach ($name in $Category) {
    if (!$groups.Contains($name)) { throw "Unknown category '$name'. Use -List." }
    $groups[$name]
}
if (!$Godot) {
    $Godot = (Get-Command godot -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    if (!$Godot) {
        $Godot = (Get-ChildItem -Path 'C:\GodotEngine' -Filter 'Godot*console.exe' -File -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending | Select-Object -First 1).FullName
    }
}
if (!$Godot) { throw 'Specify -Godot or set the GODOT environment variable.' }

$project = Split-Path -Parent $PSScriptRoot
foreach ($test in ($selected | Select-Object -Unique)) {
    $benchmark = $test -eq 'benchmark_piano_drop'
    $file = if ($benchmark) { "$test.gd" } else { "test_$test.gd" }
    $frames = if ($benchmark) { 2000 } elseif ($test -in @('auto_sync', 'artwork')) { 1800 } else { 600 }
    $modes = @('headless')
    if ($test -in @('piano_render', 'impact_light', 'bar_render', 'noise_flow', 'benchmark_piano_drop')) {
        if ($Renderer -eq 'all') { $modes = @('default', 'mobile', 'compatibility') }
        elseif ($Renderer -ne 'both') { $modes = @($Renderer) }
        elseif ($benchmark) { $modes = @('default') }
        else { $modes = @('default', 'compatibility') }
    }
    foreach ($mode in $modes) {
        $options = @('--path', $project, '--log-file', ".godot/$test-$mode.log", '--quit-after', $frames)
        if ($mode -eq 'headless') { $options += '--headless' }
        else { $options += @('--windowed', '--resolution', '1280x720', '--audio-driver', 'Dummy', '--disable-vsync') }
        if ($mode -eq 'compatibility') { $options += @('--rendering-method', 'gl_compatibility') }
        if ($mode -eq 'mobile') { $options += @('--rendering-method', 'mobile', '--rendering-driver', 'vulkan') }
        Write-Output "[$mode] $file"
        $output = & $Godot @options -s "tests/$file" 2>&1
        $code = $LASTEXITCODE
        $output | ForEach-Object { Write-Output "$_" }
        # Godot may return 0 after an assertion stops the script or --quit-after expires.
        $marker = if ($benchmark) { 'Noise Flow dense: frame' } else { 'checks passed|Audio filters passed' }
        $log = $output -join "`n"
        if ($mode -eq 'mobile' -and $log -notmatch ' - (Forward )?Mobile - ') {
            throw "Mobile renderer unavailable for $file"
        }
        if ($code -ne 0 -or $log -match 'ERROR:|Assertion failed' -or $log -notmatch $marker) {
            throw "Failed $file ($mode)"
        }
    }
}
