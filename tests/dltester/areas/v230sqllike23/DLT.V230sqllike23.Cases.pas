unit DLT.V230sqllike23.Cases;

/// <summary>SQLLIKE23: sql-like-leading-wildcard is silent when a key column (ID, X_ID, KEY, PK, GUID, UUID) is compared for
/// equality with a parameter, number or text in the same AND group, and its message names the real pattern; the literals of an
/// external clause are not counted by repeated-string-literal.</summary>
/// <remarks>A fixture line that must report carries "FIRE rule"; every other line is a negative case. The controls: a lone
/// leading-wildcard LIKE, a LIKE beside a non-key equality and a LIKE beside an OR still fire; a repeated non-external literal
/// still fires. The engine runs in the mode DLTester selects. Category v230sqllike23.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The two SQLLIKE23 false positives and the message text.</summary>
  [TestFixture]
  [Category('v230sqllike23')]
  TDLV230SqlLike23Test = class
  strict private
    FDir: string;
    function Findings(const pArgs: array of string): TArray<string>;
  public
    /// <summary>Copies the fixtures to a scratch folder and indexes them.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The LIKE rule reports exactly the marked lines (key equality beside the LIKE is silent).</summary>
    [Test] procedure LikeMarkedLinesOnly;
    /// <summary>The message shows the pattern as written: '%.dfm'.</summary>
    [Test] procedure MessageNamesThePattern;
    /// <summary>repeated-string-literal reports the repeated plain literal and not the external clause literal.</summary>
    [Test] procedure ExternalLiteralsNotCounted;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine;

const
  FIXTURES = 'tests\fixtures\v230\sqllike23';
  F_LIKE = 'LikeCases.pas';
  F_EXT = 'ExtCases.pas';
  DB_NAME = 'sqllike23.sqlite';
  RULE_LIKE = 'sql-like-leading-wildcard';
  RULE_REPEAT = 'repeated-string-literal';

procedure TDLV230SqlLike23Test.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v230sqllike23');
  for var LName: string in [F_LIKE, F_EXT] do
    TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), LName), TPath.Combine(FDir, LName));
  TFile.WriteAllText(TPath.Combine(FDir, 'empty.json'), '{}', TEncoding.ASCII);
  var R: TDLRunResult:= TDLEngine.Run(['index', FDir, '--db', TPath.Combine(FDir, DB_NAME)], FDir);
  Assert.IsTrue(TFile.Exists(TPath.Combine(FDir, DB_NAME)), 'index: ' + R.StdErr);
end;

procedure TDLV230SqlLike23Test.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ The findings as 'file:line:rule:message'. }
function TDLV230SqlLike23Test.Findings(const pArgs: array of string): TArray<string>;
begin
  Result:= nil;
  var LArgs: TArray<string>:= nil;
  for var LA: string in pArgs do LArgs:= LArgs + [LA];
  LArgs:= LArgs + ['--json', '--config', TPath.Combine(FDir, 'empty.json')];
  var R: TDLRunResult:= TDLEngine.Run(LArgs, FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsNotNull(LRoot, 'no JSON; stderr: ' + R.StdErr);
    var LItems: TJSONArray:= if LRoot is TJSONArray then TJSONArray(LRoot) else LRoot.GetValue<TJSONArray>('findings');
    for var LItem: TJSONValue in LItems do
      Result:= Result + [Format('%s:%d:%s:%s', [ExtractFileName(LItem.GetValue<string>('file_path')),
        LItem.GetValue<Integer>('start_line'), LItem.GetValue<string>('rule'), LItem.GetValue<string>('message')])];
  finally
    LRoot.Free;
  end;
end;

procedure TDLV230SqlLike23Test.LikeMarkedLinesOnly;
begin
  var LWant: string:= '';
  var LLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, F_LIKE));
  for var I: Integer:= 0 to High(LLines) do
    if LLines[I].TrimRight.EndsWith('FIRE ' + RULE_LIKE) then LWant:= LWant + Format('%d,', [I + 1]);
  Assert.AreNotEqual('', LWant, 'positive control: the fixture marks lines');
  var LGot: string:= '';
  for var LF: string in Findings(['lint', TPath.Combine(FDir, F_LIKE), '--enable', RULE_LIKE]) do
  begin
    var LParts: TArray<string>:= LF.Split([':']);
    if LParts[2] = RULE_LIKE then LGot:= LGot + LParts[1] + ',';
  end;
  Assert.AreEqual(LWant, LGot);
end;

procedure TDLV230SqlLike23Test.MessageNamesThePattern;
begin
  var LMsg: string:= '';
  for var LF: string in Findings(['lint', TPath.Combine(FDir, F_LIKE), '--enable', RULE_LIKE]) do
    if LF.Contains(':' + RULE_LIKE + ':') and (LMsg = '') then LMsg:= LF.Substring(LF.IndexOf(RULE_LIKE + ':') + Length(RULE_LIKE) + 1);
  Assert.IsTrue(LMsg.StartsWith('LIKE ''%form'' begins with a wildcard'), 'message: ' + LMsg);
  var LHole: string:= '';
  for var LF: string in Findings(['lint', TPath.Combine(FDir, F_LIKE), '--enable', RULE_LIKE]) do
    if LF.Contains(':22:' + RULE_LIKE + ':') then LHole:= LF;
  Assert.IsTrue(LHole.Contains('LIKE ''%\<expr>.dfm'' begins'), 'a computed part is shown as <expr>: ' + LHole);
end;

procedure TDLV230SqlLike23Test.ExternalLiteralsNotCounted;
begin
  var LGot: TArray<string>:= Findings(['lint-all', '--db', TPath.Combine(FDir, DB_NAME), '--enable', RULE_REPEAT]);
  var LPlain: Integer:= 0;
  for var LF: string in LGot do
  begin
    if not LF.Contains(':' + RULE_REPEAT + ':') then Continue;
    Assert.IsFalse(LF.Contains('kernel32') or LF.Contains('GetTickCount'), 'external literal reported: ' + LF);
    if LF.Contains('plain repeated text') then Inc(LPlain);
  end;
  Assert.AreEqual(1, LPlain, 'positive control: the plain repeated literal is reported once');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230SqlLike23Test);

end.
