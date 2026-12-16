param([string]$Previous)

$text = [Console]::In.ReadToEnd()
$dir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }
$limits = try { ($text | ConvertFrom-Json).rate_limits } catch { $null }
if ($limits) { $limits | ConvertTo-Json -Depth 5 -Compress | Set-Content "$dir\quomi-usage.json" -Encoding utf8NoBOM }

if ($Previous) {
    $command = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Previous))
    if (Get-Command bash -ErrorAction SilentlyContinue) { $text | bash -c $command } else { $text | cmd /c $command }
} elseif ($limits) {
    '5h {0:0}% · 7d {1:0}%' -f $limits.five_hour.used_percentage, $limits.seven_day.used_percentage
}
