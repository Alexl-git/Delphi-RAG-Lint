unit DLT.V210threadmore.Rules;

/// <summary>2.1 thread rules. The fixtures of tests\fixtures\v210\threadmore are copied to a scratch folder and indexed; per
/// file a lint with --db reports its rule on exactly the lines marked "// FIRE" and no thread rule anywhere else. Without an
/// index nothing reports, and rules --json lists every rule with its category, severity and default.</summary>
/// <remarks>Every engine call is a SPAWNED engine (DLT.T3s1.Common). Category v210threadmore.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Thread rule checks.</summary>
  [TestFixture]
  [Category('v210threadmore,v210threadmore2')]
  TDLV210ThreadMoreTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixtures and runs every engine call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ThreadCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.TwinKit,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4bs6.Rcg;

const
  FIX_DIR = 'tests\fixtures\v210\threadmore';
  MARK_FIRE = '// FIRE';
  RULE_NOT_RELEASED = 'criticalsection-not-released';
  CHECK_LOCK_DB = 'criticalsection-not-released: only a receiver with a lock type reports';
  CHECK_LOCK_NODB = 'criticalsection-not-released without --db: only a receiver declared with a known lock type reports';

type
  /// One rule: its fixture and its catalog row.
  TRuleCase = record
    Rule: string;
    FileName: string;
    Severity: string;
    Enabled: Boolean;
    Category: string;
  end;

const
  CASES: array[0..7] of TRuleCase = (
    (Rule: 'task-synchronize-deadlock'; FileName: 'WaitedSync.pas'; Severity: 'warning'; Enabled: False; Category: 'concurrency'),
    (Rule: 'field-written-under-read-lock'; FileName: 'ReadLockWrite.pas'; Severity: 'error'; Enabled: False; Category: 'bug-patterns'),
    (Rule: 'threadvar-set-in-initialization'; FileName: 'ThreadVarInit.pas'; Severity: 'warning'; Enabled: False; Category: 'concurrency'),
    (Rule: 'object-freed-while-task-runs'; FileName: 'TaskFree.pas'; Severity: 'warning'; Enabled: True; Category: 'concurrency'),
    (Rule: 'lock-taken-twice'; FileName: 'LockTwice.pas'; Severity: 'error'; Enabled: True; Category: 'bug-patterns'),
    (Rule: 'shared-database-component-in-thread'; FileName: 'SharedDb.pas'; Severity: 'warning'; Enabled: False; Category: 'concurrency'),
    (Rule: 'com-in-thread-without-coinitialize'; FileName: 'ComThread.pas'; Severity: 'warning'; Enabled: True; Category: 'concurrency'),
    (Rule: 'thread-execute-called-directly'; FileName: 'ExecDirect.pas'; Severity: 'warning'; Enabled: True; Category: 'concurrency'));

/// The marked lines of pPath as ' rule:line' words.
function Expected(const pPath, pRule: string): string;
begin
  Result:= '';
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].TrimRight.EndsWith(MARK_FIRE) then Result:= Result + ' ' + pRule + ':' + IntToStr(I + 1);
end;

/// The findings of the thread rules as ' rule:line' words in line order.
function Reported(pFx: TC4Fx; const pArgs: array of string): string;
begin
  Result:= '';
  var Words: TArray<string>:= nil;
  for var F: TTwinFind in TT3.Finds(pFx, pArgs) do
    for var C: TRuleCase in CASES do
      if F.Rule = C.Rule then Words:= Words + [Format('%.5d %s', [F.Line, F.Rule])];
  TArray.Sort<string>(Words);
  for var W: string in Words do Result:= Result + ' ' + W.Substring(6) + ':' + IntToStr(StrToInt(W.Substring(0, 5)));
end;

/// The findings of one rule as ' rule:line' words in line order.
function ReportedOf(pFx: TC4Fx; const pArgs: array of string; const pRule: string): string;
begin
  Result:= '';
  var Lines: TArray<Integer>:= nil;
  for var F: TTwinFind in TT3.Finds(pFx, pArgs) do
    if F.Rule = pRule then Lines:= Lines + [F.Line];
  TArray.Sort<Integer>(Lines);
  for var L: Integer in Lines do Result:= Result + ' ' + pRule + ':' + IntToStr(L);
