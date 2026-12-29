unit DLT.V170bb.LspPerFileDefines;

/// <summary>Twin of run_lsp_per_file_defines_guard.ps1: the LSP (and `lint`) preprocess EACH file with the define profile of ITS OWN project's active
/// build (LSP C10 / A7-L, Task 3). Fixture: proj\App.dproj (marker Config=Debug, Debug defines MYFEATURE) + a project index; proj\uUnit.pas is a
/// member, other\uLoose.pas is not; both hold garbage inside {$IFNDEF MYFEATURE}; alt\Other.dproj (marker Release, no defines) proves an
/// EXPLICIT --project wins. Cases (rule parser-error, the last publishDiagnostics per file): a/b `lsp --db` with parity to `lint --json --db`,
/// c the with-statement line, d the .dproj changing under a running server, e explicit --project, g a non-member file with an explicit project,
/// f `lsp --full-rules`.</summary>
/// <remarks>14 tests, 1:1 with the runner's Check lines (the runner's `c` label carries the line number of the fixture, 26). Live lsp sessions over
/// TS6Live (the fixture changes between messages, so a recorded stdin cannot drive them); the runner's hover barrier and its 60 s read are kept.
/// Category v170bb.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_per_file_defines_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v170bb')]
  TDLV170bbLspPerFileDefinesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspPerFileDefinesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.DateUtils,
  System.Diagnostics,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common;

