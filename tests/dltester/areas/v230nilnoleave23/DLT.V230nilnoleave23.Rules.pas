unit DLT.V230nilnoleave23.Rules;

/// <summary>nil-test-does-not-leave: `if X = nil then Log('x'); X.Run;` -- the reference is tested and not handled.</summary>
/// <remarks>The fixture folder tests\lint-project\nilnoleave is indexed on its own, then lint-all runs with an empty
/// config. A line marked // HIT must carry the rule; every other line must not: Exit, Exit(False), raise, Abort, Break,
/// Continue, an assignment, X passed to a call, a method of the unit that assigns the field, an else branch, a member call on the holder of a dotted reference, a later
/// guarded use, a lone Free, a compound condition, a `<> nil` test. The rule ships OFF. Category v230nilnoleave23.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines and the default state of nil-test-does-not-leave.</summary>
  [TestFixture]
  [Category('v230nilnoleave23')]
  TDLTV230NilNoLeaveRulesTest = class
  public
    /// <summary>The rule reports exactly the five HIT lines of uNilNoLeave (`= nil`, `not Assigned`, a begin..end
    /// branch, a field, a dotted reference) and none of the handled controls.</summary>
    [Test]
    procedure ReportsHitLinesOnly;
    /// <summary>The message names the tested reference and the line of the dereference.</summary>
    [Test]
    procedure NamesTheDereference;
    /// <summary>lint-all without --rule reports no nil-test-does-not-leave finding (the rule ships OFF).</summary>
    [Test]
    procedure OffByDefault;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE     = 'tests\lint-project\nilnoleave';
  UNIT_NAME   = 'uNilNoLeave';
  RULE_ID     = 'nil-test-does-not-leave';
  HIT_MARK    = '// HIT';
  HIT_COUNT   = 5;
  SHOWN_CHARS = 200;
  { fixture lines: the test of LocalHit and the X.Run that follows it }
  LINE_LOCAL_TEST = 67;
  LINE_LOCAL_DEREF = '68';

/// <summary>The findings of pRule in unit UNIT_NAME of a lint-all --json answer (a bare array): line -> message.</summary>
function RuleFindings(const pJson, pRule: string): TDictionary<Integer, string>;
begin
  Result:= TDictionary<Integer, string>.Create;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
      if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith(UNIT_NAME + '.pas', True) then
        Result.AddOrSetValue(F.GetValue<Integer>('start_line', 0), F.GetValue<string>('message', ''));
  finally
    Doc.Free;
  end;
end;

/// <summary>Indexes the fixture into a new work folder and runs lint-all; pOnlyRule = True adds --rule RULE_ID.</summary>
function LintFixture(const pWork: string; pOnlyRule: Boolean): string;
begin
  var Src: string:= TPath.Combine(pWork, 'src');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), Src);
  var Cfg: string:= TPath.Combine(pWork, 'empty.json');
  TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
  var Db: string:= TPath.Combine(pWork, 'm.sqlite');
  TDLEngine.Run(['index', Src, '--db', Db], pWork);
  var Args: TArray<string>:= ['lint-all', '--db', Db, '--json', '--quiet', '--config', Cfg, '--rules-dir', TDLPaths.Repo('rules')];
  if pOnlyRule then Args:= Args + ['--rule', RULE_ID];
  var R: TDLRunResult:= TDLEngine.Run(Args, pWork);
  Result:= R.StdOut;
end;

// positive-control: nil-test-does-not-leave
procedure TDLTV230NilNoLeaveRulesTest.ReportsHitLinesOnly;
begin
  var Work: string:= TDLWorkDir.New('v230nilnoleave23');
  try
    var Marks: TArray<string>:= nil;
    var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + UNIT_NAME + '.pas'));
    for var I: Integer:= 0 to High(Text) do
      if Text[I].Contains(HIT_MARK) then Marks:= Marks + [IntToStr(I + 1)];
    Assert.AreEqual<Integer>(HIT_COUNT, Length(Marks), 'fixture marks');
    var Want: string:= string.Join(',', Marks);
    var Found: TDictionary<Integer, string>:= RuleFindings(LintFixture(Work, True), RULE_ID);
    try
      var Lines: TArray<Integer>:= Found.Keys.ToArray;
      TArray.Sort<Integer>(Lines);
      var Got: TArray<string>:= nil;
      SetLength(Got, Length(Lines));
      for var L: Integer:= 0 to High(Lines) do Got[L]:= IntToStr(Lines[L]);
      Assert.AreEqual(Want, string.Join(',', Got), RULE_ID + ': finding lines vs HIT lines');
    finally
      Found.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV230NilNoLeaveRulesTest.NamesTheDereference;
begin
  var Work: string:= TDLWorkDir.New('v230nilnoleave23');
  try
    var Found: TDictionary<Integer, string>:= RuleFindings(LintFixture(Work, True), RULE_ID);
    try
      var Msg: string;
      Assert.IsTrue(Found.TryGetValue(LINE_LOCAL_TEST, Msg), 'LocalHit test line reported');
      Assert.Contains(Msg, 'X', 'message names the reference');
      Assert.Contains(Msg, 'line ' + LINE_LOCAL_DEREF, 'message names the dereference line');
    finally
      Found.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV230NilNoLeaveRulesTest.OffByDefault;
begin
  var Work: string:= TDLWorkDir.New('v230nilnoleave23');
  try
    var Found: TDictionary<Integer, string>:= RuleFindings(LintFixture(Work, False), RULE_ID);
    try
      Assert.AreEqual<Integer>(0, Found.Count, RULE_ID + ' must not run unless named with --rule');
    finally
      Found.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV230NilNoLeaveRulesTest);

end.
