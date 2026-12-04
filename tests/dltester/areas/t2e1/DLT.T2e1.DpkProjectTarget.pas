unit DLT.T2e1.DpkProjectTarget;

/// <summary>A .dpk is a project target wherever a .dpr/.dproj is (closure reads `contains`, not `requires`; resolve-dbs sees a manifest section including the .dpk), and a POSITIONAL project file beats a .drag-lint.json "project" key.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (9 Checks -> 9 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_dpk_project_target.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eDpkProjectTargetTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A: index --project P.dpk --dry-run lists the contains unit U1.pas.</summary>
    [Test] procedure ClosureListsContainsUnit;
    /// <summary>A-: a requires entry is not read as a unit.</summary>
    [Test] procedure RequiresNotReadAsUnit;
    /// <summary>A+ control: index --project App.dpr lists its uses unit U1.pas.</summary>
    [Test] procedure DprClosureListsUsesUnit;
    /// <summary>B: resolve-dbs --project P.dpk prints the owning DB.</summary>
    [Test] procedure ResolveDbsProjectPrintsDb;
    /// <summary>C: resolve-dbs --in U1.pas beside P.dpk prints that DB.</summary>
    [Test] procedure ResolveDbsInPrintsDb;
    /// <summary>D: index App.dpr under config project Other.dpr does not scan Other.</summary>
    [Test] procedure PositionalBeatsConfigProject;
    /// <summary>D: stderr names the positional override.</summary>
    [Test] procedure StderrNamesOverride;
    /// <summary>D+ control: with no positional the config project applies.</summary>
    [Test] procedure ConfigProjectStillApplies;
    /// <summary>E: explicit --project beats the config key.</summary>
    [Test] procedure ExplicitProjectBeatsConfig;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir;

function HasUnitLine(const pText, pUnit: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '(?m)^\s+.*\\' + pUnit + '\.pas\s*$');
end;

function Prog(const pName, pUnit: string): string;
begin
  Result:= 'program ' + pName + ';' + sLineBreak + 'uses' + sLineBreak + '  ' + pUnit + ' in ''' + pUnit + '.pas'';' + sLineBreak + 'begin' + sLineBreak + 'end.' + sLineBreak;
end;

function Stub(const pName: string): string;
begin
  Result:= 'unit ' + pName + ';' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + 'end.' + sLineBreak;
end;

