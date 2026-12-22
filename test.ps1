$ErrorActionPreference = 'Stop'
$sample = Get-Content "$PSScriptRoot/sample.json" -Raw | ConvertFrom-Json
$file = New-TemporaryFile
function Verify($expected) {
    $sample | ConvertTo-Json -Depth 5 | Set-Content $file.FullName
    $result = pwsh -NoProfile -File "$PSScriptRoot/check.ps1" -Snapshot $file.FullName -Json
    if ($LASTEXITCODE -ne $expected) { throw "Expected $expected, got $LASTEXITCODE" }
    if ($expected -ne 3 -and ($result | ConvertFrom-Json).Count -ne 6) { throw 'Missing checks' }
}
try {
    Verify 2
    $sample.services[1].status = 'Running'
    Verify 2
    $sample.drives[1].FreeSpace = 30000000000
    Verify 1
    $sample.patchDays = 35
    $sample.reboot = $false
    Verify 0
    $sample.patchDays = $null
    Verify 1
    $sample.drives[0].Size = 0
    Verify 3
    '6 cases passed'
} finally { Remove-Item -LiteralPath $file.FullName }
