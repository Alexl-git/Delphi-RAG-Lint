unit DLT.T4fs12.ProptreeOutputSpeed;

/// <summary>Twin of run_proptree_output_speed.ps1 (DTEST4F slice 12, 1.68/1.69, under the parity gate): proptree / convert-scaffold write their stdout document fast, byte-identical, and AFTER every stderr byte (engine 1.20.6, task T2i). Arm m the merged stream (cmd 2&gt;&amp;1) of a stale-index fixture equals stderr bytes ++ stdout bytes for proptree json / text and convert-scaffold, arm p `--progress-interval` as the last argument exits 2 naming the flag, arm h the help says "whole seconds", arm e the other JSON verbs the rules editor runs merged (convert-apply dry run and --apply, convert-reemit, info, query, outline, sql), arm k stdout on a console; with an old engine arms a / r / c and the e old-vs-new bytes, with the platform library arms b (depth-5 speed through the editor's pipe drain), l (merged stream on the real library), c and r.</summary>
/// <remarks>Twin of run_proptree_output_speed.ps1, check for check (fixture + m 7 + p 2 + h 2 + e 21 + k 1 = 34 labels always; a 2, r 1, c 1, e x7 old-vs-new, b 2, l 3 under the conditions below). The runner's switches are environment variables: DLT_PT_OLDEXE (-OldExe), DLT_PT_OLDD5JSON (-OldD5Json); -LibDb is the one scratch copy of the platform library per process (TT3s5bLib.Path, never the real DB), arms b / l / c / r and the library form of k SKIP when it is absent, arms a / r / the e old-vs-new check when no old engine is named, exactly as the runner. The runner's C# T2iEditorDrain (CreatePipe + CreateProcessW, 4 KB reads while PeekNamedPipe reports bytes, else a 40 ms wait) is ported natively as Drain below; the runner's own PowerShell shim of arm a is read from the runner source and run through pwsh. Bytes come from TT4Raw (stdout and stderr separately) and from `cmd` redirection files (merged). No real DB is read or written. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_proptree_output_speed.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12ProptreeOutputSpeedTest = class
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
    procedure T1OutputSpeedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Math,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s5b.Common,
  DLT.T4f.Common,
  DLT.T4fs5.RawProc,
  DLT.T4fs12.ProptreeCommon;

const
  IdFix = 'fixture: index built';
  IdHelp1 = '--help: "--progress-interval S (whole seconds"';
  IdHelp2 = '--help: no "decimal seconds"';
  IdK = 'k: proptree --json to a console exits 0';
  IdA1 = 'a: compared cases > 0';
  IdA2 = 'a: SHA256(stdout) and exit code equal, old vs new';
  IdR = 'r: SHA256 equal, old vs new';
  IdBj = 'b: json depth 5 best of 2';
  IdBt = 'b: text depth 5 best of 2';
  IdL1 = 'l: the separate run writes no stderr, or only a resolver / freshness note';
  IdL2 = 'l: merged bytes == stderr bytes ++ stdout bytes';
  IdL3 = 'l: slice parses with the full node count';
  IdC = 'c: SHA256 equal';
  LimitS = 60;
  LongMs = 900_000;
  ConsoleMs = 300_000;
  RunnerMs = 1_800_000;
  PollMs = 40;
  KillWaitMs = 2000;
  QTQuery = 'Bde.DBTables.TQuery';
  QTfdQuery = 'FireDAC.Comp.Client.TFDQuery';
  MTags: array[0..2] of string = ('m-json', 'm-text', 'm-scaf');
  EdNames: array[0..6] of string = ('convert-apply (dry run)', 'convert-apply --apply', 'convert-reemit', 'info --json', 'query --name --json', 'outline --format json', 'sql --json');
  EdOpen: array[0..6] of Char = ('{', '{', '{', '{', '[', '[', '{');
  EdClose: array[0..6] of Char = ('}', '}', '}', '}', ']', ']', '}');

  OutFix = '''
    unit OutFix;

    interface

    uses
      Classes;

    type
      TLeafObj = class(TPersistent)
      private
        FV: Integer;
        FS: string;
      published
        property V: Integer read FV write FV default 3;
        property S: string read FS write FS;
      end;

      TMidObj = class(TPersistent)
      private
        FLeaf: TLeafObj;
        FW: Integer;
      public
        property PubW: Integer read FW write FW;
      published
        property Leaf: TLeafObj read FLeaf write FLeaf;
        property W: Integer read FW write FW;
      end;

      TSrcComp = class(TComponent)
      private
        FMid: TMidObj;
        FCaption: string;
      public
        PubField: Integer;
      published
        property Mid: TMidObj read FMid write FMid;
        property Caption: string read FCaption write FCaption;
      end;

      TDstComp = class(TComponent)
      private
        FMid: TMidObj;
        FCaption: string;
        FExtra: Integer;
      published
        property Mid: TMidObj read FMid write FMid;
        property Caption: string read FCaption write FCaption;
        property Extra: Integer read FExtra write FExtra;
      end;

    implementation

    end.
    ''';

  EdFix = '''
    unit EdFix;

    interface

    uses
      Classes, OldUnit;

    type
      TSrcComp = class(TComponent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

      TDstComp = class(TComponent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

    implementation

    end.
    ''';

type
  /// <summary>What one capture of an engine call gave: exit code and the raw stdout / stderr bytes.</summary>
  TOsRaw = TT4RawResult;

