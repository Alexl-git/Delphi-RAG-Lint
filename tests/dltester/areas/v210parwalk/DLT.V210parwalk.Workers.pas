unit DLT.V210parwalk.Workers;

/// <summary>2.1 PARWALK: the index walk with extraction workers (--workers N) writes exactly the rows of
/// the one-thread walk, survives a failing worker without hanging, caps the pool, and switches the
/// memory manager only when workers run.</summary>
/// <remarks>New test (no PowerShell runner). Every engine call is spawned (TDLProcess) so the engine's
/// own memory-manager decision (src\cli\DRagLint.CLI.HeapMM.pas, first unit of drag-lint.dpr) is what
/// is tested. Corpus: a copy of src\delphi-plugin plus three generated units, one of them including an
/// .inc from two hosts (the walk drains its queue before such an include). Runs at 1, 4, 6 and 8
/// workers; above 1 the test seam DRAGLINT_INDEX_TEST_WORKER_JITTER (up to 3 ms before each
/// extraction) makes the workers finish out of walk order, so a store that does not follow walk order
/// changes ids and fails the row comparison. The comparison covers every ordinary table and every
/// column, ids included, both directions; left out are the clocks: files.parsed_at and the schema_meta
/// keys indexed_at_unix, prop_types_filled, concept_derived_stamp_unix. Pool proof: DRAGLINT_PROFILE
/// prints "INDEX WORKERS: N, memory manager: rtl|process heap". Category v210parwalk.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Extraction workers: row identity, failure, cap, memory manager.</summary>
  [TestFixture]
  [Category('v210parwalk')]
  TDLV210parwalkWorkersTest = class
  strict private
    FWork  : string;
    FCorpus: string;
    FOut   : array[0..3] of string;  { 1, 4, 6, 8 workers: stdout + stderr }
    FExit  : array[0..3] of Integer;
    FDiff  : array[1..3] of string;  { against the 1-worker DB; '' = identical }
    FFail  : string;
    FFailTimedOut: Boolean;
    FFailFiles   : Integer;
    FBaseFiles   : Integer;
    FFailHasLeaf : Boolean;
    FFailExit    : Integer;
    FLastOut     : string;
    FLastExit    : Integer;
    FLastTimedOut: Boolean;
    FCapOut: string;
    function DbOf(pIndex: Integer): string;
  public
    /// <summary>Builds the corpus, runs the walk at 1/4/6/8 workers, a failing run and a cap run.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every run at 1/4/6/8 workers exits 0.</summary>
    [Test] procedure AllRunsExitZero;
    /// <summary>Each run reports the worker count it asked for (capped to the logical processors - 2).</summary>
    [Test] procedure PoolRunsAtTheRequestedCount;
    /// <summary>4 workers: every row of the 1-worker DB, ids included.</summary>
    [Test] procedure FourWorkersRowsIdentical;
    /// <summary>6 workers: every row of the 1-worker DB, ids included.</summary>
    [Test] procedure SixWorkersRowsIdentical;
    /// <summary>8 workers: every row of the 1-worker DB, ids included.</summary>
    [Test] procedure EightWorkersRowsIdentical;
    /// <summary>One worker keeps the RTL memory manager; more than one runs on the process heap.</summary>
    [Test] procedure MemoryManagerOnlyWithWorkers;
    /// <summary>A worker that fails on one file: the run ends (no hang) and its output names that file.</summary>
    [Test] procedure WorkerFailureNamesTheFileWithoutHang;
    /// <summary>A worker failure mid-walk is the one-thread SKIP of that file (exit 0): the line names the
    /// failed file, never the file the walk was at.</summary>
    [Test] procedure WorkerFailureIsTheSkipOfThatFile;
    /// <summary>A worker failure on the walk's last file (met by the final drain) is a SKIP too, not FATAL.</summary>
    [Test] procedure WorkerFailureOnTheLastFileIsASkip;
    /// <summary>A worker failure loses that one file only: every other file is stored.</summary>
    [Test] procedure WorkerFailureLosesOnlyThatFile;
    /// <summary>--workers 999 is capped to the logical processors - 2 (at least 1), in the 32-bit engine also to 8 (2.16).</summary>
    [Test] procedure PoolIsCapped;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  Winapi.Windows,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Companions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  WORKER_COUNTS: array[0..3] of Integer = (1, 4, 6, 8);
  ENGINE_TIMEOUT_MS = 600_000;
  FAIL_TIMEOUT_MS   = 300_000;
  JITTER_MS         = '3';
  CAP_REQUEST       = '999';
  CPU_RESERVE       = 2;
  FAIL_LEAF         = 'PwFailMe.pas';
  FAIL_LINE_TAIL    = 'EIndexWorkerFailed: forced worker failure (DRAGLINT_INDEX_TEST_WORKER_FAIL)';
  CLOCK_KEYS        = '''indexed_at_unix'', ''prop_types_filled'', ''concept_derived_stamp_unix''';
  ENV_PROFILE = 'DRAGLINT_PROFILE';
  ENV_JITTER  = 'DRAGLINT_INDEX_TEST_WORKER_JITTER';
  ENV_FAIL    = 'DRAGLINT_INDEX_TEST_WORKER_FAIL';
  CRLF = #13#10;

