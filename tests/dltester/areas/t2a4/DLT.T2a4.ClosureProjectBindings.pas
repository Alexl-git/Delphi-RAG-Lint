unit DLT.T2a4.ClosureProjectBindings;

/// <summary>GH #13: the compile closure gives the project's own unit bindings (.dpr `in` entries first, then
/// DCCReference entries) precedence over any path search; a missing listed file is not a binding; a rooted `in` path
/// holding `..` joins normalised, so the printed count is the number of distinct files.</summary>
/// <remarks>Twin of the retired tests\autotest\run_closure_project_bindings.ps1 (30 checks -> 30 tests, one per Check,
/// in the runner's order; every assert message names its Check). Driven through `index --project --dry-run`; each of
/// the 12 groups builds its fixture and runs the engine ONCE, in [SetupFixture] (cached in the fixture), its checks are separate tests.
/// Group 9 is the positive control; group 12 sets DRAGLINT_TEST_BDS_REGISTRY (restored after the run). Category t2a4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2a4.Common;

type
  /// <summary>The 12 fixture groups of the runner (group 6 also read as a .dpr, 8 as a second fixture).</summary>
  TGroupId = (grGh13, grNoPath, grCase, grDotted, grAbsolute, grConflict, grInPath, grMissing, grUnlisted, grRooted, grTail, grMissingB, grConflictDpr);

  /// <summary>run_closure_project_bindings.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4ClosureProjectBindingsTest = class
  strict private
    FWork: string;
    FDone: array[TGroupId] of Boolean;
    FClos: array[TGroupId] of TClosure;
    FRaw10: string;
    class procedure WriteUnit(const pPath, pName: string; const pUses: string = '');
    class procedure WriteDproj(const pDir, pSearch: string; const pRefs: array of string);
    function Group(pId: TGroupId): TClosure;
    function BuildGroup(pId: TGroupId): TClosure;
    function BuildG1: TClosure;
    function BuildG2: TClosure;
    function BuildG3: TClosure;
    function BuildG4: TClosure;
    function BuildG5: TClosure;
    function BuildG6: TClosure;
    function BuildG6Dpr: TClosure;
    function BuildG7: TClosure;
    function BuildG8: TClosure;
    function BuildG8b: TClosure;
    function BuildG9: TClosure;
    function BuildG10: string;
    function BuildG11: TClosure;
    function BuildG12: TClosure;
    class function DotDotPaths(const pC: TClosure): Integer;
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>[1] GH #13 repro: the listing parser found files.</summary>
    [Test] procedure Gh13ListingParsed;
    /// <summary>[1] Shared\Lib.pas is listed.</summary>
    [Test] procedure Gh13SharedListed;
    /// <summary>[1] Other\Lib.pas is NOT listed.</summary>
    [Test] procedure Gh13OtherNotListed;
    /// <summary>[1] The unit has one file.</summary>
    [Test] procedure Gh13OneFile;
    /// <summary>[1] A dry run wrote no DB.</summary>
    [Test] procedure Gh13DryRunWroteNoDb;
    /// <summary>[2] Without DCC_UnitSearchPath: Shared\Lib.pas is listed.</summary>
    [Test] procedure NoSearchPathSharedListed;
    /// <summary>[2] Without DCC_UnitSearchPath: Other\Lib.pas is NOT listed.</summary>
    [Test] procedure NoSearchPathOtherNotListed;
    /// <summary>[3] A binding matches the name in any case.</summary>
    [Test] procedure CaseInsensitiveName;
    /// <summary>[4] A dotted unit name binds whole.</summary>
    [Test] procedure DottedName;
    /// <summary>[5] An absolute DCCReference binds, with no `in` in the .dpr.</summary>
    [Test] procedure AbsoluteDccReference;
    /// <summary>[6] DCCReference and `in` disagree (.dproj): Shared\Y.pas is listed.</summary>
    [Test] procedure ConflictDprojSharedListed;
    /// <summary>[6] .dproj: Dup\Y.pas is NOT listed.</summary>
    [Test] procedure ConflictDprojDupNotListed;
    /// <summary>[6] One WARN line names both files.</summary>
    [Test] procedure ConflictOneWarn;
    /// <summary>[6] Resolving the .dpr: Shared\Y.pas is listed.</summary>
    [Test] procedure ConflictDprSharedListed;
    /// <summary>[6] Resolving the .dpr: Dup\Y.pas is NOT listed.</summary>
    [Test] procedure ConflictDprDupNotListed;
    /// <summary>[7] An `in` path is relative to the .dpr, wherever the using unit sits.</summary>
    [Test] procedure InPathRelativeToDpr;
    /// <summary>[8] A missing listed file: the search still answers.</summary>
    [Test] procedure MissingListedFileSearchAnswers;
    /// <summary>[8] The missing file is not listed.</summary>
    [Test] procedure MissingListedFileNotListed;
    /// <summary>[8] The .dpr's `in` file missing: the DCCReference binds.</summary>
    [Test] procedure MissingInFileDccReferenceBinds;
    /// <summary>[9] POSITIVE CONTROL: Paths\Helper.pas came through the path.</summary>
    [Test] procedure UnlistedUnitResolvesThroughPath;
    /// <summary>[9] Its own use Paths\Deep.pas too.</summary>
    [Test] procedure UnlistedUnitDeepToo;
    /// <summary>[9] The listed unit still has one file.</summary>
    [Test] procedure UnlistedListedStillOneFile;
    /// <summary>[10] Resolving the .dpr: DCCReference binds a USED unit.</summary>
    [Test] procedure DprArmBinds;
    /// <summary>[10] ...and never seeds an unused one.</summary>
    [Test] procedure DprArmNeverSeeds;
    /// <summary>[11] A rooted `in` path holding `..`: no listed path holds a `..`.</summary>
    [Test] procedure RootedNoDotDot;
    /// <summary>[11] Y.pas is listed once.</summary>
    [Test] procedure RootedYListedOnce;
    /// <summary>[11] The printed count equals the distinct files.</summary>
    [Test] procedure RootedCountIsDistinct;
    /// <summary>[12] POSITIVE CONTROL: the tail unit came through.</summary>
    [Test] procedure LibraryTailUnitCameThrough;
    /// <summary>[12] No listed path holds a `..`.</summary>
    [Test] procedure LibraryTailNoDotDot;
    /// <summary>[12] Y.pas is listed once.</summary>
    [Test] procedure LibraryTailYListedOnce;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Engine,
  DLT.WorkDir;

