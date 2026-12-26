unit DLT.V290rules29.Rules;

/// <summary>Three rules on the project tests\lint-project\rulereach, whose folder lib stands for the platform library.</summary>
/// <remarks>A line marked // HIT must carry the rule of its unit in the lint of the unit and in lint-all; every other line must not.
/// Category v290rules29.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the widened rules.</summary>
  [TestFixture]
  [Category('v290rules29')]
  TDLTV290RulesTest = class
  strict private
    var
      FWork: string;
      FAll : string;
    function WithFlags(const pHead: TArray<string>): TArray<string>;
    procedure CheckRefusals(const pUnit, pRule: string; const pReasons: TArray<string>);
    procedure CheckUnit(const pUnit, pRule: string);
  public
    /// <summary>Copies the project, indexes the code and the library apart, and runs lint-all with the three rules.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>thread-writes-global-unlocked follows a call chain through conditions, functions without parentheses, nested routines,
    /// inherited and overridden methods and objects of the unit; it does not follow a method that is only named, a locked call, an
    /// overloaded name or a virtual method of another object.</summary>
    [Test]
    procedure ThreadReachesTheWrite;
    /// <summary>A write before SetEvent, PostMessage or Queue is silent when every reader waits for that signal, also in another unit; it is
    /// reported when one reader polls, waits for another event or with a limit, reads too early, or when nobody reads.</summary>
    [Test]
    procedure SignalHandsOver;
    /// <summary>member-hides-ancestor-member reports class variables, constants, class methods and class properties; override,
    /// reintroduce, overload and strict private members stay silent.</summary>
    [Test]
    procedure StaticMembersHide;
    /// <summary>rtl-result-discarded reports a library function the library index proves to do nothing else; not one that writes, can
    /// raise, takes a var parameter or a pointer, calls a virtual method, has no body, or may be another routine of that name.</summary>
    [Test]
    procedure LibraryResultDropped;
    /// <summary>Two used units declare the name and one of them is not proven: only the call that names the unit is reported.</summary>
    [Test]
    procedure TwoLibrariesOneName;
    /// <summary>Without the library index nothing is proven and nothing reported.</summary>
    [Test]
    procedure NoLibraryNoProof;
    /// <summary>The fix of empty-conditional names a reason for each if it leaves alone, and rewrites the plain one.</summary>
    [Test]
    procedure EmptyIfSaysWhy;
    /// <summary>The fixes of unused-unit-in-uses and uses-not-alphabetical name a reason for each entry or clause they leave alone.</summary>
    [Test]
    procedure UsesClauseSaysWhy;
    /// <summary>The fix of begin-end-pair-not-in-finally says of a transaction that Commit does not belong into a finally.</summary>
    [Test]
    procedure TransactionSaysWhy;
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
  AREA         = 'v290rules29';
  FIXTURE      = 'tests\lint-project\rulereach';
  RULE_THREAD  = 'thread-writes-global-unlocked';
  RULE_HIDES   = 'member-hides-ancestor-member';
  RULE_DROPPED = 'rtl-result-discarded';
  UNIT_DROP    = 'uLibraryDrop';
  MARK_HIT     = '// HIT';
  SHOWN_CHARS  = 200;

/// <summary>The lines of pUnit that carry pRule in a findings array, sorted, each line once, as a comma list.</summary>
function FindingLines(const pJson, pRule, pUnit: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
    begin
      var Line: Integer:= F.GetValue<Integer>('start_line', 0);
      if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith('\' + pUnit + '.pas', True) and not Lines.Contains(Line) then
        Lines.Add(Line);
    end;
    Lines.Sort;
    Result:= '';
    for var Line: Integer in Lines do Result:= Result + (if Result = '' then '' else ',') + IntToStr(Line);
  finally
    Lines.Free;
    Doc.Free;
  end;
end;

/// <summary>The numbers of the marked lines of pUnit, as a comma list.</summary>
function MarkedLines(const pUnit: string): string;
begin
  Result:= '';
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\code\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].Contains(MARK_HIT) then Result:= Result + (if Result = '' then '' else ',') + IntToStr(I + 1);
  Assert.IsTrue(Result <> '', pUnit + ' has marks');
end;

function TDLTV290RulesTest.WithFlags(const pHead: TArray<string>): TArray<string>;
begin
  Result:= pHead + ['--db', TPath.Combine(FWork, 'code.sqlite'), '--json', '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
end;

procedure TDLTV290RulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'library'));
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src\code'), '--db', TPath.Combine(FWork, 'code.sqlite'), '--deep'], FWork);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src\lib'), '--db', TPath.Combine(FWork, 'library\lib.sqlite')], FWork);
  FAll:= TDLEngine.Run(WithFlags(['lint-all', '--quiet', '--library-db', TPath.Combine(FWork, 'library\lib.sqlite'), '--enable',
    string.Join(',', [RULE_THREAD, RULE_HIDES, RULE_DROPPED])]), FWork).StdOut;
