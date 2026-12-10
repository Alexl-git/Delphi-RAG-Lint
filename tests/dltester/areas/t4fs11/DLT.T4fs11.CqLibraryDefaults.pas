unit DLT.T4fs11.CqLibraryDefaults;

/// <summary>Twin of run_cq_library_defaults.ps1 (lane 150 CQ items 1 and 3, DTEST4F slice 11, 1.68/1.69, under the parity gate): RQ-6b a library is recognised by its manifest library SECTION, never by a library- file-name prefix (A1 a project DB named library-Fixture.sqlite runs the project-rules pass and reports circular-uses, A2 the section's stdlib.sqlite does not; A3 the framework-context tie-break puts Vcl.StdCtrls.TEdit first for a VCL project DB plus the section library-Pair.sqlite, and a library-Stray.sqlite no section names is a second project DB); RT-3 `lint --fix --fix-rule redundant-cast --platform win32` without --library-db loads the manifest library and says so on stderr (B1 NOTE names the library DB, B2 same plan as --library-db &lt;same db&gt;, B3 control --library-db none gives fewer fixes).</summary>
/// <remarks>Twin of run_cq_library_defaults.ps1, check for check (16 labels, loop-free; the two SANITY indexed labels carry the DB file name). Hermetic like the runner: the engine under test is COPIED to a private folder with its own drag-lint.json (library sections), run from a neutral cwd, so no machine manifest is read; the fixture libraries are indexed into scratch DBs (no real DB, no platform library). Spawns the engine on scratch DBs only. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cq_library_defaults.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11CqLibraryDefaultsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CqLibraryCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T3s5b.Common,
  DLT.T4fs11.Common;

const
  IdSanA1 = 'SANITY: indexed library-Fixture.sqlite';
  IdSanA2 = 'SANITY: indexed stdlib.sqlite';
  IdA1 = 'A1 project DB named library-*.sqlite (no section): project-rules pass runs';
  IdA1b = 'A1b same: circular-uses is reported';
  IdA2 = 'A2 CONTROL: a manifest library section db (no library- prefix): no project-rules pass';
  IdA2b = 'A2b CONTROL: same: no circular-uses finding';
  IdA2c = 'A2c CONTROL: same: the store still serves the per-file checkers';
  IdSanA3 = 'SANITY A3: both TEdit rows exist';
  IdA3 = 'A3 manifest names library-Pair as a library: the VCL project context puts Vcl.StdCtrls.TEdit first';
  IdA3b = 'A3b CONTROL: a library-*.sqlite no section names is a project DB: two project DBs give no single context (SQL order, FMX first)';
  IdSanBLib = 'SANITY B: library indexed';
  IdSanBProj = 'SANITY B: project indexed';
  IdSanBFix = 'SANITY B: explicit --library-db yields fixes';
  IdB1 = 'B1 default (no --library-db): NOTE names the manifest library db';
  IdB2 = 'B2 default plan has the same fixes as the explicit --library-db plan';
  IdB3 = 'B3 CONTROL: --library-db none refuses the library class cast (fewer fixes)';
  CycA = 'unit uCycA;'#10#10'interface'#10#10'uses'#10'  uCycB;'#10#10'/// <summary>Fixture routine.</summary>'#10'function A1: Integer;'#10#10'implementation'#10#10'function A1: Integer;'#10'begin'#10'  Result:= B1;'#10'end;'#10#10'end.'#10;
  CycB = 'unit uCycB;'#10#10'interface'#10#10'uses'#10'  uCycA;'#10#10'/// <summary>Fixture routine.</summary>'#10'function B1: Integer;'#10#10'implementation'#10#10'function B1: Integer;'#10'begin'#10'  Result:= 1;'#10'end;'#10#10'end.'#10;
  EditUnit = 'unit %s;'#10'interface'#10'type'#10'  TEdit = class end;'#10'implementation'#10'end.'#10;
  VclApp = 'unit uVclApp;'#10'interface'#10'uses'#10'  Vcl.StdCtrls;'#10'implementation'#10'end.'#10;
  ManifestFmt = '{'#10'  "settings": { "defaultPlatform": "Win32", "maxJobs": 1 },'#10'  "indexes": { "outDir": "%s", "sections": ['#10 +
    '    { "name": "Lib", "db": "stdlib.sqlite", "source": "registry-libraries", "platforms": ["Win32"] },'#10 +
    '    { "name": "LibPair", "db": "library-Pair.sqlite", "source": "registry-libraries", "platforms": ["Win32"] },'#10 +
    '    { "name": "LibW32", "db": "library-Win32.sqlite", "source": "registry-libraries", "platforms": ["Win32"] }'#10'  ] }'#10'}'#10;
  ManifestB = '{ "settings": { "defaultPlatform": "Win32", "maxJobs": 1 }, "indexes": { "outDir": "%s", "sections": [ ' +
    '{ "name": "LibW32", "db": "library-Win32.sqlite", "source": "registry-libraries", "platforms": ["Win32"] } ] } }';
  RunTimeoutMs = 180000;

