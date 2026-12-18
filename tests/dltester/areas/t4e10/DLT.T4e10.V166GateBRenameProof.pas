unit DLT.T4e10.V166GateBRenameProof;

/// <summary>Twin of run_v166_GATE_B_rename_proof.ps1: lane GATE-B (1.66), the three rename paths on GATE-A's proved build -- `rename --apply` (p1 refused on a sibling project, p2 positive control), the `lint --fix` naming rename (n1 refused, n2 positive control), the multi-project rename (m1: a unit compiled only by B is rewritten and counted in the proof) and the LSP `textDocument/rename` with renameCompileGate (l1 stale index refused by the mirror build, l2 control without the option, l3 positive control, l4 not-compiled refusal).</summary>
/// <remarks>Native twin (1.70 TESTCONVCE): each check of the runner is one test (id = the runner's check name, 21 checks); the engine is an engine COPY with its own drag-lint.json manifest under the scratch folder (never a real DB); every msbuild-spawning engine call holds one TT4eDcc.Slot (machine-wide dcc gate); the LSP session is one spawned `lsp` child with DRAGLINT_RENAME_TEST_UNGATED=1 (the runner's library seam, set in this process for the call). rsvars.bat missing -> the runner's SKIP (every check records SKIP). A check after a step that threw is red with "not reached". Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_GATE_B_rename_proof.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V166GateBRenameProofTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10GateBCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T4e.Dcc,
  DLT.T4e10.Common,
  DLT.T4f.Common,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  CK: array[0..20] of string = (
    'p1 --project C (never compiles the renamed units): exit 1, REFUSED not-compiled', 'p1 rolled back: every source byte-identical',
    'p2 POSITIVE CONTROL --project A: exit 0, renamed', 'p2 the proof line names the 2 rewritten files',
    'p2 no proof directive left in a written file', 'n1 NamingFix --project C: exit 1, not-compiled', 'n1 uA byte-identical',
    'n2 POSITIVE CONTROL NamingFix --project A: exit 0, my_count renamed, proof line',
    'm1 multi-project: exit 0, uB (compiled only by B) renamed', 'm1 the proof counts uB from B''s after-build: 3 files',
    'l1 LSP + renameCompileGate, stale index: error -32803 naming the compile gate',
    'l1 the error names the file the build failed in (tree path, not the mirror)', 'l1 no source changed', 'l1 the mirror is deleted',
    'l2 CONTROL: without the option the same rename replies a WorkspaceEdit',
    'l3 POSITIVE CONTROL: option on, valid rename: a WorkspaceEdit for uShared and uA', 'l3 the server says the gate proved it (stderr)',
    'l3 no source changed (the client applies the edit)', 'l3 the mirror is deleted',
    'l4 client project C never compiles the renamed units: -32803 naming not-compiled', 'l4 no source changed');
  PROOF_RX = 'compile gate: proof: build 2 compiled every rewritten source file \((\d+)\)';
  GUID_A = 'A1A1A1A1-0000-4000-8000-0000000000A1';
  GUID_B = 'B2B2B2B2-0000-4000-8000-0000000000B2';
  GUID_C = 'C3C3C3C3-0000-4000-8000-0000000000C3';
  LSP_ERR_GATE = -32803;
  LSP_ID = 11;
  LSP_TIMEOUT_MS = 900000;
  PROOF_FILES_RENAME = '2';
  PROOF_FILES_MULTI = '3';
  SHARED_TEXT: array[0..17] of string = ('unit uShared;', '', 'interface', '', 'type', '  TShared = class', '  public',
    '    function Compute: Integer;', '  end;', '', 'implementation', '', 'function TShared.Compute: Integer;', 'begin',
    '  Result:= 42;', 'end;', '', 'end.');

type
  /// <summary>One rename-over-LSP reply: the error object or the result, plus the raw text for the check detail.</summary>
  TLspReply = record
    Err: TJSONObject;
    Res: TJSONValue;
    Raw: string;
    Stderr: string;
  end;