/// <summary>The runners' Ascii: bytes as ASCII text.</summary>
function AsciiOf(const pB: TBytes): string;
begin
  Result:= TEncoding.ASCII.GetString(pB);
end;

/// <summary>SHA256 of bytes as upper-case hex (the runners' Sha).</summary>
function ShaOf(const pB: TBytes): string;
begin
  var H: THashSHA2:= THashSHA2.Create(SHA256);
  H.Update(pB);
  Result:= H.HashAsString.ToUpper;
end;

/// <summary>The runners' SameBytes.</summary>
function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

/// <summary>The runners' SliceBy: the text between the first pOpen and the last pClose, parsed; nil when none (owned by the caller).</summary>
function SliceBy(const pText: string; pOpen, pClose: Char): TJSONValue;
begin
  Result:= nil;
  var A: Integer:= pText.IndexOf(pOpen);
  var B: Integer:= pText.LastIndexOf(pClose);
  if (A < 0) or (B <= A) then
    Exit;
  Result:= TJSONObject.ParseJSONValue(pText.Substring(A, B - A + 1));
end;

/// <summary>The properties[] count of a proptree document sliced from pText; pMissing when it does not parse.</summary>
function NodeCount(const pText: string; pMissing: Integer): Integer;
begin
  var J: TJSONObject:= PtSlice(pText);
  try
    Result:= (if J = nil then pMissing else Length(PtNodes(J)));
  finally
    J.Free;
  end;
end;

/// <summary>True when the object has a non-null key.</summary>
function HasKey(pObj: TJSONValue; const pKey: string): Boolean;
begin
  Result:= False;
  if pObj is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pObj).GetValue(pKey);
    Result:= (V <> nil) and (V is not TJSONNull);
  end;
end;

/// <summary>A proptree / convert-scaffold style argument line the way the runners quote it: an argument with whitespace gets double quotes.</summary>
function ArgLine(const pArgs: array of string): string;
begin
  Result:= '';
  for var A: string in pArgs do
    Result:= Result + (if Result = '' then '' else ' ') + (if A.Contains(' ') then '"' + A + '"' else A);
end;

/// <summary>Both streams into ONE file, the way cmd's 2&gt;&amp;1 shares a handle (the runners' RunMergedCmd); the redirection runs from a one-line cmd file.</summary>
function RunMergedCmd(const pDir, pExe, pLine, pTag: string; out pBytes: TBytes): Boolean;
begin
  var Merged: string:= TPath.Combine(pDir, pTag + '.merged');
  var Cmd: string:= TPath.Combine(pDir, pTag + '.cmd');
  TFile.WriteAllText(Cmd, '@"' + pExe + '" ' + pLine + ' > "' + Merged + '" 2>&1'#13#10, TEncoding.ASCII);
  var R: TOsRaw:= TT4Raw.Run(GetEnvironmentVariable('ComSpec'), ['/d', '/c', Cmd], '', LongMs);
  Result:= R.ExitCode <> -1;
  pBytes:= TFile.ReadAllBytes(Merged);
end;

/// <summary>The runners' RunMergedIn: cmd's 2&gt;&amp;1 with stdout captured by the caller's pipe, from a working directory.</summary>
function RunMergedIn(const pDir, pCwd, pExe: string; const pArgs: array of string; const pTag: string): TBytes;
begin
  var Cmd: string:= TPath.Combine(pDir, pTag + '.cmd');
  TFile.WriteAllText(Cmd, '@"' + pExe + '" ' + ArgLine(pArgs) + ' 2>&1'#13#10, TEncoding.ASCII);
  Result:= TT4Raw.Run(GetEnvironmentVariable('ComSpec'), ['/d', '/c', Cmd], pCwd, LongMs).StdOut;
end;

/// <summary>The runners' T2iEditorDrain.Run: ONE pipe for stdout AND stderr, 4 KB reads while PeekNamedPipe reports bytes, else a 40 ms wait on the process (the rules editor's own drain).</summary>
function Drain(const pExe, pArgLine: string; pTimeoutMs: Cardinal; out pCode: Cardinal; out pSecs: Double): TBytes;
var
  Sa: TSecurityAttributes;
  Rp, Wp: THandle;
  Si: TStartupInfo;
  Pi: TProcessInformation;
  Buf: array[0..4095] of Byte;
  Avail, Got: DWORD;
begin
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  Win32Check(CreatePipe(Rp, Wp, @Sa, 0));
  FillChar(Si, SizeOf(Si), 0);
  Si.cb:= SizeOf(Si);
  Si.dwFlags:= STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW;
  Si.wShowWindow:= SW_HIDE;
  Si.hStdOutput:= Wp;
  Si.hStdError:= Wp;
  Si.hStdInput:= GetStdHandle(STD_INPUT_HANDLE);
  var Cmd: string:= '"' + pExe + '" ' + pArgLine;
  UniqueString(Cmd);
  var T0: UInt64:= GetTickCount64;
  Win32Check(CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, nil, Si, Pi));
  CloseHandle(Wp);
  var Ms: TBytesStream:= TBytesStream.Create;
  try
    var Deadline: UInt64:= GetTickCount64 + pTimeoutMs;
    while True do
    begin
      if PeekNamedPipe(Rp, nil, 0, nil, @Avail, nil) and (Avail > 0) then
      begin
        if not ReadFile(Rp, Buf, SizeOf(Buf), Got, nil) or (Got = 0) then
          Break;
        Ms.WriteBuffer(Buf, Got);
        Continue;
      end;
      if WaitForSingleObject(Pi.hProcess, PollMs) = WAIT_OBJECT_0 then
      begin
        while PeekNamedPipe(Rp, nil, 0, nil, @Avail, nil) and (Avail > 0) do
        begin
          if not ReadFile(Rp, Buf, SizeOf(Buf), Got, nil) or (Got = 0) then
            Break;
          Ms.WriteBuffer(Buf, Got);
        end;
        Break;
      end;
      if GetTickCount64 >= Deadline then
      begin
        TerminateProcess(Pi.hProcess, $FFFFFFFF);
        WaitForSingleObject(Pi.hProcess, KillWaitMs);
        Break;
      end;
    end;
    GetExitCodeProcess(Pi.hProcess, pCode);
    pSecs:= (GetTickCount64 - T0) / 1000;  // dl:ok magic-literal@426c -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    Result:= Copy(Ms.Bytes, 0, Ms.Size);
  finally
    Ms.Free;
    CloseHandle(Pi.hProcess);
    CloseHandle(Pi.hThread);
    CloseHandle(Rp);
  end;
end;

/// <summary>Arm k: a hidden window still gets its own console, so stdout is a console handle; returns whether the child finished and its exit code.</summary>
function RunOnConsole(const pExe: string; const pArgs: array of string; pTimeoutMs: Cardinal; out pCode: Cardinal): Boolean;
var
  Si: TStartupInfo;
  Pi: TProcessInformation;
begin
  FillChar(Si, SizeOf(Si), 0);
  Si.cb:= SizeOf(Si);
  Si.dwFlags:= STARTF_USESHOWWINDOW;
  Si.wShowWindow:= SW_HIDE;
  var Cmd: string:= TDLProcess.QuoteArg(pExe);
  for var A: string in pArgs do
    Cmd:= Cmd + ' ' + TDLProcess.QuoteArg(A);
  UniqueString(Cmd);
  Win32Check(CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, False, CREATE_NEW_CONSOLE, nil, nil, Si, Pi));
  try
    Result:= WaitForSingleObject(Pi.hProcess, pTimeoutMs) = WAIT_OBJECT_0;
    if Result then
      GetExitCodeProcess(Pi.hProcess, pCode)
    else
    begin
      pCode:= $FFFFFFFF;
      TerminateProcess(Pi.hProcess, $FFFFFFFF);
    end;
  finally
    CloseHandle(Pi.hProcess);
    CloseHandle(Pi.hThread);
  end;