const
  WITH_LINE = 26;
  ID_SETUP = 'SETUP project index built';
  ID_A1 = 'a uUnit.pas: 0 parser-error';
  ID_A2 = 'a parity with lint --json --db';
  ID_B1 = 'b uLoose.pas: >= 1 parser-error (POSITIVE CONTROL)';
  ID_B2 = 'b parity with lint --json --db';
  ID_C = 'c with-statement on line 26';
  ID_D1 = 'd1 marker -> Release, didSave: >= 1 parser-error';
  ID_D2 = 'd2 marker-less .dproj + delphilsp.json -DMYFEATURE, didSave: 0';
  ID_E1 = 'e lsp --project Other.dproj: uUnit.pas >= 1 parser-error';
  ID_E2 = 'e lint --project Other.dproj: uUnit.pas >= 1 parser-error';
  ID_E3 = 'e control: lint without --project: 0';
  ID_G = 'g lint uLoose.pas --project App.dproj (not a DB member): 0 parser-error';
  ID_F1 = 'f full-rules uUnit.pas: 0 parser-error';
  ID_F2 = 'f full-rules uLoose.pas: >= 1 parser-error';
  READ_MS = 60000;
  SLICE_MS = 500;
  INIT_ID = 1;
  LINT_MS = 180000;
  MARKER_LINE = '        <Config Condition="''$(Config)''==''''">%s</Config>'#13#10 +
    '        <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10;
  DELPHILSP_JSON = '{"settings":{"project":"file:///x/App.dpr","dllname":"dcc64370.dll","dccOptions":"-$O- -DMYFEATURE;;FRAMEWORK_VCL -E.\\Win64\\Debug","projectFiles":[]}}';

type
  /// <summary>What the runner's Push returns: NO-PUBLISH, or the parser-error lines of the last publish for the file.</summary>
  TPush = record
    Seen: Boolean;
    Lines: TArray<Integer>;
    /// <summary>The runner's `($a -join ',')`.</summary>
    /// <returns>The comma list.</returns>
    function Joined: string;
    /// <summary>The runner's `$a.Count -ge 1 -and $a -notcontains 'NO-PUBLISH'`.</summary>
    /// <returns>True when there was a publish with at least one parser-error.</returns>
    function AtLeastOne: Boolean;
  end;

  /// <summary>The state of one run: fixture paths, the live session, the project clock.</summary>
  TPfd = class
  strict private
    FWork: string;
    FDb: string;
    FTick: Integer;
    FLive: TS6Live;
    FNextId: Integer;
  public
    /// <summary>Remembers the scratch folder and DB.</summary>
    /// <param name="pWork">Scratch folder.</param>
    /// <param name="pDb">The project index.</param>
    constructor Create(const pWork, pDb: string);
    /// <summary>Stops a session left open.</summary>
    destructor Destroy; override;
    /// <summary>Writes a .dproj the way the runner's New-Dproj does and moves its mtime forward by one second per call.</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pMarker">Config marker text.</param>
    /// <param name="pWithMarkers">Write the Config / Platform markers.</param>
    /// <param name="pDefine">Define MYFEATURE in the debug configuration.</param>
    procedure NewDproj(const pPath, pMarker: string; pWithMarkers, pDefine: Boolean);
    /// <summary>The runner's Start-Lsp: spawns `lsp pArgs` and runs initialize / initialized.</summary>
    /// <param name="pArgs">Arguments after `lsp`.</param>
    procedure StartLsp(const pArgs: array of string);
    /// <summary>The runner's Stop-Lsp.</summary>
    procedure StopLsp;
    /// <summary>Waits up to READ_MS for the reply to pId, in slices, and gives up as soon as the child has exited (the shared session does not notice an exit by itself).</summary>
    /// <param name="pId">The request id.</param>
    procedure WaitReply(pId: Integer);
    /// <summary>The runner's Push: open or save a file, then a hover as a barrier.</summary>
    /// <param name="pFile">The file.</param>
    /// <param name="pMethod">textDocument/didOpen or didSave.</param>
    /// <returns>The parser-error lines last published for the file.</returns>
    function Push(const pFile, pMethod: string): TPush;
    /// <summary>The runner's Push-FullRules: Push, then read on until the file's publish lands.</summary>
    /// <param name="pFile">The file.</param>
    /// <param name="pMethod">textDocument/didOpen or didSave.</param>
    /// <returns>The parser-error lines.</returns>
    function PushFullRules(const pFile, pMethod: string): TPush;
    /// <summary>The runner's CliLines: parser-error start lines of `lint pFile --json --db`.</summary>
    /// <param name="pFile">The file.</param>
    /// <param name="pExtra">Extra arguments.</param>
    /// <returns>The lines.</returns>
    function CliLines(const pFile: string; const pExtra: array of string): TArray<Integer>;
    /// <summary>The runner's WithLines: with-statement start lines of `lint pFile --json --db`.</summary>
    /// <param name="pFile">The file.</param>
    /// <returns>The lines.</returns>
    function WithLines(const pFile: string): TArray<Integer>;
  end;

function IntsJoined(const pArr: TArray<Integer>): string;
begin
  Result:= '';
  for var I: Integer in pArr do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(I);
end;

function TPush.Joined: string;
begin
  Result:= if Seen then IntsJoined(Lines) else 'NO-PUBLISH';
end;

function TPush.AtLeastOne: Boolean;
begin
  Result:= Seen and (Length(Lines) >= 1);
end;

/// <summary>The runner's Uri: file:/// + the path with / separators.</summary>
function UriOf(const pPath: string): string;
begin
  Result:= TS4.Uri(pPath);
end;

/// <summary>The runner's New-Body: a unit with garbage inside {$IFNDEF MYFEATURE} and a with-statement on line WITH_LINE.</summary>
function NewBody(const pUnit: string): string;
begin
  Result:= string.Join(#13#10, ['unit ' + pUnit + ';', '', 'interface', '', 'function CurDir: string;', 'procedure Other(X: TObject);', '',
    'implementation', '', 'function CurDir: string;', 'begin', '{$IFNDEF MYFEATURE}', '  Result := := ) ;', '{$ENDIF}', '  Result := ''C:\'';',
    'end;', '', 'procedure Other(X: TObject);', 'begin', '  X.Free;', '  X := nil;', '', '', '', '', '  with X do Free;', 'end;', '', 'end.']) + #13#10;
end;

constructor TPfd.Create(const pWork, pDb: string);
begin
  inherited Create;
  FWork:= pWork;
  FDb:= pDb;
end;

destructor TPfd.Destroy;
begin
  FLive.Free;
  inherited Destroy;
end;

procedure TPfd.NewDproj(const pPath, pMarker: string; pWithMarkers, pDefine: Boolean);
begin
  var Mk: string:= if pWithMarkers then Format(MARKER_LINE, [pMarker]) else '';
  var Def: string:= if pDefine then 'MYFEATURE;$(DCC_Define)' else '$(DCC_Define)';
  var T: string:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '    <PropertyGroup>'#13#10 +
    '        <ProjectGuid>{11111111-2222-3333-4444-555555555555}</ProjectGuid>'#13#10 + Mk +
    '        <MainSource>App.dpr</MainSource>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#13#10 +
    '        <CfgParent>Base</CfgParent>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">'#13#10 +
    '        <CfgParent>Base</CfgParent>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#13#10 +
    '        <DCC_Define>' + Def + '</DCC_Define>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Cfg_2)''!=''''">'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <ItemGroup>'#13#10 +
    '        <DCCReference Include="uUnit.pas"/>'#13#10 +
    '    </ItemGroup>'#13#10 +
    '</Project>'#13#10;
  TFile.WriteAllText(pPath, T, TEncoding.ASCII);
  Inc(FTick);
  TFile.SetLastWriteTime(pPath, IncSecond(Now, FTick));