var
  GWork: string;
  GExe: string;
  GLib: string;
  GTemplate: string;
  GLast: Integer;

function JoinLines(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + #13#10;
end;

procedure WriteAscii(const pPath: string; const pLines: array of string);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TFile.WriteAllText(pPath, JoinLines(pLines), TEncoding.ASCII);
end;

function Txt(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath);
end;

function Run(const pArgs: array of string): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(GExe, pArgs, GWork, LSP_TIMEOUT_MS);
  GLast:= R.ExitCode;
  Result:= R.Both;
end;

/// <summary>Run of an engine call that spawns msbuild: holds one machine-wide dcc slot for the call.</summary>
function RunBuild(const pArgs: array of string): string;
begin
  var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- REVIEWED 2026-12-18 TESTCONVCE: the reference IS the held gate slot; dropping it releases the slot
  Result:= Run(pArgs);
  Held:= nil;
end;

/// <summary>Writes P.dproj and P.dpr in pDir: uShared from pSharedRel (relative to pDir) + uP + the extra units.</summary>
procedure WriteProject(const pDir, pP, pGuid, pSharedRel: string; const pExtra: array of string);
begin
  var X: string:= GTemplate.Replace('PrecRen', pP).Replace('{6A1F3C52-91B7-4D3E-8E20-5C7A2B9D1E44}', '{' + pGuid + '}');
  X:= TRegEx.Replace(X, '(?m)^\s*<DCCReference Include="RnTypes\.pas"/>\r?\n', '');
  X:= TRegEx.Replace(X, '(?m)^\s*<DCCReference Include="RnUse\.pas"/>\r?\n', '');
  var Refs: string:= '<DCCReference Include="' + pSharedRel + '"/>'#13#10'        <DCCReference Include="u' + pP + '.pas"/>'#13#10'        ';
  for var E: string in pExtra do
    Refs:= Refs + '<DCCReference Include="' + E + '.pas"/>'#13#10'        ';
  X:= X.Replace('<DelphiCompile ', Refs + '<DelphiCompile ');
  TFile.WriteAllText(TPath.Combine(pDir, pP + '.dproj'), X, TEncoding.ASCII);
  var UseLines: TArray<string>:= ['  uShared in ''' + pSharedRel + ''','];
  for var E: string in pExtra do
    UseLines:= UseLines + ['  ' + E + ' in ''' + E + '.pas'','];
  UseLines:= UseLines + ['  u' + pP + ' in ''u' + pP + '.pas'';'];
  var Prog: TArray<string>:= ['program ' + pP + ';', '', '{$APPTYPE CONSOLE}', '', 'uses'] + UseLines + ['', 'begin', '  Writeln(u' + pP + '.Get);', 'end.'];
  WriteAscii(TPath.Combine(pDir, pP + '.dpr'), Prog);
end;

function UnitUser(const pName: string; const pBody: array of string): TArray<string>;
begin
  Result:= ['unit ' + pName + ';', '', 'interface', '', 'function Get: Integer;', '', 'implementation', '', 'uses', '  uShared;', '',
    'function Get: Integer;', 'var', '  S: TShared;', '  my_count: Integer;', 'begin', '  my_count:= 1;', '  Inc(my_count);',
    '  S:= TShared.Create;'];
  for var B: string in pBody do
    Result:= Result + [B];
  Result:= Result + ['  S.Free;', 'end;', '', 'end.'];
end;

procedure WriteManifest(const pRoot: string; const pNames: array of string);
begin
  var J: string:= pRoot.Replace('\', '\\');
  var Secs: string:= '';
  for var N: string in pNames do
    Secs:= Secs + (if Secs = '' then '' else ','#13#10) + '  { "name": "' + N + '", "include": ["' + J + '\\' + N + '\\' + N + '.dproj"], "db": "'
      + J + '\\' + N + '.sqlite" }';
  WriteAscii(TPath.Combine(TPath.GetDirectoryName(GExe), 'drag-lint.json'), ['{ "indexes": { "sections": [', Secs, ']}}']);
end;

/// <summary>A fresh lab: A (indexed) and C (own uShared copy, never indexed); B only with pWithB.</summary>
function NewLab(const pName: string; pWithB: Boolean): string;
begin
  Result:= TPath.Combine(GWork, pName);
  var UA: TArray<string>:= UnitUser('uA', ['  Result:= S.Compute + my_count;']);
  WriteAscii(TPath.Combine(Result, 'shared\uShared.pas'), SHARED_TEXT);
  WriteAscii(TPath.Combine(Result, 'A\uA.pas'), UA);
  WriteProject(TPath.Combine(Result, 'A'), 'A', GUID_A, '..\shared\uShared.pas', []);
  WriteAscii(TPath.Combine(Result, 'C\uShared.pas'), SHARED_TEXT);
  WriteAscii(TPath.Combine(Result, 'C\uC.pas'), UnitUser('uC', ['  Result:= S.Compute + my_count;']));
  WriteProject(TPath.Combine(Result, 'C'), 'C', GUID_C, 'uShared.pas', []);
  if pWithB then
  begin
    WriteAscii(TPath.Combine(Result, 'B\uB.pas'), UnitUser('uB', ['  Result:= S.Compute;']));
    WriteProject(TPath.Combine(Result, 'B'), 'B', GUID_B, '..\shared\uShared.pas', []);
    WriteManifest(Result, ['A', 'B']);
    Run(['index', '--project', TPath.Combine(Result, 'B\B.dproj'), '--db', TPath.Combine(Result, 'B.sqlite'), '--library-db', 'none']);
  end
  else
    WriteAscii(TPath.Combine(TPath.GetDirectoryName(GExe), 'drag-lint.json'), ['{ "indexes": { "sections": [] } }']);
  Run(['index', '--project', TPath.Combine(Result, 'A\A.dproj'), '--db', TPath.Combine(Result, 'A.sqlite'), '--library-db', 'none']);
end;

function Sources(const pRoot: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pRoot, '*', TSearchOption.soAllDirectories);
  TArray.Sort<string>(Files);
  Result:= '';
  for var F: string in Files do
    if SameText(TPath.GetExtension(F), '.pas') or SameText(TPath.GetExtension(F), '.dpr') then
      Result:= Result + F + '|' + Txt(F);
end;

function RenameApply(const pRoot, pProject: string): string;
begin
  Result:= RunBuild(['rename', '--kind', 'symbol', '--name', 'uShared.TShared.Compute', '--to', 'Tally', '--db', TPath.Combine(pRoot, 'A.sqlite'),
    '--library-db', GLib, '--project', pProject, '--build-timeout', '600', '--apply', '--no-backup', '--rsvars', T4E_RSVARS]);
end;

function NamingFix(const pRoot, pProject: string): string;
begin
  Result:= RunBuild(['lint', '--in', TPath.Combine(pRoot, 'A\uA.pas'), '--db', TPath.Combine(pRoot, 'A.sqlite'), '--library-db', GLib,
    '--enable', 'local-var-casing', '--fix', '--fix-rule', 'local-var-casing', '--apply', '--no-backup', '--rsvars', T4E_RSVARS,
    '--project', pProject, '--build-timeout', '600']);
end;

function ProofFiles(const pOut: string): string;
begin
  var M: TMatch:= TRegEx.Match(pOut, PROOF_RX);
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

function MirrorCount: Integer;
begin
  var Tmp: string:= GetEnvironmentVariable('TEMP');  // dl-hyg:ok read only: counts the product mirror dirs under the run private TEMP, writes nothing
  Result:= 0;
  if TDirectory.Exists(Tmp) then
    Result:= Length(TDirectory.GetDirectories(Tmp, 'drag-lint-lsp-rename-*'));
end;

function DeclPos(const pRoot: string; out pLine, pCol: Integer): Boolean;
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(pRoot, 'shared\uShared.pas'));
  pLine:= -1;
  pCol:= -1;
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], '^\s*function Compute') then
    begin
      pLine:= I;
      pCol:= Lines[I].IndexOf('Compute');
      Exit(True);
    end;
  Result:= False;