end;

/// <summary>The old-engine switch (-OldExe): the file named by DLT_PT_OLDEXE, or '' when unset or missing.</summary>
function OldExe: string;
begin
  Result:= GetEnvironmentVariable('DLT_PT_OLDEXE');
  if (Result <> '') and not TFile.Exists(Result) then
    Result:= '';
end;

/// <summary>The kept old depth-5 output (-OldD5Json): the file named by DLT_PT_OLDD5JSON, or '' when unset or missing.</summary>
function OldD5Json: string;
begin
  Result:= GetEnvironmentVariable('DLT_PT_OLDD5JSON');
  if (Result <> '') and not TFile.Exists(Result) then
    Result:= '';
end;

/// <summary>The merged-stream id of an m tag.</summary>
function IdMrg(const pTag: string): string;
begin
  Result:= pTag + ': merged bytes == stderr bytes ++ stdout bytes';
end;

/// <summary>The e-arm id of case pIdx and part pPart (0 banner, 1 merged, 2 slice, 3 old-vs-new).</summary>
function IdEd(pIdx, pPart: Integer): string;
begin
  case pPart of
    0:  // dl:ok case-magic-numbers@ba76 -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      Result:= (if pIdx <= 2 then 'e ' + EdNames[pIdx] + ': separate run exits 0 and writes the banner to stderr'
        else 'e ' + EdNames[pIdx] + ': separate run exits 0 and prints NO defaults banner (IJSON)');
    1:  // dl:ok case-magic-numbers@0758 -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      Result:= 'e ' + EdNames[pIdx] + ': merged bytes == stderr bytes ++ stdout bytes';
    2:  // dl:ok case-magic-numbers@0c9d -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      Result:= 'e ' + EdNames[pIdx] + ': the ''' + EdOpen[pIdx] + '''..''' + EdClose[pIdx] + ''' slice of the merged output parses with the expected keys';
  else
    Result:= 'e ' + EdNames[pIdx] + ': stdout identical to the old engine';
  end;
end;

/// <summary>The ids this twin runs, in the runner's order, from the same conditions as the run.</summary>
function AllIds: TArray<string>;
begin
  Result:= [IdFix];
  for var T: string in MTags do
  begin
    Result:= Result + [T + ': separate run exits 0 with a stderr note (the stale index)', IdMrg(T)];
    if T = 'm-json' then
      Result:= Result + [T + ': first-''{''..last-''}'' slice parses with the full node count'];
  end;
  Result:= Result + ['proptree ... --progress-interval (no value): exit 2 naming the flag', 'convert-scaffold ... --progress-interval (no value): exit 2 naming the flag', IdHelp1, IdHelp2];
  for var I: Integer:= 0 to High(EdNames) do
  begin
    Result:= Result + [IdEd(I, 0), IdEd(I, 1), IdEd(I, 2)];
    if OldExe <> '' then
      Result:= Result + [IdEd(I, 3)];  // dl:ok magic-literal@5639 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
  end;
  Result:= Result + [IdK + (if TT3s5bLib.Available then ' (TQuery depth 3, ~180 KB)' else ' (fixture)')];
  if OldExe <> '' then
    Result:= Result + [IdA1, IdA2];
  if (OldExe <> '') and TT3s5bLib.Available then
    Result:= Result + [IdR];
  if TT3s5bLib.Available then
  begin
    Result:= Result + [IdBj, IdBt, IdL1, IdL2, IdL3];
    if (OldD5Json <> '') or (OldExe <> '') then
      Result:= Result + [IdC];
  end;
