# Windows shift check

A read-only PowerShell 7 check for a morning handover. Run from this directory.

~~~powershell
pwsh -File ./check.ps1 -Snapshot ./sample.json
pwsh -File ./test.ps1
pwsh -File ./check.ps1 -Json > handover.json
~~~

The last command queries the local Windows machine. Keep real reports private. Override the default EventLog and Winmgmt list with -Services in PowerShell. Snapshot mode checks the services listed in the file.

The sample exits 2. D: has 4% free and Winmgmt is stopped. Check volume growth and the last service failure event before taking action. Preserve logs, record a ticket and repeat the check after approved maintenance. Compare both JSON reports before closing the ticket.

| Exit | Meaning |
|---|---|
| 0 | All checks clear |
| 1 | Below 15% free, last hotfix over 35 days old or unknown, or Windows Update restart pending |
| 2 | Below 5% free or a required service is missing, unreadable or stopped |
| 3 | Collection or input error |

Critical takes priority over warning. MinFree and MaxPatchDays tune warnings. Get-HotFix gives partial update history. Confirm missing updates against the patch management console. The restart check covers only the Windows Update registry flag. The final test deliberately sends an invalid disk size and expects a diagnostic.
