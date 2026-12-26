unit DLT.V290lintspeed29a.NarrowedRuns;

/// <summary>2.9 LINTSPEED29: a lint-all with --rule reports exactly the rows the full run reports for these rules, and does not
/// compute what they do not need. One rule per part that can be left out: each flow pass, the type checks, the query rules, the
/// dead-code checks, the rule groups, the project rules. A part that is left out by mistake makes its rule's check red.</summary>
/// <remarks>The unit of the fixture has at least one site of every rule named in RULES. Category v290lintspeed29a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Narrowed runs against the full run, on one small index.</summary>
  [TestFixture]
  [Category('v290lintspeed29a')]
  TDLTV290lintspeed29aNarrowedRunsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the unit, runs the full lint-all and the narrowed ones.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V290lintspeed29aCheck(const pId: string);
    /// <summary>The plan of a narrowed run holds no table of rules: a rule that nobody registered runs when it is listed, and is
    /// left out only when it is not listed or the run's filter drops it.</summary>
    [Test] procedure Plan_RunsARuleItDoesNotKnow;
  end;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DRagLint.Lint.RunPlan;

const
  ENV_PROFILE = 'DRAGLINT_PROFILE';
  SKIPPED     = 'skipped';
  { one rule for each part of the run that can be left out }
  RULES: array[0..21] of string = (
    'used-before-assignment', 'not-assigned-interface', 'function-result-not-set', 'out-param-not-set', 'double-free',
    'overwrite-before-read', 'write-only-local', 'split-variable', 'local-only-out-arg', 'dead-store-before-out-arg',
    'loop-var-after-loop', 'object-leak', 'string-equality-comparison', 'empty-except', 'unused-parameter',
    'random-without-randomize', 'member-could-be-private', 'unused-public-symbol', 'missing-doc', 'length-zero-compare',
    'maybe-used-before-assignment', 'maybe-object-leak');
  { more rules of the rule groups than the ten that had a pass each before 2.9; of four groups }
  GROUP_RULES = 'except-handler-order,exception-freed,inherited-order,inherited-wrong-method,' +
    'message-handler-without-inherited,inherited-without-ancestor,override-only-inherited,destroy-called-directly,' +
    'missing-inherited-call,random-without-randomize,member-could-be-private,method-could-be-static';
  MAX_GROUPS  = 8;  { four groups, each per file and per project }
  CHECK_RULE  = 'R alone as in the full run: ';
  IDS: array[0..12] of string = (
    'L a list of all these rules: the rows of the full run',
    'G a list of rule-group rules: the rows of the full run',
    'G a list of rule-group rules calls only the groups that have them',
    'F one flow rule: less than half of the solver runs of the full run',
    'T full run: the phases and the checks of the scan have run',
    'T a project rule alone: the per-file scan is skipped, with the reason',
    'T a flow rule alone: the flow checks ran, the rule groups and the project rules are skipped',
    'T --notices-file: the timings object has the phases',
    'T --timings changes nothing on stdout',
    'T without --timings there is no table',
    'a query rule that is OFF does not run its query', 'the same rule runs and reports when --enable or --rule names it',
    'a review marker that names an OFF query rule keeps its query running');
  CT_UNIT = '''
    unit uMany;

    interface

    uses
      System.Classes, System.SysUtils, System.StrUtils;

    type
      TBox = class
      private
        FSize: Integer;
      public
        procedure Grow;
      end;

      IThing = interface
        ['{0C9B2C1D-5D8E-4B1A-9D57-6E4B5B8C0A11}']
        procedure Go;
      end;

      TColor3 = (cRed, cGreen, cBlue);

      TMany = class(TObject)
      public
        Data: Integer;
        procedure NeverCalled;
        function Half(AValue: Integer; ALabel: string): Double;
      end;

    procedure FreedTwice;
    procedure ReadFirst;
    procedure OnlyWritten;
    procedure WrittenOver;
    procedure Leaks;
    procedure MayLeak(AFlag: Boolean);
    procedure SurelyLeaks;
    procedure SplitUse(AValue: Integer);
    procedure AfterLoop;
    function NoResult(AFlag: Boolean): Integer;
    procedure NoOut(AFlag: Boolean; out AValue: Integer);
    procedure OutOnly;
    procedure DeadBeforeOut;
    procedure NilInterface;
    procedure Compares(A, B: Double; const S: string; C: TColor3);
    procedure Swallows;

    implementation

    procedure Fill(out AValue: Integer);
    begin
      AValue := 5;
    end;

    procedure TMany.NeverCalled;
    begin
      Data := 1;
    end;

    function TMany.Half(AValue: Integer; ALabel: string): Double;
    begin
      Result := AValue / 2;
    end;

    procedure FreedTwice;
    var
      List: TStringList;
    begin
      List := TStringList.Create;
      List.Free;
      List.Free;
    end;

    procedure ReadFirst;
    var
      N: Integer;
    begin
      if N = 0 then
        Writeln('zero');
      N := 1;
      Writeln(N);
    end;

    procedure OnlyWritten;
    var
      N: Integer;
    begin
      N := 7;
    end;

    procedure WrittenOver;
    var
      N: Integer;
    begin
      N := Random(10);
      N := 2;
      Writeln(N);
    end;

    procedure Leaks;
    var
      List: TStringList;
    begin
      List := TStringList.Create;
      List.Add('x');
    end;

    procedure MayLeak(AFlag: Boolean);
    var
      List : TStringList;
      Total: Integer;
    begin
      List := TStringList.Create;
      if AFlag then
      begin
        Total := 1;
        List.Free;
      end;
      Writeln(Total);
    end;

    procedure TBox.Grow;
    begin
      Inc(FSize);
    end;

    { an own class, so no library is needed to know that its maker must free it }
    procedure SurelyLeaks;
    var
      Box: TBox;
    begin
      Box := TBox.Create;
      Box.Grow;
    end;

    procedure SplitUse(AValue: Integer);
    var
      Temp: Integer;
    begin
      Temp := AValue * 2;
      Writeln(Temp);
      Temp := AValue + 100;
      Writeln(Temp);
    end;

    procedure AfterLoop;
    var
      I: Integer;
    begin
      for I := 0 to 9 do
        Writeln('x');
      if I > 5 then
        Writeln('late');
    end;

    function NoResult(AFlag: Boolean): Integer;
    begin
      if AFlag then
        Result := 1;
    end;

    procedure NoOut(AFlag: Boolean; out AValue: Integer);
    begin
      if AFlag then
        AValue := 1;
    end;

    procedure OutOnly;
    var
      N: Integer;
    begin
      Fill(N);
    end;

    procedure DeadBeforeOut;
    var
      N: Integer;
    begin
      N := 3;
      Fill(N);
      Writeln(N);
    end;

    procedure NilInterface;
    var
      Thing: IThing;
    begin
      Thing.Go;
    end;

    procedure Compares(A, B: Double; const S: string; C: TColor3);
    begin
      if A = B then
        Writeln('same');
      if Length(S) = 0 then
        Writeln('empty');
      if S = 'abc' then Writeln('abc');
      case C of
        cRed: Writeln('r');
        cGreen: Writeln('g');
      end;
    end;

    procedure Swallows;
    begin
      try
        Writeln('x');
      except
      end;
    end;

    end.
    ''';

  OFF_QUERY = 'empty-argument-list';

  MARKED_UNIT = '''
    unit uMarked;

    interface

    procedure Say;

    implementation

    uses
      System.SysUtils;

    procedure Say;
    begin
      Beep();  // dl:ok empty-argument-list -- REVIEWED 2026-12-25 LINTSPEED29: a call of the example
    end;

    end.
    ''';