end;

procedure TPfd.StartLsp(const pArgs: array of string);
begin
  var A: TArray<string>:= ['lsp'];
  for var S: string in pArgs do
    A:= A + [S];
  FLive.Free;
  FLive:= TS6Live.Create(TS2.Exe, A, FWork);
  FNextId:= INIT_ID;
  FLive.Send(TT4fRpc.Msg(FNextId, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}'));
  WaitReply(FNextId);
  FLive.Send(TT4fRpc.Msg(0, 'initialized', '{}'));
end;

procedure TPfd.WaitReply(pId: Integer);
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  var Idx: Integer:= FLive.WaitId(pId, SLICE_MS);
  while (Idx < 0) and (Sw.ElapsedMilliseconds < READ_MS) and not FLive.WaitExit(0) do
    Idx:= FLive.WaitId(pId, SLICE_MS);
end;

procedure TPfd.StopLsp;
begin
  if FLive <> nil then
    FLive.Shutdown;
  FreeAndNil(FLive);
end;

/// <summary>The parser-error start lines (1-based) of one publishDiagnostics params object.</summary>
/// <param name="pParams">The params or nil.</param>
/// <returns>The lines.</returns>
function ParserLines(pParams: TJSONObject): TArray<Integer>;
begin
  Result:= nil;
  if pParams = nil then
    Exit;
  var D: TJSONArray:= pParams.GetValue('diagnostics') as TJSONArray;
  if D = nil then
    Exit;
  for var E: TJSONValue in D do
    if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('code', '') = 'parser-error') then
      Result:= Result + [TJSONObject(E).GetValue<Integer>('range.start.line', 0) + 1];
end;

function TPfd.Push(const pFile, pMethod: string): TPush;
begin
  var Uri: string:= UriOf(pFile);
  var Text: string:= TFile.ReadAllText(pFile, TEncoding.ASCII);
  var Before: Integer:= FLive.PubCount(Uri);
  if pMethod = 'textDocument/didOpen' then
    FLive.Send(TT4fRpc.Msg(0, pMethod, '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(Text) + '}}'))
  else
    FLive.Send(TT4fRpc.Msg(0, pMethod, '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '},"text":' + TT4fRpc.JStr(Text) + '}'));
  Inc(FNextId);
  FLive.Send(TT4fRpc.Msg(FNextId, 'textDocument/hover', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '},"position":{"line":0,"character":1}}'));
  WaitReply(FNextId);
  Result.Seen:= FLive.PubCount(Uri) > Before;
  Result.Lines:= if Result.Seen then ParserLines(FLive.LastPub(Uri)) else nil;
end;

