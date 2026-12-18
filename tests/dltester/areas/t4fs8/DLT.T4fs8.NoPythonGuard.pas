unit DLT.T4fs8.NoPythonGuard;

/// <summary>Twin of run_no_python_guard.ps1 (v168 PY-ZERO): no .ps1 / .bat / .pas under tests\ tools\ build\ src\ INVOKES python (a real call: `& python ..`, `python -c`, `python $script`, `python.exe`, `Get-Command python`, `Start-Process python`, `py -I`, `Python314`); a MENTION (a comment line, or a Write-Host / Check message that merely names python) is allowed.</summary>
/// <remarks>All 3 checks of the runner. A pure in-process file scan of the tester's own repo (no engine, no process). The detector is self-tested first: a planted line holding the call MUST be reported and a planted comment / message line MUST NOT, so the guard cannot pass by matching nothing. The pattern and the planted samples are built from pieces so this file never matches its own detector. Skips the runner and this unit. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_no_python_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8NoPythonGuardTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1NoPythonCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T2c4.Common;

const
  Py = 'py' + 'thon';
  LabelPos = 'positive control: "& ' + Py + ' -c 1" is reported';
  MaxShown = 100;
  SelfUnit = 'DLT.T4fs8.NoPythonGuard.pas';
  SelfRunner = 'run_no_python_guard.ps1';
  ScanDirs: array[0..3] of string = ('tests', 'tools', 'build', 'src');
  ScanExts: array[0..2] of string = ('.ps1', '.bat', '.pas');

function RealPattern: string;
begin
  Result:= '(&\s*\$?\(?' + Py + '|^\s*' + Py + '(\.exe)?\s+[-$"''@(]|[(=;{|]\s*' + Py + '(\.exe)?\s+[-$"''@(]' +
    '|Get-Command\s+' + Py + '|Start-Process\s+' + Py + '|\b' + Py + '3?\s+-[IcmuB]\b|' + 'C:\\P' + 'ython3\d+' +  // dl:ok hardcoded-absolute-path@dff3 -- REVIEWED 2026-12-18 TESTCONVBF: regex text of the detector (mirrors the runner), never a path handed to a filesystem call
    '|\bpy\s+-I\b|\|\s*py\s+-|\$pyExe\s*=\s*''' + Py + '''|\b' + Py + '(3)?\.exe\b)';
end;

/// <summary>Lines of pText that are a REAL call; mirrors Find-Real of the runner (block comments only for .ps1).</summary>
function FindReal(const pRe: TRegEx; const pFile: string; const pLines: TArray<string>; pHits: TList<string>): Integer;
begin
  Result:= 0;
  var InBlock: Boolean:= False;
  var N: Integer:= 0;
  var IsPs1: Boolean:= SameText(ExtractFileExt(pFile), '.ps1');
  for var Line: string in pLines do
  begin
    Inc(N);
    var T: string:= Line.Trim;
    if IsPs1 then
    begin
      if T.StartsWith('<#') then InBlock:= True;
      if InBlock then
      begin
        if T.Contains('#>') then InBlock:= False;
        Continue;
      end;
    end;
    if TRegEx.IsMatch(T, '^(#|//|\{|\(\*|REM\b|::)', [roIgnoreCase]) then Continue;
    if TRegEx.IsMatch(T, '^(Write-Host|Write-Output|Check\s|Write-Warning)', [roIgnoreCase]) then Continue;
    if pRe.IsMatch(T) then
    begin
      Inc(Result);
      if pHits <> nil then pHits.Add(Format('%s:%d: %s', [pFile, N, T.Substring(0, Min(MaxShown, Length(T)))]));
    end;
  end;
end;

procedure TDLT4fs8NoPythonGuardTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1NoPythonCheck');
  var Re: TRegEx:= TRegEx.Create(RealPattern, []);
  var Root: string:= TDLPaths.RepoRoot;

  FRec.Add(LabelPos, FindReal(Re, 'pos.ps1', ['& ' + Py + ' -c 1'], nil) = 1);
  FRec.Add('negative control: comment / message mentions are allowed',
    FindReal(Re, 'neg.ps1', ['# needs ' + Py + ' no more', 'Write-Host ''no ' + Py + ' here'''], nil) = 0);

  var Hits: TList<string>:= TList<string>.Create;
  try
    for var D: string in ScanDirs do
    begin
      var Dir: string:= TPath.Combine(Root, D);
      if not TDirectory.Exists(Dir) then Continue;
      for var F: string in TDirectory.GetFiles(Dir, '*', TSearchOption.soAllDirectories) do
      begin
        var Ext: string:= ExtractFileExt(F).ToLower;
        var Wanted: Boolean:= False;
        for var E: string in ScanExts do
          if E = Ext then Wanted:= True;
        var Low: string:= F.ToLower;
        if not Wanted or Low.Contains('\third_party\') or Low.Contains('\node_modules\') or Low.Contains('\.git\') then Continue;
        var Name: string:= ExtractFileName(F);
        if SameText(Name, SelfRunner) or SameText(Name, SelfUnit) then Continue;
        FindReal(Re, F.Substring(Length(Root) + 1), TFile.ReadAllLines(F), Hits);
      end;
    end;
    FRec.Add('no file invokes ' + Py, Hits.Count = 0, IntToStr(Hits.Count) + ' REAL hits: ' + string.Join(' | ', Hits.ToArray));
  finally
    Hits.Free;
  end;
end;

procedure TDLT4fs8NoPythonGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8NoPythonGuardTest.T1NoPythonCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NoPythonCheck', [LabelPos, 'negative control: comment / message mentions are allowed',
    'no file invokes python']);
  TDUnitX.RegisterTestFixture(TDLT4fs8NoPythonGuardTest);

end.