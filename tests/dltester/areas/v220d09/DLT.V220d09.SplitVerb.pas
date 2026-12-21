unit DLT.V220d09.SplitVerb;

/// <summary>`datamodule split --part N --preview-json` and `--apply --project X.dproj` as a spawned engine (exe mode) on
/// scratch copies of tests\fixtures\v220\DMSPLIT-APPLY: the preview is a refactor-preview/1 document that writes nothing
/// and whose apply_cmd is the apply; the apply writes through the compile gate (the project builds before and after,
/// --no-backup leaves no backup); a broken project is refused before any write; refusals and usage errors exit by the
/// documented codes, each beside a positive control; the plan-only MCP tool datamodule_split_preview answers the same
/// document as the command line and takes no apply argument.</summary>
/// <remarks>Exit codes under test (apply and preview): 0 applied / a preview that can be applied; 1 the gate refused
/// (nothing left written); 2 a named refusal, a usage error, or a failed rollback; 3 unknown flag. The build halves hold
/// a TT4eDcc slot and pass (SKIP text) without rsvars.bat. Category v220d09.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DLT.Process;

type
  /// <summary>The split --part verb on fixture copies.</summary>
  [TestFixture]
  [Category('v220d09')]
  TDLV220d09SplitVerbTest = class
  strict private
    FFx: TT4e7Fx;
    function Copy(const pSub: string; const pEdits: TArray<string> = nil): string;
    function Split(const pDir: string; const pArgs: array of string; pWithDb: Boolean = True): TDLProcResult;
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>--plan --json carries plan_hash (16 lower-case hex digits, the same for two runs); the text output has no hash
    /// (it stays the D04 golden); control: another threshold gives another hash.</summary>
    [Test] procedure PlanJsonCarriesTheHash;
    /// <summary>--preview-json: refactor-preview/1, verb, the 2 created files, the changed consumers, module, .dpr and
    /// .dproj; writes nothing (every file byte- and mtime-equal); apply_cmd = the same command with --apply and the plan
    /// hash, no --preview-json; exit 0. Control: the files list is not empty.</summary>
    [Test] procedure PreviewIsADocumentAndWritesNothing;
    /// <summary>Applying through the gate: exit 0, the new unit exists with the preview's lines, the module lost the part,
    /// the .dpr creates the new module, the project BUILDS; without --no-backup a backup exists, with --no-backup none.</summary>
    [Test] procedure ApplyWritesThroughTheGate;
    /// <summary>A project that does not build before the write is refused by the gate (exit 1) and nothing is written
    /// (byte- and mtime-equal); control: the same copy without the break applies.</summary>
    [Test] procedure BrokenProjectIsRefusedNothingWritten;
    /// <summary>A part the plan lacks, a wrong plan hash and a module that is not a data module are refused with a named
    /// code (exit 2, preview and apply alike, nothing written); controls: the real part / hash pass.</summary>
    [Test] procedure RefusalsExitTwoAndWriteNothing;
    /// <summary>Usage errors exit 2 with the reason on stderr (mode missing, --part without a mode, --plan with --part,
    /// --apply with --preview-json, no --project, --part 0, --part abc, --plan-hash without --part); an unknown flag exits 3;
    /// control: the valid command exits 0.</summary>
    [Test] procedure UsageErrorsExitTwo;
    /// <summary>datamodule_split_preview: tools/list offers it with a closed schema (name, part, project required; no apply
    /// argument), it answers the document of the command line, writes nothing, a refused part is still a document, a missing
    /// part is -32602; control: datamodule_split_plan is still offered.</summary>
    [Test] procedure McpPreviewToolIsPlanOnly;
    /// <summary>D07's AddDprCreateForm (reused by the split): the new module is created right after EVERY statement that creates
    /// the original, on its own line after a line-start one, inline after an inline one; a statement with no ; after it is
    /// refused with the line; the module created already, and no pAfterVar, keep their old behaviour (controls).</summary>
    [Test] procedure AddDprCreateFormFollowsEveryCreate;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.DateUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.T4e.Dcc,
  DLT.T4f.Common,
  DRagLint.Refactor.ExtractInterface.Units;

