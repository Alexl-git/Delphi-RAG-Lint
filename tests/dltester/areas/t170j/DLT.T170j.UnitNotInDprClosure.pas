unit DLT.T170j.UnitNotInDprClosure;

/// <summary>Twin of run_v1522_Q5_unit_not_in_dpr_closure.ps1 (1.52.2 Q5 + 1.67 IB-C): `unit-not-in-dpr` reports a unit that the project's closure uses but the
/// .dpr does not list, in the project's own roots (UDeep, UMid) and in a shared folder outside them (UShared, reported once), and exempts a unit under a library
/// include root (UVendor) named in .drag-lint.json. Positive controls: the same run with a manifest WITHOUT the include reports UVendor; `--disable` reports
/// nothing. With a manifest that names the project, `lint-all --db` (project inferred), `lint --project` and the `index --project` report all name UShared once and
/// never UVendor.</summary>
/// <remarks>All 13 checks of the runner, one test case each (the ids are the runner's messages). The engine copy is the hermetic one (no drag-lint.json beside it);
/// the manifests are written into the scratch folder only. Category t170j.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v1522_Q5_unit_not_in_dpr_closure.ps1 twin.</summary>
  [TestFixture]
  [Category('t170j')]
  TDLT170jUnitNotInDprClosureTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UnitNotInDprCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  CRule = 'unit-not-in-dpr';

function Dproj: string;
begin
  Result:= string.Join(#10, ['<?xml version="1.0" encoding="utf-8"?>', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">',
    '  <PropertyGroup><MainSource>App.dpr</MainSource><Config Condition="''$(Config)''==''''">Debug</Config><Base>true</Base></PropertyGroup>',
    '  <PropertyGroup Condition="''$(Base)''!=''''"><DCC_UnitSearchPath>..\shared;..\vendor;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>',
    '  <ItemGroup>', '    <DelphiCompile Include="App.dpr"><MainSource>MainSource</MainSource></DelphiCompile>', '    <DCCReference Include="UMain.pas"/>',
    '  </ItemGroup>', '</Project>']) + #10;
end;

function UnitText(const pName, pProc, pUses, pBody: string): string;
begin
  Result:= 'unit ' + pName + ';'#10#10'interface'#10#10'procedure ' + pProc + ';'#10#10'implementation'#10#10 + pUses + 'procedure ' + pProc + ';'#10'begin'#10 + pBody +
    'end;'#10#10'end.'#10;
end;

/// <summary>The unit-not-in-dpr findings of a lint JSON answer (stdout only): the messages.</summary>
function Hits(const pRaw: string): TArray<string>;
begin
  Result:= nil;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pRaw);
  if V = nil then
    Exit;
  try
    if V is TJSONArray then
      for var I: TJSONValue in TJSONArray(V) do
        if (I is TJSONObject) and (TJSONObject(I).GetValue<string>('rule', '') = CRule) then
          Result:= Result + [TJSONObject(I).GetValue<string>('message', '')];
  finally
    V.Free;
  end;
end;

function CountUnit(const pHits: TArray<string>; const pUnit: string): Integer;
begin
  Result:= 0;
  for var H: string in pHits do
    if H.Contains('"' + pUnit + '"') then
      Inc(Result);
end;