procedure TDLT2eDpkProjectTargetTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('dpktgt');
  var Pkg: string:= TPath.Combine(FWork, 'pkg');
  var Cfg: string:= TPath.Combine(FWork, 'cfg');
  var Out: string:= TPath.Combine(FWork, 'out');
  TDirectory.CreateDirectory(Out);
  TT2e.Put(TPath.Combine(Pkg, 'P.dpk'), 'package P;' + sLineBreak + 'requires' + sLineBreak + '  rtl,' + sLineBreak + '  ReqPkgUnit;' + sLineBreak +
    'contains' + sLineBreak + '  U1 in ''U1.pas'';' + sLineBreak + 'end.' + sLineBreak);
  TT2e.Put(TPath.Combine(Pkg, 'U1.pas'), Stub('U1'));
  TT2e.Put(TPath.Combine(Pkg, 'ReqPkgUnit.pas'), Stub('ReqPkgUnit'));
  TT2e.Put(TPath.Combine(Pkg, 'App.dpr'), Prog('App', 'U1'));
  var A: TDLRunResult:= TT2e.Eng(['index', '--project', TPath.Combine(Pkg, 'P.dpk'), '--db', TPath.Combine(Out, 'a.sqlite'), '--dry-run'], Pkg);
  FO.Rec('ClosureListsContainsUnit', HasUnitLine(A.StdOut, 'U1'), 'exit=' + IntToStr(A.ExitCode) + ' ' + A.StdOut);
  FO.Rec('RequiresNotReadAsUnit', not A.StdOut.Contains('ReqPkgUnit.pas'), A.StdOut);
  var Ap: TDLRunResult:= TT2e.Eng(['index', '--project', TPath.Combine(Pkg, 'App.dpr'), '--db', TPath.Combine(Out, 'ap.sqlite'), '--dry-run'], Pkg);
  FO.Rec('DprClosureListsUsesUnit', HasUnitLine(Ap.StdOut, 'U1'), 'exit=' + IntToStr(Ap.ExitCode));
  var Esc: string:= FWork.Replace('\', '\\');
  var M: string:= TPath.Combine(FWork, 'm.json');
  TFile.WriteAllText(M, '{"indexes":{"outDir":"' + Esc + '\\out","sections":[{"name":"Pkg","include":["' + Esc + '\\pkg\\P.dpk"]}]}}', TEncoding.ASCII);  // dl:ok hardcoded-absolute-path@0176 -- REVIEWED 2026-12-04 DLINT: JSON text fixture: the work-dir path is escaped into a generated config, the engine under test reads it; no filesystem operation of this test touches the literal
  var B: TDLRunResult:= TT2e.Eng(['resolve-dbs', '--project', TPath.Combine(Pkg, 'P.dpk'), '--config', M], Pkg);
  FO.Rec('ResolveDbsProjectPrintsDb', (B.ExitCode = 0) and B.StdOut.Contains('.sqlite'), 'exit=' + IntToStr(B.ExitCode) + ' out=' + B.StdOut + ' err=' + B.StdErr);
  var C: TDLRunResult:= TT2e.Eng(['resolve-dbs', '--in', TPath.Combine(Pkg, 'U1.pas'), '--config', M], Pkg);
  FO.Rec('ResolveDbsInPrintsDb', C.StdOut.Contains('.sqlite'), 'out=' + C.StdOut + ' err=' + C.StdErr);
  TT2e.Put(TPath.Combine(Cfg, 'App.dpr'), Prog('App', 'U1'));
  TT2e.Put(TPath.Combine(Cfg, 'U1.pas'), Stub('U1'));
  TT2e.Put(TPath.Combine(Cfg, 'other\Other.dpr'), Prog('Other', 'O1'));
  TT2e.Put(TPath.Combine(Cfg, 'other\O1.pas'), Stub('O1'));
  TFile.WriteAllText(TPath.Combine(Cfg, '.drag-lint.json'), '{"project":"' + Esc + '\\cfg\\other\\Other.dpr"}', TEncoding.ASCII);  // dl:ok hardcoded-absolute-path@22a5 -- REVIEWED 2026-12-04 DLINT: JSON text fixture: the work-dir path is escaped into a generated config, the engine under test reads it; no filesystem operation of this test touches the literal
  var D: TDLRunResult:= TT2e.Eng(['index', TPath.Combine(Cfg, 'App.dpr'), '--db', TPath.Combine(Out, 'd.sqlite'), '--dry-run'], Cfg);
  FO.Rec('PositionalBeatsConfigProject', not TRegEx.IsMatch(D.StdOut, 'Other\.dpr|O1\.pas'), D.StdOut);
  FO.Rec('StderrNamesOverride', D.StdErr.Contains('positional'), 'err=' + D.StdErr);
  var Dp: TDLRunResult:= TT2e.Eng(['index', '--db', TPath.Combine(Out, 'dp.sqlite'), '--dry-run'], Cfg);
  FO.Rec('ConfigProjectStillApplies', TRegEx.IsMatch(Dp.StdOut, 'Project: .*Other\.dpr'), 'exit=' + IntToStr(Dp.ExitCode));
  var E: TDLRunResult:= TT2e.Eng(['index', '--project', TPath.Combine(Cfg, 'App.dpr'), '--db', TPath.Combine(Out, 'e.sqlite'), '--dry-run'], Cfg);
  FO.Rec('ExplicitProjectBeatsConfig', TRegEx.IsMatch(E.StdOut, 'Project: .*\\cfg\\App\.dpr') and not E.StdOut.Contains('Other.dpr'), 'exit=' + IntToStr(E.ExitCode));
end;

procedure TDLT2eDpkProjectTargetTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eDpkProjectTargetTest.ClosureListsContainsUnit;
begin
  FO.Expect('ClosureListsContainsUnit');
end;

procedure TDLT2eDpkProjectTargetTest.RequiresNotReadAsUnit;
begin
  FO.Expect('RequiresNotReadAsUnit');
end;

procedure TDLT2eDpkProjectTargetTest.DprClosureListsUsesUnit;
begin
  FO.Expect('DprClosureListsUsesUnit');
end;

procedure TDLT2eDpkProjectTargetTest.ResolveDbsProjectPrintsDb;
begin
  FO.Expect('ResolveDbsProjectPrintsDb');
end;

procedure TDLT2eDpkProjectTargetTest.ResolveDbsInPrintsDb;
begin
  FO.Expect('ResolveDbsInPrintsDb');
end;

procedure TDLT2eDpkProjectTargetTest.PositionalBeatsConfigProject;
begin
  FO.Expect('PositionalBeatsConfigProject');
end;

procedure TDLT2eDpkProjectTargetTest.StderrNamesOverride;
begin
  FO.Expect('StderrNamesOverride');
end;

procedure TDLT2eDpkProjectTargetTest.ConfigProjectStillApplies;
begin
  FO.Expect('ConfigProjectStillApplies');
end;

procedure TDLT2eDpkProjectTargetTest.ExplicitProjectBeatsConfig;
begin
  FO.Expect('ExplicitProjectBeatsConfig');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eDpkProjectTargetTest);

end.