function TPfd.PushFullRules(const pFile, pMethod: string): TPush;
begin
  var Uri: string:= UriOf(pFile);
  var Before: Integer:= FLive.PubCount(Uri);
  Result:= Push(pFile, pMethod);
  if Result.Seen or FLive.WaitExit(0) then  // a child that already exited publishes nothing more
    Exit;
  var P: TJSONObject:= nil;
  var Sw: TStopwatch:= TStopwatch.StartNew;
  while (P = nil) and (Sw.ElapsedMilliseconds < READ_MS) and not FLive.WaitExit(0) do
    P:= FLive.WaitPub(Uri, Before, SLICE_MS);
  Result.Seen:= P <> nil;
  Result.Lines:= ParserLines(P);
end;

function TPfd.CliLines(const pFile: string; const pExtra: array of string): TArray<Integer>;
begin
  Result:= nil;
  var A: TArray<string>:= ['lint', pFile, '--json', '--db', TT4fDb.Guard(FDb)];
  for var S: string in pExtra do
    A:= A + [S];
  var R: TDLProcResult:= TDLProcess.Run(TS2.Exe, A, FWork, LINT_MS);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
        if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('rule', '') = 'parser-error') then
          Result:= Result + [TJSONObject(E).GetValue<Integer>('start_line', 0)];
  finally
    J.Free;
  end;
end;

function TPfd.WithLines(const pFile: string): TArray<Integer>;
begin
  Result:= nil;
  var R: TDLProcResult:= TDLProcess.Run(TS2.Exe, ['lint', pFile, '--json', '--db', TT4fDb.Guard(FDb)], FWork, LINT_MS);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
        if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('rule', '') = 'with-statement') then
          Result:= Result + [TJSONObject(E).GetValue<Integer>('start_line', 0)];
  finally
    J.Free;
  end;
end;

