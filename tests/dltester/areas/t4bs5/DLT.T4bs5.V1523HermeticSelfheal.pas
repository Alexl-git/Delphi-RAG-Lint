unit DLT.T4bs5.V1523HermeticSelfheal;

/// <summary>The private engine copy of a run (an engine with a drag-lint.json beside it is copied without it): H1 a new copy holds every companion, H2 a copy that lost sqlite3.dll, tree-sitter.dll and one rules file is complete again after the next call, H3 which returns the same path, H4 a file of the run in that folder stays.</summary>
/// <remarks>From run_v1523_hermetic_selfheal.ps1 (1.52.3), whose subject kept its copies in a cache shared by every run. TDLBEngine.Hermetic runs in this process on a fake engine folder. Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The private engine copy of a run.</summary>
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
  DLB.Engine;

const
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

procedure TDLT4bs5V1523HermeticSelfhealTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5heal');
  try
    var Eng: string:= Fx.P('engine');
    MakeEngine(Eng);
    var Exe: string:= TPath.Combine(Eng, 'drag-lint.exe');
    var Run: string:= Fx.P('run');
    var H: string:= TDLBEngine.Hermetic(Exe, Run);
    var Dest: string:= TPath.GetDirectoryName(H);
    var Miss: string:= Missing(Dest, ['sqlite3.dll', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'casts.castlib', 'rules\a.scm']);
    FRec.Add('H1', (Miss = '') and not SameText(Dest, Eng) and not TFile.Exists(TPath.Combine(Dest, 'drag-lint.json')), 'H1 a new copy is complete; missing=' + Miss + ' at ' + H);
    TFile.Delete(TPath.Combine(Dest, 'sqlite3.dll'));
    TFile.Delete(TPath.Combine(Dest, 'tree-sitter.dll'));
    TFile.Delete(TPath.Combine(Dest, 'rules\a.scm'));  { a PARTIAL rules\ dir (the real 238 -> 10 case) }
    TFile.WriteAllText(TPath.Combine(Dest, 'marker.txt'), 'm');
    var H2: string:= TDLBEngine.Hermetic(Exe, Run);
    Miss:= Missing(Dest, ['sqlite3.dll', 'tree-sitter.dll', 'rules\a.scm']);
    FRec.Add('H2', Miss = '', 'H2 a damaged copy is complete again; still missing=' + Miss);
    FRec.Add('H3', SameText(H2, H), 'H3 the second call returns the same exe path: ' + H2 + ' vs ' + H);
    FRec.Add('H4', TFile.Exists(TPath.Combine(Dest, 'marker.txt')), 'H4 a file of the run stays');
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
