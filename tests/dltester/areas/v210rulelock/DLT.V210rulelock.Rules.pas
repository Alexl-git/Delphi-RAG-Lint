unit DLT.V210rulelock.Rules;

/// <summary>2.1 lock-misuse rules: lock-release-kind-mismatch, lock-empty-region, lock-record-copied and
/// lock-on-unsuitable-object. The fixtures of tests\fixtures\v210\rulelock are copied to a scratch folder and indexed; per file a
/// lint with --db reports exactly the marked lines of each rule and nothing on any other line. lock-empty-region is OFF by
/// default, the other three are ON; none reports without an index, and OwnTypes.pas (project types that only look like locks) stays silent.</summary>
/// <remarks>Every engine call is a SPAWNED engine (DLT.T3s1.Common). Category v210rulelock.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Lock-misuse rule checks.</summary>
  [TestFixture]
  [Category('v210rulelock')]
  TDLV210RuleLockTest = class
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
    procedure T1LockCheck(const pId: string);
  end;

implementation

// positive-control: lock-empty-region
// positive-control: lock-on-unsuitable-object
// positive-control: lock-record-copied
// positive-control: lock-release-kind-mismatch

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.TwinKit,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4bs6.Rcg;

const
  RULE_KIND = 'lock-release-kind-mismatch';
  RULE_EMPTY = 'lock-empty-region';
  RULE_COPIED = 'lock-record-copied';
  RULE_OBJECT = 'lock-on-unsuitable-object';
  LOCK_RULES: array[0..3] of string = (RULE_KIND, RULE_EMPTY, RULE_COPIED, RULE_OBJECT);
  FIX_DIR = 'tests\fixtures\v210\rulelock';
  CFG_ON = '{ "enabled": ["lock-empty-region"] }';
  MARK_FIRE = '// FIRE$';
  MARK_KIND = '// FIRE-KIND$';
  MARK_NEXT = '// FIRE-NEXT$';  { the finding is on the next line: a comment behind the acquire would silence the rule }

type
  /// One expectation: the lines of FileName whose comment matches Mark are the findings of Rule.
  TLockCase = record
    FileName: string;
    Rule: string;
    Mark: string;
  end;

const
  CASES: array[0..5] of TLockCase = (
    (FileName: 'LockRelease.pas'; Rule: RULE_KIND; Mark: MARK_FIRE),
    (FileName: 'LockEmpty.pas'; Rule: RULE_EMPTY; Mark: MARK_NEXT),
    (FileName: 'LockCopy.pas'; Rule: RULE_COPIED; Mark: MARK_FIRE),
    (FileName: 'LockObject.pas'; Rule: RULE_OBJECT; Mark: MARK_FIRE),
    (FileName: 'SpringUse.pas'; Rule: RULE_KIND; Mark: MARK_KIND),
    (FileName: 'SpringUse.pas'; Rule: RULE_EMPTY; Mark: MARK_NEXT));
  FILES: array[0..6] of string = ('LockRelease.pas', 'LockEmpty.pas', 'LockCopy.pas', 'LockObject.pas', 'SpringUse.pas',
    'OwnTypes.pas', 'Spring.pas');

/// The marked lines of pFile as ' rule:line' words, for the cases that name the file.
function Expected(const pPath, pFile: string): string;
begin
  Result:= '';
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath);
  for var C: TLockCase in CASES do
    if C.FileName = pFile then
      for var I: Integer:= 0 to High(Lines) do
        if TRegEx.IsMatch(Lines[I], C.Mark) then Result:= Result + ' ' + C.Rule + ':' + IntToStr(if C.Mark = MARK_NEXT then I + 2 else I + 1);
end;

/// The findings of the four rules as ' rule:line' words, grouped by rule as Expected groups them.
function Reported(pFx: TC4Fx; const pArgs: array of string): string;
begin
  Result:= '';
  var Finds: TArray<TTwinFind>:= TT3.Finds(pFx, pArgs);
  for var Rule: string in LOCK_RULES do
  begin
    var Lines: TArray<string>:= nil;
    for var F: TTwinFind in Finds do
      if F.Rule = Rule then Lines:= Lines + [Format('%.5d', [F.Line])];
    TArray.Sort<string>(Lines);
    for var L: string in Lines do Result:= Result + ' ' + Rule + ':' + IntToStr(StrToInt(L));
  end;
end;

// positive-control: lock-release-kind-mismatch
// positive-control: lock-empty-region
// positive-control: lock-record-copied
// positive-control: lock-on-unsuitable-object
procedure TDLV210RuleLockTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v210rulelock');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    for var F: string in FILES do
      TFile.Copy(TDLPaths.Repo(TPath.Combine(FIX_DIR, F)), TPath.Combine(Src, F), True);
    var Db: string:= TT4fDb.Guard(Fx.P('locks.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('index of the fixtures exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode));
    var Cfg: string:= TT6Rcg.Cfg(Fx, 'on.json', CFG_ON);
    for var F: string in FILES do
    begin
      var Path: string:= TPath.Combine(Src, F);
      var Want: string:= Expected(Path, F);
      var Got: string:= Reported(Fx, ['lint', Path, '--db', Db, '--config', Cfg]);
      FRec.Add(F + ': the marked lines report and no other line does', Got = Want, 'want:' + Want + ' got:' + Got);
    end;
    var Release: string:= TPath.Combine(Src, 'LockRelease.pas');
    FRec.Add('without --db nothing reports', Reported(Fx, ['lint', Release, '--config', Cfg]) = '');
    FRec.Add('lock-empty-region reports nothing until it is enabled',
      Reported(Fx, ['lint', TPath.Combine(Src, 'LockEmpty.pas'), '--db', Db]) = '');
    FRec.Add('the other rules report without a config', Reported(Fx, ['lint', Release, '--db', Db]) = Expected(Release, 'LockRelease.pas'));
    TT6Rcg.Catalog(FRec, Fx, [
      TT6Rcg.Mk(RULE_KIND, '', '', 'bug-patterns', 'error', 1, True, [], '', ''),
      TT6Rcg.Mk(RULE_EMPTY, '', '', 'bug-patterns', 'warning', 1, False, [], '', ''),
      TT6Rcg.Mk(RULE_COPIED, '', '', 'bug-patterns', 'warning', 1, True, [], '', ''),
      TT6Rcg.Mk(RULE_OBJECT, '', '', 'bug-patterns', 'warning', 1, True, [], '', '')], False);
  finally
    Fx.Free;
  end;
end;

procedure TDLV210RuleLockTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV210RuleLockTest.T1LockCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LockCheck', [
    'index of the fixtures exits 0',
    'LockRelease.pas: the marked lines report and no other line does',
    'LockEmpty.pas: the marked lines report and no other line does',
    'LockCopy.pas: the marked lines report and no other line does',
    'LockObject.pas: the marked lines report and no other line does',
    'SpringUse.pas: the marked lines report and no other line does',
    'OwnTypes.pas: the marked lines report and no other line does',
    'Spring.pas: the marked lines report and no other line does',
    'without --db nothing reports',
    'lock-empty-region reports nothing until it is enabled',
    'the other rules report without a config',
    'rules lists lock-release-kind-mismatch (bug-patterns, error, enabled=true)',
    'rules lists lock-empty-region (bug-patterns, warning, enabled=false)',
    'rules lists lock-record-copied (bug-patterns, warning, enabled=true)',
    'rules lists lock-on-unsuitable-object (bug-patterns, warning, enabled=true)']);
  TDUnitX.RegisterTestFixture(TDLV210RuleLockTest);

end.
