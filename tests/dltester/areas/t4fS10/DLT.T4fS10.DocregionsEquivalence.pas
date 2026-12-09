unit DLT.T4fS10.DocregionsEquivalence;

/// <summary>Twin of run_docregions_equivalence.ps1 (E-TDOCREGIONS-RFC): the TDocRegions split is behaviour-preserving, i.e. an ARCHIVED engine built BEFORE the split (env DL_DOCREGIONS_OLD_EXE) and the engine under test print BYTE-EQUAL output for every `document` mode that runs the region engine (--json, text, --stubs, --stubs --json, --strip, --strip --json) on the real project indexes of DataCopy, YADF and TableTools370P. Controls: determinism (the old engine twice on the first project is byte-equal), positive (--no-seealso must differ) and non-empty (every compared output is larger than 2 bytes).</summary>
/// <remarks>Twin of run_docregions_equivalence.ps1. 38 checks (3 projects x 6 modes x 2 + 2 controls), 1:1 with the runner; with no archived old engine the runner SKIPs (exit 77) and so does every check here (SKIP-ARM). Each project DB is a SCRATCH COPY made with TT4fDb.ScratchCopy (one at a time, never the real file; deleted after its project); both engines get --db &lt;copy&gt; and every run is a dry run. Output is captured as RAW bytes into a file (a CreateProcess with a redirected stdout handle, as Start-Process -RedirectStandardOutput does) and compared by SHA-256, so a changed byte is never hidden by text decoding. Category t4fS10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_docregions_equivalence.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10DocregionsEquivalenceTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S10DocregionsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  OldExeVar = 'DL_DOCREGIONS_OLD_EXE';
  IdDeterminism = 'CONTROL determinism: old twice is byte-equal';
  IdPositive = 'CONTROL positive: --no-seealso output differs (the comparison can fail)';
  RunTimeoutMs = 900000;
  MinBytes = 2;
  ProjectPairs: array[0..2, 0..1] of string = (
    ('C:\Projects\DataCopy\DataCopy.dproj', 'C:\Projects\DataCopy\_D-RAG\DataCopy.sqlite'),  // dl:ok hardcoded-absolute-path@0138 -- REVIEWED 2026-12-09 DTEST4F: the runner's own real-project list / the machine Graphviz install; read-only, never written
    ('C:\Projects\YADF\YADF.dproj', 'C:\Projects\YADF\_D-RAG\YADF.sqlite'),  // dl:ok hardcoded-absolute-path@e280 -- REVIEWED 2026-12-09 DTEST4F: the runner's own real-project list / the machine Graphviz install; read-only, never written
    ('C:\Projects\TableTools\TableTools370P.dproj', 'C:\Projects\TableTools\_D-RAG\TableTools370P.sqlite'));  // dl:ok hardcoded-absolute-path@581d -- REVIEWED 2026-12-09 DTEST4F: the runner's own real-project list / the machine Graphviz install; read-only, never written
  ModeNames: array[0..5] of string = ('merge', 'merge-text', 'stubs', 'stubs-text', 'strip', 'strip-text');

type
  /// <summary>One raw run: SHA-256 of the stdout bytes, their length, the exit code.</summary>
  TRaw = record
    Sha: string;
    Len: Integer;
    Exit: Integer;
  end;

function ModeArgs(pIdx: Integer): TArray<string>;
begin
  case pIdx of
    0: Result:= ['--json'];  // dl:ok case-magic-numbers@8a3e -- REVIEWED 2026-12-09 DTEST4F: mode index of the runner's ordered mode table
    1: Result:= [];  // dl:ok case-magic-numbers@c5e3 -- REVIEWED 2026-12-09 DTEST4F: mode index of the runner's ordered mode table
    2: Result:= ['--stubs', '--json'];  // dl:ok case-magic-numbers@aa5f -- REVIEWED 2026-12-09 DTEST4F: mode index of the runner's ordered mode table
    3: Result:= ['--stubs'];  // dl:ok case-magic-numbers@a938 -- REVIEWED 2026-12-09 DTEST4F: mode index of the runner's ordered mode table
    4: Result:= ['--strip', '--json'];  // dl:ok case-magic-numbers@ae76 -- REVIEWED 2026-12-09 DTEST4F: mode index of the runner's ordered mode table
  else Result:= ['--strip'];
  end;
