unit DLT.T4e4.CyclesSuffixMapping;

/// <summary>Twin of run_cycles_suffix_mapping.ps1 (N-08 + A3-b): `cycles` and the circular-uses lint rule agree on a bare uses name and bind it the way dcc does -- an exact unit name wins, otherwise the FIRST unit scope of the project (DCC_Namespace) that makes a project unit of it; a name that matches neither is external (no project edge).</summary>
/// <remarks>13 runner checks -> 13 tests, 1:1: four cases (a: scope Proj.Storage, n: scope absent, b: Other.Lib first, o: Proj.Storage first), each with its "indexed" check and the lint / cycles pair, plus the control c1 (Other.Lib.SQLite is really indexed). The runner's "json parses" checks exist only as a failure branch; here a document that does not parse makes the case's pair of checks fail. Fixture tests\fixtures\cyclefix\suffix is copied into a TDLWorkDir folder; every call is a spawned engine with --library-db none. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cycles_suffix_mapping.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4CyclesSuffixMappingTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclesSuffixMappingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.Process,
  DLT.T4e4.Common;

const
  KEYS: array[0..12] of string = (
  'a.idx',
  'a1',
  'a2',
  'n.idx',
  'n1',
  'n2',
  'b.idx',
  'c1',
  'b1',
  'b2',
  'o.idx',
  'o1',
  'o2');
  CHECKS: array[0..12] of string = (
  'a indexed',
  'a1 control: lint-all reports circular-uses',
  'a2 cycles reports the group proj.app + proj.storage.sqlite',
  'n indexed',
  'n1 lint-all reports no circular-uses',
  'n2 cycles reports no group',
  'b indexed',
  'c1 control: Other.Lib.SQLite is indexed',
  'b1 lint-all reports no circular-uses',
  'b2 cycles reports no group',
  'o indexed',
  'o1 lint-all reports circular-uses',
  'o2 cycles reports the group proj.app + proj.storage.sqlite');

type
  /// <summary>The runner's Measure-Both result.</summary>
  TMeasure = record
    Indexed: Boolean;
    Lint: Integer;
    Groups: TArray<TJSONObject>;
    Doc: TJSONValue;
    Query: string;
    LintMsg: string;
  end;

procedure Cleanup(var pM: TMeasure);
begin
  FreeAndNil(pM.Doc);
end;

/// <summary>Index + lint-all (circular-uses) + cycles --format json for one case, into a per-tag DB.</summary>
function MeasureBoth(pFx: TC4Fx; const pRoot, pTag: string): TMeasure;
begin
  var Db: string:= pFx.P(pTag + '.sqlite');
  Result.Indexed:= TT3.Go(pFx, ['index', pRoot, '--db', Db, '--library-db', 'none']).ExitCode = 0;
  var Li: TDLProcResult:= TT3.Go(pFx, ['lint-all', '--db', Db, '--rule', 'circular-uses', '--json']);
  var Cy: TDLProcResult:= TT3.Go(pFx, ['cycles', '--db', Db, '--library-db', 'none', '--format', 'json']);
  Result.Lint:= 0;
  Result.LintMsg:= '';
  var LJ: TJSONValue:= TT4.Json(Li.StdOut, True);
  try
    if LJ is TJSONArray then
      for var E: TJSONValue in TJSONArray(LJ) do
        if SameText(C4Str(E, 'rule'), 'circular-uses') then
        begin
          Inc(Result.Lint);
          Result.LintMsg:= Result.LintMsg + C4Str(E, 'message') + ' | ';
        end;
  finally
    LJ.Free;
  end;
  Result.Doc:= TT4.Json(Cy.StdOut, True);
  Result.Groups:= nil;
  if Result.Doc is TJSONArray then
    for var G: TJSONValue in TJSONArray(Result.Doc) do
      if G is TJSONObject then
        Result.Groups:= Result.Groups + [TJSONObject(G)];
  Result.Query:= TT3.Go(pFx, ['query', '--name', 'Other.Lib.SQLite', '--db', Db]).StdOut;
end;

