unit DLT.T2m1.Sbom1;

/// <summary>Twin of run_v156_SBOM1.ps1: drag-lint sbom --project: the CycloneDX 1.6 document from the compile closure (project index + scratch library index, shipped catalogue), the positive controls (--library-db none, another --catalogue, --exe / --app-version, --out), the refusals, read-only and the purl spelling. PARTIAL: the Test-Json schema arm (the vendored CycloneDX 1.6 schema and its two reject controls) has no twin.</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_SBOM1.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1Sbom1Test = class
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
    procedure M1Sbom1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.JSON,
  System.Hash,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths;

const
  RefRtl = 'lib:embarcadero-rtl';
  RefSpring = 'lib:spring4d';
  RefDx = 'lib:devexpress-vcl';
  RefAcme = 'unknown-dir:libs/AcmeWidgets';
  RefVendor = 'unknown-dir:proj/vendor';
  RefNoSrc = 'unknown-unit:NoSrcLib';
  RefApp = 'app:SbomApp';

/// <summary>Text by path; empty when missing or null.</summary>
function Str(pRoot: TJSONValue; const pPath: string): string;
begin
  var V: TJSONValue:= (if pRoot = nil then nil else pRoot.FindValue(pPath));
  Result:= (if (V = nil) or (V is TJSONNull) then '' else V.Value);
end;

/// <summary>Length of an array by path; 0 when missing.</summary>
function ArrLen(pRoot: TJSONValue; const pPath: string): Integer;
begin
  var V: TJSONValue:= (if pRoot = nil then nil else pRoot.FindValue(pPath));
  Result:= (if V is TJSONArray then TJSONArray(V).Count else 0);
end;

/// <summary>The elements of a JSON array as text; empty for a non-array.</summary>
function Strs(pArr: TJSONValue): TArray<string>;
begin
  Result:= nil;
  if pArr is TJSONArray then
    for var E: TJSONValue in TJSONArray(pArr) do
      Result:= Result + [E.Value];
end;

/// <summary>Case-insensitive membership.</summary>
function Has(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

/// <summary>Comma-joined text.</summary>
function Joined(const pList: TArray<string>): string;
begin
  Result:= string.Join('|', pList);
end;

/// <summary>Whether two lists hold the same texts in the same order (the runner's Same, joined and compared).</summary>
function SameList(const pA: TArray<string>; const pB: array of string): Boolean;
begin
  var B: TArray<string>:= nil;
  for var S: string in pB do
    B:= B + [S];
  Result:= SameText(Joined(pA), Joined(B));
end;

/// <summary>Sorts a list case-insensitively, as the runner's Sort-Object does for sets.</summary>
function Sorted(const pList: TArray<string>): TArray<string>;
begin
  Result:= Copy(pList);
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const pX, pY: string): Integer
    begin
      Result:= CompareText(pX, pY);
    end));
end;

/// <summary>The values of the properties named "drag-lint:" + pName of a component or metadata object.</summary>
function PropVals(pObj: TJSONValue; const pName: string): TArray<string>;
begin
  Result:= nil;
  var P: TJSONValue:= (if pObj = nil then nil else pObj.FindValue('properties'));
  if P is TJSONArray then
    for var E: TJSONValue in TJSONArray(P) do
      if Str(E, 'name') = 'drag-lint:' + pName then
        Result:= Result + [Str(E, 'value')];
end;

/// <summary>The sorted bom-refs of the components.</summary>
function Refs(pDoc: TJSONValue): TArray<string>;
begin
  Result:= nil;
  var C: TJSONValue:= (if pDoc = nil then nil else pDoc.FindValue('components'));
  if C is TJSONArray then
    for var E: TJSONValue in TJSONArray(C) do
      Result:= Result + [Str(E, 'bom-ref')];
  Result:= Sorted(Result);
end;

