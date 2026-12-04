unit DLT.T2a4.ClosureProjectBindings;

/// <summary>GH #13: the compile closure gives the project's own unit bindings (.dpr `in` entries first, then
/// DCCReference entries) precedence over any path search; a missing listed file is not a binding; a rooted `in` path
/// holding `..` joins normalised, so the printed count is the number of distinct files.</summary>
/// <remarks>Twin of tests\autotest\run_closure_project_bindings.ps1 (30 checks -> 12 tests, one per group; every
/// assert message names its Check). Driven through `index --project --dry-run`; group 9 is the positive control; group
/// 12 sets DRAGLINT_TEST_BDS_REGISTRY (restored after the test). Category t2a4.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_closure_project_bindings.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4ClosureProjectBindingsTest = class
  strict private
    FWork: string;
    procedure WriteUnit(const pPath, pName: string; const pUses: string = '');
    procedure WriteDproj(const pDir, pSearch: string; const pRefs: array of string);
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>[1] GH #13 repro: the .dpr names Shared\Lib.pas, Other is on the search path.</summary>
    [Test] procedure Gh13Repro;
    /// <summary>[2] The same without DCC_UnitSearchPath.</summary>
    [Test] procedure WithoutSearchPath;
    /// <summary>[3] A binding matches the name in any case.</summary>
    [Test] procedure CaseInsensitiveName;
    /// <summary>[4] A dotted unit name binds whole.</summary>
    [Test] procedure DottedName;
    /// <summary>[5] An absolute DCCReference binds, with no `in` in the .dpr.</summary>
    [Test] procedure AbsoluteDccReference;
    /// <summary>[6] DCCReference and `in` disagree: the .dpr wins, one WARN names both.</summary>
    [Test] procedure ConflictDprWins;
    /// <summary>[7] An `in` path is relative to the .dpr, wherever the using unit sits.</summary>
    [Test] procedure InPathRelativeToDpr;
    /// <summary>[8] A binding whose file is missing does not bind: the search still answers.</summary>
    [Test] procedure MissingListedFile;
    /// <summary>[9] POSITIVE CONTROL: a unit the project does not list still resolves through the path.</summary>
    [Test] procedure UnlistedUnitResolvesThroughPath;
    /// <summary>[10] Resolving the .dpr: DCCReference binds a USED unit, never seeds an unused one.</summary>
    [Test] procedure DprArmBindsButNeverSeeds;
    /// <summary>[11] A rooted `in` path holding `..` joins normalised; the count is distinct files.</summary>
    [Test] procedure RootedDotDotNormalised;
    /// <summary>[12] The same when the older target's library path holds the `..`.</summary>
    [Test] procedure LibraryTailDotDotNormalised;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a4.Common;

const
  MIN_FILES = 4;  // group 1 lists A, Lib, B and the program files

procedure TDLT2a4ClosureProjectBindingsTest.WriteUnit(const pPath, pName, pUses: string);
begin
  if pUses <> '' then
    TT2a.Put(pPath, ['unit ' + pName + ';', 'interface', 'uses ' + pUses + ';', 'implementation', 'end.'])
  else
    TT2a.Put(pPath, ['unit ' + pName + ';', 'interface', 'implementation', 'end.']);
end;

procedure TDLT2a4ClosureProjectBindingsTest.WriteDproj(const pDir, pSearch: string; const pRefs: array of string);
begin
  var Sp: string:= if pSearch <> '' then '<PropertyGroup><DCC_UnitSearchPath>' + pSearch + '</DCC_UnitSearchPath></PropertyGroup>' else '';
  var Items: string:= '';
  for var R: string in pRefs do
    Items:= Items + '<DCCReference Include="' + R + '"/>';
  TT2a.Put(TPath.Combine(pDir, 'P.dproj'), ['<Project><PropertyGroup><MainSource>P.dpr</MainSource><ProjectVersion>20.1</ProjectVersion></PropertyGroup>' +
    Sp + '<ItemGroup><DelphiCompile Include="P.dpr"/>' + Items + '</ItemGroup></Project>']);
end;

procedure TDLT2a4ClosureProjectBindingsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('closbind');
end;

