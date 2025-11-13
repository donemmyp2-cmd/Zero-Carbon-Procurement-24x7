$files = @(
    'contracts\time-matching-oracle.clar',
    'contracts\cert-bridge.clar',
    'contracts\slo-enforcement.clar'
)

foreach ($file in $files) {
    $content = [System.IO.File]::ReadAllText($file)
    $content = $content.Replace("`r`n", "`n")
    $content = $content.Replace("`r", "`n")
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($file, $content, $utf8NoBom)
    Write-Host "Converted $file"
}