/// <summary>True when pArr holds pLine.</summary>
function HasLine(const pArr: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var I: Integer in pArr do
    if I = pLine then
      Exit(True);
end;

procedure TDLV170bbLspPerFileDefinesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v170bbpfd');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('drag-lint-lint.json', '{ "enabled": ["with-statement"] }'); { OFF by default since 2.12 }
    var Proj: string:= Fx.P('proj');
    TDirectory.CreateDirectory(TPath.Combine(Proj, '_D-RAG'));
    TDirectory.CreateDirectory(Fx.P('other'));
    TDirectory.CreateDirectory(Fx.P('alt'));
    var Dproj: string:= TPath.Combine(Proj, 'App.dproj');
    var Unit1: string:= TPath.Combine(Proj, 'uUnit.pas');
    var Loose: string:= Fx.P('other\uLoose.pas');
    var Other: string:= Fx.P('alt\Other.dproj');
    var Db: string:= TPath.Combine(Proj, '_D-RAG\App.sqlite');
    var Pf: TPfd:= TPfd.Create(Fx.Work, Db);
    try
      Pf.NewDproj(Dproj, 'Debug', True, True);
      Pf.NewDproj(Other, 'Release', True, False);
      TFile.WriteAllText(TPath.Combine(Proj, 'App.dpr'), 'program App;'#13#10'uses uUnit in ''uUnit.pas'';'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
      TFile.WriteAllText(Unit1, NewBody('uUnit'), TEncoding.ASCII);
      TFile.WriteAllText(Loose, NewBody('uLoose'), TEncoding.ASCII);
      var Idx: TDLProcResult:= TDLProcess.Run(TS2.Exe, ['index', '--project', Dproj, '--db', TT4fDb.Guard(Db)], Fx.Work, LINT_MS);
      var M: TMatch:= TRegEx.Match(Idx.Both, 'Files:\s*(\d+)');
      FRec.Add(ID_SETUP, M.Success and (StrToIntDef(M.Groups[1].Value, 0) >= 2), Idx.Both);
      // a/b/c/d: one session, no --project
      Pf.StartLsp(['--db', Db]);
      try
        var A: TPush:= Pf.Push(Unit1, 'textDocument/didOpen');
        var CliA: TArray<Integer>:= Pf.CliLines(Unit1, []);
        FRec.Add(ID_A1, A.Joined = '', 'lsp=[' + A.Joined + ']');
        FRec.Add(ID_A2, A.Joined = IntsJoined(CliA), 'cli=[' + IntsJoined(CliA) + ']');
        var B: TPush:= Pf.Push(Loose, 'textDocument/didOpen');
        var CliB: TArray<Integer>:= Pf.CliLines(Loose, []);
        FRec.Add(ID_B1, B.AtLeastOne, 'lsp=[' + B.Joined + ']');
        FRec.Add(ID_B2, B.Joined = IntsJoined(CliB), 'cli=[' + IntsJoined(CliB) + ']');
        var W: TArray<Integer>:= Pf.WithLines(Unit1);
        FRec.Add(ID_C, HasLine(W, WITH_LINE), 'lint=[' + IntsJoined(W) + ']');
        // d: the .dproj changes under a running server
        Pf.NewDproj(Dproj, 'Release', True, True);
        var D1: TPush:= Pf.Push(Unit1, 'textDocument/didSave');
        FRec.Add(ID_D1, D1.AtLeastOne, 'lsp=[' + D1.Joined + ']');
        Pf.NewDproj(Dproj, 'Release', False, True);
        TFile.WriteAllText(TPath.Combine(Proj, 'App.delphilsp.json'), DELPHILSP_JSON, TEncoding.ASCII);
        var D2: TPush:= Pf.Push(Unit1, 'textDocument/didSave');
        FRec.Add(ID_D2, D2.Joined = '', 'lsp=[' + D2.Joined + ']');
      finally
        Pf.StopLsp;
      end;
      // restore the fixture
      TFile.Delete(TPath.Combine(Proj, 'App.delphilsp.json'));
      Pf.NewDproj(Dproj, 'Debug', True, True);
      // e: explicit --project wins
      Pf.StartLsp(['--db', Db, '--project', Other]);
      try
        var E1: TPush:= Pf.Push(Unit1, 'textDocument/didOpen');
        FRec.Add(ID_E1, E1.AtLeastOne, 'lsp=[' + E1.Joined + ']');
      finally
        Pf.StopLsp;
      end;
      var E2: TArray<Integer>:= Pf.CliLines(Unit1, ['--project', Other]);
      FRec.Add(ID_E2, Length(E2) >= 1, 'cli=[' + IntsJoined(E2) + ']');
      var E3: TArray<Integer>:= Pf.CliLines(Unit1, []);
      FRec.Add(ID_E3, Length(E3) = 0, 'cli=[' + IntsJoined(E3) + ']');
      // g: one profile per explicit --project
      var G1: TArray<Integer>:= Pf.CliLines(Loose, ['--project', Dproj]);
      FRec.Add(ID_G, Length(G1) = 0, 'cli=[' + IntsJoined(G1) + ']');
      // f: --full-rules
      Pf.StartLsp(['--db', Db, '--full-rules']);
      try
        var F1: TPush:= Pf.PushFullRules(Unit1, 'textDocument/didOpen');
        FRec.Add(ID_F1, F1.Joined = '', 'lsp=[' + F1.Joined + ']');
        var F2: TPush:= Pf.PushFullRules(Loose, 'textDocument/didOpen');
        FRec.Add(ID_F2, F2.AtLeastOne, 'lsp=[' + F2.Joined + ']');
      finally
        Pf.StopLsp;
      end;
    finally
      Pf.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLV170bbLspPerFileDefinesTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLV170bbLspPerFileDefinesTest.T1LspPerFileDefinesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspPerFileDefinesCheck', [ID_SETUP, ID_A1, ID_A2, ID_B1, ID_B2, ID_C, ID_D1, ID_D2, ID_E1, ID_E2, ID_E3, ID_G, ID_F1, ID_F2]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLV170bbLspPerFileDefinesTest);

end.