procedure SetEnv(const pName, pValue: string);
begin
  if pValue = '' then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

function RunIndex(const pWork, pCorpus, pDb, pWorkers: string; pTimeoutMs: Cardinal): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, ['index', pCorpus, '--db', pDb, '--workers', pWorkers], pWork, pTimeoutMs);
end;

{ The "INDEX WORKERS: N, memory manager: X" line's N; -1 when it is not there. }
function ReportedWorkers(const pOut: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pOut, 'INDEX WORKERS: (\d+), memory manager: ([a-z ]+)');
  Result:= if M.Success then StrToInt(M.Groups[1].Value) else -1;
end;

function ReportedManager(const pOut: string): string;
begin
  var M: TMatch:= TRegEx.Match(pOut, 'INDEX WORKERS: (\d+), memory manager: ([a-z ]+)');
  Result:= if M.Success then M.Groups[2].Value else '(no INDEX WORKERS line)';
end;

function Capped(pRequested: Integer): Integer;
begin
  Result:= Max(1, Min(pRequested, TThread.ProcessorCount - CPU_RESERVE));
end;

function OpenDb(const pDb: string): TFDConnection;
begin
  Result:= TFDConnection.Create(nil);
  try
    Result.DriverName:= 'SQLite';
    Result.Params.Values['Database']:= pDb;
    Result.LoginPrompt:= False;
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

function Scalar(pConn: TFDConnection; const pSql: string): Int64;
begin
  Result:= pConn.ExecSQLScalar(pSql);
end;

{ Every ordinary table of pA against pB, every column, both directions. '' = identical; else one line per
  differing table. }
function CompareDbs(const pA, pB: string): string;
var
  Tables, Cols: TStringList;
begin
  Result:= '';
  if not (TFile.Exists(pA) and TFile.Exists(pB)) then
    Exit('DB missing: ' + pA + ' / ' + pB);
  var C: TFDConnection:= OpenDb(pA);
  Tables:= TStringList.Create;
  Cols:= TStringList.Create;
  try
    C.ExecSQL('ATTACH DATABASE ''' + pB.Replace('''', '''''') + ''' AS o');
    var Q: TFDQuery:= TFDQuery.Create(nil);
    try
      Q.Connection:= C;
      Q.Open('SELECT name FROM main.sqlite_master WHERE type = ''table'' AND sql NOT LIKE ''CREATE VIRTUAL%'' ' +
             'AND name NOT LIKE ''sqlite_%'' ORDER BY name');
      while not Q.Eof do
      begin
        Tables.Add(Q.Fields[0].AsString);
        Q.Next;
      end;
      Q.Close;
      var NB: Int64:= Scalar(C, 'SELECT count(*) FROM o.sqlite_master WHERE type = ''table'' AND sql NOT LIKE ''CREATE VIRTUAL%'' ' +
                                'AND name NOT LIKE ''sqlite_%''');
      if NB <> Tables.Count then
        Result:= Result + Format('table count %d / %d', [Tables.Count, NB]) + CRLF;
      for var T: string in Tables do
      begin
        Cols.Clear;
        Q.Open('SELECT name FROM pragma_table_info(''' + T + ''')');  // dl:ok query-in-loop@5ec1 -- REVIEWED 2026-12-20 PARWALK2: one column list per table of a scratch DB
        while not Q.Eof do
        begin
          { 2.1 STAMPHASH: files.size carries a clock bit (-(size+1) = read inside the write second), so
            only its byte count is compared; parsed_at is a clock. }
          if (T = 'files') and (Q.Fields[0].AsString = 'size') then
            Cols.Add('CASE WHEN "size" < 0 THEN -"size" - 1 ELSE "size" END')
          else if not ((T = 'files') and (Q.Fields[0].AsString = 'parsed_at')) then
            Cols.Add('"' + Q.Fields[0].AsString + '"');
          Q.Next;
        end;
        Q.Close;
        var Where: string:= '';
        if (T = 'schema_meta') and (Cols.Count > 0) then
          Where:= ' WHERE ' + Cols[0] + ' NOT IN (' + CLOCK_KEYS + ')';
        var Sel: string:= 'SELECT ' + string.Join(',', Cols.ToStringArray) + ' FROM %s."' + T + '"' + Where;
        var SelA: string:= Format(Sel, ['main']);
        var SelB: string:= Format(Sel, ['o']);
        var CA: Int64:= Scalar(C, 'SELECT count(*) FROM (' + SelA + ')');
        var CB: Int64:= Scalar(C, 'SELECT count(*) FROM (' + SelB + ')');
        var OnlyA: Int64:= Scalar(C, 'SELECT count(*) FROM (' + SelA + ' EXCEPT ' + SelB + ')');
        var OnlyB: Int64:= Scalar(C, 'SELECT count(*) FROM (' + SelB + ' EXCEPT ' + SelA + ')');
        if (CA <> CB) or (OnlyA <> 0) or (OnlyB <> 0) then
          Result:= Result + Format('%s rows %d / %d, only in 1-worker DB %d, only in N-worker DB %d', [T, CA, CB, OnlyA, OnlyB]) + CRLF;
      end;
    finally
      Q.Free;
    end;
    C.ExecSQL('DETACH DATABASE o');
  finally
    Cols.Free;
    Tables.Free;
    C.Free;
  end;
end;

function FileRows(const pDb: string): Integer;
begin
  Result:= -1;
  if not TFile.Exists(pDb) then Exit;
  var C: TFDConnection:= OpenDb(pDb);
  try
    Result:= Scalar(C, 'SELECT count(*) FROM files');
  finally
    C.Free;
  end;
end;

function HasFileRow(const pDb, pLeaf: string): Boolean;
begin
  Result:= False;
  if not TFile.Exists(pDb) then Exit;
  var C: TFDConnection:= OpenDb(pDb);
  try
    Result:= Scalar(C, 'SELECT count(*) FROM files WHERE lower(path) LIKE ''%\' + LowerCase(pLeaf) + '''') > 0;
  finally
    C.Free;
  end;
end;

function UnitText(const pName, pBody: string): string;
begin
  Result:= 'unit ' + pName + ';' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'function ' + pName + 'Value: Integer;' + CRLF +
    CRLF + 'implementation' + CRLF + CRLF + pBody + CRLF + 'function ' + pName + 'Value: Integer;' + CRLF + 'begin' + CRLF +
    '  Result := 42;' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF;
end;

function TDLV210parwalkWorkersTest.DbOf(pIndex: Integer): string;
begin
  Result:= TPath.Combine(FWork, Format('w%d.sqlite', [WORKER_COUNTS[pIndex]]));
end;

procedure TDLV210parwalkWorkersTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v210parwalk');
  FCorpus:= TPath.Combine(FWork, 'corpus');
  TDirectory.Copy(TDLPaths.Repo('src\delphi-plugin'), TPath.Combine(FCorpus, 'plugin'));
  var Gen: string:= TPath.Combine(FCorpus, 'gen');
  TDirectory.CreateDirectory(Gen);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Gen, 'PwShared.inc'),
    '{$IFDEF PW_HOST_A}' + CRLF + 'const PwHostConst = 1;' + CRLF + '{$ELSE}' + CRLF + 'const PwHostConst = 2;' + CRLF + '{$ENDIF}' + CRLF);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Gen, 'PwHostA.pas'), UnitText('PwHostA', '{$DEFINE PW_HOST_A}' + CRLF + '{$I PwShared.inc}' + CRLF));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Gen, 'PwHostB.pas'), UnitText('PwHostB', '{$I PwShared.inc}' + CRLF));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Gen, FAIL_LEAF), UnitText(TPath.GetFileNameWithoutExtension(FAIL_LEAF), ''));
  SetEnv(ENV_PROFILE, '1');
  try
    for var I: Integer:= Low(WORKER_COUNTS) to High(WORKER_COUNTS) do
    begin
      SetEnv(ENV_JITTER, if WORKER_COUNTS[I] > 1 then JITTER_MS else '');
      var R: TDLProcResult:= RunIndex(FWork, FCorpus, DbOf(I), IntToStr(WORKER_COUNTS[I]), ENGINE_TIMEOUT_MS);
      FOut[I]:= R.Both;
      FExit[I]:= R.ExitCode;
    end;
    SetEnv(ENV_JITTER, '');
    for var I: Integer:= 1 to High(WORKER_COUNTS) do
      FDiff[I]:= CompareDbs(DbOf(0), DbOf(I));
    FBaseFiles:= FileRows(DbOf(0));

    SetEnv(ENV_FAIL, FAIL_LEAF);
    var FailDb: string:= TPath.Combine(FWork, 'fail.sqlite');
    var F: TDLProcResult:= RunIndex(FWork, FCorpus, FailDb, '4', FAIL_TIMEOUT_MS);
    SetEnv(ENV_FAIL, '');
    FFail:= F.Both;
    FFailTimedOut:= F.TimedOut;
    FFailFiles:= FileRows(FailDb);
    FFailHasLeaf:= HasFileRow(FailDb, FAIL_LEAF);
    FFailExit:= F.ExitCode;
    var Last: string:= TPath.Combine(FWork, 'last');
    TDirectory.CreateDirectory(Last);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Last, FAIL_LEAF), UnitText(TPath.GetFileNameWithoutExtension(FAIL_LEAF), ''));
    SetEnv(ENV_FAIL, FAIL_LEAF);
    var LR: TDLProcResult:= RunIndex(FWork, Last, TPath.Combine(FWork, 'last.sqlite'), '4', FAIL_TIMEOUT_MS);
    SetEnv(ENV_FAIL, '');
    FLastOut:= LR.Both;
    FLastExit:= LR.ExitCode;
    FLastTimedOut:= LR.TimedOut;

    FCapOut:= RunIndex(FWork, Gen, TPath.Combine(FWork, 'cap.sqlite'), CAP_REQUEST, ENGINE_TIMEOUT_MS).Both;
  finally
    SetEnv(ENV_PROFILE, '');
    SetEnv(ENV_JITTER, '');
    SetEnv(ENV_FAIL, '');
  end;