type
  /// <summary>The runner's Plan result: the parsed JSON plan (nil when none) and stderr.</summary>
  TCqPlan = record
    J: TJSONValue;
    Err: string;
  end;

  /// <summary>The runner script over one private engine copy, one scratch work folder and one neutral cwd.</summary>
  TCqScript = class
  strict private
    FRec: TC4Rec;
    FExe: string;
    FWork: string;
    FNeutral: string;
    FOut: string;
    function Run(const pArgs: array of string): TDLProcResult;
    function Index(const pPath, pDb: string; const pExtra: array of string): TDLProcResult;
    function LintDbg(const pFile, pDb: string): string;
    function TEditOrder(const pDbs: array of string): TArray<string>;
    function PlanOf(const pDb, pProj: string; const pExtra: array of string): TCqPlan;
    class function FixCount(const pPlan: TCqPlan): Integer; static;
    procedure PartA;
    procedure PartA3;
    procedure PartB;
  public
    /// <summary>Binds the script to a scratch work folder.</summary>
    /// <param name="pRec">The recorder (not owned).</param>
    /// <param name="pWork">The scratch work folder.</param>
    constructor Create(pRec: TC4Rec; const pWork: string);
    /// <summary>The runner's body, check for check.</summary>
    procedure Execute;
  end;

constructor TCqScript.Create(pRec: TC4Rec; const pWork: string);
begin
  inherited Create;
  FRec:= pRec;
  FWork:= pWork;
end;