end;

function Cat(const pA, pB: array of string): TArray<string>;
begin
  SetLength(Result, Length(pA) + Length(pB));
  for var I: Integer:= 0 to High(pA) do Result[I]:= pA[I];
  for var I: Integer:= 0 to High(pB) do Result[Length(pA) + I]:= pB[I];
end;

{ Runs pExe with stdout redirected into pOutFile as raw bytes (stderr and stdin to NUL); returns the exit code, -1 on timeout. }
function RunToFile(const pExe: string; const pArgs: array of string; const pCwd, pOutFile: string): Integer;
begin
  var SA: TSecurityAttributes;
  SA.nLength:= SizeOf(SA);
  SA.lpSecurityDescriptor:= nil;
  SA.bInheritHandle:= True;
  var HOut: THandle:= CreateFile(PChar(pOutFile), GENERIC_WRITE, FILE_SHARE_READ, @SA, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  if HOut = INVALID_HANDLE_VALUE then RaiseLastOSError;
  var HIn: THandle:= CreateFile('NUL', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, OPEN_EXISTING, 0, 0);
  var HErr: THandle:= CreateFile('NUL', GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, OPEN_EXISTING, 0, 0);
  try
    var Cmd: string:= TDLProcess.QuoteArg(pExe);
    for var A: string in pArgs do Cmd:= Cmd + ' ' + TDLProcess.QuoteArg(A);
    UniqueString(Cmd);
    var SI: TStartupInfo;
    ZeroMemory(@SI, SizeOf(SI));
    SI.cb:= SizeOf(SI);
    SI.dwFlags:= STARTF_USESTDHANDLES;
    SI.hStdInput:= HIn;
    SI.hStdOutput:= HOut;
    SI.hStdError:= HErr;
    var PI: TProcessInformation;
    if not CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, PChar(pCwd), SI, PI) then RaiseLastOSError;
    try
      if WaitForSingleObject(PI.hProcess, RunTimeoutMs) = WAIT_TIMEOUT then
      begin
        TerminateProcess(PI.hProcess, 1);
        WaitForSingleObject(PI.hProcess, 10000);  // dl:ok large-magic-number@4aad, magic-literal@4aad -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
        Exit(-1);
      end;
      var Code: DWORD:= 0;
      GetExitCodeProcess(PI.hProcess, Code);
      Result:= Integer(Code);
    finally
      CloseHandle(PI.hThread);
      CloseHandle(PI.hProcess);
    end;
  finally
    CloseHandle(HOut);
    CloseHandle(HIn);
    CloseHandle(HErr);
  end;
end;

function Sha256(const pBytes: TBytes): string;
begin
  var H: THashSHA2:= THashSHA2.Create;
  H.Update(pBytes);
  Result:= H.HashAsString;
end;

function RawRun(const pExe, pWork, pTag: string; const pArgs: array of string): TRaw;
begin
  var OutFile: string:= TPath.Combine(pWork, pTag + '.out');
  Result.Exit:= RunToFile(pExe, pArgs, pWork, OutFile);
  var B: TBytes:= TFile.ReadAllBytes(OutFile);
  Result.Len:= Length(B);
  Result.Sha:= Sha256(B);
end;

function ShaOfFile(const pPath: string): string;
begin
  Result:= Sha256(TFile.ReadAllBytes(pPath));
end;