const
  FIXTURE = 'tests\fixtures\v220\DMSPLIT-APPLY';
  RUN_MS = 300000;
  EXIT_OK = 0;
  EXIT_GATE = 1;
  EXIT_REFUSED = 2;
  EXIT_UNKNOWN_FLAG = 3;
  SKIP_TEXT = 'SKIP the build half: no rsvars.bat';
  HASH_LEN = 16;
  NO_SUCH_PART = '3';
  INVALID_PARAMS = -32602;
  ID_INIT = 1;
  ID_LIST = 2;
  ID_PREVIEW = 3;
  ID_PREVIEW_REFUSED = 4;
  ID_NO_PART = 5;
  CREATED_FILES = 2;
  RES_NEW_UNIT = 'uDmFatPart1.pas';
  NEW_CREATE = 'Application.CreateForm(TDmFatPart1, DmFatPart1);';
  BROKEN = 'NoSuchIdentifierD09;';

type
  TSnap = TDictionary<string, string>;

function Ansi(const pBytes: TBytes): string;
begin
  SetLength(Result, Length(pBytes));
  for var I: Integer:= 0 to High(pBytes) do
    Result[I + 1]:= Char(pBytes[I]);
end;

function Snapshot(const pDir: string): TSnap;
begin
  Result:= TSnap.Create;
  for var F: string in TDirectory.GetFiles(pDir) do
    if MatchStr(LowerCase(ExtractFileExt(F)), ['.pas', '.dpr', '.dproj', '.dfm']) then
      Result.Add(LowerCase(F), Ansi(TFile.ReadAllBytes(F)) + '|' + DateToISO8601(TFile.GetLastWriteTimeUtc(F)));
end;

function SameSnap(pA, pB: TSnap; out pWhy: string): Boolean;
begin
  pWhy:= '';
  if pA.Count <> pB.Count then pWhy:= Format('%d files before, %d after', [pA.Count, pB.Count]);
  for var Pair in pA do
    if not pB.ContainsKey(Pair.Key) or (pB[Pair.Key] <> Pair.Value) then pWhy:= pWhy + ' changed: ' + Pair.Key;  // dl:ok concat-in-loop@72da -- REVIEWED 2026-12-21 LZ22-7: test helper joins a handful of fixture strings, quadratic cost is irrelevant
  Result:= pWhy = '';
end;

function Doc(const pText: string): TJSONObject;
begin
  Result:= TJSONObject.ParseJSONValue(pText) as TJSONObject;
  Assert.IsNotNull(Result, 'one JSON document: ' + pText);
end;

{ ' (first difference at N: ...)' for a failure message; '' when one text is the start of the other and they are equal }
function FirstDifference(const pA, pB: string): string;
const
  CONTEXT_BEFORE = 5;
  CONTEXT_LEN = 20;
