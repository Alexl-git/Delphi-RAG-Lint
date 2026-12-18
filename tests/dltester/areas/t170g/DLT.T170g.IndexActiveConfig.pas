unit DLT.T170g.IndexActiveConfig;

/// <summary>Twin of run_index_active_config_guard.ps1 (LSP C10 / A7-I): a PROJECT index is parsed against the project's ACTIVE build config, not a hard-wired
/// Release, and the fingerprint records it so a config switch re-parses exactly that DB. Fixture: App.dproj marks Config=Debug; Debug defines MYFEATURE,
/// Release none; uUnit.pas declares OnlyInDebug under IFDEF and OnlyInRelease under IFNDEF. Groups a-g of the runner (marker Debug, summary line, marker
/// flipped to Release without --rebuild, --build-config Debug, folder DB, marker-less dproj plus delphilsp.json, defines edit).</summary>
/// <remarks>All 18 checks of the runner, one test case each (the ids are the runner's messages). Only a scratch folder is written; the indexes are scratch
/// DBs. Category t170g.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_index_active_config_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t170g')]
  TDLT170gIndexActiveConfigTest = class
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
    procedure T1ActiveConfigCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  CHex8 = '[0-9a-f]{8}';

function NewDproj(const pMarker: string; pWithMarkers: Boolean; const pDebugDefine: string): string;
begin
  var Mk: string:= '';
  if pWithMarkers then
    Mk:= '        <Config Condition="''$(Config)''==''''">' + pMarker + '</Config>'#10 +
      '        <Platform Condition="''$(Platform)''==''''">Win64</Platform>'#10;
  Result:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '    <PropertyGroup>'#10 +
    '        <ProjectGuid>{11111111-2222-3333-4444-555555555555}</ProjectGuid>'#10 +
    Mk + '        <MainSource>App.dpr</MainSource>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#10 +
    '        <CfgParent>Base</CfgParent>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">'#10 +
    '        <CfgParent>Base</CfgParent>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Base)''!=''''">'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#10 +
    '        <DCC_Define>' + pDebugDefine + ';$(DCC_Define)</DCC_Define>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Cfg_2)''!=''''">'#10 +
    '    </PropertyGroup>'#10 +
    '</Project>'#10;
end;

/// <summary>The indexer fingerprint of a DB (the runner's Fp); an unparsable answer gives the runner's "unparsed" text.</summary>
function Fp(const pExe, pDb: string): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(pExe, ['sql', '--query', 'SELECT value FROM schema_meta WHERE key=''indexer_fingerprint''', '--db', pDb, '--json'],
    '', CTimeoutMs);
  Result:= '<unparsed: ' + R.StdOut + '>';
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  if V = nil then
    Exit;
  try
    var Rows: TJSONArray:= nil;
    if V is TJSONObject then
      Rows:= TJSONObject(V).GetValue('rows') as TJSONArray;
    if (Rows <> nil) and (Rows.Count > 0) and (Rows.Items[0] is TJSONArray) and (TJSONArray(Rows.Items[0]).Count > 0) then
      Result:= TJSONArray(Rows.Items[0]).Items[0].Value;
  finally
    V.Free;
  end;
end;

/// <summary>Number of `query --name N --exact --json` hits (the runner's Cnt): 0 for an empty answer, -1 when unparsable.</summary>
function Cnt(const pExe, pDb, pName: string): Integer;
begin
  var R: TDLProcResult:= TDLProcess.Run(pExe, ['query', '--name', pName, '--db', pDb, '--exact', '--json'], '', CTimeoutMs);
  if R.StdOut.Trim = '' then
    Exit(0);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  if V = nil then
    Exit(-1);
  try
    if V is TJSONArray then
      Result:= TJSONArray(V).Count
    else if V is TJSONNull then
      Result:= 0
    else
      Result:= 1;
  finally
    V.Free;
  end;
end;

