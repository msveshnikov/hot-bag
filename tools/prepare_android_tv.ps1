$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$template = Join-Path $projectRoot 'android/build'
if (!(Test-Path -LiteralPath (Join-Path $template 'build.gradle'))) {
    throw 'Install the Android Gradle build template in Godot before preparing the Android TV resources.'
}

$overlay = Join-Path $projectRoot 'store/android_tv'
$flavor = Join-Path $template 'src/standard'
$drawable = Join-Path $flavor 'res/drawable-xhdpi'
[IO.Directory]::CreateDirectory($drawable) | Out-Null
Copy-Item -LiteralPath (Join-Path $overlay 'AndroidManifest.xml') -Destination $flavor
Copy-Item -LiteralPath (Join-Path $overlay 'tv_banner.png') -Destination $drawable
