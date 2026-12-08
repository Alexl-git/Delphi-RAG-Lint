unit DLT.T4fs1.DbselectAllLibrarySections;

/// <summary>Twin of run_dbselect_all_library_sections.ps1 (wave 152b DBS / O4): TDbSelect.Resolve returns EVERY library section of the platform, not only the first. A private manifest (DRAGLINT_MANIFEST) with one project section and TWO Win64 library sections (library-Win64 and libextra-Win64) plus a Win32-only one: query and resolve-dbs see both Win64 libraries in manifest order (P1, R1 x2, R2), controls without the second section / with the Win32-only section (C1 x2, C2 x2), and a manifest-driven LSP hover (no --db) answers from the first and from the second library (L0, L1).</summary>
/// <remarks>Same 11 checks as the runner (1:1). The runner was listed as realdb-blocked by a keyword match: its "library" DBs are scratch indexes of its own fixture units. Hermetic engine copy without drag-lint.json (DLT.T3s1.Common TT3.HermeticExe, the runner's Get-HermeticEngine); DRAGLINT_MANIFEST / DRAGLINT_CONTEXT_DEFAULTS are set for one spawned call only. The LSP session is scripted (TT4fRpc.Script, stdin from a file, no --db). Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_dbselect_all_library_sections.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1DbselectAllLibrarySectionsTest = class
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
    procedure T1DbselectCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Lib1 = 'unit LibOneUnit;'#10'interface'#10'procedure LibOneRoutine(AValue: Integer);'#10'implementation'#10'procedure LibOneRoutine(AValue: Integer);'#10'begin'#10'end;'#10'end.'#10;
  Lib2 = 'unit LibTwoUnit;'#10'interface'#10'procedure LibTwoOnlyRoutine(AValue: Integer);'#10'implementation'#10'procedure LibTwoOnlyRoutine(AValue: Integer);'#10'begin'#10'end;'#10'end.'#10;
  Lib3 = 'unit LibWin32Unit;'#10'interface'#10'procedure LibWin32OnlyRoutine(AValue: Integer);'#10'implementation'#10'procedure LibWin32OnlyRoutine(AValue: Integer);'#10'begin'#10'end;'#10'end.'#10;
  ProjSrc = 'unit ProjUnit;'#10'interface'#10'procedure DriveProject;'#10'implementation'#10'procedure DriveProject;'#10'begin'#10'end;'#10'end.'#10;
  LooseSrc = 'unit LooseUnit;'#10'interface'#10'procedure DriveLoose;'#10'implementation'#10'uses'#10'  LibOneUnit, LibTwoUnit;'#10'procedure DriveLoose;'#10'begin'#10 +
    '  LibOneRoutine(1);'#10'  LibTwoOnlyRoutine(2);'#10'end;'#10'end.'#10;
  ProjSec = '{"name":"Proj","include":["projsrc"]}';
  SecLibrary = '{"name":"Library","db":"library-{platform}.sqlite","source":"registry-libraries","platforms":["Win64"],"include":[]}';
  SecExtra = '{"name":"LibExtra","db":"libextra-{platform}.sqlite","source":"registry-libraries","platforms":["Win64"],"include":[]}';
  SecW32 = '{"name":"LibW32","db":"libw32-{platform}.sqlite","source":"registry-libraries","platforms":["Win32"],"include":[]}';
  HoverWaitMs = 60000;

/// <summary>A manifest text with the given section JSON texts.</summary>
function ManifestOf(const pSections: array of string): string;
begin
  Result:= '';
  for var S: string in pSections do
    Result:= Result + (if Result = '' then '' else ',') + S;
  Result:= '{"settings":{"defaultPlatform":"Win64"},"indexes":{"outDir":"OUT","exclude":[],"sections":[' + Result + ']}}';
end;

/// <summary>The runner's Run-Engine: the hermetic engine in the work dir with DRAGLINT_MANIFEST set for this call, stdout + stderr.</summary>
function RunEngine(const pWork, pManifest: string; const pArgs: array of string): string;
begin
  SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(pManifest));
  try
    Result:= TDLProcess.Run(TT3.HermeticExe, pArgs, pWork).Both;
  finally
    SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
  end;