const
  MIN_FILES = 4;  // group 1 lists A, Lib, B and the program files

class procedure TDLT2a4ClosureProjectBindingsTest.WriteUnit(const pPath, pName, pUses: string);
begin
  if pUses <> '' then
    TT2a.Put(pPath, ['unit ' + pName + ';', 'interface', 'uses ' + pUses + ';', 'implementation', 'end.'])
  else
    TT2a.Put(pPath, ['unit ' + pName + ';', 'interface', 'implementation', 'end.']);
end;

class procedure TDLT2a4ClosureProjectBindingsTest.WriteDproj(const pDir, pSearch: string; const pRefs: array of string);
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
  { Every group runs the engine HERE, so the harness books the fixture-setup spawns to every test (P4 evidence; a lazy
    build booked them only to the first test of each group). A group that raises stays unbuilt: its tests build it
    again and fail on their own. }
  for var G: TGroupId:= Low(TGroupId) to High(TGroupId) do
    try
      Group(G);
    except  // dl:ok try-except-swallowed@d67a -- REVIEWED 2026-12-18 FIXP4: setup pre-build only; the unbuilt group is built again by its own tests, which raise there
      on Exception do FDone[G]:= False;
    end;
  try
    BuildG10;
  except  // dl:ok try-except-swallowed@e39c -- REVIEWED 2026-12-18 FIXP4: setup pre-build only; the unbuilt group is built again by its own tests, which raise there
    on Exception do FRaw10:= '';
  end;
