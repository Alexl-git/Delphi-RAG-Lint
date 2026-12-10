unit DLT.T4fs19.Sbomvex;

/// <summary>Twin of run_v161_SBOMVEX.ps1 (1.61 SBOMVEX): `drag-lint sbom --vex &lt;file.json&gt;` writes a CycloneDX 1.6 `vulnerabilities` array whose verdict is read from the index conservatively (not_affected / code_not_reachable only for a routine no unit of the closure references by name; in_triage for dispatch, published, no source, undeclared, property accessors, enumerators, operators, interfaces; code_not_present only with --map), the closure (not the library index) decides, a map flips code_not_present back to in_triage when it links the unit, bad input is refused, and every document validates against the vendored CycloneDX 1.6 schema.</summary>
/// <remarks>Twin of run_v161_SBOMVEX.ps1, check for check: all 50 checks (setup x2, V x34 incl. its SCHEMA check, P0, P1 x3, M x4 incl. its SCHEMA check, P2, R1-R5). The runner's Test-Json -SchemaFile is TS19Schema (DLT.T4fs19.H3Common): the schema is bundled exactly as the runner does (the spdx $ref is replaced by its enum, the jsf signature $ref by {"type":"object"}) and the document is validated against it. Fixture read in place from tests\fixtures\sbom-vex (the engine never writes there: --db and --library-db are scratch DBs). The engine is SPAWNED, stdout and stderr apart. Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_SBOMVEX.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19SbomvexTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19SbomvexCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4fs19.H3Common;

type
  TDispatchRow = record
    Id, What, Say: string;
  end;

const
  DispatchRows: array[0..7] of TDispatchRow = (
    (Id: 'CVE-TEST-0011'; What: 'Render, virtual'; Say: 'dispatch'),
    (Id: 'CVE-TEST-0012'; What: 'Paint, override'; Say: 'dispatch'),
    (Id: 'CVE-TEST-0013'; What: 'Destroy, destructor (reached through Free)'; Say: 'destructor'),
    (Id: 'CVE-TEST-0015'; What: 'TVec.Add, class operator'; Say: 'operator'),
    (Id: 'CVE-TEST-0016'; What: 'Exec, implements IExec'; Say: 'interface'),
    (Id: 'CVE-TEST-0017'; What: 'WMPing, message handler'; Say: 'dispatch'),
    (Id: 'CVE-TEST-0018'; What: 'Tick, dynamic'; Say: 'dispatch'),
    (Id: 'CVE-TEST-0021'; What: 'TRunner.Run, its type implements an interface no index declares'; Say: 'interface no index'));
  ForInRows: array[0..1] of TDispatchRow = (
    (Id: 'CVE-TEST-0019'; What: 'TBagEnum.MoveNext'; Say: ''),
    (Id: 'CVE-TEST-0020'; What: 'TBag.GetEnumerator'; Say: ''));
  RefAcme = 'unknown-dir:libs/Acme';
  RefApp = 'app:VexApp';

var
  Ids: TArray<string>;

/// <summary>The vulnerability object with an id (nil when absent).</summary>
function Vuln(pJ: TJSONValue; const pId: string): TJSONValue;
begin
  Result:= nil;
  var A: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('vulnerabilities'));
  if A is TJSONArray then
    for var V: TJSONValue in TJSONArray(A) do
      if SameText(C4Str(V, 'id'), pId) then
        Exit(V);
end;

/// <summary>"state/justification" of a vulnerability, '&lt;none&gt;' when absent.</summary>
function State(pJ: TJSONValue; const pId: string): string;
begin
  var V: TJSONValue:= Vuln(pJ, pId);
  Result:= (if V = nil then '<none>' else C4Str(V, 'analysis.state') + '/' + C4Str(V, 'analysis.justification'));
end;

/// <summary>The analysis.detail text.</summary>
function Detail(pJ: TJSONValue; const pId: string): string;
begin
  Result:= C4Str(Vuln(pJ, pId), 'analysis.detail');
end;