procedure TDLT2a4ClosureProjectBindingsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4ClosureProjectBindingsTest.Gh13Repro;
begin
  var D: string:= TPath.Combine(FWork, 'g1');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  A in ''A.pas'',', '  Lib in ''Shared\Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'A.pas'), 'A');
  WriteUnit(TPath.Combine(D, 'Shared\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib');
  WriteDproj(D, 'Other', ['A.pas', 'Shared\Lib.pas', 'Other\B.pas']);
  var C: TClosure:= TT2a.Closure(FWork, D, 'P.dproj');
  Assert.IsTrue(Length(C.Files) >= MIN_FILES, 'the listing parser found files (raw shape): ' + C.Raw);
  Assert.IsTrue(C.Has(D + '\Shared\Lib.pas'), 'Shared\Lib.pas is listed: ' + C.Show);
  Assert.IsFalse(C.Has(D + '\Other\Lib.pas'), 'Other\Lib.pas is NOT listed: ' + C.Show);
  Assert.AreEqual(1, C.LeafCount('Lib.pas'), 'the unit has one file: ' + C.Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.WithoutSearchPath;  // dl:ok duplicate-code -- REVIEWED 2026-12-03 DTEST2a: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g2');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  Lib in ''Shared\Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Shared\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib');
  WriteDproj(D, '', ['Shared\Lib.pas', 'Other\B.pas']);
  var C: TClosure:= TT2a.Closure(FWork, D, 'P.dproj');
  Assert.IsTrue(C.Has(D + '\Shared\Lib.pas'), 'Shared\Lib.pas is listed: ' + C.Show);
  Assert.IsFalse(C.Has(D + '\Other\Lib.pas'), 'Other\Lib.pas is NOT listed: ' + C.Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.CaseInsensitiveName;  // dl:ok duplicate-code@1a80 -- REVIEWED 2026-12-03 DTEST2a: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g3');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  lib in ''Shared\Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Shared\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'LIB');
  WriteDproj(D, 'Other', []);
  var C: TClosure:= TT2a.Closure(FWork, D, 'P.dproj');
  Assert.IsTrue(C.Has(D + '\Shared\Lib.pas') and (C.LeafCount('Lib.pas') = 1), 'only Shared\Lib.pas: ' + C.Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.DottedName;  // dl:ok duplicate-code@a7cb -- REVIEWED 2026-12-03 DTEST2a: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g4');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  My.Lib in ''Shared\My.Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Shared\My.Lib.pas'), 'My.Lib');
  WriteUnit(TPath.Combine(D, 'Other\My.Lib.pas'), 'My.Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'My.Lib');
  WriteDproj(D, 'Other', []);
  var C: TClosure:= TT2a.Closure(FWork, D, 'P.dproj');
  Assert.IsTrue(C.Has(D + '\Shared\My.Lib.pas') and (C.LeafCount('My.Lib.pas') = 1), 'only Shared\My.Lib.pas: ' + C.Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.AbsoluteDccReference;  // dl:ok duplicate-code -- REVIEWED 2026-12-03 DTEST2a: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g5');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Elsewhere\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib');
  WriteDproj(D, 'Other', [D + '\Elsewhere\Lib.pas', 'Other\B.pas']);
  var C: TClosure:= TT2a.Closure(FWork, D, 'P.dproj');
  Assert.IsTrue(C.Has(D + '\Elsewhere\Lib.pas') and (C.LeafCount('Lib.pas') = 1), 'only Elsewhere\Lib.pas: ' + C.Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.ConflictDprWins;  // dl:ok duplicate-code -- REVIEWED 2026-12-03 DTEST2a: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g6');
  var Pd: string:= D + '\App';
  TT2a.Put(TPath.Combine(Pd, 'P.dpr'), ['program P;', 'uses', '  A in ''A.pas'',', '  Y in ''..\Shared\Y.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(Pd, 'A.pas'), 'A', 'Y');
  WriteUnit(TPath.Combine(D, 'Shared\Y.pas'), 'Y');
  WriteUnit(TPath.Combine(D, 'Dup\Y.pas'), 'Y');
  WriteDproj(Pd, '', ['A.pas', '..\Dup\Y.pas']);
  var C: TClosure:= TT2a.Closure(FWork, Pd, 'P.dproj');
  Assert.IsTrue(C.Has(D + '\Shared\Y.pas'), '.dproj entry: Shared\Y.pas is listed: ' + C.Show);
  Assert.IsFalse(C.Has(D + '\Dup\Y.pas'), '.dproj entry: Dup\Y.pas is NOT listed: ' + C.Show);
  Assert.AreEqual(1, TT2a.LinesMatching(C.Raw, 'WARN: unit Y is listed twice: \S*\\Shared\\Y\.pas wins, \S*\\Dup\\Y\.pas is left out'),
    'one WARN line: the .dpr file wins, the DCCReference file is left out: ' + C.Raw);
  C:= TT2a.Closure(FWork, Pd, 'P.dpr');
  Assert.IsTrue(C.Has(D + '\Shared\Y.pas'), '.dpr entry: Shared\Y.pas is listed: ' + C.Show);
  Assert.IsFalse(C.Has(D + '\Dup\Y.pas'), '.dpr entry: Dup\Y.pas is NOT listed: ' + C.Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.InPathRelativeToDpr;
begin
  var D: string:= TPath.Combine(FWork, 'g7');
  var Pd: string:= D + '\App\Proj';
  TT2a.Put(TPath.Combine(Pd, 'P.dpr'), ['program P;', 'uses', '  Lib in ''..\Shared\Lib.pas'',', '  B in ''..\Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'App\Shared\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'App\Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'App\Other\B.pas'), 'B', 'Lib');
  WriteDproj(Pd, '..\Other', []);
  var C: TClosure:= TT2a.Closure(FWork, Pd, 'P.dproj');
  Assert.IsTrue(C.Has(D + '\App\Shared\Lib.pas') and (C.LeafCount('Lib.pas') = 1), 'only App\Shared\Lib.pas: ' + C.Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.MissingListedFile;
begin
  var D: string:= TPath.Combine(FWork, 'g8');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  Lib in ''Gone\Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib');
  WriteDproj(D, 'Other', ['Gone\Lib.pas', 'Other\B.pas']);
  var C: TClosure:= TT2a.Closure(FWork, D, 'P.dproj');
  Assert.IsTrue(C.Has(D + '\Other\Lib.pas'), 'Other\Lib.pas answers for the missing listing: ' + C.Show);
  Assert.IsFalse(C.Has(D + '\Gone\Lib.pas'), 'the missing file is not listed: ' + C.Show);
  D:= TPath.Combine(FWork, 'g8b');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  Lib in ''Gone\Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Listed\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib');
  WriteDproj(D, 'Other', ['Listed\Lib.pas', 'Other\B.pas']);
  C:= TT2a.Closure(FWork, D, 'P.dproj');
  Assert.IsTrue(C.Has(D + '\Listed\Lib.pas') and (C.LeafCount('Lib.pas') = 1), 'the .dpr''s `in` file missing: the DCCReference binds: ' + C.Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.UnlistedUnitResolvesThroughPath;  // dl:ok duplicate-code@9f4f -- REVIEWED 2026-12-03 DTEST2a: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g9');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  Lib in ''Shared\Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Shared\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib, Helper');
  WriteUnit(TPath.Combine(D, 'Paths\Helper.pas'), 'Helper', 'Deep');
  WriteUnit(TPath.Combine(D, 'Paths\Deep.pas'), 'Deep');
  WriteDproj(D, 'Other;Paths', []);
  var C: TClosure:= TT2a.Closure(FWork, D, 'P.dproj');
  Assert.IsTrue(C.Has(D + '\Paths\Helper.pas'), 'Paths\Helper.pas came through the path: ' + C.Show);
  Assert.IsTrue(C.Has(D + '\Paths\Deep.pas'), 'its own use Paths\Deep.pas too: ' + C.Show);
  Assert.AreEqual(1, C.LeafCount('Lib.pas'), 'and the listed unit still has one file: ' + C.Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.DprArmBindsButNeverSeeds;  // dl:ok duplicate-code@e5de -- REVIEWED 2026-12-03 DTEST2a: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g10');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Listed\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib');
  WriteUnit(TPath.Combine(D, 'Listed\NeverUsed.pas'), 'NeverUsed');
  WriteDproj(D, 'Other', ['Listed\Lib.pas', 'Listed\NeverUsed.pas', 'Other\B.pas']);
  var R: TDLRunResult:= TDLEngine.Run(['selftest', 'closure', '--project', D + '\P.dpr'], FWork);
  var Raw: string:= R.StdOut + R.StdErr;
  Assert.IsTrue(Raw.Contains(D + '\Listed\Lib.pas') and not Raw.Contains(D + '\Other\Lib.pas'), 'the used unit binds to the listed file: ' + Raw);
  Assert.IsFalse(Raw.Contains('NeverUsed'), 'the listed but unused unit is not seeded: ' + Raw);
end;

procedure TDLT2a4ClosureProjectBindingsTest.RootedDotDotNormalised;
begin
  var D: string:= TPath.Combine(FWork, 'g11');
  var Pd: string:= D + '\Proj';
  TT2a.Put(TPath.Combine(Pd, 'P.dpr'), ['program P;', 'uses', '  A in ''A.pas'',', '  X in ''..\Shared\X.pas'',',
    '  Y in ''' + Pd + '\..\Shared\Y.pas'',', '  Y2 in ''' + Pd + '\..\SHARED\Y2.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(Pd, 'A.pas'), 'A', 'X, Y, Y2, Z');
  WriteUnit(TPath.Combine(D, 'Shared\X.pas'), 'X', 'Y');
  WriteUnit(TPath.Combine(D, 'Shared\Y.pas'), 'Y');
  WriteUnit(TPath.Combine(D, 'Shared\Y2.pas'), 'Y2');
  WriteUnit(TPath.Combine(D, 'Shared\Z.pas'), 'Z');
  WriteDproj(Pd, '..\Shared', ['A.pas', '..\Shared\X.pas']);
  var C: TClosure:= TT2a.Closure(FWork, Pd, 'P.dproj');
  Assert.AreEqual(0, TT2a.LinesMatching(C.Show.Replace(' | ', #10), '\\\.\.\\'), 'no listed path holds a ..: ' + C.Show);
  Assert.AreEqual(1, C.LeafCount('Y.pas'), 'Y.pas is listed once: ' + C.Show);
  var Distinct: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var F: string in C.Files do
      Distinct.AddOrSetValue(TPath.GetFullPath(F).ToLowerInvariant, True);
    Assert.IsTrue((C.Count = Distinct.Count) and (C.Count = Length(C.Files)),
      Format('the printed count equals the distinct files: count=%d distinct=%d listed=%d', [C.Count, Distinct.Count, Length(C.Files)]));
  finally
    Distinct.Free;
  end;
end;

procedure TDLT2a4ClosureProjectBindingsTest.LibraryTailDotDotNormalised;  // dl:ok duplicate-code@e8fc -- REVIEWED 2026-12-03 DTEST2a: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g12');
  var Pd: string:= D + '\Proj';
  TT2a.Put(TPath.Combine(Pd, 'P.dpr'), ['program P;', 'uses', '  A in ''A.pas'',', '  Y in ''..\Shared\Y.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(Pd, 'A.pas'), 'A', 'Y, TailOnly');
  WriteUnit(TPath.Combine(D, 'Shared\Y.pas'), 'Y');
  WriteUnit(TPath.Combine(D, 'Shared\TailOnly.pas'), 'TailOnly', 'Y');
  TT2a.Put(TPath.Combine(Pd, 'P.dproj'), ['<Project><PropertyGroup><MainSource>P.dpr</MainSource><ProjectVersion>20.1</ProjectVersion></PropertyGroup></Project>']);
  var S23: string:= D + '\Studio\23.0';
  var S37: string:= D + '\Studio\37.0';
  TDirectory.CreateDirectory(S23);
  TDirectory.CreateDirectory(S37);
  var Sp: string:= (Pd + '\..\Shared').Replace('\', '\\');
  var Lib: string:= '{"Win32":{"Search Path":"' + Sp + '","Browsing Path":""},"Win64":{"Search Path":"' + Sp + '","Browsing Path":""}}';
  var None: string:= '{"Win32":{"Search Path":"","Browsing Path":""},"Win64":{"Search Path":"","Browsing Path":""}}';
  var Reg: string:= D + '\registry.json';
  TDLWorkDir.WriteAsciiCrlf(Reg, '{"23.0":{"RootDir":"' + S23.Replace('\', '\\') + '","Library":' + Lib + ',"Environment Variables":{}},' +
    '"37.0":{"RootDir":"' + S37.Replace('\', '\\') + '","Library":' + None + ',"Environment Variables":{}}}');
  var C: TClosure;
  TT2a.SetEnv('DRAGLINT_TEST_BDS_REGISTRY', Reg);
  try
    C:= TT2a.Closure(FWork, Pd, 'P.dproj');
  finally
    TT2a.SetEnv('DRAGLINT_TEST_BDS_REGISTRY', '');
  end;
  Assert.IsTrue(C.Has(D + '\Shared\TailOnly.pas'), 'the tail unit came through (positive control): ' + C.Raw);
  Assert.AreEqual(0, TT2a.LinesMatching(C.Show.Replace(' | ', #10), '\\\.\.\\'), 'no listed path holds a ..: ' + C.Show);
  Assert.AreEqual(1, C.LeafCount('Y.pas'), 'Y.pas is listed once: ' + C.Show);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4ClosureProjectBindingsTest);

end.
