[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
$source = [Drawing.Image]::FromFile((Join-Path $root 'assets/images/aicos_logo.jpg'))
try {
    # Same whitespace crop as AicosLogo; artwork and source file are unchanged.
    $crop = [Drawing.RectangleF]::new($source.Width * .1875, $source.Height * .171, $source.Width * .625, $source.Height * .658)
    $targets = @(
        'android/app/src/main/res/mipmap-*/ic_launcher.png',
        'ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png',
        'macos/Runner/Assets.xcassets/AppIcon.appiconset/*.png',
        'web/favicon.png', 'web/icons/*.png'
    )
    $count = 0
    foreach ($pattern in $targets) {
        foreach ($file in @(Get-ChildItem -Path (Join-Path $root $pattern) -File)) {
            $current = [Drawing.Image]::FromFile($file.FullName)
            $width = $current.Width; $height = $current.Height; $current.Dispose()
            $bitmap = [Drawing.Bitmap]::new($width, $height)
            $graphics = [Drawing.Graphics]::FromImage($bitmap)
            try {
                $graphics.Clear([Drawing.Color]::White)
                $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                # Extra inset keeps the full wordmark inside adaptive/maskable icons.
                $scale = [Math]::Min($width * .7 / $crop.Width, $height * .7 / $crop.Height)
                $destination = [Drawing.RectangleF]::new(($width-$crop.Width*$scale)/2, ($height-$crop.Height*$scale)/2, $crop.Width*$scale, $crop.Height*$scale)
                $graphics.DrawImage($source, $destination, $crop, [Drawing.GraphicsUnit]::Pixel)
                $bitmap.Save($file.FullName, [Drawing.Imaging.ImageFormat]::Png)
                $count++
            } finally { $graphics.Dispose(); $bitmap.Dispose() }
        }
    }
    foreach ($entry in @(@('LaunchImage.png',1),@('LaunchImage@2x.png',2),@('LaunchImage@3x.png',3))) {
        $scale = [int]$entry[1]
        $bitmap = [Drawing.Bitmap]::new(168*$scale, 136*$scale)
        $graphics = [Drawing.Graphics]::FromImage($bitmap)
        try {
            $graphics.Clear([Drawing.Color]::White)
            $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $graphics.DrawImage($source, [Drawing.RectangleF]::new(0,0,$bitmap.Width,$bitmap.Height), $crop, [Drawing.GraphicsUnit]::Pixel)
            $bitmap.Save((Join-Path $root ('ios/Runner/Assets.xcassets/LaunchImage.imageset/'+$entry[0])),[Drawing.Imaging.ImageFormat]::Png)
        } finally { $graphics.Dispose(); $bitmap.Dispose() }
    }
    Write-Output "Updated $count platform icons and three launch images from the supplied logo."
} finally { $source.Dispose() }