/// <summary>The runner's Test-Cycle: exactly one group holds both proj.app and proj.storage.sqlite.</summary>
function TestCycle(const pM: TMeasure): Boolean;
begin
  var N: Integer:= 0;
  for var G: TJSONObject in pM.Groups do
  begin
    var Units: TArray<string>:= C4Strs(G, 'units');
    if TT4.Has(Units, 'proj.app') and TT4.Has(Units, 'proj.storage.sqlite') then
      Inc(N);
  end;
  Result:= N = 1;
end;

function GroupsText(const pM: TMeasure): string;
begin
  Result:= (if pM.Doc = nil then '<no json>' else pM.Doc.ToJSON);
end;

/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4CyclesSuffixMappingTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4CyclesSuffixMappingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4cyclessuffixmapping');
  try
    var Root: string:= Fx.P('suffix');
    Fx.CopyFixture('tests\fixtures\cyclefix\suffix', 'suffix');
    // The runner's Set-Scopes: one Suffix.dproj per case with the DCC_Namespace under test.
    var SetScopes: TProc<string>:= procedure(pNs: string)
      begin
        Fx.Put('suffix\Suffix.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup><MainSource>Suffix.dpr</MainSource>' +
          (if pNs <> '' then '<DCC_Namespace>' + pNs + '</DCC_Namespace>' else '') + '</PropertyGroup>'#10'  <ItemGroup>'#10 +
          '    <DelphiCompile Include="Suffix.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
          '    <DCCReference Include="Proj.App.pas"/>'#10'    <DCCReference Include="Proj.Storage.SQLite.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10);
      end;

    // (a) scope Proj.Storage in DCC_Namespace
    SetScopes('Proj.Storage;System;Vcl');
    var A: TMeasure:= MeasureBoth(Fx, Root, 'a');
    Chk('a.idx', A.Indexed, 'index failed');
    Chk('a1', A.Lint >= 1, A.LintMsg);
    Chk('a2', TestCycle(A), GroupsText(A));
    Cleanup(A);

    // (n) DCC_Namespace without Proj.Storage
    SetScopes('System;Xml;Data;Datasnap;Web;Soap;Winapi;System.Win;$(DCC_Namespace)');
    var N: TMeasure:= MeasureBoth(Fx, Root, 'n');
    Chk('n.idx', N.Indexed, 'index failed');
    Chk('n1', N.Lint = 0, N.LintMsg);
    Chk('n2', (N.Doc <> nil) and (Length(N.Groups) = 0), GroupsText(N));
    Cleanup(N);

    // (b) Other.Lib.SQLite, DCC_Namespace Other.Lib first
    Fx.Put('suffix\Other.Lib.SQLite.pas', TT4.L(['unit Other.Lib.SQLite;', '', 'interface', '', 'function OtherName: string;', '', 'implementation', '',
      'function OtherName: string;', 'begin', '  Result := ''other'';', 'end;', '', 'end.']));
    SetScopes('Other.Lib;Proj.Storage;System');
    var B: TMeasure:= MeasureBoth(Fx, Root, 'b');
    Chk('b.idx', B.Indexed, 'index failed');
    Chk('c1', C4Rx(B.Query, 'Other\.Lib\.SQLite'), B.Query);
    Chk('b1', B.Lint = 0, B.LintMsg);
    Chk('b2', (B.Doc <> nil) and (Length(B.Groups) = 0), GroupsText(B));
    Cleanup(B);

    // (o) same files, DCC_Namespace Proj.Storage first
    SetScopes('Proj.Storage;Other.Lib;System');
    var O: TMeasure:= MeasureBoth(Fx, Root, 'o');
    Chk('o.idx', O.Indexed, 'index failed');
    Chk('o1', O.Lint >= 1, O.LintMsg);
    Chk('o2', TestCycle(O), GroupsText(O));
    Cleanup(O);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4CyclesSuffixMappingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4CyclesSuffixMappingTest.T1CyclesSuffixMappingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1CyclesSuffixMappingCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4CyclesSuffixMappingTest);

end.