end;

// positive-control: task-synchronize-deadlock
// positive-control: field-written-under-read-lock
// positive-control: threadvar-set-in-initialization
// positive-control: object-freed-while-task-runs
// positive-control: lock-taken-twice
// positive-control: shared-database-component-in-thread
// positive-control: com-in-thread-without-coinitialize
// positive-control: thread-execute-called-directly
procedure TDLV210ThreadMoreTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v210threadmore');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIX_DIR), '*.pas') do
      TFile.Copy(F, TPath.Combine(Src, TPath.GetFileName(F)), True);
    var Db: string:= TT4fDb.Guard(Fx.P('threads.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('index of the fixtures exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode));
    var On_: string:= '';
    for var C: TRuleCase in CASES do On_:= On_ + (if On_ = '' then '' else ', ') + '"' + C.Rule + '"';
    var Cfg: string:= TT6Rcg.Cfg(Fx, 'on.json', '{ "enabled": [' + On_ + '] }');
    var Silent: string:= '';
    for var C: TRuleCase in CASES do
    begin
      var Path: string:= TPath.Combine(Src, C.FileName);
      var Want: string:= Expected(Path, C.Rule);
      var Got: string:= Reported(Fx, ['lint', Path, '--db', Db, '--config', Cfg]);
      FRec.Add(C.Rule + ': exactly the marked lines report', (Want <> '') and (Got = Want), 'want:' + Want + ' got:' + Got);
      Silent:= Silent + Reported(Fx, ['lint', Path, '--config', Cfg]);
      TT6Rcg.Catalog(FRec, Fx, [TT6Rcg.Mk(C.Rule, '', '', C.Category, C.Severity, 1, C.Enabled, [], '', '')], False);
    end;
    FRec.Add('without --db nothing reports', Silent = '', 'got:' + Silent);
    var LockFile: string:= TPath.Combine(Src, 'LockNames.pas');
    var LockWant: string:= Expected(LockFile, RULE_NOT_RELEASED);
    var LockGot: string:= ReportedOf(Fx, ['lint', LockFile, '--db', Db], RULE_NOT_RELEASED);
    FRec.Add(CHECK_LOCK_DB, (LockWant <> '') and (LockGot = LockWant), 'want:' + LockWant + ' got:' + LockGot);
    LockGot:= ReportedOf(Fx, ['lint', LockFile], RULE_NOT_RELEASED);
    { without an index only the written type names count: neither the alias nor the descendant }
    LockWant:= '';
    for var I: Integer:= 0 to High(TFile.ReadAllLines(LockFile)) do
    begin
      var L: string:= TFile.ReadAllLines(LockFile)[I];
      if L.EndsWith(MARK_FIRE) and not L.Contains('FGate') and not L.Contains('FAlias') then
        LockWant:= LockWant + ' ' + RULE_NOT_RELEASED + ':' + IntToStr(I + 1);
    end;
    FRec.Add(CHECK_LOCK_NODB, LockGot = LockWant, 'want:' + LockWant + ' got:' + LockGot);
  finally
    Fx.Free;
  end;
end;

procedure TDLV210ThreadMoreTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV210ThreadMoreTest.T1ThreadCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// The check ids: two per rule plus the two common ones.
function CheckIds: TArray<string>;
begin
  Result:= ['index of the fixtures exits 0', 'without --db nothing reports', CHECK_LOCK_DB, CHECK_LOCK_NODB];
  for var C: TRuleCase in CASES do
    Result:= Result + [C.Rule + ': exactly the marked lines report',
      Format('rules lists %s (%s, %s, enabled=%s)', [C.Rule, C.Category, C.Severity, LowerCase(BoolToStr(C.Enabled, True))])];
end;

initialization
  TC4Registry.Add('T1ThreadCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLV210ThreadMoreTest);

end.