/// <summary>The component with a bom-ref; nil when none.</summary>
function Comp(pDoc: TJSONValue; const pRef: string): TJSONValue;
begin
  Result:= nil;
  var C: TJSONValue:= (if pDoc = nil then nil else pDoc.FindValue('components'));
  if C is TJSONArray then
    for var E: TJSONValue in TJSONArray(C) do
      if Str(E, 'bom-ref') = pRef then
        Exit(E);
end;

/// <summary>The sorted dependsOn list of a ref.</summary>
function Deps(pDoc: TJSONValue; const pRef: string): TArray<string>;
begin
  Result:= nil;
  var C: TJSONValue:= (if pDoc = nil then nil else pDoc.FindValue('dependencies'));
  if C is TJSONArray then
    for var E: TJSONValue in TJSONArray(C) do
      if Str(E, 'ref') = pRef then
        Result:= Result + Strs(E.FindValue('dependsOn'));
  Result:= Sorted(Result);
end;

/// <summary>Every purl of the shipped catalogue rules\sbom-libraries.json (rows may sit in arrays one level down).</summary>
function CataloguePurls: TArray<string>;
begin
  Result:= nil;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('rules\sbom-libraries.json')));
  try
    if J is TJSONObject then
      for var Pair: TJSONPair in TJSONObject(J) do
      begin
        var Rows: TArray<TJSONValue>:= nil;
        if Pair.JsonValue is TJSONArray then
          for var E: TJSONValue in TJSONArray(Pair.JsonValue) do
            Rows:= Rows + [E]
        else
          Rows:= [Pair.JsonValue];
        for var Row: TJSONValue in Rows do
          if Str(Row, 'purl') <> '' then
            Result:= Result + [Str(Row, 'purl')];
      end;
  finally
    J.Free;
  end;