end;

procedure TDLTV290RulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV290RulesTest.CheckUnit(const pUnit, pRule: string);
begin
  var Expected: string:= MarkedLines(pUnit);
  var Alone: string:= TDLEngine.Run(WithFlags(['lint', TPath.Combine(FWork, 'src\code\' + pUnit + '.pas'), '--rule', pRule, '--library-db',
    TPath.Combine(FWork, 'library\lib.sqlite')]), FWork).StdOut;
  Assert.AreEqual(Expected, FindingLines(Alone, pRule, pUnit), pRule + ': lint of the unit alone');
  Assert.AreEqual(Expected, FindingLines(FAll, pRule, pUnit), pRule + ': lint-all');
end;

procedure TDLTV290RulesTest.ThreadReachesTheWrite;
begin
  // positive-control: thread-writes-global-unlocked
  CheckUnit('uDeepWrites', RULE_THREAD);
end;

procedure TDLTV290RulesTest.SignalHandsOver;
begin
  // positive-control: thread-writes-global-unlocked
  CheckUnit('uHandOver', RULE_THREAD);
end;

procedure TDLTV290RulesTest.StaticMembersHide;
begin
  // positive-control: member-hides-ancestor-member
  CheckUnit('uStaticMembers', RULE_HIDES);
end;

procedure TDLTV290RulesTest.LibraryResultDropped;
begin
  // positive-control: rtl-result-discarded
  CheckUnit(UNIT_DROP, RULE_DROPPED);
end;

procedure TDLTV290RulesTest.TwoLibrariesOneName;
begin
  CheckUnit('uTwoLibraries', RULE_DROPPED);
end;

procedure TDLTV290RulesTest.NoLibraryNoProof;
begin
  var Alone: string:= TDLEngine.Run(WithFlags(['lint', TPath.Combine(FWork, 'src\code\' + UNIT_DROP + '.pas'), '--rule', RULE_DROPPED, '--library-db', 'none']), FWork).StdOut;
  Assert.AreEqual('', FindingLines(Alone, RULE_DROPPED, UNIT_DROP), 'no library index');
end;

{ Each entry <line>:<reason> has its line in the error output, and there is no other refusal. }
procedure TDLTV290RulesTest.CheckRefusals(const pUnit, pRule: string; const pReasons: TArray<string>);
begin
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src\fix'), '--db', TPath.Combine(FWork, 'fix.sqlite')], FWork);
  var Said: string:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'src\fix\' + pUnit + '.pas'), '--db', TPath.Combine(FWork, 'fix.sqlite'), '--library-db', 'none',
    '--rule', pRule, '--fix', '--fix-rule', pRule, '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdErr;
  var Count: Integer:= 0;
  for var Line: string in Said.Split([#10]) do
    if Line.Contains(pRule + ' not fixed: ') then Inc(Count);
  for var Reason: string in pReasons do
  begin
    var Parts: TArray<string>:= Reason.Split([':'], 2);
    var Wanted: string:= Format('%s.pas:%s %s not fixed: %s', [pUnit, Parts[0], pRule, Parts[1]]);
    Assert.IsTrue(Said.Contains(Wanted), Wanted + sLineBreak + Said);
  end;
  Assert.AreEqual(Integer(Length(pReasons)), Count, pUnit + ', number of reasons: ' + Said);
end;

procedure TDLTV290RulesTest.EmptyIfSaysWhy;
begin
  CheckRefusals('uEmptyIf', 'empty-conditional', ['15:only an empty then branch', '20:only an empty then branch', '23:only an empty then branch',
    '23:both branches are empty', '26:a comment between the parts of the if would be lost', '32:the condition spans lines', '37:the if shares a line with other code',
    '43:the else behind the statement would belong to the new if']);
end;

procedure TDLTV290RulesTest.TransactionSaysWhy;
begin
  CheckRefusals('uSaleBook', 'begin-end-pair-not-in-finally', ['22:a transaction ends with Commit or, after an error, with Rollback']);
end;

procedure TDLTV290RulesTest.UsesClauseSaysWhy;
begin
  CheckRefusals('uUsesPlain', 'unused-unit-in-uses', ['15:another unit on the same line is removed in this run', '16:its entry shares lines with a comment']);
  CheckRefusals('uUsesMixed', 'uses-not-alphabetical', ['11:some lines of the uses clause hold one unit and others several']);
  CheckRefusals('uUsesComment', 'uses-not-alphabetical', ['12:a comment or directive in the uses clause belongs to one of its units']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290RulesTest);

end.