/// <summary>The affects refs joined with '|'.</summary>
function Affects(pJ: TJSONValue; const pId: string): string;
begin
  Result:= '';
  var A: TJSONValue:= Vuln(pJ, pId);
  A:= (if A = nil then nil else A.FindValue('affects'));
  if A is TJSONArray then
    for var X: TJSONValue in TJSONArray(A) do
      Result:= Result + (if Result = '' then '' else '|') + C4Str(X, 'ref');
end;

/// <summary>The values of the properties of a node that have a given name.</summary>
function PropValues(pNode: TJSONValue; const pName: string): TArray<string>;
begin
  Result:= nil;
  var A: TJSONValue:= (if pNode = nil then nil else pNode.FindValue('properties'));
  if A is TJSONArray then
    for var P: TJSONValue in TJSONArray(A) do
      if SameText(C4Str(P, 'name'), pName) then
        Result:= Result + [C4Str(P, 'value')];
end;

/// <summary>A Delphi linker map listing the given units (the runner's MapText).</summary>
function MapText(const pUnits: array of string): string;
begin
  Result:= ''#13#10' Start         Length     Name                   Class'#13#10' 0001:00401000 000F0000H .text                   CODE'#13#10#13#10#13#10'Detailed map of segments'#13#10#13#10;
  for var I: Integer:= 0 to High(pUnits) do
    Result:= Result + Format(' 0001:%.8X 00000010 C=CODE     S=.text    G=(none)   M=%s ACBP=A9'#13#10, [I * 16, pUnits[I]]);  // dl:ok concat-in-loop@e8de, magic-literal@e8de -- REVIEWED 2026-12-05 DTEST3: a handful of short strings for a failure message or id list, not a hot path; REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  Result:= Result + #13#10;
end;

/// <summary>The CycloneDX 1.6 schema bundled as the runner does: the spdx $ref becomes its enum, the jsf signature $ref becomes an object.</summary>
function BundledSchema: TJSONValue;
begin
  var Dir: string:= TDLPaths.Repo('tests\fixtures\sbom\schema');
  var Spdx: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Dir + '\spdx.schema.json'));
  try
    var Enum: string:= '"type": "string", "enum": ' + Spdx.FindValue('enum').ToJSON;
    var Text: string:= TFile.ReadAllText(Dir + '\bom-1.6.schema.json').Replace('"$ref": "spdx.schema.json"', Enum).Replace('"$ref": "jsf-0.82.schema.json#/definitions/signature"', '"type": "object"');
    Result:= TJSONObject.ParseJSONValue(Text);
  finally
    Spdx.Free;
  end;
end;

/// <summary>The runner's SchemaOk: one "SCHEMA valid" check for the document of a run.</summary>
procedure SchemaCheck(pRec: TC4Rec; pSchema: TS19Schema; pDoc: TJSONValue; const pLabel: string);
begin
  pRec.Add(pLabel + ' SCHEMA valid against the vendored CycloneDX 1.6 schema', (pDoc <> nil) and pSchema.Valid(pDoc), 'schema: ' + pSchema.Error);
end;