end;
procedure TDLT2m1Sbom1Test.SetupFixture;  // dl:ok cyclomatic-complexity@5353, cognitive-complexity@9a53 -- REVIEWED 2026-12-04 DTEST2m: one-script twin: straight-line list of the runner checks
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2msbom1');
  try
    Fx.CopyFixture('tests\fixtures\sbom', 'fix');
    var ProjDb: string:= Fx.P('proj.sqlite');
    var LibDb: string:= Fx.P('lib.sqlite');
    var Dproj: string:= Fx.P('fix\proj\app\SbomApp.dproj');
    var Deliv: string:= Fx.P('fix\delivered\SbomApp.exe.txt');
    var Catalogue: string:= Fx.P('fix\catalogue\');
    var R: TDLRunResult:= TTwinKit.Eng(Fx, ['index', Fx.P('fix\proj'), '--db', ProjDb]);
    FRec.Add('setup: project fixture indexed', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
    R:= TTwinKit.Eng(Fx, ['index', Fx.P('fix\libs'), '--db', LibDb]);
    FRec.Add('setup: library fixture indexed', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
    var HashBefore: string:= THashSHA2.GetHashStringFromFile(ProjDb);

    // 1: the document (project index + library index, shipped catalogue)
    R:= TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb]);
    FRec.Add('1 exit 0', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
    FRec.Add('1 stdout parses as JSON', J <> nil, 'not JSON');
    try
      if J <> nil then
      begin
        FRec.Add('1 bomFormat CycloneDX', Str(J, 'bomFormat') = 'CycloneDX', Str(J, 'bomFormat'));
        FRec.Add('1 specVersion 1.6', Str(J, 'specVersion') = '1.6', Str(J, 'specVersion'));
        FRec.Add('1 serialNumber is urn:uuid', TRegEx.IsMatch(Str(J, 'serialNumber'), '^urn:uuid:[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'), Str(J, 'serialNumber'));
        FRec.Add('1 version 1', Str(J, 'version') = '1', Str(J, 'version'));
        FRec.Add('1 metadata.timestamp is ISO 8601 UTC', TRegEx.IsMatch(Str(J, 'metadata.timestamp'), '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(\.\d+)?Z$'), Str(J, 'metadata.timestamp'));
        FRec.Add('1 metadata.tools names drag-lint with a version', (Str(J, 'metadata.tools.components[0].name') = 'drag-lint') and TRegEx.IsMatch(Str(J, 'metadata.tools.components[0].version'), '^\d+\.\d+'), Str(J, 'metadata.tools.components[0].version'));
        var App: TJSONValue:= J.FindValue('metadata.component');
        FRec.Add('1 metadata.component is the application', (Str(App, 'type') = 'application') and (Str(App, 'name') = 'SbomApp') and (Str(App, 'bom-ref') = RefApp), Str(App, 'type') + ' ' + Str(App, 'name') + ' ' + Str(App, 'bom-ref'));
        FRec.Add('1 no version and no hash invented for the application', (App <> nil) and (App.FindValue('version') = nil) and (App.FindValue('hashes') = nil), 'version or hashes present');
        FRec.Add('1 application units = AppMain, SbomApp, SharedUnit', SameList(PropVals(App, 'unit'), ['AppMain', 'SbomApp', 'SharedUnit']), Joined(PropVals(App, 'unit')));
        FRec.Add('1 lifecycle pre-build', Str(J, 'metadata.lifecycles[0].phase') = 'pre-build', Str(J, 'metadata.lifecycles[0].phase'));
        FRec.Add('1 metadata says v1 / no MAP input', (Joined(PropVals(J.FindValue('metadata'), 'sbom:slice')) = 'v1') and Joined(PropVals(J.FindValue('metadata'), 'sbom:scope')).Contains('no MAP input'), Joined(PropVals(J.FindValue('metadata'), 'sbom:scope')));
        FRec.Add('1 metadata says the library index was read', Joined(PropVals(J.FindValue('metadata'), 'sbom:libraryIndex')).StartsWith('read', True), Joined(PropVals(J.FindValue('metadata'), 'sbom:libraryIndex')));
        FRec.Add('1 compositions: incomplete', (Str(J, 'compositions[0].aggregate') = 'incomplete') and Has(Strs(J.FindValue('compositions[0].assemblies')), RefApp), Str(J, 'compositions[0].aggregate'));
        FRec.Add('1 one component per unit group (6)', SameList(Refs(J), [RefDx, RefRtl, RefSpring, RefAcme, RefVendor, RefNoSrc]), Joined(Refs(J)));
        var BadComp: Integer:= 0;
        for var V: TJSONValue in (J.FindValue('components') as TJSONArray) do
          if not ((Str(V, 'type') = 'library') and (Str(V, 'name') <> '') and (Str(V, 'bom-ref') <> '') and (Str(V, 'supplier.name') <> '')) then
            Inc(BadComp);
        FRec.Add('1 required keys on every component (type, name, bom-ref, supplier.name)', BadComp = 0, IntToStr(BadComp) + ' bad');
        var Rtl: TJSONValue:= Comp(J, RefRtl);
        FRec.Add('1 RTL: supplier from the catalogue', Str(Rtl, 'supplier.name').StartsWith('Embarcadero', True), Str(Rtl, 'supplier.name'));
        FRec.Add('1 RTL: version 37.0 read from the path', Str(Rtl, 'version') = '37.0', Str(Rtl, 'version'));
        FRec.Add('1 RTL: System.FixRtl and the implicit System, SysInit', SameList(PropVals(Rtl, 'unit'), ['SysInit', 'System', 'System.FixRtl']), Joined(PropVals(Rtl, 'unit')));
        FRec.Add('1 RTL: mixed evidence, path+unit-name attribution', (Joined(PropVals(Rtl, 'evidence')) = 'mixed') and (Joined(PropVals(Rtl, 'attribution')) = 'path+unit-name'), Joined(PropVals(Rtl, 'evidence')) + ' ' + Joined(PropVals(Rtl, 'attribution')));
        FRec.Add('1 RTL: licence by name', Str(Rtl, 'licenses[0].license.name').StartsWith('Embarcadero', True), Str(Rtl, 'licenses[0].license.name'));
        var Spr: TJSONValue:= Comp(J, RefSpring);
        FRec.Add('1 Spring4D: present though the project never names it', Spr <> nil, 'missing');
        FRec.Add('1 Spring4D: SPDX id + purl + path attribution', (Str(Spr, 'licenses[0].license.id') = 'Apache-2.0') and Str(Spr, 'purl').StartsWith('pkg:', True) and (Joined(PropVals(Spr, 'attribution')) = 'path'), Str(Spr, 'purl'));
        FRec.Add('1 Spring4D: no version claimed', (Spr <> nil) and (Spr.FindValue('version') = nil), 'version present');
        var Dx: TJSONValue:= Comp(J, RefDx);
        FRec.Add('1 sourceless cxFixSourceless attributed by NAME, said so', (Joined(PropVals(Dx, 'attribution')) = 'unit-name') and (Joined(PropVals(Dx, 'evidence')) = 'sourceless') and SameList(PropVals(Dx, 'unit'), ['cxFixSourceless']), Joined(PropVals(Dx, 'attribution')));
        var Acme: TJSONValue:= Comp(J, RefAcme);
        FRec.Add('1 library root with no catalogue row: listed, unknown supplier', Str(Acme, 'supplier.name') = 'unknown supplier', Str(Acme, 'supplier.name'));
        FRec.Add('1 unknown root: both units, no version, no licence', SameList(PropVals(Acme, 'unit'), ['AcmeCore', 'AcmeGrid']) and (Acme <> nil) and (Acme.FindValue('version') = nil) and (Acme.FindValue('licenses') = nil), Joined(PropVals(Acme, 'unit')));
        FRec.Add('1 unknown root: unitCount = 2', Joined(PropVals(Acme, 'unitCount')) = '2', Joined(PropVals(Acme, 'unitCount')));
        FRec.Add('1 project-index unit outside the project, no row: unknown directory', Str(Comp(J, RefVendor), 'supplier.name') = 'unknown supplier', 'supplier ' + Str(Comp(J, RefVendor), 'supplier.name'));
        FRec.Add('1 unit with no source and no row: its own unknown component', (Str(Comp(J, RefNoSrc), 'supplier.name') = 'unknown supplier') and (Joined(PropVals(Comp(J, RefNoSrc), 'evidence')) = 'sourceless'), 'supplier ' + Str(Comp(J, RefNoSrc), 'supplier.name'));
        FRec.Add('1 dependencies: one entry per component + the application (7)', ArrLen(J, 'dependencies') = 7, IntToStr(ArrLen(J, 'dependencies')));  // dl:ok magic-literal@8ba0 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
        FRec.Add('1 application depends on what it names, not on Spring4D', SameList(Deps(J, RefApp), [RefDx, RefRtl, RefAcme, RefVendor, RefNoSrc]), Joined(Deps(J, RefApp)));
        FRec.Add('1 Acme -> Spring4D + RTL', SameList(Deps(J, RefAcme), [RefRtl, RefSpring]), Joined(Deps(J, RefAcme)));
        FRec.Add('1 Spring4D -> RTL', SameList(Deps(J, RefSpring), [RefRtl]), Joined(Deps(J, RefSpring)));
        FRec.Add('1 RTL depends on nothing', Length(Deps(J, RefRtl)) = 0, Joined(Deps(J, RefRtl)));
        var All: TArray<string>:= Refs(J) + [RefApp];
        var Dangling: TArray<string>:= nil;
        for var D: TJSONValue in (J.FindValue('dependencies') as TJSONArray) do
        begin
          if (Str(D, 'ref') <> '') and not Has(All, Str(D, 'ref')) then
            Dangling:= Dangling + [Str(D, 'ref')];
          for var X: string in Strs(D.FindValue('dependsOn')) do
            if not Has(All, X) then
              Dangling:= Dangling + [X];
        end;
        FRec.Add('1 every dependency ref is a bom-ref of the document', Length(Dangling) = 0, Joined(Dangling));
        FRec.Add('1 stderr names every component without a catalogue row', R.StdErr.Contains('AcmeWidgets') and R.StdErr.Contains('NoSrcLib') and R.StdErr.Contains('vendor'), R.StdErr);
      end;
    finally
      J.Free;
    end;

    // P1: positive control, --library-db none
    R:= TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', 'none']);
    var J1: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
    try
      FRec.Add('P1 exit 0, parses', (R.ExitCode = 0) and (J1 <> nil), 'exit ' + IntToStr(R.ExitCode));
      FRec.Add('P1 Spring4D is gone (nothing walked the library)', (J1 <> nil) and (Comp(J1, RefSpring) = nil), 'still there');
      FRec.Add('P1 AcmeGrid is a unit without source now', (J1 <> nil) and (Comp(J1, 'unknown-unit:AcmeGrid') <> nil), Joined(Refs(J1)));
      FRec.Add('P1 bare FixRtl stays unresolved, listed as unknown', (J1 <> nil) and (Comp(J1, 'unknown-unit:FixRtl') <> nil), Joined(Refs(J1)));
      FRec.Add('P1 the document says no library index was read', (J1 <> nil) and Joined(PropVals(J1.FindValue('metadata'), 'sbom:libraryIndex')).StartsWith('none', True), 'wrong libraryIndex');
      FRec.Add('P1 stderr NOTE: no library index', R.StdErr.Contains('no library index was read'), R.StdErr);
    finally
      J1.Free;
    end;

    // P2: positive control, another --catalogue
    R:= TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--catalogue', Catalogue + 'acme.json']);
    var J2: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
    try
      FRec.Add('P2 exit 0, parses', (R.ExitCode = 0) and (J2 <> nil), 'exit ' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
      var A2: TJSONValue:= Comp(J2, 'lib:acme');
      FRec.Add('P2 Acme row: supplier, fixed version, licence name', (Str(A2, 'supplier.name') = 'Acme GmbH') and (Str(A2, 'version') = '4.2') and (Str(A2, 'licenses[0].license.name') = 'Acme EULA'), Str(A2, 'supplier.name') + ' ' + Str(A2, 'version'));
      FRec.Add('P2 firstParty row folds proj\vendor into the application', (J2 <> nil) and (Comp(J2, RefVendor) = nil) and Has(PropVals(J2.FindValue('metadata.component'), 'unit'), 'VendUnit'), 'not folded');
      FRec.Add('P2 without its row the RTL directory is unknown, not dropped', (J2 <> nil) and (Comp(J2, RefRtl) = nil) and (Str(Comp(J2, 'unknown-dir:rtl/common'), 'supplier.name') = 'unknown supplier'), Joined(Refs(J2)));
    finally
      J2.Free;
    end;

    // P3: --exe and --app-version
    R:= TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--exe', Deliv, '--app-version', '1.2.3']);
    var J3: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
    try
      FRec.Add('P3 exit 0, parses', (R.ExitCode = 0) and (J3 <> nil), 'exit ' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
      var Sha: string:= THashSHA2.GetHashStringFromFile(Deliv, THashSHA2.TSHA2Version.SHA512).ToLower;
      FRec.Add('P3 SHA-512 of the delivered file', (ArrLen(J3, 'metadata.component.hashes') = 1) and (Str(J3, 'metadata.component.hashes[0].alg') = 'SHA-512') and (Str(J3, 'metadata.component.hashes[0].content') = Sha), Str(J3, 'metadata.component.hashes[0].content'));
      FRec.Add('P3 the hashed file is named', (J3 <> nil) and (Joined(PropVals(J3.FindValue('metadata.component'), 'hashedFile')) = 'SbomApp.exe.txt'), 'not named');
      FRec.Add('P3 application version as given', Str(J3, 'metadata.component.version') = '1.2.3', Str(J3, 'metadata.component.version'));
    finally
      J3.Free;
    end;
    R:= TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--exe', Fx.P('no-such.exe')]);
    FRec.Add('P3 a missing --exe is a failure with no document', (R.ExitCode = 1) and (R.StdOut.Trim = '') and R.StdErr.Contains('not found', True), 'exit ' + IntToStr(R.ExitCode));

    // P4: --out
    var OutFile: string:= Fx.P('SbomApp.cdx.json');
    R:= TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--out', OutFile]);
    FRec.Add('P4 exit 0, file written', (R.ExitCode = 0) and FileExists(OutFile), 'exit ' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    var OutFile2: string:= Fx.P('SbomApp2.cdx.json');
    var R2: TDLRunResult:= TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--output', OutFile2]);
    FRec.Add('P4 the canonical --output spelling works as --out does', (R2.ExitCode = 0) and FileExists(OutFile2), 'exit ' + IntToStr(R2.ExitCode) + ' ' + R2.StdErr);
    if FileExists(OutFile) then
    begin
      var Bytes: TBytes:= TFile.ReadAllBytes(OutFile);
      FRec.Add('P4 UTF-8 without BOM', not ((Length(Bytes) > 1) and (Bytes[0] = $EF) and (Bytes[1] = $BB)), 'BOM');  // dl:ok magic-literal@e058 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
      var J4: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(OutFile));
      var JRef: TJSONValue:= TJSONObject.ParseJSONValue(TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb]).StdOut);
      try
        FRec.Add('P4 the file parses and carries the same components', (J4 <> nil) and (JRef <> nil) and SameList(Refs(J4), Refs(JRef)), 'differs');
      finally
        JRef.Free;
        J4.Free;
      end;
      FRec.Add('P4 stdout is one summary line, not the document', R.StdOut.Contains('CycloneDX 1.6 written to') and not R.StdOut.Contains('bomFormat'), R.StdOut.Trim);
    end;

    // P5: refusals
    R:= TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--map', 'x.map']);
    FRec.Add('P5 --map of a file that does not exist: exit 1, no document', (R.ExitCode = 1) and not R.StdOut.Contains('bomFormat'), 'exit ' + IntToStr(R.ExitCode));
    R:= TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--bsi']);
    FRec.Add('P5 --bsi writes a document, exit 0', (R.ExitCode = 0) and R.StdOut.Contains('bomFormat'), 'exit ' + IntToStr(R.ExitCode));
    R:= TTwinKit.Eng(Fx, ['sbom', '--db', ProjDb]);
    FRec.Add('P5 no --project: usage, exit 2', (R.ExitCode = 2) and R.StdErr.Contains('--project'), 'exit ' + IntToStr(R.ExitCode));
    R:= TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', Fx.P('none.sqlite')]);
    FRec.Add('P5 no index: exit 2, names the index command', (R.ExitCode = 2) and R.StdErr.Contains('index --project') and (R.StdOut.Trim = ''), 'exit ' + IntToStr(R.ExitCode));
    R:= TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', Fx.P('nolib.sqlite')]);
    FRec.Add('P5 a --library-db that does not exist: exit 1, no document', (R.ExitCode = 1) and (R.StdOut.Trim = ''), 'exit ' + IntToStr(R.ExitCode));
    R:= TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--catalogue', Catalogue + 'bad.json']);
    FRec.Add('P5 a catalogue row with an unknown member: exit 1, named, no document', (R.ExitCode = 1) and R.StdErr.Contains('pathz') and (R.StdOut.Trim = ''), 'exit ' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    R:= TTwinKit.Eng(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--catalogue', Fx.P('no-catalogue.json')]);
    FRec.Add('P5 a missing catalogue: exit 1, no document', (R.ExitCode = 1) and (R.StdOut.Trim = ''), 'exit ' + IntToStr(R.ExitCode));

    // P6: read-only
    FRec.Add('P6 the project index is byte-identical after every run', THashSHA2.GetHashStringFromFile(ProjDb) = HashBefore, 'the index changed');

    // P7: catalogue purls follow the purl spec
    var Purls: TArray<string>:= CataloguePurls;
    var BadPurl: TArray<string>:= nil;
    for var P: string in Purls do
      if (P.StartsWith('pkg:github/') or P.StartsWith('pkg:bitbucket/')) and (P <> P.ToLower) then
        BadPurl:= BadPurl + [P];
    FRec.Add('P7 github/bitbucket purls are lowercase', (Length(Purls) > 0) and (Length(BadPurl) = 0), Joined(BadPurl));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2m1Sbom1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1Sbom1Test.M1Sbom1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('M1Sbom1Check', ['setup: project fixture indexed',
    'setup: library fixture indexed',
    '1 exit 0',
    '1 stdout parses as JSON',
    '1 bomFormat CycloneDX',
    '1 specVersion 1.6',
    '1 serialNumber is urn:uuid',
    '1 version 1',
    '1 metadata.timestamp is ISO 8601 UTC',
    '1 metadata.tools names drag-lint with a version',
    '1 metadata.component is the application',
    '1 no version and no hash invented for the application',
    '1 application units = AppMain, SbomApp, SharedUnit',
    '1 lifecycle pre-build',
    '1 metadata says v1 / no MAP input',
    '1 metadata says the library index was read',
    '1 compositions: incomplete',
    '1 one component per unit group (6)',
    '1 required keys on every component (type, name, bom-ref, supplier.name)',
    '1 RTL: supplier from the catalogue',
    '1 RTL: version 37.0 read from the path',
    '1 RTL: System.FixRtl and the implicit System, SysInit',
    '1 RTL: mixed evidence, path+unit-name attribution',
    '1 RTL: licence by name',
    '1 Spring4D: present though the project never names it',
    '1 Spring4D: SPDX id + purl + path attribution',
    '1 Spring4D: no version claimed',
    '1 sourceless cxFixSourceless attributed by NAME, said so',
    '1 library root with no catalogue row: listed, unknown supplier',
    '1 unknown root: both units, no version, no licence',
    '1 unknown root: unitCount = 2',
    '1 project-index unit outside the project, no row: unknown directory',
    '1 unit with no source and no row: its own unknown component',
    '1 dependencies: one entry per component + the application (7)',
    '1 application depends on what it names, not on Spring4D',
    '1 Acme -> Spring4D + RTL',
    '1 Spring4D -> RTL',
    '1 RTL depends on nothing',
    '1 every dependency ref is a bom-ref of the document',
    '1 stderr names every component without a catalogue row',
    'P1 exit 0, parses',
    'P1 Spring4D is gone (nothing walked the library)',
    'P1 AcmeGrid is a unit without source now',
    'P1 bare FixRtl stays unresolved, listed as unknown',
    'P1 the document says no library index was read',
    'P1 stderr NOTE: no library index',
    'P2 exit 0, parses',
    'P2 Acme row: supplier, fixed version, licence name',
    'P2 firstParty row folds proj\vendor into the application',
    'P2 without its row the RTL directory is unknown, not dropped',
    'P3 exit 0, parses',
    'P3 SHA-512 of the delivered file',
    'P3 the hashed file is named',
    'P3 application version as given',
    'P3 a missing --exe is a failure with no document',
    'P4 exit 0, file written',
    'P4 the canonical --output spelling works as --out does',
    'P4 UTF-8 without BOM',
    'P4 the file parses and carries the same components',
    'P4 stdout is one summary line, not the document',
    'P5 --map of a file that does not exist: exit 1, no document',
    'P5 --bsi writes a document, exit 0',
    'P5 no --project: usage, exit 2',
    'P5 no index: exit 2, names the index command',
    'P5 a --library-db that does not exist: exit 1, no document',
    'P5 a catalogue row with an unknown member: exit 1, named, no document',
    'P5 a missing catalogue: exit 1, no document',
    'P6 the project index is byte-identical after every run',
    'P7 github/bitbucket purls are lowercase']);
  TDUnitX.RegisterTestFixture(TDLT2m1Sbom1Test);

end.