end;

procedure TDLT2a4ClosureProjectBindingsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLT2a4ClosureProjectBindingsTest.Group(pId: TGroupId): TClosure;
begin
  if not FDone[pId] then
  begin
    FClos[pId]:= BuildGroup(pId);
    FDone[pId]:= True;
  end;
  Result:= FClos[pId];
end;

function TDLT2a4ClosureProjectBindingsTest.BuildGroup(pId: TGroupId): TClosure;
begin
  case pId of
    grGh13: Result:= BuildG1;
    grNoPath: Result:= BuildG2;
    grCase: Result:= BuildG3;
    grDotted: Result:= BuildG4;
    grAbsolute: Result:= BuildG5;
    grConflict: Result:= BuildG6;
    grInPath: Result:= BuildG7;
    grMissing: Result:= BuildG8;
    grUnlisted: Result:= BuildG9;
    grRooted: Result:= BuildG11;
    grTail: Result:= BuildG12;
    grMissingB: Result:= BuildG8b;
    grConflictDpr: Result:= BuildG6Dpr;
  else
    raise EArgumentOutOfRangeException.Create('no builder for the group');
  end;
end;

class function TDLT2a4ClosureProjectBindingsTest.DotDotPaths(const pC: TClosure): Integer;
begin
  Result:= TT2a.LinesMatching(pC.Show.Replace(' | ', #10), '\\\.\.\\');
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG1: TClosure;
begin
  var D: string:= TPath.Combine(FWork, 'g1');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  A in ''A.pas'',', '  Lib in ''Shared\Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'A.pas'), 'A');
  WriteUnit(TPath.Combine(D, 'Shared\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib');
  WriteDproj(D, 'Other', ['A.pas', 'Shared\Lib.pas', 'Other\B.pas']);
  Result:= TT2a.Closure(FWork, D, 'P.dproj');
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG2: TClosure;  // dl:ok duplicate-code -- REVIEWED 2026-12-18 TESTCONVZ: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g2');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  Lib in ''Shared\Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Shared\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib');
  WriteDproj(D, '', ['Shared\Lib.pas', 'Other\B.pas']);
  Result:= TT2a.Closure(FWork, D, 'P.dproj');
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG3: TClosure;  // dl:ok duplicate-code -- REVIEWED 2026-12-18 TESTCONVZ: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g3');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  lib in ''Shared\Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Shared\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'LIB');
  WriteDproj(D, 'Other', []);
  Result:= TT2a.Closure(FWork, D, 'P.dproj');
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG4: TClosure;  // dl:ok duplicate-code -- REVIEWED 2026-12-18 TESTCONVZ: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g4');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  My.Lib in ''Shared\My.Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Shared\My.Lib.pas'), 'My.Lib');
  WriteUnit(TPath.Combine(D, 'Other\My.Lib.pas'), 'My.Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'My.Lib');
  WriteDproj(D, 'Other', []);
  Result:= TT2a.Closure(FWork, D, 'P.dproj');
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG5: TClosure;  // dl:ok duplicate-code -- REVIEWED 2026-12-18 TESTCONVZ: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g5');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Elsewhere\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib');
  WriteDproj(D, 'Other', [D + '\Elsewhere\Lib.pas', 'Other\B.pas']);
  Result:= TT2a.Closure(FWork, D, 'P.dproj');
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG6: TClosure;  // dl:ok duplicate-code -- REVIEWED 2026-12-18 TESTCONVZ: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g6');
  var Pd: string:= D + '\App';
  TT2a.Put(TPath.Combine(Pd, 'P.dpr'), ['program P;', 'uses', '  A in ''A.pas'',', '  Y in ''..\Shared\Y.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(Pd, 'A.pas'), 'A', 'Y');
  WriteUnit(TPath.Combine(D, 'Shared\Y.pas'), 'Y');
  WriteUnit(TPath.Combine(D, 'Dup\Y.pas'), 'Y');
  WriteDproj(Pd, '', ['A.pas', '..\Dup\Y.pas']);
  Result:= TT2a.Closure(FWork, Pd, 'P.dproj');
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG6Dpr: TClosure;
begin
  Group(grConflict);  // the fixture of group 6 is on disk
  Result:= TT2a.Closure(FWork, FWork + '\g6\App', 'P.dpr');
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG7: TClosure;
begin
  var D: string:= TPath.Combine(FWork, 'g7');
  var Pd: string:= D + '\App\Proj';
  TT2a.Put(TPath.Combine(Pd, 'P.dpr'), ['program P;', 'uses', '  Lib in ''..\Shared\Lib.pas'',', '  B in ''..\Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'App\Shared\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'App\Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'App\Other\B.pas'), 'B', 'Lib');
  WriteDproj(Pd, '..\Other', []);
  Result:= TT2a.Closure(FWork, Pd, 'P.dproj');
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG8: TClosure;
begin
  var D: string:= TPath.Combine(FWork, 'g8');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  Lib in ''Gone\Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib');
  WriteDproj(D, 'Other', ['Gone\Lib.pas', 'Other\B.pas']);
  Result:= TT2a.Closure(FWork, D, 'P.dproj');
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG8b: TClosure;  // dl:ok duplicate-code -- REVIEWED 2026-12-18 TESTCONVZ: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g8b');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  Lib in ''Gone\Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Listed\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib');
  WriteDproj(D, 'Other', ['Listed\Lib.pas', 'Other\B.pas']);
  Result:= TT2a.Closure(FWork, D, 'P.dproj');
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG9: TClosure;  // dl:ok duplicate-code -- REVIEWED 2026-12-18 TESTCONVZ: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
begin
  var D: string:= TPath.Combine(FWork, 'g9');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  Lib in ''Shared\Lib.pas'',', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Shared\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib, Helper');
  WriteUnit(TPath.Combine(D, 'Paths\Helper.pas'), 'Helper', 'Deep');
  WriteUnit(TPath.Combine(D, 'Paths\Deep.pas'), 'Deep');
  WriteDproj(D, 'Other;Paths', []);
  Result:= TT2a.Closure(FWork, D, 'P.dproj');
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG10: string;
begin
  if FRaw10 <> '' then Exit(FRaw10);
  var D: string:= TPath.Combine(FWork, 'g10');
  TT2a.Put(TPath.Combine(D, 'P.dpr'), ['program P;', 'uses', '  B in ''Other\B.pas'';', 'begin', 'end.']);
  WriteUnit(TPath.Combine(D, 'Listed\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\Lib.pas'), 'Lib');
  WriteUnit(TPath.Combine(D, 'Other\B.pas'), 'B', 'Lib');
  WriteUnit(TPath.Combine(D, 'Listed\NeverUsed.pas'), 'NeverUsed');
  WriteDproj(D, 'Other', ['Listed\Lib.pas', 'Listed\NeverUsed.pas', 'Other\B.pas']);
  var R: TDLRunResult:= TDLEngine.Run(['selftest', 'closure', '--project', D + '\P.dpr'], FWork);
  FRaw10:= R.StdOut + R.StdErr;
  Result:= FRaw10;
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG11: TClosure;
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
  Result:= TT2a.Closure(FWork, Pd, 'P.dproj');
end;

function TDLT2a4ClosureProjectBindingsTest.BuildG12: TClosure;  // dl:ok duplicate-code -- REVIEWED 2026-12-18 TESTCONVZ: each group spells out its own fixture so one group reads (and fails) on its own, as in the runner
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
  TT2a.SetEnv('DRAGLINT_TEST_BDS_REGISTRY', Reg);
  try
    Result:= TT2a.Closure(FWork, Pd, 'P.dproj');
  finally
    TT2a.SetEnv('DRAGLINT_TEST_BDS_REGISTRY', '');
  end;
end;

procedure TDLT2a4ClosureProjectBindingsTest.Gh13ListingParsed;
begin
  Assert.IsTrue(Length(Group(grGh13).Files) >= MIN_FILES, 'the listing parser found files (raw shape): ' + Group(grGh13).Raw);
end;

procedure TDLT2a4ClosureProjectBindingsTest.Gh13SharedListed;
begin
  Assert.IsTrue(Group(grGh13).Has(FWork + '\g1\Shared\Lib.pas'), 'Shared\Lib.pas is listed: ' + Group(grGh13).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.Gh13OtherNotListed;
begin
  Assert.IsFalse(Group(grGh13).Has(FWork + '\g1\Other\Lib.pas'), 'Other\Lib.pas is NOT listed: ' + Group(grGh13).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.Gh13OneFile;
begin
  Assert.AreEqual(1, Group(grGh13).LeafCount('Lib.pas'), 'the unit has one file: ' + Group(grGh13).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.Gh13DryRunWroteNoDb;
begin
  Assert.IsFalse(Group(grGh13).DbWritten, 'a dry run wrote no DB');
end;

procedure TDLT2a4ClosureProjectBindingsTest.NoSearchPathSharedListed;
begin
  Assert.IsTrue(Group(grNoPath).Has(FWork + '\g2\Shared\Lib.pas'), 'Shared\Lib.pas is listed: ' + Group(grNoPath).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.NoSearchPathOtherNotListed;
begin
  Assert.IsFalse(Group(grNoPath).Has(FWork + '\g2\Other\Lib.pas'), 'Other\Lib.pas is NOT listed: ' + Group(grNoPath).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.CaseInsensitiveName;
begin
  Assert.IsTrue(Group(grCase).Has(FWork + '\g3\Shared\Lib.pas') and (Group(grCase).LeafCount('Lib.pas') = 1), 'only Shared\Lib.pas: ' + Group(grCase).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.DottedName;
begin
  Assert.IsTrue(Group(grDotted).Has(FWork + '\g4\Shared\My.Lib.pas') and (Group(grDotted).LeafCount('My.Lib.pas') = 1), 'only Shared\My.Lib.pas: ' + Group(grDotted).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.AbsoluteDccReference;
begin
  Assert.IsTrue(Group(grAbsolute).Has(FWork + '\g5\Elsewhere\Lib.pas') and (Group(grAbsolute).LeafCount('Lib.pas') = 1), 'only Elsewhere\Lib.pas: ' + Group(grAbsolute).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.ConflictDprojSharedListed;
begin
  Assert.IsTrue(Group(grConflict).Has(FWork + '\g6\Shared\Y.pas'), '.dproj entry: Shared\Y.pas is listed: ' + Group(grConflict).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.ConflictDprojDupNotListed;
begin
  Assert.IsFalse(Group(grConflict).Has(FWork + '\g6\Dup\Y.pas'), '.dproj entry: Dup\Y.pas is NOT listed: ' + Group(grConflict).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.ConflictOneWarn;
begin
  Assert.AreEqual(1, TT2a.LinesMatching(Group(grConflict).Raw, 'WARN: unit Y is listed twice: \S*\\Shared\\Y\.pas wins, \S*\\Dup\\Y\.pas is left out'),
    'one WARN line: the .dpr file wins, the DCCReference file is left out: ' + Group(grConflict).Raw);
end;

procedure TDLT2a4ClosureProjectBindingsTest.ConflictDprSharedListed;
begin
  Assert.IsTrue(Group(grConflictDpr).Has(FWork + '\g6\Shared\Y.pas'), '.dpr entry: Shared\Y.pas is listed: ' + Group(grConflictDpr).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.ConflictDprDupNotListed;
begin
  Assert.IsFalse(Group(grConflictDpr).Has(FWork + '\g6\Dup\Y.pas'), '.dpr entry: Dup\Y.pas is NOT listed: ' + Group(grConflictDpr).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.InPathRelativeToDpr;
begin
  Assert.IsTrue(Group(grInPath).Has(FWork + '\g7\App\Shared\Lib.pas') and (Group(grInPath).LeafCount('Lib.pas') = 1), 'only App\Shared\Lib.pas: ' + Group(grInPath).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.MissingListedFileSearchAnswers;
begin
  Assert.IsTrue(Group(grMissing).Has(FWork + '\g8\Other\Lib.pas'), 'Other\Lib.pas answers for the missing listing: ' + Group(grMissing).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.MissingListedFileNotListed;
begin
  Assert.IsFalse(Group(grMissing).Has(FWork + '\g8\Gone\Lib.pas'), 'the missing file is not listed: ' + Group(grMissing).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.MissingInFileDccReferenceBinds;
begin
  Assert.IsTrue(Group(grMissingB).Has(FWork + '\g8b\Listed\Lib.pas') and (Group(grMissingB).LeafCount('Lib.pas') = 1),
    'the .dpr''s `in` file missing: the DCCReference binds: ' + Group(grMissingB).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.UnlistedUnitResolvesThroughPath;
begin
  Assert.IsTrue(Group(grUnlisted).Has(FWork + '\g9\Paths\Helper.pas'), 'Paths\Helper.pas came through the path: ' + Group(grUnlisted).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.UnlistedUnitDeepToo;
begin
  Assert.IsTrue(Group(grUnlisted).Has(FWork + '\g9\Paths\Deep.pas'), 'its own use Paths\Deep.pas too: ' + Group(grUnlisted).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.UnlistedListedStillOneFile;
begin
  Assert.AreEqual(1, Group(grUnlisted).LeafCount('Lib.pas'), 'and the listed unit still has one file: ' + Group(grUnlisted).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.DprArmBinds;
begin
  var Raw: string:= BuildG10;
  Assert.IsTrue(Raw.Contains(FWork + '\g10\Listed\Lib.pas') and not Raw.Contains(FWork + '\g10\Other\Lib.pas'), 'the used unit binds to the listed file: ' + Raw);
end;

procedure TDLT2a4ClosureProjectBindingsTest.DprArmNeverSeeds;
begin
  Assert.IsFalse(BuildG10.Contains('NeverUsed'), 'the listed but unused unit is not seeded (reconcile''s EXTRA stays honest): ' + BuildG10);
end;

procedure TDLT2a4ClosureProjectBindingsTest.RootedNoDotDot;
begin
  Assert.AreEqual(0, DotDotPaths(Group(grRooted)), 'no listed path holds a ..: ' + Group(grRooted).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.RootedYListedOnce;
begin
  Assert.AreEqual(1, Group(grRooted).LeafCount('Y.pas'), 'Y.pas is listed once: ' + Group(grRooted).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.RootedCountIsDistinct;
begin
  var C: TClosure:= Group(grRooted);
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

procedure TDLT2a4ClosureProjectBindingsTest.LibraryTailUnitCameThrough;
begin
  Assert.IsTrue(Group(grTail).Has(FWork + '\g12\Shared\TailOnly.pas'), 'the tail unit came through (positive control): ' + Group(grTail).Raw);
end;

procedure TDLT2a4ClosureProjectBindingsTest.LibraryTailNoDotDot;
begin
  Assert.AreEqual(0, DotDotPaths(Group(grTail)), 'no listed path holds a ..: ' + Group(grTail).Show);
end;

procedure TDLT2a4ClosureProjectBindingsTest.LibraryTailYListedOnce;
begin
  Assert.AreEqual(1, Group(grTail).LeafCount('Y.pas'), 'Y.pas is listed once: ' + Group(grTail).Show);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4ClosureProjectBindingsTest);

end.