procedure TDLT4fs19SbomvexTest.SetupFixture;  // dl:ok cyclomatic-complexity@9ff7 -- REVIEWED 2026-12-09 DTEST4F: one fixture setup mirrors the runner linear Check list 1:1; splitting it would hide the runner correspondence
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1sbomvex');
  var Docs: TArray<TJSONValue>:= nil;
  var SchemaJson: TJSONValue:= BundledSchema;
  var Schema: TS19Schema:= TS19Schema.Create(SchemaJson);
  try
    var Fix: string:= TDLPaths.Repo('tests\fixtures\sbom-vex');
    var ProjDb: string:= Fx.P('proj.sqlite');
    var LibDb: string:= Fx.P('lib.sqlite');
    var Dproj: string:= Fix + '\proj\app\VexApp.dproj';
    var Vex: string:= Fix + '\vex.json';
    // Sbom: one `sbom` run; the parsed document is owned by Docs.
    var Sbom: TFunc<string, string, TArray<string>, TDLProcResult>:=
      function(pProj, pDb: string; pMore: TArray<string>): TDLProcResult
      begin
        var A: TArray<string>:= ['sbom', '--project', pProj, '--db', pDb, '--library-db', LibDb];
        Result:= TT3.Go(Fx, A + pMore);
      end;
    // Doc: the JSON document of a run (nil when stdout is not JSON), owned by Docs.
    var Doc: TFunc<TDLProcResult, TJSONValue>:=
      function(pR: TDLProcResult): TJSONValue
      begin
        Result:= TJSONObject.ParseJSONValue(pR.StdOut);
        if Result <> nil then
          Docs:= Docs + [Result];
      end;

    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fix + '\proj', '--db', ProjDb]);
    FRec.Add('setup: project fixture indexed', Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));
    Ix:= TT3.Go(Fx, ['index', Fix + '\libs', '--db', LibDb]);
    FRec.Add('setup: library fixture indexed', Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));

    var R: TDLProcResult:= Sbom(Dproj, ProjDb, ['--vex', Vex]);
    FRec.Add('V exit 0', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    var J: TJSONValue:= Doc(R);
    FRec.Add('V stdout parses as JSON', J <> nil);
    if J <> nil then
    begin
      SchemaCheck(FRec, Schema, J, 'V');
      FRec.Add('V one vulnerabilities entry per input row (22)', C4Len(J, 'vulnerabilities') = 22, IntToStr(C4Len(J, 'vulnerabilities')));  // dl:ok large-magic-number@3639, magic-literal@3639 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      FRec.Add('V 0001 ParseUnsafe, called only from a unit OUTSIDE the closure: not_affected/code_not_reachable', State(J, 'CVE-TEST-0001') = 'not_affected/code_not_reachable', State(J, 'CVE-TEST-0001'));
      FRec.Add('V 0001 affects the Acme component; source and description carried over', (Affects(J, 'CVE-TEST-0001') = RefAcme) and (C4Str(Vuln(J, 'CVE-TEST-0001'), 'source.name') = 'TEST') and
        C4Rx(C4Str(Vuln(J, 'CVE-TEST-0001'), 'source.url'), 'CVE-TEST-0001$') and C4Rx(C4Str(Vuln(J, 'CVE-TEST-0001'), 'description'), 'outside the closure'), Affects(J, 'CVE-TEST-0001'));
      FRec.Add('V 0001 detail names the method and its blind spots', C4Rx(Detail(J, 'CVE-TEST-0001'), 'no reference'), Detail(J, 'CVE-TEST-0001'));
      FRec.Add('V 0002 ParseSafe, called by AppMain: in_triage, the call site named', (State(J, 'CVE-TEST-0002') = 'in_triage/') and C4Rx(Detail(J, 'CVE-TEST-0002'), 'AppMain\.pas:\d+'),
        State(J, 'CVE-TEST-0002') + ' ' + Detail(J, 'CVE-TEST-0002'));
      FRec.Add('V 0002 the call site is relative to the project folder: no build-machine path in the document', not C4Rx(R.StdOut, TRegEx.Escape(Fix.Replace('\', '\\'))));
      FRec.Add('V 0003 Inner, called inside the library by ParseSafe: in_triage (conservative)', State(J, 'CVE-TEST-0003') = 'in_triage/', State(J, 'CVE-TEST-0003'));
      FRec.Add('V 0004 Recurse, called only by itself: not_affected/code_not_reachable', State(J, 'CVE-TEST-0004') = 'not_affected/code_not_reachable', State(J, 'CVE-TEST-0004'));
      FRec.Add('V 0005 Dump (unreferenced) + Load (called): in_triage -- one reachable routine decides', State(J, 'CVE-TEST-0005') = 'in_triage/', State(J, 'CVE-TEST-0005'));
      FRec.Add('V 0006 TParser.Dump alone: not_affected/code_not_reachable', State(J, 'CVE-TEST-0006') = 'not_affected/code_not_reachable', State(J, 'CVE-TEST-0006'));
      FRec.Add('V 0007 published OnLoaded (RTTI / form file reachable): in_triage, says published', (State(J, 'CVE-TEST-0007') = 'in_triage/') and C4Rx(Detail(J, 'CVE-TEST-0007'), 'published'), State(J, 'CVE-TEST-0007'));
      FRec.Add('V 0008 a unit without source: in_triage, says no source', (State(J, 'CVE-TEST-0008') = 'in_triage/') and C4Rx(Detail(J, 'CVE-TEST-0008'), 'no source'), State(J, 'CVE-TEST-0008'));
      FRec.Add('V 0009 a unit in no closure, no --map: in_triage (never code_not_present without a map), affects the application', (State(J, 'CVE-TEST-0009') = 'in_triage/') and (Affects(J, 'CVE-TEST-0009') = RefApp),
        State(J, 'CVE-TEST-0009') + ' ' + Affects(J, 'CVE-TEST-0009'));
      FRec.Add('V 0010 a routine the unit does not declare: in_triage, says not declared', (State(J, 'CVE-TEST-0010') = 'in_triage/') and C4Rx(Detail(J, 'CVE-TEST-0010'), 'not declared'), State(J, 'CVE-TEST-0010'));
      for var D: TDispatchRow in DispatchRows do
        FRec.Add('V ' + D.Id + ' ' + D.What + ', no name reference: in_triage, says ' + D.Say, (State(J, D.Id) = 'in_triage/') and C4Rx(Detail(J, D.Id), D.Say), State(J, D.Id) + ' ' + Detail(J, D.Id));
      for var D: TDispatchRow in ForInRows do
        FRec.Add('V ' + D.Id + ' ' + D.What + ', reached only by a for-in loop: in_triage through its implied reference', State(J, D.Id) = 'in_triage/', State(J, D.Id) + ' ' + Detail(J, D.Id));
      FRec.Add('V 0022 TIdleEnum.MoveNext, an enumerator no for-in uses: in_triage by leaf name, the for-in site named (conservative)', (State(J, 'CVE-TEST-0022') = 'in_triage/') and C4Rx(Detail(J, 'CVE-TEST-0022'), 'AppMain\.pas:\d+'),
        State(J, 'CVE-TEST-0022') + ' ' + Detail(J, 'CVE-TEST-0022'));
      FRec.Add('V 0014 GetSize, a property accessor: in_triage through its property-spec reference', State(J, 'CVE-TEST-0014') = 'in_triage/', State(J, 'CVE-TEST-0014') + ' ' + Detail(J, 'CVE-TEST-0014'));
      var Never: Integer:= 0;
      for var V: TJSONValue in TJSONArray(J.FindValue('vulnerabilities')) do
        if not SameText(C4Str(V, 'analysis.state'), 'not_affected') and not SameText(C4Str(V, 'analysis.state'), 'in_triage') then
          Inc(Never);
      FRec.Add('V no verdict other than not_affected / in_triage is ever written', Never = 0);
      var Routine: TArray<string>:= PropValues(Vuln(J, 'CVE-TEST-0005'), 'drag-lint:vex:routine');
      FRec.Add('V 0005 one drag-lint:vex:routine property per routine', Length(Routine) = 2, string.Join(' || ', Routine));
      var MProps: TArray<string>:= PropValues(J.FindValue('metadata'), 'drag-lint:sbom:vex');
      var Slice: string:= string.Join(' ', PropValues(J.FindValue('metadata'), 'drag-lint:sbom:slice'));
      FRec.Add('V metadata names the vex input file', (Length(MProps) > 0) and (MProps[0] = 'vex.json') and C4Rx(Slice, 'vex'));
      FRec.Add('V stderr NOTE counts the verdicts', C4Rx(R.StdErr, 'not_affected') and C4Rx(R.StdErr, 'in_triage'), R.StdErr);
    end;

    R:= Sbom(Dproj, ProjDb, []);
    var J0: TJSONValue:= Doc(R);
    FRec.Add('P0 exit 0, no vulnerabilities', (R.ExitCode = 0) and (J0 <> nil) and (J0.FindValue('vulnerabilities') = nil), 'exit ' + IntToStr(R.ExitCode));

    // P1: AcmeUnused in the closure (and called) makes ParseUnsafe reachable
    for var F: string in ['VexApp.dproj', 'VexApp.dpr', 'AppMain.pas'] do
    begin
      TDirectory.CreateDirectory(Fx.P('p1\proj\app'));
      TFile.Copy(Fix + '\proj\app\' + F, Fx.P('p1\proj\app\' + F), True);
    end;
    var Am: string:= Fx.P('p1\proj\app\AppMain.pas');
    TFile.WriteAllText(Am, TFile.ReadAllText(Am).Replace('AcmeParse, NoSrcVuln;', 'AcmeParse, AcmeUnused, NoSrcVuln;').Replace('  ParseSafe(''x'');', '  ParseSafe(''x'');'#13#10'  Vulnerable;'));
    var P1Db: string:= Fx.P('p1.sqlite');
    Ix:= TT3.Go(Fx, ['index', Fx.P('p1\proj'), '--db', P1Db]);
    FRec.Add('P1 setup: indexed', Ix.ExitCode = 0);
    var J1: TJSONValue:= Doc(Sbom(Fx.P('p1\proj\app\VexApp.dproj'), P1Db, ['--vex', Vex]));
    FRec.Add('P1 0001 flips to in_triage, the AcmeUnused call site named', (J1 <> nil) and (State(J1, 'CVE-TEST-0001') = 'in_triage/') and C4Rx(Detail(J1, 'CVE-TEST-0001'), 'AcmeUnused\.pas:\d+'));
    FRec.Add('P1 0004 (Recurse) stays not_affected', (J1 <> nil) and (State(J1, 'CVE-TEST-0004') = 'not_affected/code_not_reachable'));

    // M: --map decides code_not_present
    Fx.Put('a.map', MapText(['System', 'SysInit', 'AcmeParse', 'AppMain', 'VexApp']));
    R:= Sbom(Dproj, ProjDb, ['--vex', Vex, '--map', Fx.P('a.map')]);
    var Jm: TJSONValue:= Doc(R);
    FRec.Add('M exit 0', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    if Jm <> nil then
      SchemaCheck(FRec, Schema, Jm, 'M');
    FRec.Add('M 0008 NoSrcVuln not linked: not_affected/code_not_present', (Jm <> nil) and (State(Jm, 'CVE-TEST-0008') = 'not_affected/code_not_present'));
    FRec.Add('M 0009 a unit neither in the closure nor linked: not_affected/code_not_present', (Jm <> nil) and (State(Jm, 'CVE-TEST-0009') = 'not_affected/code_not_present'));
    FRec.Add('M 0001 AcmeParse linked: still code_not_reachable; 0002 still in_triage', (Jm <> nil) and (State(Jm, 'CVE-TEST-0001') = 'not_affected/code_not_reachable') and (State(Jm, 'CVE-TEST-0002') = 'in_triage/'));
    Fx.Put('b.map', MapText(['System', 'SysInit', 'AcmeParse', 'AppMain', 'VexApp', 'NoSrcVuln', 'Missing.Vendor']));
    var Jb: TJSONValue:= Doc(Sbom(Dproj, ProjDb, ['--vex', Vex, '--map', Fx.P('b.map')]));
    FRec.Add('P2 a map that links NoSrcVuln / Missing.Vendor: 0008 and 0009 back to in_triage (no source to read)', (Jb <> nil) and (State(Jb, 'CVE-TEST-0008') = 'in_triage/') and (State(Jb, 'CVE-TEST-0009') = 'in_triage/'));

    // R: refusals
    TFile.WriteAllText(Fx.P('bad.json'), '{ "vulnerabilities": [ { "id": "X", "routine": ["A.B"] } ] }', TEncoding.ASCII);
    R:= Sbom(Dproj, ProjDb, ['--vex', Fx.P('bad.json')]);
    FRec.Add('R1 an unknown member (a typo) is an error: exit 1, named, no document', (R.ExitCode = 1) and C4Rx(R.StdErr, 'routine') and (R.StdOut.Trim = ''), 'exit ' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    TFile.WriteAllText(Fx.P('bad.json'), '{ "vulnerabilities": [ { "id": "X", "routines": [] } ] }', TEncoding.ASCII);
    R:= Sbom(Dproj, ProjDb, ['--vex', Fx.P('bad.json')]);
    FRec.Add('R2 no routines: exit 1', (R.ExitCode = 1) and C4Rx(R.StdErr, 'routines'), 'exit ' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    TFile.WriteAllText(Fx.P('bad.json'), '{ "vulnerabilities": [ { "id": "X", "routines": ["NoDot"] } ] }', TEncoding.ASCII);
    R:= Sbom(Dproj, ProjDb, ['--vex', Fx.P('bad.json')]);
    FRec.Add('R3 a routine without a unit part: exit 1', (R.ExitCode = 1) and C4Rx(R.StdErr, 'NoDot'), 'exit ' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    R:= Sbom(Dproj, ProjDb, ['--vex', Fx.P('missing.json')]);
    FRec.Add('R4 a missing --vex file: exit 1', R.ExitCode = 1, 'exit ' + IntToStr(R.ExitCode));
    R:= Sbom(Dproj, ProjDb, ['--vex']);
    FRec.Add('R5 --vex without a value: usage, exit 2', R.ExitCode = 2, 'exit ' + IntToStr(R.ExitCode));
  finally
    for var D: TJSONValue in Docs do
      D.Free;
    Fx.Free;
    Schema.Free;
    SchemaJson.Free;
  end;
end;

procedure TDLT4fs19SbomvexTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19SbomvexTest.T1S19SbomvexCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  Ids:= ['setup: project fixture indexed', 'setup: library fixture indexed', 'V exit 0', 'V stdout parses as JSON', 'V SCHEMA valid against the vendored CycloneDX 1.6 schema', 'V one vulnerabilities entry per input row (22)',
    'V 0001 ParseUnsafe, called only from a unit OUTSIDE the closure: not_affected/code_not_reachable', 'V 0001 affects the Acme component; source and description carried over',
    'V 0001 detail names the method and its blind spots', 'V 0002 ParseSafe, called by AppMain: in_triage, the call site named',
    'V 0002 the call site is relative to the project folder: no build-machine path in the document', 'V 0003 Inner, called inside the library by ParseSafe: in_triage (conservative)',
    'V 0004 Recurse, called only by itself: not_affected/code_not_reachable', 'V 0005 Dump (unreferenced) + Load (called): in_triage -- one reachable routine decides',
    'V 0006 TParser.Dump alone: not_affected/code_not_reachable', 'V 0007 published OnLoaded (RTTI / form file reachable): in_triage, says published',
    'V 0008 a unit without source: in_triage, says no source', 'V 0009 a unit in no closure, no --map: in_triage (never code_not_present without a map), affects the application',
    'V 0010 a routine the unit does not declare: in_triage, says not declared'];
  for var D: TDispatchRow in DispatchRows do
    Ids:= Ids + ['V ' + D.Id + ' ' + D.What + ', no name reference: in_triage, says ' + D.Say];
  for var D: TDispatchRow in ForInRows do
    Ids:= Ids + ['V ' + D.Id + ' ' + D.What + ', reached only by a for-in loop: in_triage through its implied reference'];
  Ids:= Ids + ['V 0022 TIdleEnum.MoveNext, an enumerator no for-in uses: in_triage by leaf name, the for-in site named (conservative)',
    'V 0014 GetSize, a property accessor: in_triage through its property-spec reference', 'V no verdict other than not_affected / in_triage is ever written',
    'V 0005 one drag-lint:vex:routine property per routine', 'V metadata names the vex input file', 'V stderr NOTE counts the verdicts', 'P0 exit 0, no vulnerabilities',
    'P1 setup: indexed', 'P1 0001 flips to in_triage, the AcmeUnused call site named', 'P1 0004 (Recurse) stays not_affected', 'M exit 0', 'M SCHEMA valid against the vendored CycloneDX 1.6 schema',
    'M 0008 NoSrcVuln not linked: not_affected/code_not_present', 'M 0009 a unit neither in the closure nor linked: not_affected/code_not_present',
    'M 0001 AcmeParse linked: still code_not_reachable; 0002 still in_triage', 'P2 a map that links NoSrcVuln / Missing.Vendor: 0008 and 0009 back to in_triage (no source to read)',
    'R1 an unknown member (a typo) is an error: exit 1, named, no document', 'R2 no routines: exit 1', 'R3 a routine without a unit part: exit 1', 'R4 a missing --vex file: exit 1',
    'R5 --vex without a value: usage, exit 2'];
  TC4Registry.Add('T1S19SbomvexCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4fs19SbomvexTest);

end.
