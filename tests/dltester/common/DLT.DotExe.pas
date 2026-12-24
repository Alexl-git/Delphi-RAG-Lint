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

/// <summary>The dot.exe walk with every input given, so a twin can drive each step hermetically (the PowerShell helper's parameters).</summary>
/// <param name="pEnvValue">The value of env DRAGLINT_DOT ('' = unset).</param>
/// <param name="pSettingsPath">The settings.json to read the "dot" key from ('' or a missing file = skip the step).</param>
/// <param name="pPathValue">The PATH to walk, ';'-separated.</param>
/// <param name="pKnownDirs">Folders holding dot.exe directly, in order (the Graphviz installer folders).</param>
/// <param name="pGraphWizRoots">Folders whose sub-folders hold bin\dot.exe; the newest version name wins.</param>
/// <returns>The path, or '' when none of the steps finds one.</returns>
function DotExeWalk(const pEnvValue, pSettingsPath, pPathValue: string; const pKnownDirs, pGraphWizRoots: array of string): string;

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
  VERSION_PARTS = 4;
  DECIMAL_BASE = 10;
  GRAPHWIZ_ROOT = 'C:\Projects\GraphWiz';  // dl:ok hardcoded-absolute-path@c927 -- REVIEWED 2026-12-07 DOTFIX: the last candidate of the dot walk, a tool folder (test harness only, never shipped)
  PF_FALLBACK = 'C:\Program Files\Graphviz\bin';  // dl:ok hardcoded-absolute-path@0f4d -- REVIEWED 2026-12-07 DOTFIX: the Graphviz installer's default folder, a tool path

function SettingsDot(const pPath: string): string;
begin
  Result:= '';
  if (pPath = '') or not TFile.Exists(pPath) then Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pPath));
  try
    if J is TJSONObject then
    begin
      Result:= TJSONObject(J).GetValue<string>('dot', '');
    end;
  finally
    J.Free;
  end;
end;

function OnPath(const pPathValue: string): string;
begin
  Result:= '';
  for var Dir: string in pPathValue.Split([';']) do
  begin
    if (Trim(Dir) <> '') and TFile.Exists(TPath.Combine(Trim(Dir).DeQuotedString('"'), 'dot.exe')) then
    begin
      Exit(TPath.Combine(Trim(Dir).DeQuotedString('"'), 'dot.exe'));
    end;
  end;
end;

/// <summary>The version a Graphviz folder name carries ('Graphviz-16.1.0-win64' = 16.1.0), as four numbers; 0.0.0.0 without digits.</summary>
function VersionOf(const pName: string): TArray<Integer>;
begin
  SetLength(Result, VERSION_PARTS);
  var Start: Integer:= 0;
  for var I: Integer:= 1 to Length(pName) do
  begin
    if CharInSet(pName[I], ['0'..'9']) then
    begin
      Start:= I;
      Break;
    end;
  end;
  if Start = 0 then Exit;
  var Part: Integer:= 0;
  var I: Integer:= Start;
  while (I <= Length(pName)) and (Part < VERSION_PARTS) and CharInSet(pName[I], ['0'..'9']) do
  begin
    var N: Integer:= 0;
    while (I <= Length(pName)) and CharInSet(pName[I], ['0'..'9']) do
    begin
      N:= N * DECIMAL_BASE + Ord(pName[I]) - Ord('0');
      Inc(I);
    end;
    Result[Part]:= N;
    Inc(Part);
    if (I < Length(pName)) and (pName[I] = '.') and CharInSet(pName[I + 1], ['0'..'9']) then
    begin
      Inc(I);
    end
    else
    begin
      Break;
    end;
  end;
end;

function CompareVersions(const pA, pB: TArray<Integer>): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to VERSION_PARTS - 1 do
  begin
    if pA[I] <> pB[I] then
    begin
      Exit(if pA[I] < pB[I] then -1 else 1);
    end;
  end;
end;

function NewestGraphWiz(const pRoots: array of string): string;
begin
  Result:= '';
  for var Root: string in pRoots do
  begin
    if not TDirectory.Exists(Root) then
    begin
      Continue;
    end;
    var Dirs: TArray<string>:= TDirectory.GetDirectories(Root);
    TArray.Sort<string>(Dirs, TComparer<string>.Construct(
      function(const A, B: string): Integer
      begin
        Result:= CompareVersions(VersionOf(ExtractFileName(B)), VersionOf(ExtractFileName(A)));
        if Result = 0 then
        begin
          Result:= CompareText(B, A);
        end;
      end));
    for var D: string in Dirs do
    begin
      if TFile.Exists(TPath.Combine(D, 'bin\dot.exe')) then
      begin
        Exit(TPath.Combine(D, 'bin\dot.exe'));
      end;
    end;
  end;
end;

function DotExeWalk(const pEnvValue, pSettingsPath, pPathValue: string; const pKnownDirs, pGraphWizRoots: array of string): string;
begin
  if (pEnvValue <> '') and TFile.Exists(pEnvValue) then Exit(pEnvValue);
  Result:= SettingsDot(pSettingsPath);
  if (Result <> '') and TFile.Exists(Result) then Exit;
  Result:= OnPath(pPathValue);
  if Result <> '' then Exit;
  for var Dir: string in pKnownDirs do
  begin
    if (Dir <> '') and TFile.Exists(TPath.Combine(Dir, 'dot.exe')) then
    begin
      Exit(TPath.Combine(Dir, 'dot.exe'));
    end;
  end;
  Result:= NewestGraphWiz(pGraphWizRoots);
end;

function DotExe: string;
begin
  var AppData: string:= GetEnvironmentVariable('APPDATA');
  var Settings: string:= if AppData = '' then '' else TPath.Combine(AppData, 'drag-lint\settings.json');
  var ProgFiles: string:= GetEnvironmentVariable('ProgramFiles');
  Result:= DotExeWalk(GetEnvironmentVariable('DRAGLINT_DOT'), Settings, GetEnvironmentVariable('PATH'),
    [if ProgFiles = '' then '' else TPath.Combine(ProgFiles, 'Graphviz\bin'), PF_FALLBACK], [GRAPHWIZ_ROOT]);
end;
function DotSkipReason: string;
begin
  Result:= 'Graphviz dot.exe not found (set DRAGLINT_DOT, put dot.exe on PATH or install Graphviz)';
end;

end.