function Cfg(const pInclude, pProject: string): string;
begin
  var Sect: string:= '';
  if pProject <> '' then
    Sect:= '{ "name": "App", "include": ["' + pProject.Replace('\', '\\') + '"] },';
  var Inc: string:= '';
  if pInclude <> '' then
    Inc:= ',' + #10 + '        "include": ["' + pInclude.Replace('\', '\\') + '"]';
  Result:= '{'#10'  "indexes": {'#10'    "sections": [' + Sect + #10'      { "name": "Library", "source": "registry-libraries", "platforms": ["Win64"]' + Inc +
    ' }'#10'    ]'#10'  }'#10'}'#10;
end;

procedure TDLT170jUnitNotInDprClosureTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1UnitNotInDprCheck');
  var Work: string:= TDLWorkDir.New('q5dpr');
  try
    var Exe: string:= TT3.HermeticExe;
    var App: string:= TPath.Combine(Work, 'app');
    var ProjectFile: string:= TPath.Combine(App, 'App.dproj');
    var Db: string:= TPath.Combine(Work, 'app.sqlite');
    for var Sub: string in ['app', 'shared', 'vendor'] do
      TDirectory.CreateDirectory(TPath.Combine(Work, Sub));
    TDLWorkDir.WriteAsciiCrlf(ProjectFile, Dproj);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(App, 'App.dpr'), 'program App;'#10#10'uses'#10'  UMain in ''UMain.pas'';'#10#10'begin'#10'  MainRun;'#10'end.'#10);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(App, 'UMain.pas'), UnitText('UMain', 'MainRun', 'uses'#10'  UMid;'#10#10, '  MidRun;'#10));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(App, 'UMid.pas'), UnitText('UMid', 'MidRun', 'uses'#10'  UDeep, UShared, UVendor;'#10#10,
      '  DeepRun;'#10'  SharedRun;'#10'  VendorRun;'#10));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(App, 'UDeep.pas'), UnitText('UDeep', 'DeepRun', '', ''));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Work, 'shared\UShared.pas'), UnitText('UShared', 'SharedRun', '', ''));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Work, 'vendor\UVendor.pas'), UnitText('UVendor', 'VendorRun', '', ''));
    var Manifest: string:= TPath.Combine(Work, '.drag-lint.json');
    var Vendor: string:= TPath.Combine(Work, 'vendor');
    TDLWorkDir.WriteAsciiCrlf(Manifest, Cfg(Vendor, ''));
    TDLProcess.Run(Exe, ['index', '--project', ProjectFile, '--db', Db], App, CTimeoutMs);
    var H: TArray<string>:= Hits(TDLProcess.Run(Exe, ['lint-all', '--db', Db, '--project', ProjectFile, '--rule', CRule, '--json'], App, CTimeoutMs).StdOut);
    FRec.Add('T1 UDeep (transitive, own root) reported', CountUnit(H, 'UDeep') >= 1, 'n=' + IntToStr(CountUnit(H, 'UDeep')));
    FRec.Add('T2 UMid (own root) reported', CountUnit(H, 'UMid') >= 1, 'n=' + IntToStr(CountUnit(H, 'UMid')));
    FRec.Add('T3 UShared (outside root, not library) reported once', CountUnit(H, 'UShared') = 1, 'n=' + IntToStr(CountUnit(H, 'UShared')));
    FRec.Add('L1 UVendor (library include root) NOT reported', CountUnit(H, 'UVendor') = 0, 'n=' + IntToStr(CountUnit(H, 'UVendor')));
    TDLWorkDir.WriteAsciiCrlf(Manifest, Cfg('', ''));
    var P: TArray<string>:= Hits(TDLProcess.Run(Exe, ['lint-all', '--db', Db, '--project', ProjectFile, '--rule', CRule, '--json'], App, CTimeoutMs).StdOut);
    FRec.Add('P1 positive control: no include -> UVendor reported', CountUnit(P, 'UVendor') = 1, 'n=' + IntToStr(CountUnit(P, 'UVendor')));
    var Off: TArray<string>:= Hits(TDLProcess.Run(Exe, ['lint-all', '--db', Db, '--project', ProjectFile, '--rule', CRule, '--json', '--disable', CRule], App,
      CTimeoutMs).StdOut);
    FRec.Add('P2 positive control: --disable -> nothing', Length(Off) = 0, 'n=' + IntToStr(Length(Off)));
    // 1.67 IB-C: the manifest names the project, so its DB app\_D-RAG\App.sqlite is the project's own and lint-all infers it.
    TDLWorkDir.WriteAsciiCrlf(Manifest, Cfg(Vendor, ProjectFile));
    var Db2: string:= TPath.Combine(App, '_D-RAG\App.sqlite');
    var Idx2: TDLProcResult:= TDLProcess.Run(Exe, ['index', '--project', ProjectFile, '--db', Db2], App, CTimeoutMs);
    var Ha: TArray<string>:= Hits(TDLProcess.Run(Exe, ['lint-all', '--db', Db2, '--rule', CRule, '--json'], App, CTimeoutMs).StdOut);
    var Hp: TArray<string>:= Hits(TDLProcess.Run(Exe, ['lint', '--project', ProjectFile, '--db', Db2, '--rule', CRule, '--json'], App, CTimeoutMs).StdOut);
    var IdxShared: Integer:= 0;
    var IdxVendor: Integer:= 0;
    for var L: string in Idx2.Both.Replace(#13#10, #10).Split([#10]) do
    begin
      if L.Contains('unit-not-in-dpr: Unit "UShared"') then
        Inc(IdxShared);
      if L.Contains('unit-not-in-dpr: Unit "UVendor"') then
        Inc(IdxVendor);
    end;
    FRec.Add('T4 lint-all --db, no --project (project inferred): UShared reported once', CountUnit(Ha, 'UShared') = 1, 'n=' + IntToStr(CountUnit(Ha, 'UShared')));
    FRec.Add('T4 POSITIVE CONTROL: the inferred run reports the own-root UDeep too', CountUnit(Ha, 'UDeep') >= 1, 'n=' + IntToStr(CountUnit(Ha, 'UDeep')));
    FRec.Add('L4 lint-all --db, no --project: UVendor (library) NOT reported', CountUnit(Ha, 'UVendor') = 0, 'n=' + IntToStr(CountUnit(Ha, 'UVendor')));
    FRec.Add('T5 lint --project (project-level run): UShared reported once', CountUnit(Hp, 'UShared') = 1, 'n=' + IntToStr(CountUnit(Hp, 'UShared')));
    FRec.Add('L5 lint --project: UVendor (library) NOT reported', CountUnit(Hp, 'UVendor') = 0, 'n=' + IntToStr(CountUnit(Hp, 'UVendor')));
    FRec.Add('T6 index --project report names UShared once', IdxShared = 1, 'n=' + IntToStr(IdxShared));
    FRec.Add('L6 index --project report does not name UVendor (library)', IdxVendor = 0, 'n=' + IntToStr(IdxVendor));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170jUnitNotInDprClosureTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170jUnitNotInDprClosureTest.T1UnitNotInDprCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnitNotInDprCheck', ['T1 UDeep (transitive, own root) reported', 'T2 UMid (own root) reported',
    'T3 UShared (outside root, not library) reported once', 'L1 UVendor (library include root) NOT reported', 'P1 positive control: no include -> UVendor reported',
    'P2 positive control: --disable -> nothing', 'T4 lint-all --db, no --project (project inferred): UShared reported once',
    'T4 POSITIVE CONTROL: the inferred run reports the own-root UDeep too', 'L4 lint-all --db, no --project: UVendor (library) NOT reported',
    'T5 lint --project (project-level run): UShared reported once', 'L5 lint --project: UVendor (library) NOT reported', 'T6 index --project report names UShared once',
    'L6 index --project report does not name UVendor (library)']);
  TDUnitX.RegisterTestFixture(TDLT170jUnitNotInDprClosureTest);

end.