unit DLT.T4fs19.V156Sbom1;

/// <summary>Twin of run_v156_SBOM1.ps1: `drag-lint sbom --project X.dproj [--out F]` writes a CycloneDX 1.6 JSON document from the compile closure -- one component per unit group attributed by the library catalogue rules\sbom-libraries.json, a group with no row listed as "unknown supplier" and never dropped, v1 = source closure only (--map / --bsi registered by SBOM-2). Covers the document (1), the positive controls P1 (--library-db none), P2 (another --catalogue), P3 (--exe / --app-version), P4 (--out / --output), the refusals P5, read-only P6, catalogue purls P7 and the CycloneDX 1.6 JSON-schema validation with its two negative controls.</summary>
/// <remarks>Twin of run_v156_SBOM1.ps1. Same 73 checks, same labels, same conditions; fixture tests\fixtures\sbom read in place (proj\ indexed into a scratch PROJECT index, libs\ into a scratch LIBRARY index, both under the scratch folder; no real DB). The runner's Test-Json -SchemaFile is ported to DLT.T4fs19.H1JsonSchema (draft-07 validator over the vendored bom-1.6.schema.json with the same two external references replaced, the same two negative controls); its pwsh-5 NOTE arm (required-key check only) never applies because the twin always validates. SHA-512 / SHA-256 come from System.Hash. Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_SBOM1.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19V156Sbom1Test = class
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
    procedure T1S19V156Sbom1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4fs19.H1Common,
  DLT.T4fs19.H1JsonSchema;

