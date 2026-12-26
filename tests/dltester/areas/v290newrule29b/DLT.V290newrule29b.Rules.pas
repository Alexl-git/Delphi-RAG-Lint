unit DLT.V290newrule29b.Rules;

/// <summary>lock-held-over-io, io-in-frequent-ui-event and comment-names-missing-member on the project tests\lint-project\factrules.</summary>
/// <remarks>A line that ends with // HIT must carry the rule of its unit; every other line of the project must not. The unmarked routines are
/// the counter-cases. Category v290newrule29b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines and messages of the three rules.</summary>
  [TestFixture]
  [Category('v290newrule29b')]
  TDLTV290FactRulesTest = class
  strict private
    var
      FWork: string;
      FAll : string;
    function Arguments(const pVerb: TArray<string>): TArray<string>;
    procedure CheckUnit(const pRule, pUnit: string);
  public
    /// <summary>Copies and indexes the project and its small library once and runs lint-all with the three rules named.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>lock-held-over-io reports a file or query under a lock that another routine takes for work in memory; silent when every
    /// use of the lock is for the file, for a shared query, before and after the lock, for a lock given back on the way, for a plain test, for a
    /// dataset in memory, in an anonymous method, after an error, in constructors and destructors, and between two readers.</summary>
    [Test]
    procedure LockIo;
    /// <summary>The message names the lock, the way to the file and the routine that waits.</summary>
    [Test]
    procedure LockIoMessage;
    /// <summary>io-in-frequent-ui-event reports paint, typing, timer and a write for each row; silent for keys, a combo box, a slow timer, a timer that
    /// runs once, a value that is read once, an anonymous method, after an error, a plain test, and a row that loads.</summary>
    [Test]
    procedure UiIo;
    /// <summary>The message names the event, how often it runs and the way to the file.</summary>
    [Test]
    procedure UiIoMessage;
    /// <summary>comment-names-missing-member reports a name in each kind of comment; silent for members of ancestors, helpers and nested types, for
    /// a library class of that name, an unknown ancestor, place holders, file names, history, code, crefs and generated text.</summary>
    [Test]
    procedure CommentMember;
    /// <summary>lint of the unit alone gives the same lines for comment-names-missing-member.</summary>
    [Test]
    procedure CommentMemberInLint;
    /// <summary>The new rules are OFF: a lint-all without --enable does not report them.</summary>
    [Test]
    procedure NewRulesAreOff;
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
  AREA         = 'v290newrule29b';
  FIXTURE      = 'tests\lint-project\factrules';
  RULE_LOCK    = 'lock-held-over-io';
  RULE_UI      = 'io-in-frequent-ui-event';
  RULE_COMMENT = 'comment-names-missing-member';
  ALL_RULES: array[0..2] of string = (RULE_LOCK, RULE_UI, RULE_COMMENT);
  UNIT_LOCK    = 'uLockIo';
  UNIT_CHAIN   = 'uLockChain';
  UNIT_UI      = 'uUiIo';
  UNIT_COMMENT = 'uComment';
  MARK_HIT     = '// HIT';
  SHOWN_CHARS  = 200;

/// <summary>The findings of pRule as `unit:line`, sorted, each once; pMessages gets their messages, one per line.</summary>
function FindingLines(const pJson, pRule: string; out pMessages: string): string;
begin
  pMessages:= '';
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var Lines: TList<string>:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
    begin
      if F.GetValue<string>('rule', '') <> pRule then Continue;
      pMessages:= pMessages + F.GetValue<string>('message', '') + sLineBreak;
      var Line: string:= Format('%s:%.4d', [TPath.GetFileNameWithoutExtension(F.GetValue<string>('file_path', '')), F.GetValue<Integer>('start_line', 0)]);
      if not Lines.Contains(Line) then Lines.Add(Line);
    end;
    Lines.Sort;
    Result:= string.Join(' ', Lines.ToArray);
  finally
    Lines.Free;
    Doc.Free;
  end;
end;

/// <summary>The marked lines of pUnit, in the form of FindingLines.</summary>
function MarkedLines(const pUnit: string): string;
begin
  Result:= '';
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\app\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].EndsWith(MARK_HIT) then Result:= Trim(Format('%s %s:%.4d', [Result, pUnit, I + 1]));
  Assert.IsTrue(Result <> '', pUnit + ' has marks');
end;