end;

type
  /// <summary>The script state: the scratch folder, the fixture DB and the engines.</summary>
  TOutSpeedScript = class  // dl:ok high-response@9817 -- REVIEWED 2026-12-09 DTEST4F: one script class transcribing the sections of the runner; each part is a small method
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FExe: string;
    FDb: string;
    FEx: string;
    FExDb: string;
    function Raw(const pExe: string; const pArgs: array of string; const pCwd: string = ''): TOsRaw;
    function ApplyCopy(const pTag: string): string;
    function EdArgs(pIdx: Integer; const pTag: string): TArray<string>;
    function EdOk(pIdx: Integer; pJ: TJSONValue): Boolean;
    procedure RunFixtureIndex;
    procedure RunMerged;
    procedure RunProgressAndHelp;
    procedure RunOtherVerbs;
    procedure RunConsole(const pLib: string);
    procedure RunShim;
    procedure RunRealIdentity(const pLib: string);
    procedure RunLibrarySpeed(const pLib: string);
  public
    /// <summary>Creates the script over a recorder and a scratch folder.</summary>
    /// <param name="pRec">The recorder (not owned).</param>
    /// <param name="pFx">The scratch folder (not owned).</param>
    constructor Create(pRec: TC4Rec; pFx: TC4Fx);
    /// <summary>Runs every section of the runner in its order.</summary>
    procedure Run;
  end;

constructor TOutSpeedScript.Create(pRec: TC4Rec; pFx: TC4Fx);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= pFx;
  FExe:= TDLPaths.EngineExe;
end;

function TOutSpeedScript.Raw(const pExe: string; const pArgs: array of string; const pCwd: string): TOsRaw;  // dl:ok method-could-be-static@bd1c -- REVIEWED 2026-12-09 DTEST4F: a private step of the script class kept beside its callers like the runner helper function it transcribes; the steps share script state by design
begin
  Result:= TT4Raw.Run(pExe, pArgs, pCwd, LongMs);
end;