{ The rows of a findings document as sorted text, those of pRules only ('' for all). }
function RowsOf(const pJson, pRules: string): string;
begin
  Result:= '(no JSON array)';
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  if not Assigned(Doc) then Exit;
  var Rows: TList<string>:= TList<string>.Create;
  try
    if Doc is not TJSONArray then Exit;
    for var Row: TJSONValue in TJSONArray(Doc) do
      if (pRules = '') or MatchText(Row.GetValue<string>('rule', ''), pRules.Split([','])) then Rows.Add(Row.ToJSON);
    Rows.Sort;
    Result:= string.Join(sLineBreak, Rows.ToArray);
  finally
    Rows.Free;
    Doc.Free;
  end;
end;

{ The number in front of ' solve(s)' on the line of the whole solver; -1 without one. }
function SolvesOf(const pStdErr: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pStdErr, 'of which solver\s.*?\((\d+) solve\(s\)');
  Result:= if M.Success then StrToInt(M.Groups[1].Value) else -1;
end;

{ The line of the --timings table that begins with pName; '' without one. }
function TimeLine(const pStdErr, pName: string): string;
begin
  Result:= '';
  for var Line: string in pStdErr.Split([#10]) do
    if Line.TrimLeft.StartsWith(pName + ' ') and TRegEx.IsMatch(Line, '\s{2,}(\d+[.,]\d\d|skipped)\s') then Exit(Line.Trim);
end;

function HasRun(const pStdErr, pName: string): Boolean;
begin
  var Line: string:= TimeLine(pStdErr, pName);
  Result:= (Line <> '') and not ContainsText(Line, SKIPPED);
end;

function WasSkipped(const pStdErr, pName: string): Boolean;
begin
  Result:= TRegEx.IsMatch(TimeLine(pStdErr, pName), SKIPPED + '\s+\S+ \S+');
end;

{ Has the .scm breakdown of the profile a row for OFF_QUERY? }
function QueryRan(const pStdErr: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pStdErr, '\s' + OFF_QUERY + '\s+\d.*call\(s\)');
end;

procedure TDLTV290lintspeed29aNarrowedRunsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v290lintspeed29a');
  TDLProcess.PlainDefaults:= True; { maybe- ids must arrive as they are written, and nothing is switched on but the list }
  try
    Fx.Put('src\uMany.pas', CT_UNIT);
    var All: string:= string.Join(',', RULES) + ',' + GROUP_RULES;
    Fx.Put('on.json', '{"enabled":["' + All.Replace(',', '","') + '"]}');
    var Db: string:= Fx.P('many.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db], True);
    Assert.AreEqual(0, Ix.ExitCode, 'index ' + Ix.Both);
    var Lint: TFunc<TArray<string>, TDLProcResult>:= function(pMore: TArray<string>): TDLProcResult
      begin
        var Args: TArray<string>:= ['lint-all', '--db', Db, '--library-db', 'none', '--config', Fx.P('on.json'), '--json', '--no-stand-down'];
        Result:= TT3.Go(Fx, Args + pMore, True);
      end;

    SetEnvironmentVariable(ENV_PROFILE, '1');
    var Full, Flow, Group: TDLProcResult;
    try
      Full := Lint(nil);
      Flow := Lint(['--rule', 'write-only-local']);
      Group:= Lint(['--rule', GROUP_RULES]);
    finally
      SetEnvironmentVariable(ENV_PROFILE, nil);
    end;
    for var Rule: string in RULES do
    begin
      var Want: string:= RowsOf(Full.StdOut, Rule);
      var Got : string:= RowsOf(Lint(['--rule', Rule]).StdOut, '');
      FRec.Add(CHECK_RULE + Rule, (Want <> '') and (Got = Want), 'full: ' + Want + ' | alone: ' + Got);
    end;
    var List: string:= string.Join(',', RULES);
    var Listed: string:= RowsOf(Lint(['--rule', List]).StdOut, '');
    FRec.Add(IDS[0], (Listed <> '') and (Listed = RowsOf(Full.StdOut, List)), Listed);
    var GroupRows: string:= RowsOf(Group.StdOut, '');
    FRec.Add(IDS[1], (GroupRows <> '') and (GroupRows = RowsOf(Full.StdOut, GROUP_RULES)), GroupRows);
    var Lanes: Integer:= 0;
    for var M: TMatch in TRegEx.Matches(Group.StdErr, 'v151 lane (?:(\S+)|\.\.\. (\d+) cheaper)') do
      if M.Groups.Count > 2 then Inc(Lanes, StrToInt(M.Groups[2].Value)) else Inc(Lanes);
    FRec.Add(IDS[2], (Lanes > 0) and (Lanes <= MAX_GROUPS), IntToStr(Lanes) + ' group rows in the profile');
    FRec.Add(IDS[3], (SolvesOf(Flow.StdErr) > 0) and (SolvesOf(Flow.StdErr) * 2 < SolvesOf(Full.StdErr)),
      Format('%d of %d', [SolvesOf(Flow.StdErr), SolvesOf(Full.StdErr)]));

    var Notes: string:= Fx.P('notes.json');
    var Timed: TDLProcResult:= Lint(['--timings']);
    FRec.Add(IDS[4], HasRun(Timed.StdErr, 'per-file scan') and HasRun(Timed.StdErr, 'project-rules') and HasRun(Timed.StdErr, 'flow checks')
      and HasRun(Timed.StdErr, 'rule groups') and HasRun(Timed.StdErr, 'total'), Timed.StdErr);
    var Proj: TDLProcResult:= Lint(['--rule', 'unused-public-symbol', '--timings', '--notices-file', Notes]);
    FRec.Add(IDS[5], WasSkipped(Proj.StdErr, 'per-file scan') and HasRun(Proj.StdErr, 'project-rules'), Proj.StdErr);
    var OneFlow: TDLProcResult:= Lint(['--rule', 'object-leak', '--timings']);
    FRec.Add(IDS[6], HasRun(OneFlow.StdErr, 'flow checks') and HasRun(OneFlow.StdErr, 'per-file scan') and WasSkipped(OneFlow.StdErr, 'rule groups')
      and WasSkipped(OneFlow.StdErr, 'project-rules'), OneFlow.StdErr);
    var NoteText: string:= if TFile.Exists(Notes) then TFile.ReadAllText(Notes) else '';
    FRec.Add(IDS[7], TRegEx.IsMatch(NoteText, '"rule":\s*"lint-timings"') and TRegEx.IsMatch(NoteText, '"timings":\s*\{')
      and TRegEx.IsMatch(NoteText, '"phase":\s*"per-file scan",\s*"ran":\s*false') and ContainsText(NoteText, '"skipped_because"'), NoteText);
    FRec.Add(IDS[8], (Timed.StdOut <> '') and (Timed.StdOut = Full.StdOut), Timed.StdOut);
    FRec.Add(IDS[9], TimeLine(Full.StdErr, 'per-file scan') = '', Full.StdErr);

    { empty-argument-list ships OFF; the profile has one row per query that ran }
    Fx.Put('src2\uMarked.pas', MARKED_UNIT.Replace('dl:ok', 'was ok'));
    var MarkedDb: string:= Fx.P('marked.sqlite');
    Ix:= TT3.Go(Fx, ['index', Fx.P('src2'), '--db', MarkedDb], True);
    Assert.AreEqual(0, Ix.ExitCode, 'index ' + Ix.Both);
    var Plain: TArray<string>:= ['lint-all', '--library-db', 'none', '--json', '--no-stand-down', '--db'];
    SetEnvironmentVariable(ENV_PROFILE, '1');
    var Off, Enabled, Ruled, Marked: TDLProcResult;
    try
      Off    := TT3.Go(Fx, Plain + [MarkedDb], True);
      Enabled:= TT3.Go(Fx, Plain + [MarkedDb, '--enable', OFF_QUERY], True);
      Ruled  := TT3.Go(Fx, Plain + [MarkedDb, '--rule', OFF_QUERY], True);
      Fx.Put('src2\uMarked.pas', MARKED_UNIT);
      Marked := TT3.Go(Fx, Plain + [MarkedDb], True);
    finally
      SetEnvironmentVariable(ENV_PROFILE, nil);
    end;
    FRec.Add(IDS[10], ContainsText(Off.StdErr, 'PER-RULE .scm BREAKDOWN') and not QueryRan(Off.StdErr) and QueryRan(Enabled.StdErr), Off.StdErr);
    FRec.Add(IDS[11], (RowsOf(Enabled.StdOut, OFF_QUERY) <> '')
      and (RowsOf(Enabled.StdOut, OFF_QUERY) = RowsOf(Ruled.StdOut, '')), Enabled.StdErr);
    FRec.Add(IDS[12], QueryRan(Marked.StdErr), Marked.StdErr);
  finally
    TDLProcess.PlainDefaults:= False;
    Fx.Free;
  end;
end;

procedure TDLTV290lintspeed29aNarrowedRunsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV290lintspeed29aNarrowedRunsTest.V290lintspeed29aCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLTV290lintspeed29aNarrowedRunsTest.Plan_RunsARuleItDoesNotKnow;
const
  UNKNOWN = 'a-rule-nobody-registered';
begin
  var KeepAll : TFunc<string, Boolean>:= function(AId: string): Boolean begin Result:= True; end;
  var KeepNone: TFunc<string, Boolean>:= function(AId: string): Boolean begin Result:= False; end;
  Assert.IsTrue(NarrowedKeep(UNKNOWN, KeepAll)(UNKNOWN), 'alone');
  Assert.IsTrue(NarrowedKeep('empty-except,' + UNKNOWN, KeepAll)(UNKNOWN), 'in a list');
  Assert.IsTrue(NarrowedKeep('', KeepAll)(UNKNOWN), 'a full run');
  Assert.IsFalse(NarrowedKeep('empty-except', KeepAll)(UNKNOWN), 'not listed');
  Assert.IsFalse(NarrowedKeep(UNKNOWN, KeepNone)(UNKNOWN), 'dropped by the filter');
end;
initialization
  var Names: TArray<string>:= nil;
  for var Rule: string in RULES do Names:= Names + [CHECK_RULE + Rule];
  for var Id: string in IDS do Names:= Names + [Id];
  TC4Registry.Add('V290lintspeed29aCheck', Names);
  TDUnitX.RegisterTestFixture(TDLTV290lintspeed29aNarrowedRunsTest);

end.