const
  LSu1 = 'setup: project fixture indexed';
  LSu2 = 'setup: library fixture indexed';
  LA01 = '1 exit 0';
  LA02 = '1 stdout parses as JSON';
  LA03 = '1 bomFormat CycloneDX';
  LA04 = '1 specVersion 1.6';
  LA05 = '1 serialNumber is urn:uuid';
  LA06 = '1 version 1';
  LA07 = '1 metadata.timestamp is ISO 8601 UTC';
  LA08 = '1 metadata.tools names drag-lint with a version';
  LA09 = '1 metadata.component is the application';
  LA10 = '1 no version and no hash invented for the application';
  LA11 = '1 application units = AppMain, SbomApp, SharedUnit';
  LA12 = '1 lifecycle pre-build';
  LA13 = '1 metadata says v1 / no MAP input';
  LA14 = '1 metadata says the library index was read';
  LA15 = '1 compositions: incomplete';
  LA16 = '1 one component per unit group (6)';
  LA17 = '1 required keys on every component (type, name, bom-ref, supplier.name)';
  LA18 = '1 RTL: supplier from the catalogue';
  LA19 = '1 RTL: version 37.0 read from the path';
  LA20 = '1 RTL: System.FixRtl (bare FixRtl + unit scope) and the implicit System, SysInit';
  LA21 = '1 RTL: mixed evidence, path+unit-name attribution';
  LA22 = '1 RTL: licence by name';
  LA23 = '1 Spring4D: present though the project never names it (transitive)';
  LA24 = '1 Spring4D: SPDX id + purl + path attribution';
  LA25 = '1 Spring4D: no version claimed';
  LA26 = '1 sourceless cxFixSourceless attributed by NAME, said so';
  LA27 = '1 library root with no catalogue row: listed, "unknown supplier"';
  LA28 = '1 unknown root: both units, no version, no licence';
  LA29 = '1 unknown root: unitCount = 2';
  LA30 = '1 project-index unit outside the project, no row: unknown directory';
  LA31 = '1 unit with no source and no row: its own unknown component';
  LA32 = '1 dependencies: one entry per component + the application (7)';
  LA33 = '1 application depends on what it names, not on Spring4D';
  LA34 = '1 Acme -> Spring4D + RTL';
  LA35 = '1 Spring4D -> RTL';
  LA36 = '1 RTL depends on nothing';
  LA37 = '1 every dependency ref is a bom-ref of the document';
  LA38 = '1 stderr names every component without a catalogue row';
  LA39 = '1 SCHEMA setup: both external references were replaced';
  LA40 = '1 SCHEMA: the document is valid against the vendored CycloneDX 1.6 schema';
  LA41 = '1 SCHEMA control: a document with another bomFormat is rejected';
  LA42 = '1 SCHEMA control: an unknown SPDX licence id is rejected (the inlined list is live)';
  LB01 = 'P1 exit 0, parses';
  LB02 = 'P1 Spring4D is gone (nothing walked the library)';
  LB03 = 'P1 AcmeGrid is a unit without source now';
  LB04 = 'P1 bare FixRtl stays unresolved, listed as unknown';
  LB05 = 'P1 the document says no library index was read';
  LB06 = 'P1 stderr NOTE: no library index';
  LC01 = 'P2 exit 0, parses';
  LC02 = 'P2 Acme row: supplier, fixed version, licence name';
  LC03 = 'P2 firstParty row folds proj\vendor into the application';
  LC04 = 'P2 without its row the RTL directory is unknown, not dropped';
  LD01 = 'P3 exit 0, parses';
  LD02 = 'P3 SHA-512 of the delivered file';
  LD03 = 'P3 the hashed file is named';
  LD04 = 'P3 application version as given';
  LD05 = 'P3 a missing --exe is a failure with no document';
  LE01 = 'P4 exit 0, file written';
  LE02 = 'P4 the canonical --output spelling works as --out does';
  LE03 = 'P4 UTF-8 without BOM';
  LE04 = 'P4 the file parses and carries the same components';
  LE05 = 'P4 stdout is one summary line, not the document';
  LF01 = 'P5 --map x.map (SBOM-2: registered) with a file that does not exist: exit 1, no document';
  LF02 = 'P5 --bsi (SBOM-2: registered) writes a document, exit 0';
  LF03 = 'P5 no --project: usage, exit 2';
  LF04 = 'P5 no index: exit 2, names the index command';
  LF05 = 'P5 a --library-db that does not exist: exit 1, no document';
  LF06 = 'P5 a catalogue row with an unknown member: exit 1, named, no document';
  LF07 = 'P5 a missing catalogue: exit 1, no document';
  LG01 = 'P6 the project index is byte-identical after every run';
  LH01 = 'P7 github/bitbucket purls are lowercase (purl spec: type, namespace and name)';
  LN01 = 'NOTE Test-Json with -SchemaFile needs pwsh 7: required-key check only in this shell';
  RefRtl = 'lib:embarcadero-rtl';
  RefSpring = 'lib:spring4d';
  RefDx = 'lib:devexpress-vcl';
  RefAcme = 'unknown-dir:libs/AcmeWidgets';
  RefVendor = 'unknown-dir:proj/vendor';
  RefNoSrc = 'unknown-unit:NoSrcLib';
  RefApp = 'app:SbomApp';
  CHashBuf = 65536;
  CDepCount = 7;
  CBomLead0 = $EF;
  CBomLead1 = $BB;

type
  /// <summary>One sbom run (the runner's Run: exit code, stdout, stderr).</summary>
  TSbomRun = record
    Code: Integer;
    Out: string;
    Err: string;
  end;

/// <summary>The runner's Run: one engine call with the scratch folder as working directory.</summary>
function Run(pFx: TC4Fx; const pArgs: array of string): TSbomRun;
begin
  var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, pArgs, pFx.Work);
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
end;

/// <summary>The runner's Doc: the parsed stdout, or nil when it is no JSON. Owned by pKeep.</summary>
function Doc(const pRun: TSbomRun; pKeep: TObjectList<TJSONValue>): TJSONValue;
begin
  Result:= nil;
  if Trim(pRun.Out) = '' then
    Exit;
  Result:= TJSONObject.ParseJSONValue(pRun.Out);
  if Result <> nil then
    pKeep.Add(Result);
end;

/// <summary>JSON array items of a dotted path (empty when missing).</summary>
function Items(pJ: TJSONValue; const pPath: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pPath));
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [E];
end;

