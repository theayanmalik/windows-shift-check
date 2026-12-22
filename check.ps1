[CmdletBinding()]
param(
    [string]$Snapshot,
    [string[]]$Services = @('EventLog','Winmgmt'),
    [ValidateRange(1,99)][int]$MinFree = 15,
    [ValidateRange(1,365)][int]$MaxPatchDays = 35,
    [switch]$Json
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Read-HostState {
    $disks = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3'
    $last = Get-HotFix | Where-Object InstalledOn |
        Sort-Object InstalledOn -Descending | Select-Object -First 1
    $age = if ($last) { ((Get-Date) - $last.InstalledOn).Days }
    $states = foreach ($name in $Services) {
        $svc = Get-Service -Name $name -ErrorAction SilentlyContinue
        $status = if ($svc) { [string]$svc.Status } else { 'Unknown' }
        [pscustomobject]@{name=$name; status=$status}
    }
    [pscustomobject]@{
        hostName=$env:COMPUTERNAME
        drives=@($disks | Select-Object DeviceID,FreeSpace,Size)
        services=@($states)
        patchDays=$age
        reboot=Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
    }
}

function Finding($level,$item,$detail) {
    [pscustomobject]@{machine=$state.hostName; severity=$level; check=$item; evidence=$detail}
}

function Inspect-State {
    if (!$state.drives -or !$state.services) { throw 'Incomplete inventory' }
    foreach ($disk in $state.drives) {
        if ($disk.Size -le 0 -or $null -eq $disk.FreeSpace -or
            $disk.FreeSpace -lt 0 -or $disk.FreeSpace -gt $disk.Size) { throw 'Invalid disk counters' }
        $pct = 100.0 * $disk.FreeSpace / $disk.Size
        $level = if ($pct -lt 5) {'Critical'} elseif ($pct -lt $MinFree) {'Warn'} else {'OK'}
        Finding $level $disk.DeviceID ('{0:N2}% free' -f $pct)
    }
    foreach ($svc in $state.services) {
        $level = if ($svc.status -eq 'Running') {'OK'} else {'Critical'}
        Finding $level $svc.name $svc.status
    }
    $days = $state.patchDays
    if ($null -eq $days -or $days -lt 0) { Finding Warn Hotfix 'Date unavailable or invalid' }
    elseif ($days -gt $MaxPatchDays) { Finding Warn Hotfix "$days days ago" }
    else { Finding OK Hotfix "$days days ago" }
    if ($state.reboot -isnot [bool]) { throw 'Missing reboot flag' }
    if ($state.reboot) { Finding Warn WindowsUpdate 'Restart pending' }
    else { Finding OK WindowsUpdate 'Restart flag absent' }
}

try {
    $state = if ($Snapshot) { Get-Content -Raw -LiteralPath $Snapshot | ConvertFrom-Json } else { Read-HostState }
    $rows = @(Inspect-State)
    if ($Json) { $rows | ConvertTo-Json } else { $rows | Format-Table -AutoSize | Out-Host }
    if ($rows.severity -contains 'Critical') { exit 2 }
    if ($rows.severity -contains 'Warn') { exit 1 }
    exit 0
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 3
}