begin
  var I: Integer:= 1;
  while (I <= Length(pA)) and (I <= Length(pB)) and (pA[I] = pB[I]) do Inc(I);
  Result:= Format(' (first difference at %d: [%s] vs [%s])', [I, System.Copy(pA, I - CONTEXT_BEFORE, CONTEXT_LEN).Replace(#10, '|'),
    System.Copy(pB, I - CONTEXT_BEFORE, CONTEXT_LEN).Replace(#10, '|')]);
end;

procedure TDLV220d09SplitVerbTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v220d09');
end;

procedure TDLV220d09SplitVerbTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ a fixture copy in pSub, the binary .dfm made from its text source, (file, from, to) edits applied, indexed }
function TDLV220d09SplitVerbTest.Copy(const pSub: string; const pEdits: TArray<string>): string;
const
  STRIDE = 3;
begin
  Result:= FFx.P(pSub);
  FFx.CopyFixture(FIXTURE, pSub);
  var I: Integer:= 0;  // dl:ok index-possibly-out-of-range@3235 -- I grows by STRIDE and the loop condition keeps I + STRIDE - 1 within High(pEdits)
  while I + STRIDE - 1 <= High(pEdits) do
  begin
    var Path: string:= TPath.Combine(Result, pEdits[I]);
    var T: string:= TFile.ReadAllText(Path, TEncoding.ANSI);
    Assert.IsTrue(T.Contains(pEdits[I + 1]), 'the fixture has the text to replace: ' + pEdits[I + 1]);
    TFile.WriteAllText(Path, T.Replace(pEdits[I + 1], pEdits[I + 2]), TEncoding.ANSI);
    Inc(I, STRIDE);
  end;
  var Src: TFileStream:= TFileStream.Create(TPath.Combine(Result, 'uFrmBin.binsrc'), fmOpenRead);
  var Dst: TFileStream:= TFileStream.Create(TPath.Combine(Result, 'uFrmBin.dfm'), fmCreate);
  try
    ObjectTextToResource(Src, Dst);
  finally
    Dst.Free;
    Src.Free;
  end;
  var R: TC4Res:= FFx.IndexProj(TPath.Combine(Result, 'App.dproj'), Result + '.sqlite', ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

{ datamodule split <pArgs> against the copy's index (and --output-encoding utf8) }
function TDLV220d09SplitVerbTest.Split(const pDir: string; const pArgs: array of string; pWithDb: Boolean): TDLProcResult;
begin
  var A: TArray<string>:= ['datamodule', 'split'];
  for var S: string in pArgs do A:= A + [S];
  if pWithDb then A:= A + ['--db', pDir + '.sqlite'];
  Result:= TDLProcess.Run(TDLPaths.EngineExe, A + ['--output-encoding', 'utf8'], FFx.Work, RUN_MS);
end;

procedure TDLV220d09SplitVerbTest.PlanJsonCarriesTheHash;
begin
  var Dir: string:= Copy('hash');
  var A: TDLProcResult:= Split(Dir, ['DmFat', '--plan', '--json']);
  Assert.AreEqual(EXIT_OK, A.ExitCode, 'exit: ' + A.StdErr);
  var J: TJSONObject:= Doc(A.StdOut);
  var Hash: string;
  try
    Hash:= J.GetValue<string>('plan_hash', '');
  finally
    J.Free;
  end;
  Assert.IsTrue(TRegEx.IsMatch(Hash, '^[0-9a-f]{' + IntToStr(HASH_LEN) + '}$'), 'plan_hash is 16 hex digits: "' + Hash + '"');
  var B: TDLProcResult:= Split(Dir, ['DmFat', '--plan', '--json']);
  Assert.IsTrue(B.StdOut.Contains('"plan_hash": "' + Hash + '"'), 'the same plan, the same hash');
  var T: TDLProcResult:= Split(Dir, ['DmFat', '--plan']);
  Assert.IsFalse(T.StdOut.Contains(Hash), 'the text output (the D04 golden) does not carry the hash');
  var O: TDLProcResult:= Split(Dir, ['DmFat', '--plan', '--json', '--threshold', '0.9']);
  Assert.IsFalse(O.StdOut.Contains('"plan_hash": "' + Hash + '"'), 'control: another threshold, another plan, another hash');
end;

procedure TDLV220d09SplitVerbTest.PreviewIsADocumentAndWritesNothing;
var
  Why: string;
begin
  var Dir: string:= Copy('preview');
  var Proj: string:= TPath.Combine(Dir, 'App.dproj');
  var Before: TSnap:= Snapshot(Dir);
  try
    var R: TDLProcResult:= Split(Dir, ['DmFat', '--part', '1', '--preview-json', '--project', Proj]);
    Assert.AreEqual(EXIT_OK, R.ExitCode, 'exit: ' + R.StdErr + R.StdOut);
    var J: TJSONObject:= Doc(R.StdOut);
    try
      Assert.AreEqual<string>('refactor-preview/1', J.GetValue<string>('schema'), 'schema');
      Assert.IsTrue(J.GetValue<string>('verb').StartsWith('datamodule split'), 'verb: ' + J.GetValue<string>('verb'));
      Assert.IsNull(J.GetValue('refused'), 'not refused');
      var Files: TJSONArray:= J.GetValue<TJSONArray>('files');
      Assert.IsTrue(Files.Count > CREATED_FILES, 'files listed (control: not empty): ' + IntToStr(Files.Count));
      var Joined: string;
      var CreatedN: Integer:= 0;
      for var F: TJSONValue in Files do
      begin
        Joined:= Joined + ' ' + ExtractFileName(F.GetValue<string>('path'));  // dl:ok concat-in-loop@472e -- REVIEWED 2026-12-21 LZ22-7: test helper joins a handful of fixture strings, quadratic cost is irrelevant
        if F.GetValue<Boolean>('created', False) then Inc(CreatedN);
      end;
      Assert.AreEqual(CREATED_FILES, CreatedN, 'two created files (the new .pas and .dfm):' + Joined);
      for var Want: string in ['uDmFatPart1.pas', 'uDmFatPart1.dfm', 'uDmFat.pas', 'uDmFat.dfm', 'uFrmCust.pas', 'App.dpr', 'App.dproj'] do
        Assert.IsTrue(Joined.Contains(' ' + Want), 'the document lists ' + Want + ':' + Joined);
      var Apply: string:= J.GetValue<string>('apply_cmd');
      Assert.IsFalse(Apply.Contains('--preview-json'), 'apply_cmd has no --preview-json: ' + Apply);
      for var Want: string in ['datamodule split', 'DmFat', '--part 1', '--apply', '--project', '--plan-hash'] do
        Assert.IsTrue(Apply.Contains(Want), 'apply_cmd has ' + Want + ': ' + Apply);
    finally
      J.Free;
    end;
    var After: TSnap:= Snapshot(Dir);
    try
      var Same: Boolean:= SameSnap(Before, After, Why);
      Assert.IsTrue(Same, 'a preview writes nothing:' + Why);
    finally
      After.Free;
    end;
    Assert.IsFalse(TFile.Exists(TPath.Combine(Dir, RES_NEW_UNIT)), 'the new unit is not there');
  finally
    Before.Free;
  end;
end;

procedure TDLV220d09SplitVerbTest.ApplyWritesThroughTheGate;
const
  BACKUP_MASK = '*.BCK*';
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var Dir: string:= Copy('apply');
  var Proj: string:= TPath.Combine(Dir, 'App.dproj');
  var Pv: TDLProcResult:= Split(Dir, ['DmFat', '--part', '1', '--preview-json', '--project', Proj]);
  Assert.AreEqual(EXIT_OK, Pv.ExitCode, 'preview: ' + Pv.StdErr);
  var Created: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var J: TJSONObject:= Doc(Pv.StdOut);
  try
    for var F: TJSONValue in J.GetValue<TJSONArray>('files') do
      if F.GetValue<Boolean>('created', False) then
      begin
        var Lines: string:= '';
        for var H: TJSONValue in F.GetValue<TJSONArray>('hunks') do
          for var L: string in H.GetValue<string>('text').Replace(#13, '').Split([#10]) do
            if L.StartsWith('+') then Lines:= Lines + (if Lines = '' then '' else #10) + L.Substring(1);  // dl:ok concat-in-loop@8e35 -- REVIEWED 2026-12-21 LZ22-7: test helper joins a handful of fixture strings, quadratic cost is irrelevant
        Created.Add(ExtractFileName(F.GetValue<string>('path')), Lines);
      end;
    var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference IS the held compiler slot
    var R: TDLProcResult;
    try
      { the document's own apply_cmd, as printed: it IS the apply (the engine path and the --db it was typed with included) }
      var Cmd: string:= J.GetValue<string>('apply_cmd');
      var Tail: TArray<string>:= Cmd.Substring(Cmd.IndexOf(' datamodule ') + 1).Split([' ']);
      for var K: Integer:= 0 to High(Tail) do Tail[K]:= Tail[K].DeQuotedString('"');
      R:= TDLProcess.Run(TDLPaths.EngineExe, Tail + ['--output-encoding', 'utf8'], FFx.Work, RUN_MS);
    finally
      Held:= nil;
    end;
    Assert.AreEqual(EXIT_OK, R.ExitCode, 'apply_cmd: ' + R.StdErr + R.StdOut);
    Assert.IsTrue(TFile.Exists(TPath.Combine(Dir, RES_NEW_UNIT)), 'the new unit is written');
    for var Pair in Created do
    begin
      var Disk: string:= Ansi(TFile.ReadAllBytes(TPath.Combine(Dir, Pair.Key))).Replace(#13#10, #10);
      Assert.AreEqual<string>(Pair.Value, Disk, 'the written file is the previewed one: ' + Pair.Key + FirstDifference(Pair.Value, Disk));
    end;
    Assert.IsTrue(Ansi(TFile.ReadAllBytes(TPath.Combine(Dir, 'App.dpr'))).Contains(NEW_CREATE), 'the .dpr creates the new module');
    Assert.IsFalse(Ansi(TFile.ReadAllBytes(TPath.Combine(Dir, 'uDmFat.pas'))).Contains('procedure TDmFat.OpenCustomer'), 'the module lost the part');
    Assert.IsTrue(Ansi(TFile.ReadAllBytes(TPath.Combine(Dir, 'uDmFatPart1.pas'))).Contains('procedure TDmFatPart1.OpenCustomer'), 'the new module has it');
    Assert.IsTrue(Length(TDirectory.GetFiles(Dir, BACKUP_MASK, TSearchOption.soAllDirectories)) > 0, 'a backup of a changed file exists');
    { --no-backup: the same split on a second copy leaves none (control: the first run left one) }
    var Dir2: string:= Copy('apply2');
    var Held2: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@ee14 -- the reference IS the held compiler slot
    var R2: TDLProcResult;
    try
      R2:= Split(Dir2, ['DmFat', '--part', '1', '--apply', '--no-backup', '--project', TPath.Combine(Dir2, 'App.dproj')]);
    finally
      Held2:= nil;
    end;
    Assert.AreEqual(EXIT_OK, R2.ExitCode, '--no-backup apply: ' + R2.StdErr + R2.StdOut);
    Assert.IsTrue(TFile.Exists(TPath.Combine(Dir2, RES_NEW_UNIT)), 'written with --no-backup too');
    Assert.AreEqual<Int64>(0, Length(TDirectory.GetFiles(Dir2, BACKUP_MASK, TSearchOption.soAllDirectories)), '--no-backup: no backup');
  finally
    J.Free;
    Created.Free;
  end;
end;

procedure TDLV220d09SplitVerbTest.BrokenProjectIsRefusedNothingWritten;
var
  Why: string;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var Dir: string:= Copy('broken', ['uFrmOrder.pas', 'implementation', 'implementation'#13#10#13#10'var D09Broken: Integer = ' + BROKEN]);
  var Before: TSnap:= Snapshot(Dir);
  try
    var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference IS the held compiler slot
    var R: TDLProcResult;
    try
      R:= Split(Dir, ['DmFat', '--part', '1', '--apply', '--project', TPath.Combine(Dir, 'App.dproj')]);
    finally
      Held:= nil;
    end;
    Assert.AreEqual(EXIT_GATE, R.ExitCode, 'the gate refuses: ' + R.StdErr + R.StdOut);
    var After: TSnap:= Snapshot(Dir);
    try
      var Same: Boolean:= SameSnap(Before, After, Why);
      Assert.IsTrue(Same, 'nothing written:' + Why);
    finally
      After.Free;
    end;
    Assert.IsFalse(TFile.Exists(TPath.Combine(Dir, RES_NEW_UNIT)), 'the new unit is not there');
  finally
    Before.Free;
  end;
end;

procedure TDLV220d09SplitVerbTest.RefusalsExitTwoAndWriteNothing;
var
  Why: string;
begin
  var Dir: string:= Copy('refuse');
  var Proj: string:= TPath.Combine(Dir, 'App.dproj');
  var Before: TSnap:= Snapshot(Dir);
  try
    var P: TDLProcResult:= Split(Dir, ['DmFat', '--part', NO_SUCH_PART, '--preview-json', '--project', Proj]);
    Assert.AreEqual(EXIT_REFUSED, P.ExitCode, 'preview of a part the plan lacks: ' + P.StdErr);
    Assert.IsTrue(P.StdOut.Contains('"no-such-part"'), 'the document names the code: ' + P.StdOut);
    var A: TDLProcResult:= Split(Dir, ['DmFat', '--part', NO_SUCH_PART, '--apply', '--project', Proj]);
    Assert.AreEqual(EXIT_REFUSED, A.ExitCode, 'apply of a part the plan lacks');
    Assert.IsTrue((A.StdOut + A.StdErr).Contains('no-such-part'), 'the apply names the code: ' + A.StdOut + A.StdErr);
    var H: TDLProcResult:= Split(Dir, ['DmFat', '--part', '1', '--apply', '--plan-hash', '0123456789abcdef', '--project', Proj]);
    Assert.AreEqual(EXIT_REFUSED, H.ExitCode, 'a plan hash that is not the plan');
    Assert.IsTrue((H.StdOut + H.StdErr).Contains('stale-plan'), 'stale-plan: ' + H.StdOut + H.StdErr);
    var F: TDLProcResult:= Split(Dir, ['FrmCust', '--part', '1', '--preview-json', '--project', Proj]);
    Assert.AreEqual(EXIT_REFUSED, F.ExitCode, 'a form is not a data module: ' + F.StdErr);
    var After: TSnap:= Snapshot(Dir);
    try
      var Same: Boolean:= SameSnap(Before, After, Why);
      Assert.IsTrue(Same, 'no refusal wrote anything:' + Why);
    finally
      After.Free;
    end;
    { controls: the real part previews; the real hash passes the stale check }
    var Plan: TDLProcResult:= Split(Dir, ['DmFat', '--plan', '--json']);
    var J: TJSONObject:= Doc(Plan.StdOut);
    var Hash: string;
    try
      Hash:= J.GetValue<string>('plan_hash', '');
    finally
      J.Free;
    end;
    var C: TDLProcResult:= Split(Dir, ['DmFat', '--part', '1', '--preview-json', '--plan-hash', Hash, '--project', Proj]);
    Assert.AreEqual(EXIT_OK, C.ExitCode, 'control: the real part and hash preview: ' + C.StdErr + C.StdOut);
  finally
    Before.Free;
  end;
end;

procedure TDLV220d09SplitVerbTest.UsageErrorsExitTwo;
var
  Dir, Proj: string;

  procedure Bad(const pWhy: string; const pArgs: array of string);
  begin
    var R: TDLProcResult:= Split(Dir, pArgs);
    Assert.AreEqual(EXIT_REFUSED, R.ExitCode, pWhy + ': ' + R.StdErr + R.StdOut);
    Assert.AreEqual<string>('', Trim(R.StdOut), pWhy + ': nothing on stdout');
    Assert.IsTrue(Trim(R.StdErr) <> '', pWhy + ': the reason is on stderr');
  end;

begin
  Dir:= Copy('usage');
  Proj:= TPath.Combine(Dir, 'App.dproj');
  Bad('no mode', ['DmFat']);
  Bad('--part without a mode', ['DmFat', '--part', '1', '--project', Proj]);
  Bad('--plan with --part', ['DmFat', '--plan', '--part', '1', '--project', Proj]);
  Bad('--apply with --preview-json', ['DmFat', '--part', '1', '--apply', '--preview-json', '--project', Proj]);
  Bad('--apply without --project', ['DmFat', '--part', '1', '--apply']);
  Bad('--preview-json without --project', ['DmFat', '--part', '1', '--preview-json']);
  Bad('--part 0', ['DmFat', '--part', '0', '--preview-json', '--project', Proj]);
  Bad('--part abc', ['DmFat', '--part', 'abc', '--preview-json', '--project', Proj]);
  Bad('--plan-hash without a part', ['DmFat', '--plan', '--plan-hash', '0123456789abcdef']);
  Bad('--no-backup with --plan', ['DmFat', '--plan', '--no-backup']);
  var U: TDLProcResult:= Split(Dir, ['DmFat', '--part', '1', '--preview-json', '--project', Proj, '--no-such-flag']);
  Assert.AreEqual(EXIT_UNKNOWN_FLAG, U.ExitCode, 'an unknown flag exits 3');
  var C: TDLProcResult:= Split(Dir, ['DmFat', '--part', '1', '--preview-json', '--project', Proj]);
  Assert.AreEqual(EXIT_OK, C.ExitCode, 'control: the valid command exits 0: ' + C.StdErr);
end;

function Msg(pId: Integer; const pMethod, pParams: string): string;
begin
  Result:= Format('{"jsonrpc":"2.0","id":%d,"method":"%s","params":%s}', [pId, pMethod, pParams]);
end;

function Call(pId: Integer; const pTool, pArgs: string): string;
begin
  Result:= Msg(pId, 'tools/call', '{"name":"' + pTool + '","arguments":' + pArgs + '}');
end;

{ The text of the first content item of one reply. }
function TextOf(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= '<no result>';
  var Res: TJSONValue:= pR.ResultOf(pId);
  if Res is not TJSONObject then Exit;
  var C: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('content', nil);
  if (C <> nil) and (C.Count > 0) then Result:= C.Items[0].GetValue<string>('text', '');
end;

procedure TDLV220d09SplitVerbTest.McpPreviewToolIsPlanOnly;
var
  Why: string;
begin
  var Dir: string:= Copy('mcp');
  var Proj: string:= TT4fRpc.JStr(TPath.Combine(Dir, 'App.dproj'));
  var Before: TSnap:= Snapshot(Dir);
  try
    var R: TT4fRpcResult:= TT4fRpc.McpSession(TDLPaths.EngineExe, FFx.Work, Dir + '.sqlite',
      [Msg(ID_INIT, 'initialize', '{}'), Msg(ID_LIST, 'tools/list', '{}'),
       Call(ID_PREVIEW, 'datamodule_split_preview', '{"name":"DmFat","part":1,"project":' + Proj + '}'),
       Call(ID_PREVIEW_REFUSED, 'datamodule_split_preview', '{"name":"DmFat","part":' + NO_SUCH_PART + ',"project":' + Proj + '}'),
       Call(ID_NO_PART, 'datamodule_split_preview', '{"name":"DmFat","project":' + Proj + '}')], [], RUN_MS);
    try
      var Seen: string:= '';
      var Tools: TJSONArray:= R.ResultOf(ID_LIST).GetValue<TJSONArray>('tools');
      for var T: TJSONValue in Tools do
        Seen:= Seen + ' ' + T.GetValue<string>('name', '') + ' ';  // dl:ok concat-in-loop@734b -- REVIEWED 2026-12-21 LZ22-7: test helper joins a handful of fixture strings, quadratic cost is irrelevant
      Assert.IsTrue(Seen.Contains(' datamodule_split_plan '), 'control: the plan tool is still offered:' + Seen);
      Assert.IsTrue(Seen.Contains(' datamodule_split_preview '), 'the preview tool is offered:' + Seen);
      for var T: TJSONValue in Tools do
        if T.GetValue<string>('name', '') = 'datamodule_split_preview' then
        begin
          var Schema: TJSONObject:= T.GetValue<TJSONObject>('inputSchema');
          Assert.IsFalse(Schema.GetValue<Boolean>('additionalProperties', True), 'closed schema');
          Assert.AreEqual<string>('["name","part","project"]', Schema.GetValue<TJSONArray>('required').ToJSON, 'required');
          Assert.IsNull(Schema.FindValue('properties.apply'), 'no apply argument: the tool is plan-only');
          Assert.IsNotNull(Schema.FindValue('properties.threshold'), 'takes threshold');
        end;
      var J: TJSONObject:= Doc(TextOf(R, ID_PREVIEW));
      try
        Assert.AreEqual<string>('refactor-preview/1', J.GetValue<string>('schema'), 'the tool answers a preview document');
        Assert.IsNull(J.GetValue('refused'), 'part 1 previews');
      finally
        J.Free;
      end;
      var RJ: TJSONObject:= Doc(TextOf(R, ID_PREVIEW_REFUSED));
      try
        Assert.IsNotNull(RJ.GetValue('refused'), 'a refused part is still a document');
      finally
        RJ.Free;
      end;
      var E: TJSONObject:= R.ErrorOf(ID_NO_PART);
      Assert.IsNotNull(E, 'a call without part is refused');
      Assert.AreEqual(INVALID_PARAMS, E.GetValue<Integer>('code', 0), E.ToJSON);
    finally
      R.Free;
    end;
    var After: TSnap:= Snapshot(Dir);
    try
      var Same: Boolean:= SameSnap(Before, After, Why);
      Assert.IsTrue(Same, 'the tool wrote nothing:' + Why);
    finally
      After.Free;
    end;
  finally
    Before.Free;
  end;
end;

procedure TDLV220d09SplitVerbTest.AddDprCreateFormFollowsEveryCreate;
const
  STMT = 'Application.CreateForm(TDmB, DmB);';
  DPR = 'begin'#13#10'  Application.CreateForm(TDmA, DmA);'#13#10'  if ParamCount > 1 then begin Application.CreateForm(TDmA, DmA); Application.Run; end;'#13#10 +
    '  Application.CreateForm(TFrmX, FrmX);'#13#10'end.'#13#10;
begin
  var Got, Why: string;
  Assert.IsTrue(AddDprCreateForm(DPR, 'TDmB', 'DmB', 'DmA', #13#10, Got, Why), 'added: ' + Why);
  Assert.AreEqual<string>('begin'#13#10'  Application.CreateForm(TDmA, DmA);'#13#10'  ' + STMT + #13#10 +
    '  if ParamCount > 1 then begin Application.CreateForm(TDmA, DmA); ' + STMT + ' Application.Run; end;'#13#10 +
    '  Application.CreateForm(TFrmX, FrmX);'#13#10'end.'#13#10, Got, 'after EVERY create of DmA: a line after the first, inline after the second');
  { the 6-argument form (D07's) is the same function }
  var Plain: string;
  Assert.IsTrue(AddDprCreateForm(DPR, 'TDmB', 'DmB', 'DmA', #13#10, Plain), 'the reason-less form adds');
  Assert.AreEqual<string>(Got, Plain, 'the reason-less form gives the same text');
  { controls }
  var Last: string;
  Assert.IsTrue(AddDprCreateForm(DPR, 'TDmB', 'DmB', '', #13#10, Last), 'no pAfterVar adds');
  Assert.IsTrue(Last.Contains('  Application.CreateForm(TFrmX, FrmX);'#13#10'  ' + STMT), 'no pAfterVar: after the last line-start create');
  var Again: string;
  Assert.IsTrue(AddDprCreateForm(Got, 'TDmB', 'DmB', 'DmA', #13#10, Again, Why) and (Again = Got), 'already created: unchanged');
  var Bad: string;
  Assert.IsFalse(AddDprCreateForm('begin'#13#10'  Application.CreateForm(TDmA, DmA)'#13#10'end.'#13#10, 'TDmB', 'DmB', 'DmA', #13#10, Bad, Why),
    'a create with no ; after it is refused');
  Assert.IsTrue(Why.Contains('line 2') and Why.Contains('no ; after it'), 'the reason names the line: ' + Why);
  Assert.IsFalse(AddDprCreateForm('begin'#13#10'end.'#13#10, 'TDmB', 'DmB', 'DmA', #13#10, Bad, Why), 'no CreateForm at all: refused');
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV220d09SplitVerbTest);

end.