function TCqScript.Run(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(FExe, pArgs, FNeutral, RunTimeoutMs);
end;

function TCqScript.Index(const pPath, pDb: string; const pExtra: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['index', pPath, '--db', TT4fDb.Guard(pDb)];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= Run(A);
end;

function TCqScript.LintDbg(const pFile, pDb: string): string;
begin
  SetEnvironmentVariable('DRAGLINT_DEBUG', '1');
  try
    Result:= Run(['lint', pFile, '--db', TT4fDb.Guard(pDb)]).Both;
  finally
    SetEnvironmentVariable('DRAGLINT_DEBUG', nil);
  end;
end;

function TCqScript.TEditOrder(const pDbs: array of string): TArray<string>;
begin
  var A: TArray<string>:= ['query', '--name', 'TEdit', '--json', '--quiet'];
  for var D: string in pDbs do
    A:= A + ['--db', TT4fDb.Guard(D)];
  var Kept: string:= '';
  for var L: string in Run(A).StdOut.Split([#10]) do
    if not L.TrimLeft.StartsWith('(') then
      Kept:= Kept + L.TrimRight([#13]) + #10;
  Result:= nil;
  if Kept.Trim = '' then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Kept.Trim);
  try
    if J is TJSONArray then
      for var I: Integer:= 0 to TJSONArray(J).Count - 1 do
        Result:= Result + [TJSONArray(J).Items[I].GetValue<string>('qualified_name', '')]
    else if J <> nil then
      Result:= [J.GetValue<string>('qualified_name', '')];
  finally
    J.Free;
  end;
end;

function TCqScript.PlanOf(const pDb, pProj: string; const pExtra: array of string): TCqPlan;
begin
  var A: TArray<string>:= ['lint', '--fix', '--fix-rule', 'redundant-cast', '--db', TT4fDb.Guard(pDb), '--project', pProj, '--platform', 'win32', '--format', 'json'];
  for var S: string in pExtra do
    A:= A + [S];
  var R: TDLProcResult:= Run(A);
  Result.Err:= R.StdErr;
  var Body: string:= R.StdOut.Trim;
  Result.J:= (if Body = '' then nil else TJSONObject.ParseJSONValue(Body));
end;

class function TCqScript.FixCount(const pPlan: TCqPlan): Integer;
begin
  Result:= -1;
  if pPlan.J = nil then
    Exit;
  Result:= 1;
  var V: TJSONValue:= pPlan.J.FindValue('fixes');
  if V is TJSONArray then
    Result:= TJSONArray(V).Count;
end;

procedure TCqScript.PartA;
begin
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TT3s5bTx.SetText(TPath.Combine(Src, 'uCycA.pas'), CycA);
  TT3s5bTx.SetText(TPath.Combine(Src, 'uCycB.pas'), CycB);
  var FileA: string:= TPath.Combine(Src, 'uCycA.pas');
  var PrefixDb: string:= TPath.Combine(FWork, 'library-Fixture.sqlite');
  var SectionDb: string:= TPath.Combine(FOut, 'stdlib.sqlite');
  FRec.Add(IdSanA1, Index(Src, PrefixDb, []).ExitCode = 0);
  FRec.Add(IdSanA2, Index(Src, SectionDb, []).ExitCode = 0);
  var P: string:= LintDbg(FileA, PrefixDb);
  FRec.Add(IdA1, PsMatch(P, '\[lint-checker\] project-rules'));
  FRec.Add(IdA1b, PsMatch(P, '\] circular-uses:'));
  var S: string:= LintDbg(FileA, SectionDb);
  FRec.Add(IdA2, not PsMatch(S, '\[lint-checker\] project-rules'));
  FRec.Add(IdA2b, not PsMatch(S, '\] circular-uses:'));
  FRec.Add(IdA2c, PsMatch(S, 'store=True'));
end;

procedure TCqScript.PartA3;
begin
  var Fx: string:= TPath.Combine(FWork, 'fw');
  TDirectory.CreateDirectory(TPath.Combine(Fx, 'lib'));
  TDirectory.CreateDirectory(TPath.Combine(Fx, 'vcl'));
  TT3s5bTx.SetText(TPath.Combine(Fx, 'lib\Vcl.StdCtrls.pas'), Format(EditUnit, ['Vcl.StdCtrls']));
  TT3s5bTx.SetText(TPath.Combine(Fx, 'lib\FMX.Edit.pas'), Format(EditUnit, ['FMX.Edit']));
  TT3s5bTx.SetText(TPath.Combine(Fx, 'vcl\uVclApp.pas'), VclApp);
  var PairDb: string:= TPath.Combine(FOut, 'library-Pair.sqlite');
  var VclDb: string:= TPath.Combine(FWork, 'vcl.sqlite');
  Index(TPath.Combine(Fx, 'lib'), PairDb, []);
  Index(TPath.Combine(Fx, 'vcl'), VclDb, []);
  var Plain: TArray<string>:= TEditOrder([PairDb]);
  FRec.Add(IdSanA3, Length(Plain) >= 2, string.Join(',', Plain));
  var Ctx: TArray<string>:= TEditOrder([VclDb, PairDb]);
  FRec.Add(IdA3, (Length(Ctx) >= 2) and (Ctx[0] = 'Vcl.StdCtrls.TEdit'), string.Join(',', Ctx));
  var Stray: string:= TPath.Combine(FWork, 'library-Stray.sqlite');
  TFile.Copy(PairDb, Stray);
  var Ctx2: TArray<string>:= TEditOrder([VclDb, Stray]);
  FRec.Add(IdA3b, (Length(Ctx2) >= 2) and (Ctx2[0] = 'FMX.Edit.TEdit'), string.Join(',', Ctx2));
end;

procedure TCqScript.PartB;
begin
  TFile.WriteAllText(TPath.Combine(FExe.Substring(0, FExe.LastIndexOf('\')), 'drag-lint.json'), Format(ManifestB, [FOut.Replace('\', '/')]), TEncoding.ASCII);
  var D: string:= TPath.Combine(FWork, 'rc');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\refactor\redcastlib'), D);
  var Lib: string:= TPath.Combine(FOut, 'library-Win32.sqlite');
  var Db: string:= TPath.Combine(D, 'p.sqlite');
  var Proj: string:= TPath.Combine(D, 'RcLib.dproj');
  FRec.Add(IdSanBLib, Index(TPath.Combine(D, 'lib'), Lib, ['--library-db', 'none']).ExitCode = 0);
  FRec.Add(IdSanBProj, Run(['index', '--project', Proj, '--db', TT4fDb.Guard(Db), '--library-db', Lib]).ExitCode = 0);
  var Dflt: TCqPlan:= PlanOf(Db, Proj, []);
  var Expl: TCqPlan:= PlanOf(Db, Proj, ['--library-db', Lib]);
  var None: TCqPlan:= PlanOf(Db, Proj, ['--library-db', 'none']);
  try
    var NExpl: Integer:= FixCount(Expl);
    var NDflt: Integer:= FixCount(Dflt);
    var NNone: Integer:= FixCount(None);
    FRec.Add(IdSanBFix, NExpl > 0, 'fixes=' + IntToStr(NExpl) + ' err=' + Expl.Err);
    FRec.Add(IdB1, PsMatch(Dflt.Err, 'NOTE:.*manifest platform library') and PsMatch(Dflt.Err, TRegEx.Escape('library-Win32.sqlite')), Dflt.Err);
    FRec.Add(IdB2, NDflt = NExpl, 'default=' + IntToStr(NDflt) + ' explicit=' + IntToStr(NExpl));
    FRec.Add(IdB3, (NNone >= 0) and (NNone < NExpl), 'none=' + IntToStr(NNone) + ' explicit=' + IntToStr(NExpl));
  finally
    Dflt.J.Free;
    Expl.J.Free;
    None.J.Free;
  end;
end;

procedure TCqScript.Execute;
begin
  var Eng: string:= TS11Engine.Make('t4fs11-cq-eng');
  FExe:= TPath.Combine(Eng, 'drag-lint.exe');
  FOut:= TPath.Combine(FWork, 'out');
  FNeutral:= TPath.Combine(FWork, 'cwd');
  TDirectory.CreateDirectory(FOut);
  TDirectory.CreateDirectory(FNeutral);
  TT3s5bTx.SetText(TPath.Combine(Eng, 'drag-lint.json'), Format(ManifestFmt, [FOut.Replace('\', '/')]));
  PartA;
  PartA3;
  PartB;
end;

procedure TDLT4fs11CqLibraryDefaultsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-cq');
  try
    var Script: TCqScript:= TCqScript.Create(FRec, Fx.Work);
    try
      Script.Execute;
    finally
      Script.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11CqLibraryDefaultsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11CqLibraryDefaultsTest.T1CqLibraryCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CqLibraryCheck', [IdSanA1, IdSanA2, IdA1, IdA1b, IdA2, IdA2b, IdA2c, IdSanA3, IdA3, IdA3b, IdSanBLib, IdSanBProj, IdSanBFix, IdB1, IdB2, IdB3]);
  TDUnitX.RegisterTestFixture(TDLT4fs11CqLibraryDefaultsTest);

end.