end;

procedure TDLV210parwalkWorkersTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV210parwalkWorkersTest.AllRunsExitZero;
begin
  for var I: Integer:= Low(WORKER_COUNTS) to High(WORKER_COUNTS) do
    Assert.AreEqual(0, FExit[I], Format('%d workers: exit %d; %s', [WORKER_COUNTS[I], FExit[I], FOut[I]]));
end;

procedure TDLV210parwalkWorkersTest.PoolRunsAtTheRequestedCount;
begin
  for var I: Integer:= Low(WORKER_COUNTS) to High(WORKER_COUNTS) do
    Assert.AreEqual(Capped(WORKER_COUNTS[I]), ReportedWorkers(FOut[I]),
      Format('--workers %d on %d logical processors', [WORKER_COUNTS[I], TThread.ProcessorCount]));
end;

procedure TDLV210parwalkWorkersTest.FourWorkersRowsIdentical;
begin
  Assert.AreEqual('', FDiff[1], '4 workers vs 1');
end;

procedure TDLV210parwalkWorkersTest.SixWorkersRowsIdentical;
begin
  Assert.AreEqual('', FDiff[2], '6 workers vs 1');
end;

procedure TDLV210parwalkWorkersTest.EightWorkersRowsIdentical;
begin
  Assert.AreEqual('', FDiff[3], '8 workers vs 1');
