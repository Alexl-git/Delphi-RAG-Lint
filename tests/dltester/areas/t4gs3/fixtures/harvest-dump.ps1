#Requires -Version 7.3
<#
  harvest-dump.ps1 -- parity probe for DLT.T4gs3.HarvestParity (DTEST4G s3, 1.68).
  Dot-sources the two PowerShell harvest helpers of -Repo (tests\autotest\lib\CliFlagVerbMap.ps1 and
  DocsSurfaceHarvest.ps1) and prints their results on the repo's REAL sources and the engine's --help as
  canonical lines (ordinal-sorted). The Delphi port prints the same lines; the test compares the two.
  Read-only: no file is written.
#>
param(
  [Parameter(Mandatory)][string] $Repo,
  [Parameter(Mandatory)][string] $Exe
)
$ErrorActionPreference = 'Stop'
. (Join-Path $Repo 'tests\autotest\lib\CliFlagVerbMap.ps1')
. (Join-Path $Repo 'tests\autotest\lib\DocsSurfaceHarvest.ps1')

function Join-Sorted($items) { $a = [string[]]@($items | ForEach-Object { [string]$_ }); [Array]::Sort($a, [StringComparer]::Ordinal); return ($a -join ' ') }
function Get-StrHash([string]$s) { return ([BitConverter]::ToString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($s))) -replace '-', '').ToLowerInvariant() }
$out = New-Object System.Collections.Generic.List[string]

$cli = Join-Path $Repo 'src\cli\DRagLint.CLI.pas'
$raw = [IO.File]::ReadAllText($cli)
$lex = ConvertTo-PascalProjections -Text $raw
$res = Resolve-PascalConditionals -NoComments $lex.NoComments -Code $lex.Code
$out.Add("LEX $($raw.Length) $(Get-StrHash $lex.NoComments) $(Get-StrHash $lex.Code)")
$out.Add("RES $(Get-StrHash $res.NoComments) $(Get-StrHash $res.Code)")
foreach ($u in $res.Unevaluated) { $out.Add("UE $u") }
$out.Add('SPLIT ' + (@(Get-ChildItem -LiteralPath (Split-Path -Parent $cli) -Filter 'DRagLint.CLI.*.pas' -File | Sort-Object Name | ForEach-Object Name) -join ' '))
$out.Add("SPLITCODE $(Get-StrHash (Get-CliSplitUnitCode -CliPath $cli))")

$map = Get-CliVerbFlagMap -CliPath $cli
foreach ($v in $map.VerbFlags.Keys) { $out.Add("VF $v $(Join-Sorted $map.VerbFlags[$v])") }
foreach ($f in $map.FlagFields.Keys) { $out.Add("FF $f $(Join-Sorted $map.FlagFields[$f])") }
foreach ($f in $map.FieldFlags.Keys) { $out.Add("FD $f $(Join-Sorted $map.FieldFlags[$f])") }
foreach ($r in $map.Routines.Keys) { $out.Add("RT $r R:$(Join-Sorted $map.Routines[$r].Reads) C:$(Join-Sorted $map.Routines[$r].Calls)") }
foreach ($v in $map.Dispatch.Keys) { $out.Add("DP $v $(Join-Sorted $map.Dispatch[$v])") }
$out.Add("GL $(Join-Sorted $map.Global)")
$out.Add("NF $(Join-Sorted $map.NoField)")
$out.Add("NR $(Join-Sorted $map.NoReader)")
$out.Add("NE $(Join-Sorted $map.NoEntry)")
foreach ($o in $map.Orphan) { $out.Add("OR $o") }

$sub = Get-CliVerbSubcommandMap -CliPath $cli
foreach ($v in $sub.VerbSubs.Keys) { $out.Add("VS $v $(Join-Sorted $sub.VerbSubs[$v])") }
$out.Add("SA $(Join-Sorted $sub.All)")
$out.Add("SU $(Join-Sorted $sub.Unbound)")

$help = (& { $ErrorActionPreference = 'Continue'; & $Exe --help 2>&1 | ForEach-Object { "$_" } } | Out-String)
$out.Add("HV $(Join-Sorted (Get-HelpVerbList -HelpText $help))")
$menu = Get-MenuSourceText -Repo $Repo
$out.Add("MS $($menu.Length) $(Get-StrHash $menu)")
$out.Add("DV $(Join-Sorted (Get-DialogButtonVariableNames -Source $menu))")
foreach ($c in @(Get-LiveDialogButtonCaptions -Repo $Repo)) { $out.Add("DB $c") }
foreach ($c in (Get-LiveMenuCaptions -Repo $Repo)) { $out.Add("MC $c") }
foreach ($c in (Get-LiveMenuCaptions -Repo $Repo -ExcludeDialogButtons)) { $out.Add("MX $c") }
foreach ($c in (Get-LiveMenuCaptions -Repo $Repo)) { $out.Add("CK $c => $(Get-CaptionKey -S $c)") }
$repoSrcs = [ordered]@{}
foreach ($rf in @(Get-ChildItem -LiteralPath (Join-Path $Repo 'src\cli') -Filter 'DRagLint.CLI.Repo*.pas' -File | Sort-Object Name)) { $repoSrcs[$rf.Name] = [IO.File]::ReadAllText($rf.FullName) }
$rvf = Get-CommandLineFlagVerbs -Sources $repoSrcs
foreach ($v in $rvf.Keys) { $out.Add("CL $v $(Join-Sorted $rvf[$v])") }
foreach ($x in @(Get-UndocumentedRepoVerbFlags -VerbFlags $rvf -HelpText $help)) { $out.Add("UR $x") }

$a = $out.ToArray(); [Array]::Sort($a, [StringComparer]::Ordinal)
[Console]::Out.Write(($a -join "`n") + "`n")
