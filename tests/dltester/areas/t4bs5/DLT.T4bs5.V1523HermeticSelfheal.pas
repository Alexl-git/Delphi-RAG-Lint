unit DLT.T4bs5.V1523HermeticSelfheal;

/// <summary>Twin of run_v1523_hermetic_selfheal.ps1 (1.52.3 TESTS-ENV a): the PowerShell helper Get-HermeticEngine heals an INCOMPLETE cache entry -- H1 a fresh entry holds every companion of the source dir, H2 a planted entry missing sqlite3.dll, tree-sitter.dll and one rules file is healed, H3 the healed call returns the same exe path, H4 a complete entry is returned untouched.</summary>
/// <remarks>Native since 2.5 PS25-07 (the runner is deleted): the fake engine dir (random-size drag-lint.exe, sqlite3.dll, tree-sitter.dll, tree-sitter-delphi13.dll, casts.castlib, rules\a.scm + b.scm, drag-lint.json) is built and the entry inspected and damaged by this unit; only the subject, the PowerShell function tests\autotest\lib\HermeticEngine.ps1 Get-HermeticEngine, runs in a pwsh child (a three-line script written into the scratch folder: dot-source the lib, print the returned path). DL_PS2507_LIB = another copy of the helper (the RED runs; the runner's -Lib). 4 checks = 4 tests (H1..H4, the runner's Check count). The cache entry lives under the tester's TEMP root and is deleted with the fixture. Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_hermetic_selfheal.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5V1523HermeticSelfhealTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V1523HermeticSelfhealCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T4bs5.Common;

const
  ENV_LIB = 'DL_PS2507_LIB';
  COMPANIONS: array[0..3] of string = ('sqlite3.dll', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'casts.castlib');
  BYTE_VALUES = 256;
  MIN_EXE_BYTES = 1000;
  EXE_BYTES_SPREAD = 5000;

/// <summary>The runner's fake engine dir: a random-size exe (unique cache key), the companions, two rules files and a drag-lint.json.</summary>
/// <param name="pEng">Directory to fill.</param>
procedure MakeEngine(const pEng: string);
begin
  Randomize;
  TDirectory.CreateDirectory(TPath.Combine(pEng, 'rules'));
  var Bytes: TBytes;
  SetLength(Bytes, MIN_EXE_BYTES + Random(EXE_BYTES_SPREAD));
  for var I: Integer:= 0 to High(Bytes) do
    Bytes[I]:= Random(BYTE_VALUES);
  TFile.WriteAllBytes(TPath.Combine(pEng, 'drag-lint.exe'), Bytes);
  for var N: string in COMPANIONS do
    TFile.WriteAllText(TPath.Combine(pEng, N), 'x');
  TFile.WriteAllText(TPath.Combine(pEng, 'rules\a.scm'), '; r');
  TFile.WriteAllText(TPath.Combine(pEng, 'rules\b.scm'), '; r');
  TFile.WriteAllText(TPath.Combine(pEng, 'drag-lint.json'), '{}');
end;

/// <summary>Which of the relative names is absent below the directory.</summary>
/// <param name="pDir">Directory.</param>
/// <param name="pNames">Relative file names.</param>
/// <returns>The absent names joined by commas ('' = none).</returns>
function Missing(const pDir: string; const pNames: array of string): string;
begin
  Result:= '';
  for var N: string in pNames do
    if not TFile.Exists(TPath.Combine(pDir, N)) then
      Result:= Result + (if Result = '' then '' else ',') + N;
end;

/// <summary>The last non-empty line of the child output (the returned exe path).</summary>
/// <param name="pText">Child stdout.</param>
/// <returns>The line, trimmed.</returns>
function LastLine(const pText: string): string;
begin
  var L: TArray<string>:= pText.Trim.Split([#10]);
  Result:= L[High(L)].Trim;
end;

procedure TDLT4bs5V1523HermeticSelfhealTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5heal');
  try
    var Lib: string:= GetEnvironmentVariable(ENV_LIB);
    if Lib = '' then
      Lib:= TDLPaths.Repo('tests\autotest\lib\HermeticEngine.ps1');
    var Eng: string:= Fx.P('engine');
    MakeEngine(Eng);
    var Exe: string:= TPath.Combine(Eng, 'drag-lint.exe');
    Fx.Put('call.ps1', 'param([string]$Lib, [string]$Exe)'#13#10'. $Lib'#13#10'Get-HermeticEngine $Exe'#13#10);
    var Script: string:= Fx.P('call.ps1');
    var Dest: string:= '';
    try
      var R1: string:= TT5.PwshAbs(Fx, Script, [Lib, Exe]).StdOut;
      var H: string:= LastLine(R1);
      Dest:= TPath.GetDirectoryName(H);
      var Miss: string:= Missing(Dest, ['sqlite3.dll', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'casts.castlib', 'rules\a.scm']);
      FRec.Add('H1', Miss = '', 'H1 fresh entry is complete; missing=' + Miss + ' out=' + R1);
      if (Dest = '') or not TDirectory.Exists(Dest) then
      begin
        FRec.Add('H2', False, 'no cache entry at [' + Dest + ']');
        FRec.Add('H3', False, 'not reached');
        FRec.Add('H4', False, 'not reached');
        Exit;
      end;
      TFile.Delete(TPath.Combine(Dest, 'sqlite3.dll'));
      TFile.Delete(TPath.Combine(Dest, 'tree-sitter.dll'));
      TFile.Delete(TPath.Combine(Dest, 'rules\a.scm'));  { a PARTIAL rules\ dir (the real 238 -> 10 case) }
      var H2: string:= LastLine(TT5.PwshAbs(Fx, Script, [Lib, Exe]).StdOut);
      Miss:= Missing(Dest, ['sqlite3.dll', 'tree-sitter.dll', 'rules\a.scm']);
      FRec.Add('H2', Miss = '', 'H2 planted incomplete entry is healed; still missing=' + Miss);
      FRec.Add('H3', SameText(H2, H), 'H3 healed call returns the same exe path: ' + H2 + ' vs ' + H);
      TFile.WriteAllText(TPath.Combine(Dest, 'marker.txt'), 'm');
      TT5.PwshAbs(Fx, Script, [Lib, Exe]);
      FRec.Add('H4', TFile.Exists(TPath.Combine(Dest, 'marker.txt')), 'H4 complete entry untouched');
    finally
      if (Dest <> '') and TDirectory.Exists(Dest) then
        TDirectory.Delete(Dest, True);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5V1523HermeticSelfhealTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5V1523HermeticSelfhealTest.T1V1523HermeticSelfhealCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V1523HermeticSelfhealCheck', ['H1', 'H2', 'H3', 'H4']);
  TDUnitX.RegisterTestFixture(TDLT4bs5V1523HermeticSelfhealTest);

end.