end;

/// <summary>One LSP session over A's index with one textDocument/rename request; the reply's error or result. The caller frees nothing (the JSON is cloned into the record's owner list).</summary>
function LspRename(const pRoot, pOptsJson, pFile: string; pLine, pCol: Integer; pOwn: TObjectList<TJSONValue>): TLspReply;
begin
  Result.Err:= nil;
  Result.Res:= nil;
  var Uri: string:= TT4fRpc.FileUri(pFile);
  var Init: string:= '{"processId":null,"rootUri":null,"capabilities":{}' + (if pOptsJson = '' then '' else ',"initializationOptions":' + pOptsJson) + '}';
  var SIn: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', Init)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}'))
    + TT4fRpc.Frame(TT4fRpc.Msg(LSP_ID, 'textDocument/rename', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '},"position":{"line":' + IntToStr(pLine)
      + ',"character":' + IntToStr(pCol) + '},"newName":"Tally"}'))
    + TT4fRpc.Frame(TT4fRpc.Msg(2, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- REVIEWED 2026-12-18 TESTCONVCE: the reference IS the held gate slot (the mirror build spawns msbuild); dropping it releases the slot
  var Sess: TT4fRpcResult;
  try
    Sess:= TT4fRpc.Script(GExe, ['lsp', '--db', TPath.Combine(pRoot, 'A.sqlite')], SIn, pRoot, True, LSP_TIMEOUT_MS);
  finally
    Held:= nil;
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
  end;
  try
    Result.Stderr:= Sess.Proc.StdErr;
    Result.Raw:= '--stderr--'#10 + Sess.Proc.StdErr;
    var E: TJSONObject:= Sess.ErrorOf(LSP_ID);
    if E <> nil then
    begin
      Result.Err:= TJSONObject(E.Clone);
      pOwn.Add(Result.Err);
      Result.Raw:= E.ToJSON + #10 + Result.Raw;
    end
    else
    begin
      var V: TJSONValue:= Sess.ResultOf(LSP_ID);
      if V <> nil then
      begin
        Result.Res:= V.Clone as TJSONValue;
        pOwn.Add(Result.Res);
        Result.Raw:= V.ToJSON + #10 + Result.Raw;
      end;
    end;
  finally
    Sess.Free;
  end;
end;

function ErrCode(pErr: TJSONObject): Integer;
begin
  Result:= (if pErr = nil then 0 else pErr.GetValue<Integer>('code', 0));
end;

function ErrMsg(pErr: TJSONObject): string;
begin
  Result:= (if pErr = nil then '' else pErr.GetValue<string>('message', ''));
end;

function ChangeUris(pRes: TJSONValue): TArray<string>;
begin
  Result:= [];
  var Ch: TJSONValue:= (if pRes is TJSONObject then TJSONObject(pRes).GetValue('changes') else nil);
  if Ch is TJSONObject then
    for var P: TJSONPair in TJSONObject(Ch) do
      Result:= Result + [P.JsonString.Value];
end;

function CountMatching(const pUris: TArray<string>; const pRx: string): Integer;
begin
  Result:= 0;
  for var U: string in pUris do
    if TRegEx.IsMatch(U, pRx) then
      Inc(Result);
end;

procedure SetupEngine;
begin
  var EngDir: string:= TPath.Combine(GWork, 'eng');
  TDirectory.CreateDirectory(EngDir);
  GExe:= TPath.Combine(EngDir, 'drag-lint.exe');
  TFile.Copy(TDLPaths.EngineExe, GExe, True);
  var Src: string:= TPath.GetDirectoryName(TDLPaths.EngineExe);
  for var F: string in ['tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll', 'sqlite3.dll', 'casts.castlib'] do
    if TFile.Exists(TPath.Combine(Src, F)) then
      TFile.Copy(TPath.Combine(Src, F), TPath.Combine(EngDir, F), True);
  TDirectory.Copy(TDLPaths.Repo('rules'), TPath.Combine(EngDir, 'rules'));
  var LibDir: string:= TPath.Combine(GWork, 'libsrc');
  TDirectory.CreateDirectory(LibDir);
  TFile.Copy(TDLPaths.Repo('tests\fixtures\refactor\rename\libstub\LibStub.pas'), TPath.Combine(LibDir, 'LibStub.pas'), True);
  GLib:= TPath.Combine(GWork, 'lib.sqlite');
  Run(['index', LibDir, '--db', GLib, '--library-db', 'none']);
  GTemplate:= Txt(TDLPaths.Repo('tests\fixtures\refactor\rename\PrecRen.dproj'));
end;

procedure Scenario(pRec: TC4Rec; pOwn: TObjectList<TJSONValue>);
begin
  SetupEngine;
  // p1
  var P: string:= NewLab('p1', False);
  var H: string:= Sources(P);
  var O: string:= RenameApply(P, TPath.Combine(P, 'C\C.dproj'));
  pRec.Add(CK[0], (GLast = 1) and O.Contains('not-compiled'), O);
  pRec.Add(CK[1], Sources(P) = H);
  // p2
  P:= NewLab('p2', False);
  O:= RenameApply(P, TPath.Combine(P, 'A\A.dproj'));
  pRec.Add(CK[2], (GLast = 0) and TRegEx.IsMatch(Txt(TPath.Combine(P, 'shared\uShared.pas')), 'function Tally') and TRegEx.IsMatch(Txt(TPath.Combine(P, 'A\uA.pas')), 'S\.Tally'), O);
  pRec.Add(CK[3], ProofFiles(O) = PROOF_FILES_RENAME, O);
  pRec.Add(CK[4], not Sources(P).Contains('dlgp-'));
  // n1
  P:= NewLab('n1', False);
  H:= Sources(P);
  O:= NamingFix(P, TPath.Combine(P, 'C\C.dproj'));
  pRec.Add(CK[5], (GLast = 1) and O.Contains('not-compiled'), O);
  pRec.Add(CK[6], Sources(P) = H);
  // n2
  P:= NewLab('n2', False);
  O:= NamingFix(P, TPath.Combine(P, 'A\A.dproj'));
  pRec.Add(CK[7], (GLast = 0) and not Txt(TPath.Combine(P, 'A\uA.pas')).Contains('my_count') and TRegEx.IsMatch(O, PROOF_RX), O);
  // m1
  P:= NewLab('m1', True);
  O:= RenameApply(P, TPath.Combine(P, 'A\A.dproj'));
  pRec.Add(CK[8], (GLast = 0) and TRegEx.IsMatch(Txt(TPath.Combine(P, 'B\uB.pas')), 'S\.Tally'), O);
  pRec.Add(CK[9], ProofFiles(O) = PROOF_FILES_MULTI, O);
  // l1: a stale index -- uLate joins A after indexing and calls Compute; the static proof cannot see it
  P:= NewLab('l1', False);
  WriteAscii(TPath.Combine(P, 'A\uLate.pas'), ['unit uLate;', '', 'interface', '', 'function Late: Integer;', '', 'implementation', '', 'uses', '  uShared;', '',
    'function Late: Integer;', 'var', '  S: TShared;', 'begin', '  S:= TShared.Create;', '  Result:= S.Compute;', '  S.Free;', 'end;', '', 'end.']);
  WriteProject(TPath.Combine(P, 'A'), 'A', GUID_A, '..\shared\uShared.pas', ['uLate']);
  H:= Sources(P);
  var Mc: Integer:= MirrorCount;
  var Ln, Col: Integer;
  DeclPos(P, Ln, Col);
  var Shared: string:= TPath.Combine(P, 'shared\uShared.pas');
  var R: TLspReply:= LspRename(P, '{"project":' + TT4fRpc.JStr(TPath.Combine(P, 'A\A.dproj')) + ',"renameCompileGate":true}', Shared, Ln, Col, pOwn);
  pRec.Add(CK[10], (R.Err <> nil) and (ErrCode(R.Err) = LSP_ERR_GATE) and ErrMsg(R.Err).Contains('compile gate') and ErrMsg(R.Err).Contains('compile-error'), R.Raw);
  pRec.Add(CK[11], (R.Err <> nil) and ErrMsg(R.Err).Contains('uLate') and not ErrMsg(R.Err).Contains('\mirror\'), R.Raw);
  pRec.Add(CK[12], Sources(P) = H);
  pRec.Add(CK[13], MirrorCount <= Mc);
  R:= LspRename(P, '{"project":' + TT4fRpc.JStr(TPath.Combine(P, 'A\A.dproj')) + '}', Shared, Ln, Col, pOwn);
  pRec.Add(CK[14], (R.Err = nil) and (R.Res <> nil) and (Length(ChangeUris(R.Res)) > 0), R.Raw);
  // l3
  P:= NewLab('l3', False);
  H:= Sources(P);
  Mc:= MirrorCount;
  DeclPos(P, Ln, Col);
  Shared:= TPath.Combine(P, 'shared\uShared.pas');
  R:= LspRename(P, '{"project":' + TT4fRpc.JStr(TPath.Combine(P, 'A\A.dproj')) + ',"renameCompileGate":true}', Shared, Ln, Col, pOwn);
  var Uris: TArray<string>:= ChangeUris(R.Res);
  pRec.Add(CK[15], (R.Err = nil) and (CountMatching(Uris, 'uShared\.pas') = 1) and (CountMatching(Uris, 'uA\.pas') = 1), R.Raw);
  pRec.Add(CK[16], R.Raw.Contains('rename compile gate: proved'), R.Raw);
  pRec.Add(CK[17], Sources(P) = H);
  pRec.Add(CK[18], MirrorCount <= Mc);
  // l4
  P:= NewLab('l4', False);
  H:= Sources(P);
  DeclPos(P, Ln, Col);
  Shared:= TPath.Combine(P, 'shared\uShared.pas');
  R:= LspRename(P, '{"project":' + TT4fRpc.JStr(TPath.Combine(P, 'C\C.dproj')) + ',"renameCompileGate":true}', Shared, Ln, Col, pOwn);
  pRec.Add(CK[19], (R.Err <> nil) and (ErrCode(R.Err) = LSP_ERR_GATE) and ErrMsg(R.Err).Contains('not-compiled'), R.Raw);
  pRec.Add(CK[20], Sources(P) = H);
end;

procedure TDLT4e10V166GateBRenameProofTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Ids: TArray<string>:= [];
  for var S: string in CK do
    Ids:= Ids + [S];
  if not TT4eDcc.Available then
  begin
    for var Id: string in Ids do
      FRec.Add(Id, True, 'SKIP: no rsvars');
    Exit;
  end;
  GWork:= TDLWorkDir.New('t4e10gateb');
  var Own: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  try
    try
      Scenario(FRec, Own);
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Own.Free;
    TDLWorkDir.Drop(GWork);
  end;
end;

procedure TDLT4e10V166GateBRenameProofTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V166GateBRenameProofTest.TT4e10GateBCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10GateBCheck', CK);
  TDUnitX.RegisterTestFixture(TDLT4e10V166GateBRenameProofTest);

end.
