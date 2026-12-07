unit DLT.DotExe;

/// <summary>Where the DLTester twins find Graphviz dot.exe: the same lookup order as tests\autotest\lib\DotExe.ps1.</summary>
/// <remarks>1.67 DOTFIX. Order: (1) env DRAGLINT_DOT, (2) settings.json "dot" ($APPDATA\drag-lint), (3) dot.exe on
/// PATH, (4) %ProgramFiles%\Graphviz\bin and C:\Program Files\Graphviz\bin, then C:\Projects\GraphWiz\*\bin (newest
/// folder name first). A step naming a file that does not exist falls through. A twin that gets '' SKIPs with a
/// reason; it never fails for a missing Graphviz.</remarks>

interface

/// <summary>The full path of dot.exe on this machine.</summary>
/// <returns>The path, or '' when none of the steps finds one.</returns>
function DotExe: string;

/// <summary>The reason a twin reports when DotExe is ''.</summary>
/// <returns>A one-line SKIP reason naming how to provide Graphviz.</returns>
function DotSkipReason: string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Types,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.JSON;

const
  GRAPHWIZ_ROOT = 'C:\Projects\GraphWiz';  // dl:ok hardcoded-absolute-path@c927 -- REVIEWED 2026-12-07 DOTFIX: the last candidate of the dot walk, a tool folder (test harness only, never shipped)
  PF_FALLBACK = 'C:\Program Files\Graphviz\bin';  // dl:ok hardcoded-absolute-path@0f4d -- REVIEWED 2026-12-07 DOTFIX: the Graphviz installer's default folder, a tool path

function SettingsDot: string;
begin
  Result:= '';
  var AppData:= GetEnvironmentVariable('APPDATA');
  if AppData = '' then Exit;
  var Path:= TPath.Combine(AppData, 'drag-lint\settings.json');
  if not TFile.Exists(Path) then Exit;
  var J:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Path));
  try
    if J is TJSONObject then
      Result:= TJSONObject(J).GetValue<string>('dot', '');
  finally
    J.Free;
  end;
end;

function OnPath: string;
begin
  Result:= '';
  for var Dir in GetEnvironmentVariable('PATH').Split([';']) do
    if (Trim(Dir) <> '') and TFile.Exists(TPath.Combine(Trim(Dir).DeQuotedString('"'), 'dot.exe')) then
      Exit(TPath.Combine(Trim(Dir).DeQuotedString('"'), 'dot.exe'));
end;

function NewestGraphWiz: string;
begin
  Result:= '';
  if not TDirectory.Exists(GRAPHWIZ_ROOT) then Exit;
  var Dirs:= TDirectory.GetDirectories(GRAPHWIZ_ROOT);
  TArray.Sort<string>(Dirs, TComparer<string>.Construct(
    function(const A, B: string): Integer begin Result:= CompareText(B, A) end));
  for var D in Dirs do
    if TFile.Exists(TPath.Combine(D, 'bin\dot.exe')) then
      Exit(TPath.Combine(D, 'bin\dot.exe'));
end;

function DotExe: string;
begin
  var Env:= GetEnvironmentVariable('DRAGLINT_DOT');
  if (Env <> '') and TFile.Exists(Env) then Exit(Env);
  Result:= SettingsDot;
  if (Result <> '') and TFile.Exists(Result) then Exit;
  Result:= OnPath;
  if Result <> '' then Exit;
  for var Dir in [TPath.Combine(GetEnvironmentVariable('ProgramFiles'), 'Graphviz\bin'), PF_FALLBACK] do
    if (GetEnvironmentVariable('ProgramFiles') <> '') and TFile.Exists(TPath.Combine(Dir, 'dot.exe')) then
      Exit(TPath.Combine(Dir, 'dot.exe'));
  Result:= NewestGraphWiz;
end;

function DotSkipReason: string;
begin
  Result:= 'Graphviz dot.exe not found (set DRAGLINT_DOT, put dot.exe on PATH or install Graphviz)';
end;

end.