/// <summary>Sorts strings the way PowerShell's Sort-Object does for these ASCII refs (case-insensitive).</summary>
function Sorted(const pItems: TArray<string>): TArray<string>;
begin
  Result:= Copy(pItems);
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const A, B: string): Integer
    begin
      Result:= CompareText(A, B);
    end));
end;

/// <summary>The runner's Refs: the sorted bom-ref of every component.</summary>
function Refs(pJ: TJSONValue): TArray<string>;
begin
  Result:= nil;
  for var C: TJSONValue in Items(pJ, 'components') do
    Result:= Result + [JText(C, 'bom-ref')];
  Result:= Sorted(Result);
end;

/// <summary>The runner's Comp: the component with a bom-ref (nil when none).</summary>
function Comp(pJ: TJSONValue; const pRef: string): TJSONValue;
begin
  Result:= nil;
  for var C: TJSONValue in Items(pJ, 'components') do
    if (Result = nil) and SameText(JText(C, 'bom-ref'), pRef) then
      Result:= C;
end;

/// <summary>The runner's PropVals: the values of the drag-lint:name properties of a component / metadata, in document order.</summary>
function PropVals(pC: TJSONValue; const pName: string): TArray<string>;
begin
  Result:= nil;
  for var P: TJSONValue in Items(pC, 'properties') do
    if SameText(JText(P, 'name'), 'drag-lint:' + pName) then
      Result:= Result + [JText(P, 'value')];
end;

/// <summary>The runner's Deps: the sorted dependsOn of the dependency entry of a ref.</summary>
function Deps(pJ: TJSONValue; const pRef: string): TArray<string>;
begin
  Result:= nil;
  for var D: TJSONValue in Items(pJ, 'dependencies') do
    if SameText(JText(D, 'ref'), pRef) then
      for var N: TJSONValue in Items(D, 'dependsOn') do
        Result:= Result + [N.Value];
  Result:= Sorted(Result);
end;

/// <summary>The runner's Same: element lists equal when their | joins are equal (case-insensitive, as -eq).</summary>
function Same(const pA, pB: array of string): Boolean;
begin
  Result:= SameText(string.Join('|', pA), string.Join('|', pB));
end;

/// <summary>PowerShell -eq of a value list against one string: true when any element equals it (case-insensitive).</summary>
function AnyEq(const pVals: TArray<string>; const pWant: string): Boolean;
begin
  Result:= False;
  for var V: string in pVals do
    Result:= Result or SameText(V, pWant);
end;

/// <summary>Whether a JSON member is absent or null (PowerShell -eq $null).</summary>
function IsNull(pJ: TJSONValue; const pPath: string): Boolean;
begin
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pPath));
  Result:= (V = nil) or (V is TJSONNull);
end;

/// <summary>Hex SHA hash of a file, lower case.</summary>
function FileHashHex(const pFile: string; pVer: THashSHA2.TSHA2Version): string;
begin
  var H: THashSHA2:= THashSHA2.Create(pVer);
  var S: TFileStream:= TFileStream.Create(pFile, fmOpenRead or fmShareDenyNone);
  try
    var Buf: TBytes;
    SetLength(Buf, CHashBuf);
    var N: Integer:= S.Read(Buf[0], Length(Buf));
    while N > 0 do
    begin
      H.Update(Buf, N);
      N:= S.Read(Buf[0], Length(Buf));
    end;
    Result:= LowerCase(H.HashAsString);
  finally
    S.Free;
  end;
end;