end;

/// <summary>The LSP hover text at the call `pNeedle(` of LooseUnit.pas.</summary>
function HoverAt(const pWork, pManifest, pNoDefaults, pFile, pNeedle: string): string;
begin
  var Ln: Integer:= TT4s1.Line0(LooseSrc, pNeedle + '(');
  var Col: Integer:= TT4s1.LineAt(LooseSrc, Ln).IndexOf(pNeedle) + 3;  // dl:ok magic-literal@0048 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
  var Uri: string:= 'file:///' + pFile.Replace('\', '/');
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(LooseSrc) + '}}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(2, 'textDocument/hover', TT4fRpc.PosParams(Uri, Ln, Col))) + TT4fRpc.Frame(TT4fRpc.Msg(3, 'shutdown', '{}'));
  SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(pManifest));
  SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', PChar(pNoDefaults));
  var R: TT4fRpcResult;
  try
    R:= TT4fRpc.Script(TT3.HermeticExe, ['lsp', '--platform', 'Win64'], Stdin, pWork, True, HoverWaitMs);
  finally
    SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
    SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', nil);
  end;
  try
    Result:= '';
    var V: TJSONValue:= R.ResultOf(2);
    if V is TJSONObject then
      Result:= TT4s1.Str(TJSONObject(V).GetValue('contents'), 'value');
  finally
    R.Free;
  end;
end;