/// <summary>Fixture: a small tree, indexed, then made STALE (its .pas is touched after indexing).</summary>
procedure TOutSpeedScript.RunFixtureIndex;
begin
  FFx.Put('fx\OutFix.pas', OutFix);
  FDb:= TT4fDb.Guard(FFx.P('fx.sqlite'));
  TDLProcess.Run(FExe, ['index', FFx.P('fx'), '--db', FDb], '');
  FRec.Add(IdFix, TFile.Exists(FDb), 'db=' + FDb);
  // Make it stale: the freshness note goes to STDERR on every open from now on.
  var Src: string:= FFx.P('fx\OutFix.pas');
  TFile.AppendAllText(Src, '// touched after indexing'#13#10, TEncoding.ASCII);
  TFile.SetLastWriteTime(Src, Now + 10 / 1440);  // dl:ok large-magic-number@deb5, magic-literal@deb5 -- REVIEWED 2026-12-09 DTEST4F: the runner own line number of its check, transcribed 1:1 for parity; REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
end;

/// <summary>Arm m: merged stream == stderr ++ stdout.</summary>
procedure TOutSpeedScript.RunMerged;
begin
  var Cases: TArray<TArray<string>>:= [
    ['proptree', '--qname', 'OutFix.TSrcComp', '--json', '--no-write-back', '--db', FDb],
    ['proptree', '--qname', 'OutFix.TSrcComp', '--no-write-back', '--db', FDb],
    ['convert-scaffold', '--from', 'OutFix.TSrcComp', '--to', 'OutFix.TDstComp', '--db', FDb]];
  for var I: Integer:= 0 to 2 do
  begin
    var Tag: string:= MTags[I];
    var Sep: TOsRaw:= Raw(FExe, Cases[I]);
    var Mrg: TBytes;
    RunMergedCmd(FFx.Work, FExe, ArgLine(Cases[I]), Tag, Mrg);
    var ErrTxt: string:= AsciiOf(Sep.StdErr);
    FRec.Add(Tag + ': separate run exits 0 with a stderr note (the stale index)', (Sep.ExitCode = 0) and C4Rx(ErrTxt, 'changed since this index was built'), 'exit=' + IntToStr(Sep.ExitCode) + ' stderr=' + ErrTxt.Trim);
    FRec.Add(IdMrg(Tag), SameBytes(Mrg, Sep.StdErr + Sep.StdOut), Format('merged=%d B, stderr+stdout=%d B', [Length(Mrg), Length(Sep.StdErr) + Length(Sep.StdOut)]));
    if I = 0 then
    begin
      var Nm: Integer:= NodeCount(AsciiOf(Mrg), -1);
      var Ns: Integer:= NodeCount(AsciiOf(Sep.StdOut), -2);  // dl:ok magic-literal@2feb -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
      FRec.Add(Tag + ': first-''{''..last-''}'' slice parses with the full node count', (Nm = Ns) and (Ns > 0), Format('merged=%d separate=%d', [Nm, Ns]));
    end;
  end;
end;

/// <summary>Arms p and h: --progress-interval with no value, and the --help wording.</summary>
procedure TOutSpeedScript.RunProgressAndHelp;
begin
  var Pa: TArray<TArray<string>>:= [
    ['proptree', '--qname', 'OutFix.TSrcComp', '--db', FDb, '--progress-interval'],
    ['convert-scaffold', '--from', 'OutFix.TSrcComp', '--to', 'OutFix.TDstComp', '--db', FDb, '--progress-interval']];
  for var A: TArray<string> in Pa do
  begin
    var R: TOsRaw:= Raw(FExe, A);
    var Txt: string:= AsciiOf(R.StdOut) + AsciiOf(R.StdErr);
    FRec.Add(A[0] + ' ... --progress-interval (no value): exit 2 naming the flag', (R.ExitCode = 2) and C4Rx(Txt, '--progress-interval'), 'exit=' + IntToStr(R.ExitCode) + ' out=' + Txt.Trim);
  end;
  var Help: string:= AsciiOf(Raw(FExe, ['--help']).StdOut);
  FRec.Add(IdHelp1, C4Rx(Help, '--progress-interval S \(whole seconds'));
  FRec.Add(IdHelp2, not C4Rx(Help, 'decimal seconds'));
end;

/// <summary>convert-apply --apply edits the unit: it runs on its own indexed copy, one per engine run.</summary>
function TOutSpeedScript.ApplyCopy(const pTag: string): string;
begin
  var Dir: string:= TPath.Combine(FEx, pTag);
  TDirectory.CreateDirectory(Dir);
  TFile.Copy(TPath.Combine(FEx, 'EdFix.pas'), TPath.Combine(Dir, 'EdFix.pas'), True);
  TDLProcess.Run(FExe, ['index', Dir, '--db', TT4fDb.Guard(TPath.Combine(Dir, 'c.sqlite'))], '');
  Result:= TPath.Combine(Dir, 'EdFix.pas');
end;

/// <summary>The engine arguments of e-case pIdx; pTag names the per-run copy of the --apply case.</summary>
function TOutSpeedScript.EdArgs(pIdx: Integer; const pTag: string): TArray<string>;
begin
  case pIdx of
    0:  // dl:ok case-magic-numbers@ba76 -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      Result:= ['convert-apply', '--unit', TPath.Combine(FEx, 'EdFix.pas'), '--rules', TPath.Combine(FEx, 'u.rules'), '--db', FExDb, '--format', 'json', '--no-reconcile-uses'];
    1:  // dl:ok case-magic-numbers@0758 -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      begin
        var U: string:= ApplyCopy(pTag);
        Result:= ['convert-apply', '--unit', U, '--rules', TPath.Combine(FEx, 'u.rules'), '--db', TT4fDb.Guard(TPath.Combine(TPath.GetDirectoryName(U), 'c.sqlite')), '--apply', '--no-backup', '--format', 'json'];
      end;
    2:  // dl:ok case-magic-numbers@0c9d -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      Result:= ['convert-reemit', '--from-block', TPath.Combine(FEx, 'blk.txt'), '--rules', TPath.Combine(FEx, 'r.rules'), '--from', 'EdFix.TSrcComp', '--to', 'EdFix.TDstComp', '--db', FExDb];
    3:  // dl:ok case-magic-numbers@d94a -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      Result:= ['info', '--json'];
    4:  // dl:ok case-magic-numbers@4409 -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      Result:= ['query', '--name', 'TSrcComp', '--json', '--db', FExDb];
    5:  // dl:ok case-magic-numbers@ec64 -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      Result:= ['outline', '--file', TPath.Combine(FEx, 'EdFix.pas'), '--format', 'json', '--db', FExDb];
  else
    Result:= ['sql', '--query', 'SELECT 1 AS n', '--db', FExDb, '--json'];
  end;
end;

/// <summary>The "expected keys" predicate of e-case pIdx on the sliced merged output.</summary>
function TOutSpeedScript.EdOk(pIdx: Integer; pJ: TJSONValue): Boolean;  // dl:ok method-could-be-static@a5cd -- REVIEWED 2026-12-09 DTEST4F: a private step of the script class kept beside its callers like the runner helper function it transcribes; the steps share script state by design
begin
  Result:= False;
  case pIdx of
    0:  // dl:ok case-magic-numbers@ba76 -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      Result:= (PtVal(pJ, 'schema') = 'apply/1') and (PtVal(pJ, 'mode') = 'dry-run') and PtBoolIs(pJ, 'ok', True) and (PtVal(pJ, 'uses_removed') = '1');
    1:  // dl:ok case-magic-numbers@0758 -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      Result:= (PtVal(pJ, 'schema') = 'apply/1') and (PtVal(pJ, 'mode') <> 'dry-run') and HasKey(pJ, 'ok') and HasKey(pJ, 'uses');
    2:  // dl:ok case-magic-numbers@0c9d -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      Result:= HasKey(pJ, 'report') and HasKey(pJ, 'unreachable');
    3:  // dl:ok case-magic-numbers@d94a -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      Result:= (PtVal(pJ, 'schema') = 'info/1') and (pJ is TJSONObject) and PtBoolIs(TJSONObject(pJ).GetValue('capabilities'), 'progress_lines', True);
    4:  // dl:ok case-magic-numbers@4409 -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      if pJ is TJSONArray then
        for var V: TJSONValue in TJSONArray(pJ) do
          if PtVal(V, 'name') = 'TSrcComp' then
            Result:= True;
    5:  // dl:ok case-magic-numbers@ec64 -- REVIEWED 2026-12-09 DTEST4F: the case index selects one of the runner table rows (0-based position in EdNames); a named constant per row would hide the table
      if pJ is TJSONArray then
      begin
        var N: Integer:= 0;
        for var V: TJSONValue in TJSONArray(pJ) do
          if PtVal(V, 'kind') = 'class' then
            Inc(N);
        Result:= N = 2;
      end;
  else
    Result:= HasKey(pJ, 'columns') and HasKey(pJ, 'rows');
  end;
end;

/// <summary>The text with the elapsed_ms value of sql --json masked: two runs take two times.</summary>
function NoElapsed(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '"elapsed_ms":\s*\d+', '"elapsed_ms":0');
end;

/// <summary>Arm e: the other JSON verbs the rules editor runs merged (fix round 1, ruling R18); the work dir carries a .drag-lint.json.</summary>
procedure TOutSpeedScript.RunOtherVerbs;
begin
  FEx:= FFx.P('ex');
  FFx.Put('ex\EdFix.pas', EdFix);
  FFx.Put('ex\u.rules', '#useswap OldUnit -> NewUnit'#10);
  FFx.Put('ex\r.rules', '#convert EdFix.TSrcComp -> EdFix.TDstComp'#10'#link Caption <- Caption'#10);
  FFx.Put('ex\blk.txt', 'object S1: TSrcComp'#10'  Caption = ''x'''#10'end'#10);
  FFx.Put('ex\.drag-lint.json', '{"docs":{}}');
  FExDb:= TT4fDb.Guard(TPath.Combine(FEx, 'ex.sqlite'));
  TDLProcess.Run(FExe, ['index', FEx, '--db', FExDb], '');
  var Old: string:= OldExe;
  for var I: Integer:= 0 to High(EdNames) do
  begin
    var Ci: string:= IntToStr(I + 1);
    var Sep: TOsRaw:= Raw(FExe, EdArgs(I, 's' + Ci), FEx);
    var Mrg: TBytes:= RunMergedIn(FFx.Work, FEx, FExe, EdArgs(I, 'm' + Ci), 'mg' + Ci);
    var ErrTxt: string:= AsciiOf(Sep.StdErr);
    if I <= 2 then
      FRec.Add(IdEd(I, 0), (Sep.ExitCode = 0) and C4Rx(ErrTxt, 'note: ignoring "docs" in .*a convert verb reads only'), 'exit=' + IntToStr(Sep.ExitCode) + ' stderr=' + ErrTxt.Trim)
    else
      FRec.Add(IdEd(I, 0), (Sep.ExitCode = 0) and not C4Rx(ErrTxt, 'loaded defaults'), 'exit=' + IntToStr(Sep.ExitCode) + ' stderr=' + ErrTxt.Trim);
    // The --apply case runs on per-run copies (s<i> / m<i>): the copy's directory name is the only byte allowed to differ.
    var Mt: string:= AsciiOf(Mrg).Replace('\\m' + Ci + '\\', '\\RUN\\');  // dl:ok hardcoded-absolute-path@b961 -- REVIEWED 2026-12-09 DTEST4F: the JSON-escaped directory fragment the runner strips from the merged text, a string replace and no filesystem operation
    var Ct: string:= AsciiOf(Sep.StdErr + Sep.StdOut).Replace('\\s' + Ci + '\\', '\\RUN\\');  // dl:ok hardcoded-absolute-path@96c8 -- REVIEWED 2026-12-09 DTEST4F: the JSON-escaped directory fragment the runner strips from the merged text, a string replace and no filesystem operation
    FRec.Add(IdEd(I, 1), NoElapsed(Mt) = NoElapsed(Ct), Format('merged=%d B, stderr+stdout=%d B', [Length(Mrg), Length(Sep.StdErr) + Length(Sep.StdOut)]));
    var J: TJSONValue:= SliceBy(AsciiOf(Mrg), EdOpen[I], EdClose[I]);
    try
      FRec.Add(IdEd(I, 2), (J <> nil) and EdOk(I, J), '');
    finally
      J.Free;
    end;
    if Old <> '' then
    begin
      var O: TOsRaw:= Raw(Old, EdArgs(I, 'o' + Ci), FEx);
      var N: TOsRaw:= Raw(FExe, EdArgs(I, 'n' + Ci), FEx);
      var Os: string:= AsciiOf(O.StdOut);
      var Ns: string:= AsciiOf(N.StdOut);
      if I = 3 then  // dl:ok magic-literal@7181 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
      begin
        // info names its own exe, DLLs and build time: mask exactly those values.
        Os:= TRegEx.Replace(Os, '"(exe_path|build_date|dll_delphi13|dll_dfm)":"(\\.|[^"\\])*"', '"$1":"*"');
        Ns:= TRegEx.Replace(Ns, '"(exe_path|build_date|dll_delphi13|dll_dfm)":"(\\.|[^"\\])*"', '"$1":"*"');
      end;
      if I = 1 then
      begin
        Os:= Os.Replace(TPath.Combine(FEx, 'o' + Ci).Replace('\', '\\'), '<dir>');
        Ns:= Ns.Replace(TPath.Combine(FEx, 'n' + Ci).Replace('\', '\\'), '<dir>');
      end;
      FRec.Add(IdEd(I, 3), (NoElapsed(Os) = NoElapsed(Ns)) and (O.ExitCode = N.ExitCode), Format('old=%d B new=%d B', [Length(O.StdOut), Length(N.StdOut)]));  // dl:ok magic-literal@2612 -- REVIEWED 2026-12-16 v169 INT-ROLL8: the old-engine check slot of IdEd; elapsed_ms is masked on both sides now
    end;
  end;
end;

/// <summary>Arm k: stdout is a CONSOLE (written in at most 32 KiB pieces); a positive control only.</summary>
procedure TOutSpeedScript.RunConsole(const pLib: string);
begin
  var Args: TArray<string>;
  if pLib <> '' then  // dl:ok ifthen-to-if-expression@5a49 -- REVIEWED 2026-12-09 DTEST4F: an array literal in an if-expression does not compile here (E2001), so the two assignments stay
    Args:= ['proptree', '--qname', QTQuery, '--depth', '3', '--refs-as-leaves', '--no-write-back', '--json', '--db', TT4fDb.Guard(pLib)]
  else
    Args:= ['proptree', '--qname', 'OutFix.TSrcComp', '--json', '--no-write-back', '--db', FDb];
  var Code: Cardinal;
  var Fin: Boolean:= RunOnConsole(FExe, Args, ConsoleMs, Code);
  FRec.Add(IdK + (if pLib <> '' then ' (TQuery depth 3, ~180 KB)' else ' (fixture)'), Fin and (Code = 0), 'exit=' + (if Fin then IntToStr(Code) else 'TIMEOUT'));
end;

/// <summary>Arm a: every proptree / convert-scaffold call of the existing runners, on BOTH engines through the runner's own shim, SHA256 of stdout and the exit codes compared (needs an old engine).</summary>
procedure TOutSpeedScript.RunShim;
begin
  var Old: string:= OldExe;
  var RunnerSrc: string:= TFile.ReadAllText(TDLPaths.Repo('tests\autotest\run_proptree_output_speed.ps1'), TEncoding.ASCII);
  var Mark: Integer:= RunnerSrc.IndexOf('Write-Ascii $shimPs @''');
  var Body: Integer:= RunnerSrc.IndexOf(#10, Mark) + 1;
  var Stop: Integer:= RunnerSrc.IndexOf(#10'''@', Body);
  var ShimPs: string:= FFx.P('shim.ps1');
  var ShimCmd: string:= FFx.P('shim.cmd');
  var ShimLog: string:= FFx.P('shim.tsv');
  TFile.WriteAllText(ShimPs, RunnerSrc.Substring(Body, Stop - Body + 1).Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
  TFile.WriteAllText(ShimCmd, '@pwsh -NoProfile -File "' + ShimPs + '" %*'#13#10, TEncoding.ASCII);
  SetEnvironmentVariable('DLT2I_NEW', PChar(FExe));
  SetEnvironmentVariable('DLT2I_OLD', PChar(Old));
  SetEnvironmentVariable('DLT2I_LOG', PChar(ShimLog));
  try
    var Runners: TArray<string>:= nil;
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autotest'), 'run_proptree*.ps1') + TDirectory.GetFiles(TDLPaths.Repo('tests\autotest'), 'run_convert_scaffold*.ps1') do
      if not SameText(TPath.GetFileName(F), 'run_proptree_output_speed.ps1') then
        Runners:= Runners + [F];
    TArray.Sort<string>(Runners, TComparer<string>.Construct(
      function(const pL, pR: string): Integer
      begin
        Result:= CompareText(TPath.GetFileName(pL), TPath.GetFileName(pR));
      end));
    for var Rn: string in Runners do
      TDLProcess.Run('pwsh', ['-NoProfile', '-File', Rn, '-Exe', ShimCmd, '-WorkDir', FFx.P('w-' + TPath.GetFileNameWithoutExtension(Rn))], '', RunnerMs);
  finally
    SetEnvironmentVariable('DLT2I_NEW', nil);
    SetEnvironmentVariable('DLT2I_OLD', nil);
    SetEnvironmentVariable('DLT2I_LOG', nil);
  end;
  var Total: Integer:= 0;
  var Good: Integer:= 0;
  var Pt: Integer:= 0;
  var Sc: Integer:= 0;
  var FirstBad: string:= '';
  if TFile.Exists(ShimLog) then
    for var L: string in TFile.ReadAllLines(ShimLog) do
    begin
      var P: TArray<string>:= L.Split([#9]);
      if Length(P) < 4 then  // dl:ok magic-literal@dd2c -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
        Continue;
      Inc(Total);
      if (P[2] = 'True') and (P[3] = 'True') then
        Inc(Good)
      else if FirstBad = '' then
        FirstBad:= L;
      if P[0] = 'proptree' then
        Inc(Pt);
      if P[0] = 'convert-scaffold' then
        Inc(Sc);
    end;
  FRec.Add(IdA1, Total > 0, Format('log=%s (proptree %d, convert-scaffold %d)', [ShimLog, Pt, Sc]));
  FRec.Add(IdA2, Total = Good, Format('%d of %d; first: %s', [Good, Total, FirstBad]));
end;

/// <summary>Arm r: byte-identity on the real library, TQuery / TFDQuery at depth 3 and 4, json and text, plus --min-visibility at depth 3 (needs an old engine and the library).</summary>
procedure TOutSpeedScript.RunRealIdentity(const pLib: string);
begin
  var Old: string:= OldExe;
  var Real: TArray<TArray<string>>:= nil;
  for var Q: string in [QTQuery, QTfdQuery] do
    for var D: Integer:= 3 to 4 do  // dl:ok magic-literal@8f9a -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
      for var Fmt: string in ['json', 'text'] do
      begin
        Real:= Real + [['proptree', '--qname', Q, '--depth', IntToStr(D), '--refs-as-leaves', '--no-write-back', '--format', Fmt, '--db', pLib]];
        if D = 3 then  // dl:ok magic-literal@818e -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
          for var Mv: string in ['public', 'published'] do
            Real:= Real + [['proptree', '--qname', Q, '--depth', IntToStr(D), '--refs-as-leaves', '--no-write-back', '--format', Fmt, '--min-visibility', Mv, '--db', pLib]];
      end;
  var Same: Integer:= 0;
  for var Ra: TArray<string> in Real do
  begin
    var O: TOsRaw:= Raw(Old, Ra);
    var N: TOsRaw:= Raw(FExe, Ra);
    if (ShaOf(O.StdOut) = ShaOf(N.StdOut)) and (O.ExitCode = N.ExitCode) and (N.ExitCode = 0) then
      Inc(Same);
  end;
  FRec.Add(IdR, Same = Length(Real), Format('%d of %d', [Same, Length(Real)]));
end;

/// <summary>Arms b, l and c: the real library at depth 5 / 4 through the editor's pipe drain.</summary>
procedure TOutSpeedScript.RunLibrarySpeed(const pLib: string);
begin
  var D5: string:= 'proptree --qname ' + QTfdQuery + ' --depth 5 --refs-as-leaves --no-write-back --db "' + TT4fDb.Guard(pLib) + '"';
  for var Mode: string in ['json', 'text'] do
  begin
    var Best: Double:= MaxDouble;
    var Codes: string:= '';
    for var Run: Integer:= 1 to 2 do
    begin
      var Code: Cardinal;
      var Secs: Double;
      Drain(FExe, D5 + (if Mode = 'json' then ' --json' else ''), LongMs, Code, Secs);
      Codes:= Codes + (if Codes = '' then '' else ',') + IntToStr(Code);
      if (Code = 0) and (Secs < Best) then
        Best:= Secs;
    end;
    FRec.Add((if Mode = 'json' then IdBj else IdBt), Best < LimitS, 'best=' + IntToStr(Round(Best * 1000)) + ' ms; exit codes: ' + Codes);  // dl:ok magic-literal@9767 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
  end;
  var L4: TArray<string>:= ['proptree', '--qname', QTfdQuery, '--depth', '4', '--refs-as-leaves', '--no-write-back', '--json', '--db', pLib];
  var Sep: TOsRaw:= Raw(FExe, L4);
  var Code4: Cardinal;
  var Secs4: Double;
  var Mrg: TBytes:= Drain(FExe, 'proptree --qname ' + QTfdQuery + ' --depth 4 --refs-as-leaves --no-write-back --json --db "' + pLib + '"', LongMs, Code4, Secs4);
  var ErrTxt: string:= AsciiOf(Sep.StdErr);
  FRec.Add(IdL1, (ErrTxt.Trim = '') or C4Rx(ErrTxt, 'resolver:|note:'), 'stderr=' + ErrTxt.Trim);
  FRec.Add(IdL2, SameBytes(Mrg, Sep.StdErr + Sep.StdOut), Format('merged=%d B, stderr+stdout=%d B', [Length(Mrg), Length(Sep.StdErr) + Length(Sep.StdOut)]));
  var Nm: Integer:= NodeCount(AsciiOf(Mrg), -1);
  var Ns: Integer:= NodeCount(AsciiOf(Sep.StdOut), -2);  // dl:ok magic-literal@2feb -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
  FRec.Add(IdL3, (Nm = Ns) and (Ns > 0), Format('merged=%d separate=%d', [Nm, Ns]));
  if (OldD5Json <> '') or (OldExe <> '') then
  begin
    var C5: TArray<string>:= ['proptree', '--qname', QTfdQuery, '--depth', '5', '--refs-as-leaves', '--no-write-back', '--json', '--db', pLib];
    var OldSha: string:= (if OldD5Json <> '' then ShaOf(TFile.ReadAllBytes(OldD5Json)) else ShaOf(Raw(OldExe, C5).StdOut));
    var NewSha: string:= ShaOf(Raw(FExe, C5).StdOut);
    FRec.Add(IdC, OldSha = NewSha, 'old=' + OldSha + ' new=' + NewSha);
  end;
end;

procedure TOutSpeedScript.Run;
begin
  RunFixtureIndex;
  RunMerged;
  RunProgressAndHelp;
  RunOtherVerbs;
  var Lib: string:= (if TT3s5bLib.Available then TT3s5bLib.Path else '');
  RunConsole(Lib);
  if OldExe <> '' then
    RunShim;
  if (OldExe <> '') and (Lib <> '') then
    RunRealIdentity(Lib);
  if Lib <> '' then
    RunLibrarySpeed(Lib);
end;

procedure TDLT4fs12ProptreeOutputSpeedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs12-outspeed');
  try
    var Script: TOutSpeedScript:= TOutSpeedScript.Create(FRec, Fx);
    try
      Script.Run;
    finally
      Script.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs12ProptreeOutputSpeedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12ProptreeOutputSpeedTest.T1OutputSpeedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OutputSpeedCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs12ProptreeOutputSpeedTest);

end.