procedure TDLT4fs19V156Sbom1Test.SetupFixture;  // dl:ok cyclomatic-complexity@e08d, cognitive-complexity@acdd -- REVIEWED 2026-12-09 DTEST4F: one SetupFixture mirrors the whole runner script check for check
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19-sbom1');
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  try
    var Fix: string:= TDLPaths.Repo('tests\fixtures\sbom');
    var ProjDb: string:= Fx.P('proj.sqlite');
    var LibDb: string:= Fx.P('lib.sqlite');
    var Dproj: string:= TPath.Combine(Fix, 'proj\app\SbomApp.dproj');
    var Deliv: string:= TPath.Combine(Fix, 'delivered\SbomApp.exe.txt');

    // -- setup: index the project and the library fixture into scratch indexes
    var R: TSbomRun:= Run(Fx, ['index', TPath.Combine(Fix, 'proj'), '--db', ProjDb]);
    FRec.Add(LSu1, R.Code = 0, 'exit ' + IntToStr(R.Code));
    R:= Run(Fx, ['index', TPath.Combine(Fix, 'libs'), '--db', LibDb]);
    FRec.Add(LSu2, R.Code = 0, 'exit ' + IntToStr(R.Code));
    var HashBefore: string:= FileHashHex(ProjDb, THashSHA2.TSHA2Version.SHA256);

    // -- 1: the document (project index + library index, shipped catalogue)
    R:= Run(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb]);
    FRec.Add(LA01, R.Code = 0, Format('exit %d %s', [R.Code, R.Err]));
    var J: TJSONValue:= Doc(R, Keep);
    FRec.Add(LA02, J <> nil, '');
    var J1: TJSONValue:= J;
    var Out1: string:= R.Out;
    if J <> nil then
    begin
      FRec.Add(LA03, JText(J, 'bomFormat') = 'CycloneDX', JText(J, 'bomFormat'));
      FRec.Add(LA04, JText(J, 'specVersion') = '1.6', JText(J, 'specVersion'));
      FRec.Add(LA05, TRegEx.IsMatch(JText(J, 'serialNumber'), '^urn:uuid:[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'), JText(J, 'serialNumber'));
      FRec.Add(LA06, JText(J, 'version') = '1', JText(J, 'version'));
      FRec.Add(LA07, TRegEx.IsMatch(JText(J, 'metadata.timestamp'), '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$'), JText(J, 'metadata.timestamp'));
      FRec.Add(LA08, (JText(J, 'metadata.tools.components[0].name') = 'drag-lint') and TRegEx.IsMatch(JText(J, 'metadata.tools.components[0].version'), '^\d+\.\d+'), JText(J, 'metadata.tools.components[0].version'));
      var App: TJSONValue:= J.FindValue('metadata.component');
      FRec.Add(LA09, (JText(App, 'type') = 'application') and (JText(App, 'name') = 'SbomApp') and (JText(App, 'bom-ref') = RefApp), JText(App, 'type') + ' ' + JText(App, 'name') + ' ' + JText(App, 'bom-ref'));
      FRec.Add(LA10, IsNull(App, 'version') and IsNull(App, 'hashes'), '');
      FRec.Add(LA11, Same(PropVals(App, 'unit'), ['AppMain', 'SbomApp', 'SharedUnit']), string.Join(' ', PropVals(App, 'unit')));
      FRec.Add(LA12, JText(J, 'metadata.lifecycles[0].phase') = 'pre-build', '');
      var Meta: TJSONValue:= J.FindValue('metadata');
      FRec.Add(LA13, AnyEq(PropVals(Meta, 'sbom:slice'), 'v1') and TRegEx.IsMatch(string.Join(' ', PropVals(Meta, 'sbom:scope')), 'no MAP input', [roIgnoreCase]), '');
      FRec.Add(LA14, string.Join(' ', PropVals(Meta, 'sbom:libraryIndex')).ToLower.StartsWith('read'), '');
      FRec.Add(LA15, (JText(J, 'compositions[0].aggregate') = 'incomplete') and ArrHas(J, 'compositions[0].assemblies', RefApp), '');

      var Want: TArray<string>:= Sorted([RefDx, RefRtl, RefSpring, RefAcme, RefVendor, RefNoSrc]);
      FRec.Add(LA16, Same(Refs(J), Want), string.Join(' ', Refs(J)));
      var Bad: Integer:= 0;
      for var C: TJSONValue in Items(J, 'components') do
        if not ((JText(C, 'type') = 'library') and (JText(C, 'name') <> '') and (JText(C, 'bom-ref') <> '') and (JText(C, 'supplier.name') <> '')) then
          Inc(Bad);
      FRec.Add(LA17, Bad = 0, IntToStr(Bad) + ' bad');

      var Rtl: TJSONValue:= Comp(J, RefRtl);
      FRec.Add(LA18, JText(Rtl, 'supplier.name').ToLower.StartsWith('embarcadero'), JText(Rtl, 'supplier.name'));
      FRec.Add(LA19, JText(Rtl, 'version') = '37.0', JText(Rtl, 'version'));
      FRec.Add(LA20, Same(PropVals(Rtl, 'unit'), ['SysInit', 'System', 'System.FixRtl']), string.Join(' ', PropVals(Rtl, 'unit')));
      FRec.Add(LA21, AnyEq(PropVals(Rtl, 'evidence'), 'mixed') and AnyEq(PropVals(Rtl, 'attribution'), 'path+unit-name'), '');
      FRec.Add(LA22, JText(Rtl, 'licenses[0].license.name').ToLower.StartsWith('embarcadero'), '');

      var Spr: TJSONValue:= Comp(J, RefSpring);
      FRec.Add(LA23, Spr <> nil, '');
      FRec.Add(LA24, (JText(Spr, 'licenses[0].license.id') = 'Apache-2.0') and JText(Spr, 'purl').ToLower.StartsWith('pkg:') and AnyEq(PropVals(Spr, 'attribution'), 'path'), '');
      FRec.Add(LA25, IsNull(Spr, 'version'), '');

      var Dx: TJSONValue:= Comp(J, RefDx);
      FRec.Add(LA26, AnyEq(PropVals(Dx, 'attribution'), 'unit-name') and AnyEq(PropVals(Dx, 'evidence'), 'sourceless') and Same(PropVals(Dx, 'unit'), ['cxFixSourceless']), '');

      var Acme: TJSONValue:= Comp(J, RefAcme);
      FRec.Add(LA27, JText(Acme, 'supplier.name') = 'unknown supplier', JText(Acme, 'supplier.name'));
      FRec.Add(LA28, Same(PropVals(Acme, 'unit'), ['AcmeCore', 'AcmeGrid']) and IsNull(Acme, 'version') and IsNull(Acme, 'licenses'), string.Join(' ', PropVals(Acme, 'unit')));
      FRec.Add(LA29, AnyEq(PropVals(Acme, 'unitCount'), '2'), '');
      FRec.Add(LA30, JText(Comp(J, RefVendor), 'supplier.name') = 'unknown supplier', '');
      FRec.Add(LA31, (JText(Comp(J, RefNoSrc), 'supplier.name') = 'unknown supplier') and AnyEq(PropVals(Comp(J, RefNoSrc), 'evidence'), 'sourceless'), '');

      FRec.Add(LA32, Length(Items(J, 'dependencies')) = CDepCount, IntToStr(Length(Items(J, 'dependencies'))));
      FRec.Add(LA33, Same(Deps(J, RefApp), Sorted([RefDx, RefRtl, RefAcme, RefVendor, RefNoSrc])), string.Join(' ', Deps(J, RefApp)));
      FRec.Add(LA34, Same(Deps(J, RefAcme), Sorted([RefRtl, RefSpring])), string.Join(' ', Deps(J, RefAcme)));
      FRec.Add(LA35, Same(Deps(J, RefSpring), [RefRtl]), string.Join(' ', Deps(J, RefSpring)));
      FRec.Add(LA36, Length(Deps(J, RefRtl)) = 0, '');
      var All: TArray<string>:= Refs(J) + [RefApp];
      var Dangling: string:= '';
      for var D: TJSONValue in Items(J, 'dependencies') do
      begin
        var Names: TArray<string>:= [JText(D, 'ref')];
        for var N: TJSONValue in Items(D, 'dependsOn') do
          Names:= Names + [N.Value];
        for var Nm: string in Names do
          if (Nm <> '') and not AnyEq(All, Nm) then
            Dangling:= Dangling + Nm + ' ';
      end;
      FRec.Add(LA37, Dangling = '', Dangling);
      FRec.Add(LA38, Rx(R.Err, 'AcmeWidgets') and Rx(R.Err, 'NoSrcLib') and Rx(R.Err, 'vendor'), R.Err);

      // SCHEMA: the vendored CycloneDX 1.6 schema, with its two external references resolved in a scratch copy
      FRec.Add(LN01, True, 'SKIP-ARM: Test-Json is always available to the twin (native validator)');
      var Spdx: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(Fix, 'schema\spdx.schema.json')));
      var Bundled: string;
      try
        var EnumText: string:= '"type": "string", "enum": ' + Spdx.GetValue<TJSONArray>('enum').ToJSON;
        Bundled:= TFile.ReadAllText(TPath.Combine(Fix, 'schema\bom-1.6.schema.json'));
        Bundled:= Bundled.Replace('"$ref": "spdx.schema.json"', EnumText).Replace('"$ref": "jsf-0.82.schema.json#/definitions/signature"', '"type": "object"');
      finally
        Spdx.Free;
      end;
      FRec.Add(LA39, (not Bundled.Contains('spdx.schema.json"')) and (not Bundled.Contains('jsf-0.82.schema.json#')), '');
      var SchemaDoc: TJSONValue:= TJSONObject.ParseJSONValue(Bundled);
      var Validator: TH1JsonSchema:= nil;
      try
        var Ok: Boolean:= False;
        if SchemaDoc <> nil then
        begin
          Validator:= TH1JsonSchema.Create(SchemaDoc);
          Ok:= Validator.Valid(Out1);
        end;
        FRec.Add(LA40, Ok, (if Validator <> nil then Validator.Why else 'the bundled schema does not parse'));
        // positive control: the same schema must REJECT a broken document (else the check above proves nothing)
        var Broken: string:= Out1.Replace('"bomFormat": "CycloneDX"', '"bomFormat": "SomethingElse"');
        var Rej: Boolean:= (Validator = nil) or not Validator.Valid(Broken);
        FRec.Add(LA41, Rej and (Broken <> Out1), (if Validator <> nil then Validator.Why else ''));
        var Broken2: string:= Out1.Replace('"id": "Apache-2.0"', '"id": "Not-A-Licence-Id"');
        var Rej2: Boolean:= (Validator = nil) or not Validator.Valid(Broken2);
        FRec.Add(LA42, Rej2 and (Broken2 <> Out1), (if Validator <> nil then Validator.Why else ''));
      finally
        Validator.Free;
        SchemaDoc.Free;
      end;
    end;

    // -- P1: positive control, --library-db none
    R:= Run(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', 'none']);
    var J1b: TJSONValue:= Doc(R, Keep);
    FRec.Add(LB01, (R.Code = 0) and (J1b <> nil), 'exit ' + IntToStr(R.Code));
    if J1b <> nil then
    begin
      FRec.Add(LB02, Comp(J1b, RefSpring) = nil, '');
      FRec.Add(LB03, Comp(J1b, 'unknown-unit:AcmeGrid') <> nil, string.Join(' ', Refs(J1b)));
      FRec.Add(LB04, Comp(J1b, 'unknown-unit:FixRtl') <> nil, string.Join(' ', Refs(J1b)));
      FRec.Add(LB05, string.Join(' ', PropVals(J1b.FindValue('metadata'), 'sbom:libraryIndex')).ToLower.StartsWith('none'), '');
      FRec.Add(LB06, Rx(R.Err, 'no library index was read'), '');
    end;

    // -- P2: positive control, another --catalogue
    R:= Run(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--catalogue', TPath.Combine(Fix, 'catalogue\acme.json')]);
    var J2: TJSONValue:= Doc(R, Keep);
    FRec.Add(LC01, (R.Code = 0) and (J2 <> nil), Format('exit %d %s', [R.Code, R.Err]));
    if J2 <> nil then
    begin
      var A2: TJSONValue:= Comp(J2, 'lib:acme');
      FRec.Add(LC02, (JText(A2, 'supplier.name') = 'Acme GmbH') and (JText(A2, 'version') = '4.2') and (JText(A2, 'licenses[0].license.name') = 'Acme EULA'), JText(A2, 'supplier.name') + ' ' + JText(A2, 'version'));
      FRec.Add(LC03, (Comp(J2, RefVendor) = nil) and AnyEq(PropVals(J2.FindValue('metadata.component'), 'unit'), 'VendUnit'), string.Join(' ', PropVals(J2.FindValue('metadata.component'), 'unit')));
      FRec.Add(LC04, (Comp(J2, RefRtl) = nil) and (JText(Comp(J2, 'unknown-dir:rtl/common'), 'supplier.name') = 'unknown supplier'), string.Join(' ', Refs(J2)));
    end;

    // -- P3: --exe and --app-version
    R:= Run(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--exe', Deliv, '--app-version', '1.2.3']);
    var J3: TJSONValue:= Doc(R, Keep);
    FRec.Add(LD01, (R.Code = 0) and (J3 <> nil), Format('exit %d %s', [R.Code, R.Err]));
    if J3 <> nil then
    begin
      var Sha: string:= FileHashHex(Deliv, THashSHA2.TSHA2Version.SHA512);
      var Hs: TArray<TJSONValue>:= Items(J3, 'metadata.component.hashes');
      FRec.Add(LD02, (Length(Hs) = 1) and (JText(Hs[0], 'alg') = 'SHA-512') and (JText(Hs[0], 'content') = Sha), Sha);
      FRec.Add(LD03, AnyEq(PropVals(J3.FindValue('metadata.component'), 'hashedFile'), 'SbomApp.exe.txt'), '');
      FRec.Add(LD04, JText(J3, 'metadata.component.version') = '1.2.3', '');
    end;
    R:= Run(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--exe', Fx.P('no-such.exe')]);
    FRec.Add(LD05, (R.Code = 1) and (Trim(R.Out) = '') and Rx(R.Err, 'not found'), 'exit ' + IntToStr(R.Code));

    // -- P4: --out
    var OutFile: string:= Fx.P('SbomApp.cdx.json');
    R:= Run(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--out', OutFile]);
    FRec.Add(LE01, (R.Code = 0) and TFile.Exists(OutFile), Format('exit %d %s', [R.Code, R.Err]));
    var OutFile2: string:= Fx.P('SbomApp2.cdx.json');
    var R2: TSbomRun:= Run(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--output', OutFile2]);
    FRec.Add(LE02, (R2.Code = 0) and TFile.Exists(OutFile2), Format('exit %d %s', [R2.Code, R2.Err]));
    if TFile.Exists(OutFile) then
    begin
      var Bytes: TBytes:= TFile.ReadAllBytes(OutFile);
      FRec.Add(LE03, not ((Length(Bytes) > 1) and (Bytes[0] = CBomLead0) and (Bytes[1] = CBomLead1)), '');
      var J4: TJSONValue:= nil;
      try
        J4:= TJSONObject.ParseJSONValue(TFile.ReadAllText(OutFile, TEncoding.UTF8));
      except
        on Exception do
          J4:= nil;
      end;
      try
        FRec.Add(LE04, (J4 <> nil) and (J1 <> nil) and Same(Refs(J4), Refs(J1)), '');
      finally
        J4.Free;
      end;
      FRec.Add(LE05, Rx(R.Out, 'CycloneDX 1\.6 written to') and not Rx(R.Out, 'bomFormat'), Trim(R.Out));
    end;

    // -- P5: refusals
    R:= Run(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--map', 'x.map']);
    FRec.Add(LF01, (R.Code = 1) and not Rx(R.Out, 'bomFormat'), 'exit ' + IntToStr(R.Code));
    R:= Run(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--bsi']);
    FRec.Add(LF02, (R.Code = 0) and Rx(R.Out, 'bomFormat'), 'exit ' + IntToStr(R.Code));
    R:= Run(Fx, ['sbom', '--db', ProjDb]);
    FRec.Add(LF03, (R.Code = 2) and Rx(R.Err, '--project'), 'exit ' + IntToStr(R.Code));
    R:= Run(Fx, ['sbom', '--project', Dproj, '--db', Fx.P('none.sqlite')]);
    FRec.Add(LF04, (R.Code = 2) and Rx(R.Err, 'index --project') and (Trim(R.Out) = ''), 'exit ' + IntToStr(R.Code));
    R:= Run(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', Fx.P('nolib.sqlite')]);
    FRec.Add(LF05, (R.Code = 1) and (Trim(R.Out) = ''), 'exit ' + IntToStr(R.Code));
    R:= Run(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--catalogue', TPath.Combine(Fix, 'catalogue\bad.json')]);
    FRec.Add(LF06, (R.Code = 1) and Rx(R.Err, 'pathz') and (Trim(R.Out) = ''), Format('exit %d %s', [R.Code, R.Err]));
    R:= Run(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--catalogue', Fx.P('no-catalogue.json')]);
    FRec.Add(LF07, (R.Code = 1) and (Trim(R.Out) = ''), 'exit ' + IntToStr(R.Code));

    // -- P6: read-only
    FRec.Add(LG01, FileHashHex(ProjDb, THashSHA2.TSHA2Version.SHA256) = HashBefore, '');

    // -- P7: catalogue purls follow the purl spec
    var Cat: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('rules\sbom-libraries.json')));
    var Purls: Integer:= 0;
    var BadPurl: string:= '';
    try
      if Cat is TJSONObject then
        for var P: TJSONPair in TJSONObject(Cat) do
          if P.JsonValue is TJSONArray then
            for var E: TJSONValue in TJSONArray(P.JsonValue) do
              if (E is TJSONObject) and (TJSONObject(E).GetValue('purl') <> nil) and (TJSONObject(E).GetValue('purl').Value <> '') then
              begin
                var Purl: string:= TJSONObject(E).GetValue('purl').Value;
                Inc(Purls);
                if TRegEx.IsMatch(Purl, '^pkg:(github|bitbucket)/') and (Purl <> Purl.ToLowerInvariant) then
                  BadPurl:= BadPurl + Purl + ' ';
              end;
    finally
      Cat.Free;
    end;
    FRec.Add(LH01, (Purls > 0) and (BadPurl = ''), BadPurl);
  finally
    Keep.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs19V156Sbom1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19V156Sbom1Test.T1S19V156Sbom1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S19V156Sbom1Check', [
    LSu1,
    LSu2,
    LA01,
    LA02,
    LA03,
    LA04,
    LA05,
    LA06,
    LA07,
    LA08,
    LA09,
    LA10,
    LA11,
    LA12,
    LA13,
    LA14,
    LA15,
    LA16,
    LA17,
    LA18,
    LA19,
    LA20,
    LA21,
    LA22,
    LA23,
    LA24,
    LA25,
    LA26,
    LA27,
    LA28,
    LA29,
    LA30,
    LA31,
    LA32,
    LA33,
    LA34,
    LA35,
    LA36,
    LA37,
    LA38,
    LA39,
    LA40,
    LA41,
    LA42,
    LB01,
    LB02,
    LB03,
    LB04,
    LB05,
    LB06,
    LC01,
    LC02,
    LC03,
    LC04,
    LD01,
    LD02,
    LD03,
    LD04,
    LD05,
    LE01,
    LE02,
    LE03,
    LE04,
    LE05,
    LF01,
    LF02,
    LF03,
    LF04,
    LF05,
    LF06,
    LF07,
    LG01,
    LH01,
    LN01
    ]);
  TDUnitX.RegisterTestFixture(TDLT4fs19V156Sbom1Test);

end.