procedure TDLT4fS10DocregionsEquivalenceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var OldExe: string:= GetEnvironmentVariable(OldExeVar);
  if Trim(OldExe) = '' then
  begin
    FSkip:= 'no archived old engine (' + OldExeVar + ')';
    Exit;
  end;
  var NewExe: string:= TT3.Exe;
  if not TFile.Exists(OldExe) then raise EFileNotFoundException.Create('FATAL: exe not found: ' + OldExe);
  if SameText(TPath.GetFullPath(OldExe), TPath.GetFullPath(NewExe)) then raise EInOutError.Create('FATAL: OldExe and NewExe are the same file: ' + OldExe);
  if ShaOfFile(OldExe) = ShaOfFile(NewExe) then raise EInOutError.Create('FATAL: OldExe and NewExe are byte-identical: ' + OldExe);
  var Fx: TC4Fx:= TC4Fx.Create('t4fS10-docregions');
  try
    var Work: string:= Fx.Work;
    var First: Boolean:= True;
    for var PI: Integer:= 0 to High(ProjectPairs) do
    begin
      var Proj: string:= ProjectPairs[PI, 0];
      var RealDb: string:= ProjectPairs[PI, 1];
      var Name: string:= TPath.GetFileNameWithoutExtension(Proj);
      if not TFile.Exists(Proj) or not TFile.Exists(RealDb) then raise EFileNotFoundException.Create('FATAL: missing ' + Proj + ' or ' + RealDb);
      var ScratchDb: string:= TT4fDb.ScratchCopy(RealDb, Work);
      try
        for var MI: Integer:= 0 to High(ModeNames) do
        begin
          var A: TArray<string>:= Cat(['document', '--project', Proj, '--db', TT4fDb.Guard(ScratchDb)], ModeArgs(MI));
          var O: TRaw:= RawRun(OldExe, Work, Name + '-' + ModeNames[MI] + '-old', A);
          var N: TRaw:= RawRun(NewExe, Work, Name + '-' + ModeNames[MI] + '-new', A);
          FRec.Add(Name + ' ' + ModeNames[MI] + ' non-empty', (O.Len > MinBytes) and (N.Len > MinBytes), 'old=' + IntToStr(O.Len) + ' new=' + IntToStr(N.Len) + ' bytes');
          FRec.Add(Name + ' ' + ModeNames[MI] + ' BYTE-EQUAL old vs new', (O.Sha = N.Sha) and (O.Exit = N.Exit),
            'sha old=' + Copy(O.Sha, 1, 12) + ' new=' + Copy(N.Sha, 1, 12) + ' exit ' + IntToStr(O.Exit) + '/' + IntToStr(N.Exit));  // dl:ok magic-literal@54df -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
        end;
        if First then
        begin
          First:= False;
          var Base: TArray<string>:= ['document', '--project', Proj, '--db', ScratchDb];
          var O2: TRaw:= RawRun(OldExe, Work, Name + '-merge-old2', Base);
          var O1: TBytes:= TFile.ReadAllBytes(TPath.Combine(Work, Name + '-merge-text-old.out'));
          FRec.Add(IdDeterminism, (O2.Len = Length(O1)) and (O2.Sha = Sha256(O1)), 'len=' + IntToStr(O2.Len));
          var C: TRaw:= RawRun(OldExe, Work, Name + '-noseealso-old', Cat(Base, ['--no-seealso']));
          FRec.Add(IdPositive, (C.Len > MinBytes) and (C.Sha <> O2.Sha), 'len=' + IntToStr(C.Len) + ' vs ' + IntToStr(O2.Len));
        end;
      finally
        TFile.Delete(ScratchDb);
      end;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fS10DocregionsEquivalenceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10DocregionsEquivalenceTest.T1S10DocregionsCheck(const pId: string);
begin
  if FSkip <> '' then
  begin
    Assert.Pass('SKIP: run_docregions_equivalence: ' + FSkip);
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

procedure RegisterIds;
begin
  var Ids: TList<string>:= TList<string>.Create;
  try
    for var PI: Integer:= 0 to High(ProjectPairs) do
    begin
      var Name: string:= TPath.GetFileNameWithoutExtension(ProjectPairs[PI, 0]);
      for var MI: Integer:= 0 to High(ModeNames) do
      begin
        Ids.Add(Name + ' ' + ModeNames[MI] + ' non-empty');
        Ids.Add(Name + ' ' + ModeNames[MI] + ' BYTE-EQUAL old vs new');
      end;
      if PI = 0 then
      begin
        Ids.Add(IdDeterminism);
        Ids.Add(IdPositive);
      end;
    end;
    TC4Registry.Add('T1S10DocregionsCheck', Ids.ToArray);
  finally
    Ids.Free;
  end;
end;

initialization
  RegisterIds;
  TDUnitX.RegisterTestFixture(TDLT4fS10DocregionsEquivalenceTest);

end.
