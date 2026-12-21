<#
check_eurekalog_exe.ps1 -- fails (exit 1) when an exe carries no EurekaLog options (RT_RCDATA 'ELDATA').
ecc32 --el_alter_exe writes that resource; an exe compiled with the EurekaLog units by msbuild alone has none and, when
started, shows a MODAL "tried to use EurekaLog's options ... while not having these options on board" box. The build
deletes such an exe so nothing runs, stages or ships it (v210 CELOG).
#>
param([Parameter(Mandatory)][string]$Exe)
Add-Type -Namespace DLBuild -Name ElRes -MemberDefinition @"
[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern IntPtr LoadLibraryEx(string f, IntPtr h, uint flags);
[DllImport("kernel32.dll")] public static extern bool FreeLibrary(IntPtr h);
[DllImport("kernel32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindResource(IntPtr h, string name, IntPtr type);
"@
$h = [DLBuild.ElRes]::LoadLibraryEx($Exe, [IntPtr]::Zero, 0x22)
if ($h -eq [IntPtr]::Zero) { Write-Host "CHECK-EUREKALOG: cannot open $Exe"; exit 1 }
$found = [DLBuild.ElRes]::FindResource($h, 'ELDATA', [IntPtr]10) -ne [IntPtr]::Zero
[void][DLBuild.ElRes]::FreeLibrary($h)
if (-not $found) { Write-Host "CHECK-EUREKALOG: no ELDATA resource in $Exe (EurekaLog post-process missing)"; exit 1 }
Write-Host "CHECK-EUREKALOG: OK $Exe"
exit 0