function Matches(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure TDLT170gIndexActiveConfigTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1ActiveConfigCheck');
  var Work: string:= TDLWorkDir.New('idxcfg');
  try
    var Exe: string:= TT3.Exe;
    var Dproj: string:= TPath.Combine(Work, 'proj\App.dproj');
    var Db: string:= TPath.Combine(Work, 'proj\_D-RAG\App.sqlite');
    TDirectory.CreateDirectory(TPath.Combine(Work, 'proj\_D-RAG'));
    TDirectory.CreateDirectory(TPath.Combine(Work, 'folder'));
    TDLWorkDir.WriteAsciiCrlf(Dproj, NewDproj('Debug', True, 'MYFEATURE'));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Work, 'proj\App.dpr'), 'program App;'#10'uses uUnit in ''uUnit.pas'';'#10'begin'#10'end.'#10);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Work, 'proj\uUnit.pas'),
      'unit uUnit;'#10'interface'#10'{$IFDEF MYFEATURE}'#10'procedure OnlyInDebug;'#10'{$ENDIF}'#10 +
      '{$IFNDEF MYFEATURE}'#10'procedure OnlyInRelease;'#10'{$ENDIF}'#10'implementation'#10'{$IFDEF MYFEATURE}'#10'procedure OnlyInDebug; begin end;'#10'{$ENDIF}'#10 +
      '{$IFNDEF MYFEATURE}'#10'procedure OnlyInRelease; begin end;'#10'{$ENDIF}'#10'end.'#10);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Work, 'folder\uLoose.pas'),
      'unit uLoose;'#10'interface'#10'procedure LooseProc;'#10'implementation'#10'procedure LooseProc; begin end;'#10'end.'#10);

    // ---- a/b: marker Debug ----
    var Log: string:= TDLProcess.Run(Exe, ['index', '--project', Dproj, '--db', Db], '', CTimeoutMs).Both;
    var F: string:= Fp(Exe, Db);
    FRec.Add('a OnlyInDebug=1', Cnt(Exe, Db, 'OnlyInDebug') = 1, 'got ' + IntToStr(Cnt(Exe, Db, 'OnlyInDebug')));
    FRec.Add('a OnlyInRelease=0', Cnt(Exe, Db, 'OnlyInRelease') = 0, 'got ' + IntToStr(Cnt(Exe, Db, 'OnlyInRelease')));
    FRec.Add('a fingerprint cfg=debug limb', Matches(F, ';cfg=debug;defs=' + CHex8 + '$'), F);
    var FpDebug: string:= F;
    FRec.Add('b summary line', Matches(Log, 'index: defines cfg=Debug source=dproj defs=' + CHex8), Log);

    // ---- c: flip to Release, no --rebuild ----
    TDLWorkDir.WriteAsciiCrlf(Dproj, NewDproj('Release', True, 'MYFEATURE'));
    Log:= TDLProcess.Run(Exe, ['index', '--project', Dproj, '--db', Db], '', CTimeoutMs).Both;
    F:= Fp(Exe, Db);
    FRec.Add('c announces fingerprint change', Matches(Log, 'Indexer changed since this DB was built'));
    FRec.Add('c OnlyInDebug=0', Cnt(Exe, Db, 'OnlyInDebug') = 0);
    FRec.Add('c OnlyInRelease=1', Cnt(Exe, Db, 'OnlyInRelease') = 1);
    FRec.Add('c limb cfg=release', Matches(F, ';cfg=release;defs=' + CHex8 + '$'), F);

    // ---- d: --build-config Debug on the Release-marked .dproj ----
    TDLProcess.Run(Exe, ['index', '--project', Dproj, '--db', Db, '--build-config', 'Debug'], '', CTimeoutMs);
    F:= Fp(Exe, Db);
    FRec.Add('d OnlyInDebug=1', Cnt(Exe, Db, 'OnlyInDebug') = 1);
    FRec.Add('d OnlyInRelease=0', Cnt(Exe, Db, 'OnlyInRelease') = 0);
    FRec.Add('d limb cfg=debug', Matches(F, ';cfg=debug;defs=' + CHex8 + '$'), F);
    FRec.Add('d same fingerprint as a', F = FpDebug);

    // ---- e: FOLDER db has no cfg limb ----
    var FDb: string:= TPath.Combine(Work, 'folder\folder.sqlite');
    TDLProcess.Run(Exe, ['index', TPath.Combine(Work, 'folder'), '--db', FDb], '', CTimeoutMs);
    var Ffp: string:= Fp(Exe, FDb);
    FRec.Add('e folder fingerprint has NO cfg limb', Matches(Ffp, '^v=[^;]+;schema=\d+;pp=1;plat=win32$'), Ffp);

    // ---- f: marker-less .dproj + delphilsp.json -> literal cfg=<json> ----
    TDLWorkDir.WriteAsciiCrlf(Dproj, NewDproj('Debug', False, 'MYFEATURE'));
    var Lsp: string:= TPath.Combine(Work, 'proj\App.delphilsp.json');
    TDLWorkDir.WriteAsciiCrlf(Lsp,
      '{"settings":{"project":"file:///x/App.dpr","dllname":"dcc64370.dll","dccOptions":"-$O- -DMYFEATURE;;FRAMEWORK_VCL -E.\\Win64\\Debug","projectFiles":[]}}');
    Log:= TDLProcess.Run(Exe, ['index', '--project', Dproj, '--db', Db], '', CTimeoutMs).Both;
    F:= Fp(Exe, Db);
    FRec.Add('f OnlyInDebug=1', Cnt(Exe, Db, 'OnlyInDebug') = 1);
    FRec.Add('f source=delphilsp', Matches(Log, 'source=delphilsp'), Log);
    FRec.Add('f literal cfg=<json> limb', Matches(F, ';cfg=<json>;defs=' + CHex8 + '$'), F);
    TFile.Delete(Lsp);

    // ---- g: same config name, different define set -> defs= changes, re-parse ----
    TDLWorkDir.WriteAsciiCrlf(Dproj, NewDproj('Debug', True, 'MYFEATURE'));
    TDLProcess.Run(Exe, ['index', '--project', Dproj, '--db', Db], '', CTimeoutMs);
    var FpA: string:= Fp(Exe, Db);
    TDLWorkDir.WriteAsciiCrlf(Dproj, NewDproj('Debug', True, 'MYFEATURE;EXTRADEF'));
    Log:= TDLProcess.Run(Exe, ['index', '--project', Dproj, '--db', Db], '', CTimeoutMs).Both;
    var FpB: string:= Fp(Exe, Db);
    FRec.Add('g defs digest changed', (FpA <> FpB) and Matches(FpB, ';cfg=debug;defs='), FpA + ' -> ' + FpB);
    FRec.Add('g re-parse announced', Matches(Log, 'Indexer changed since this DB was built'));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170gIndexActiveConfigTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170gIndexActiveConfigTest.T1ActiveConfigCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ActiveConfigCheck', ['a OnlyInDebug=1', 'a OnlyInRelease=0', 'a fingerprint cfg=debug limb', 'b summary line',
    'c announces fingerprint change', 'c OnlyInDebug=0', 'c OnlyInRelease=1', 'c limb cfg=release', 'd OnlyInDebug=1', 'd OnlyInRelease=0',
    'd limb cfg=debug', 'd same fingerprint as a', 'e folder fingerprint has NO cfg limb', 'f OnlyInDebug=1', 'f source=delphilsp',
    'f literal cfg=<json> limb', 'g defs digest changed', 'g re-parse announced']);
  TDUnitX.RegisterTestFixture(TDLT170gIndexActiveConfigTest);

end.