end;

procedure TDLV210parwalkWorkersTest.MemoryManagerOnlyWithWorkers;
begin
  Assert.AreEqual('rtl', ReportedManager(FOut[0]), '1 worker');
  for var I: Integer:= 1 to High(WORKER_COUNTS) do
    if Capped(WORKER_COUNTS[I]) > 1 then
      Assert.AreEqual('process heap', ReportedManager(FOut[I]), Format('%d workers', [WORKER_COUNTS[I]]));
end;

procedure TDLV210parwalkWorkersTest.WorkerFailureNamesTheFileWithoutHang;
begin
  Assert.IsFalse(FFailTimedOut, 'the failing run hung until the timeout');
  Assert.IsTrue(FFail.Contains('\' + FAIL_LEAF) and FFail.Contains('forced worker failure'),
    'output does not name ' + FAIL_LEAF + ' with the forced failure: ' + FFail);
end;

function SkipLines(const pOut: string): TArray<string>;
begin
  Result:= [];
  for var L: string in pOut.Replace(#13#10, #10).Split([#10]) do
    if L.StartsWith('  SKIP ') then
      Result:= Result + [L];
end;

procedure TDLV210parwalkWorkersTest.WorkerFailureIsTheSkipOfThatFile;
begin
  var Skips: TArray<string>:= SkipLines(FFail);
  Assert.AreEqual(1, Integer(Length(Skips)), 'SKIP lines: ' + string.Join(' | ', Skips));
  var Expected: string:= '  SKIP ' + TPath.Combine(TPath.Combine(FCorpus, 'gen'), FAIL_LEAF) + ': ' + FAIL_LINE_TAIL;
  Assert.AreEqual(Expected, Skips[0]);
  Assert.AreEqual(0, FFailExit, 'exit of the failing run: ' + FFail);
end;

procedure TDLV210parwalkWorkersTest.WorkerFailureOnTheLastFileIsASkip;
begin
  Assert.IsFalse(FLastTimedOut, 'the run hung until the timeout');
  Assert.AreEqual(0, FLastExit, 'exit: ' + FLastOut);
  var Skips: TArray<string>:= SkipLines(FLastOut);
  Assert.AreEqual(1, Integer(Length(Skips)), 'SKIP lines: ' + FLastOut);
  var Expected: string:= '  SKIP ' + TPath.Combine(TPath.Combine(FWork, 'last'), FAIL_LEAF) + ': ' + FAIL_LINE_TAIL;
  Assert.AreEqual(Expected, Skips[0]);
end;

procedure TDLV210parwalkWorkersTest.WorkerFailureLosesOnlyThatFile;
begin
  Assert.IsFalse(FFailHasLeaf, FAIL_LEAF + ' was stored although its extraction failed');
  Assert.AreEqual(FBaseFiles - 1, FFailFiles, 'files stored by the failing run vs the 1-worker run - 1');
end;

procedure TDLV210parwalkWorkersTest.PoolIsCapped;
const
  MOST_32 = 8;
begin
  Assert.AreEqual(Capped(if TDLCompanions.EngineIs32Bit then MOST_32 else StrToInt(CAP_REQUEST)), ReportedWorkers(FCapOut), '--workers ' + CAP_REQUEST + ': ' + FCapOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210parwalkWorkersTest);

end.