function TDLTV290FactRulesTest.Arguments(const pVerb: TArray<string>): TArray<string>;
begin
  Result:= pVerb + ['--db', TPath.Combine(FWork, 'app.sqlite'), '--json', '--library-db', TPath.Combine(FWork, 'lib.sqlite'),
    '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
end;

procedure TDLTV290FactRulesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src\lib'), '--db', TPath.Combine(FWork, 'lib.sqlite')], FWork);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src\app'), '--db', TPath.Combine(FWork, 'app.sqlite')], FWork);
  FAll:= TDLEngine.Run(Arguments(['lint-all', '--quiet', '--enable', string.Join(',', ALL_RULES)]), FWork).StdOut;
end;

procedure TDLTV290FactRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV290FactRulesTest.CheckUnit(const pRule, pUnit: string);
begin
  var Messages: string;
  Assert.AreEqual(MarkedLines(pUnit), FindingLines(FAll, pRule, Messages), pRule + ': lint-all');
end;

procedure TDLTV290FactRulesTest.LockIo;
begin
  // positive-control: lock-held-over-io
  var Messages: string;
  Assert.AreEqual(MarkedLines(UNIT_CHAIN) + ' ' + MarkedLines(UNIT_LOCK), FindingLines(FAll, RULE_LOCK, Messages), RULE_LOCK + ': lint-all');
end;

procedure TDLTV290FactRulesTest.LockIoMessage;
begin
  var Messages: string;
  FindingLines(FAll, RULE_LOCK, Messages);
  Assert.Contains(Messages, 'TNames.Load holds FLock while it uses a file: ReadFile > TFile.ReadAllText (uLockIo.pas:');
  { 2 ^ 14 releases below the call: the lock reader keeps a set, so the chain costs nothing and the finding is there }
  Assert.Contains(Messages, 'Loud holds GLock while it uses a file');
  Assert.Contains(Messages, 'TNames.Count (uLockIo.pas:');
  Assert.Contains(Messages, 'TRows.Load holds FLock while it uses the database: Query.Open (uLockIo.pas:');
end;

procedure TDLTV290FactRulesTest.UiIo;
begin
  // positive-control: io-in-frequent-ui-event
  CheckUnit(RULE_UI, UNIT_UI);
end;

procedure TDLTV290FactRulesTest.UiIoMessage;
begin
  var Messages: string;
  FindingLines(FAll, RULE_UI, Messages);
  Assert.Contains(Messages, 'TfrmIo.pbxPaintPaint (pbxPaint.OnPaint) runs again and again');
  Assert.Contains(Messages, 'ReadThrough > ReadText > TFile.ReadAllText (uUiIo.pas:');
  Assert.Contains(Messages, 'TfrmIo.tmrPollTimer (tmrPoll.OnTimer) runs every 2000 ms and uses a file');
  Assert.Contains(Messages, 'TfrmIo.tmrAgainTimer (tmrAgain.OnTimer) runs every 1000 ms');
  Assert.Contains(Messages, 'uses the database: SaveRow > FConnection.ExecSQL');
end;

procedure TDLTV290FactRulesTest.CommentMember;
begin
  // positive-control: comment-names-missing-member
  CheckUnit(RULE_COMMENT, UNIT_COMMENT);
end;

procedure TDLTV290FactRulesTest.CommentMemberInLint;
begin
  var Messages: string;
  var Alone: string:= TDLEngine.Run(Arguments(['lint', TPath.Combine(FWork, 'src\app\' + UNIT_COMMENT + '.pas'), '--rule', RULE_COMMENT]), FWork).StdOut;
  Assert.AreEqual(MarkedLines(UNIT_COMMENT), FindingLines(Alone, RULE_COMMENT, Messages), RULE_COMMENT + ': lint of the unit alone');
  Assert.Contains(Messages, 'The comment names ''TStore.Save'': ''TStore'' has no ''Save''');
end;

// positive-control: the other tests see the findings of the same project with the rules named
procedure TDLTV290FactRulesTest.NewRulesAreOff;
begin
  var Messages: string;
  var Plain: string:= TDLEngine.Run(Arguments(['lint-all', '--quiet']), FWork).StdOut;
  for var R: string in ALL_RULES do Assert.AreEqual('', FindingLines(Plain, R, Messages), R);
  Assert.IsTrue(Length(Plain) > SHOWN_CHARS, 'the default run reports something');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290FactRulesTest);

end.