procedure TDLT4fs1DbselectAllLibrarySectionsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs1-dbs');
  try
    var W: string:= Fx.Work;
    Fx.Put('lib1src\LibOneUnit.pas', Lib1);
    Fx.Put('lib2src\LibTwoUnit.pas', Lib2);
    Fx.Put('lib3src\LibWin32Unit.pas', Lib3);
    Fx.Put('projsrc\ProjUnit.pas', ProjSrc);
    Fx.Put('loose\LooseUnit.pas', LooseSrc);
    TDirectory.CreateDirectory(Fx.P('OUT'));
    var ProjDb: string:= Fx.P('OUT\Proj.sqlite');
    var L1: string:= Fx.P('OUT\library-Win64.sqlite');
    var L2: string:= Fx.P('OUT\libextra-Win64.sqlite');
    var L3: string:= Fx.P('OUT\libw32-Win32.sqlite');
    TT4s1.Idx(Fx, Fx.P('projsrc'), ProjDb);
    TT4s1.Idx(Fx, Fx.P('lib1src'), L1);
    TT4s1.Idx(Fx, Fx.P('lib2src'), L2);
    TT4s1.Idx(Fx, Fx.P('lib3src'), L3);
    FRec.Add('built fixture indexes', TFile.Exists(ProjDb) and TFile.Exists(L1) and TFile.Exists(L2) and TFile.Exists(L3));
    var Both: string:= Fx.P('both.drag-lint.json');
    var One: string:= Fx.P('one.drag-lint.json');
    TFile.WriteAllText(Both, ManifestOf([ProjSec, SecLibrary, SecExtra, SecW32]), TEncoding.UTF8);
    TFile.WriteAllText(One, ManifestOf([ProjSec, SecLibrary]), TEncoding.UTF8);
    var Q1: string:= RunEngine(W, Both, ['query', '--name', 'LibOneRoutine', '--platform', 'Win64']);
    FRec.Add('P1 query finds the FIRST library section''s symbol (control)', TRegEx.IsMatch(Q1, 'LibOneUnit\.LibOneRoutine', [roIgnoreCase]), 'got: [' + Q1 + ']');
    var Rd: string:= RunEngine(W, Both, ['resolve-dbs', '--platform', 'Win64', '--json']);
    var List: TList<string>:= TList<string>.Create;
    try
      var JsonLine: string:= '';
      for var L: string in Rd.Replace(#13#10, #10).Split([#10]) do
        if L.TrimLeft.StartsWith('[') then
          JsonLine:= L;
      var J: TJSONValue:= TJSONObject.ParseJSONValue(JsonLine);
      try
        if J is TJSONArray then
          for var V: TJSONValue in TJSONArray(J) do
            List.Add(V.Value);
      finally
        J.Free;
      end;
      var I1: Integer:= -1;
      var I2: Integer:= -1;
      for var I: Integer:= 0 to List.Count - 1 do
      begin
        if (I1 < 0) and List[I].EndsWith('library-Win64.sqlite', True) then I1:= I;
        if (I2 < 0) and List[I].EndsWith('libextra-Win64.sqlite', True) then I2:= I;
      end;
      FRec.Add('R1 resolve-dbs lists libextra-Win64 after library-Win64', (I1 >= 0) and (I2 > I1), 'got: [' + string.Join(' | ', List.ToArray) + ']');
      FRec.Add('R1 resolve-dbs lists the project DB first', (List.Count > 0) and List[0].EndsWith('Proj.sqlite', True), 'got: [' + string.Join(' | ', List.ToArray) + ']');
    finally
      List.Free;
    end;
    var Q2: string:= RunEngine(W, Both, ['query', '--name', 'LibTwoOnlyRoutine', '--platform', 'Win64']);
    FRec.Add('R2 query finds the SECOND library section''s symbol', TRegEx.IsMatch(Q2, 'LibTwoUnit\.LibTwoOnlyRoutine', [roIgnoreCase]), 'got: [' + Q2 + ']');
    var C1q: string:= RunEngine(W, One, ['query', '--name', 'LibTwoOnlyRoutine', '--platform', 'Win64']);
    FRec.Add('C1 without the LibExtra section the symbol is absent', not TRegEx.IsMatch(C1q, 'LibTwoUnit\.LibTwoOnlyRoutine', [roIgnoreCase]), 'got: [' + C1q + ']');
    var C1r: string:= RunEngine(W, One, ['resolve-dbs', '--platform', 'Win64', '--json']);
    FRec.Add('C1 ... and resolve-dbs does not list libextra', not C1r.ToLower.Contains('libextra') and C1r.ToLower.Contains('library-win64'), 'got: [' + C1r + ']');
    var C2q: string:= RunEngine(W, Both, ['query', '--name', 'LibWin32OnlyRoutine', '--platform', 'Win64']);
    FRec.Add('C2 a Win32-only library section does not leak into Win64', not TRegEx.IsMatch(C2q, 'LibWin32Unit\.LibWin32OnlyRoutine', [roIgnoreCase]), 'got: [' + C2q + ']');
    FRec.Add('C2 ... and resolve-dbs Win64 does not list it', not Rd.ToLower.Contains('libw32'), 'got: [' + Rd + ']');
    var NoDef: string:= Fx.P('no-context-defaults.json');
    TFile.WriteAllText(NoDef, '{"libraries":{}}', TEncoding.UTF8);
    var H0: string:= HoverAt(W, Both, NoDef, Fx.P('loose\LooseUnit.pas'), 'LibOneRoutine');
    FRec.Add('L0 LSP hover answers from the first library (control)', TRegEx.IsMatch(H0, 'LibOneUnit\.LibOneRoutine', [roIgnoreCase]), 'got: [' + H0 + ']');
    var H1: string:= HoverAt(W, Both, NoDef, Fx.P('loose\LooseUnit.pas'), 'LibTwoOnlyRoutine');
    FRec.Add('L1 LSP hover answers from the second library', TRegEx.IsMatch(H1, 'LibTwoUnit\.LibTwoOnlyRoutine', [roIgnoreCase]), 'got: [' + H1 + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs1DbselectAllLibrarySectionsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1DbselectAllLibrarySectionsTest.T1DbselectCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DbselectCheck', ['built fixture indexes', 'P1 query finds the FIRST library section''s symbol (control)',
    'R1 resolve-dbs lists libextra-Win64 after library-Win64', 'R1 resolve-dbs lists the project DB first',
    'R2 query finds the SECOND library section''s symbol', 'C1 without the LibExtra section the symbol is absent',
    'C1 ... and resolve-dbs does not list libextra', 'C2 a Win32-only library section does not leak into Win64',
    'C2 ... and resolve-dbs Win64 does not list it', 'L0 LSP hover answers from the first library (control)',
    'L1 LSP hover answers from the second library']);
  TDUnitX.RegisterTestFixture(TDLT4fs1DbselectAllLibrarySectionsTest);

end.
