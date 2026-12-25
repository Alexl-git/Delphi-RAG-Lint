unit DLT.V270newrule27b.Rules;

/// <summary>user-input-inside-transaction and ui-handler-reaches-blocking-wait (2.7 NEWRULE27-B).</summary>
/// <remarks>Each fixture folder under tests\lint-project is indexed on its own (it brings stand-ins for the library units), then
/// lint-all runs with an empty config. A line marked // HIT must carry the rule, every other line must not; the silent routines
/// are the negative controls. Category v270newrule27b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines, message text and default state of the two call-path rules.</summary>
  [TestFixture]
  [Category('v270newrule27b')]
  TDLTV270NewRule27bTest = class
  public
    /// <summary>user-input-inside-transaction reports exactly the HIT lines of uTxDialog: not the calls in code that never
    /// runs, nor routines that run on a worker thread only; their neighbours that do run on the main thread are reported.</summary>
    [Test]
    procedure TxDialogHitLinesOnly;
    /// <summary>The message names the path to the dialog and the place where the transaction started.</summary>
    [Test]
    procedure TxDialogMessage;
    /// <summary>ui-handler-reaches-blocking-wait reports exactly the HIT lines of uUiWait, none for a call or a wait that never runs.</summary>
    [Test]
    procedure UiWaitHitLinesOnly;
    /// <summary>The message names the event, the wait, the routines between them and how many events reach it.</summary>
    [Test]
    procedure UiWaitMessage;
    /// <summary>Without --rule or --enable neither rule runs: both are OFF.</summary>
    [Test]
    procedure DefaultState;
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
  AREA         = 'v270newrule27b';
  RULE_TX      = 'user-input-inside-transaction';
  RULE_WAIT    = 'ui-handler-reaches-blocking-wait';
  FIX_TX       = 'tests\lint-project\txdialog';
  FIX_WAIT     = 'tests\lint-project\uiwait';
  UNIT_TX      = 'uTxDialog';
  UNIT_WAIT    = 'uUiWait';
  HIT_MARK     = '// HIT';
  SHOWN_CHARS  = 200;

type
  /// <summary>One finding: its line and its message.</summary>
  TFound = TPair<Integer, string>;

/// <summary>The findings of pRule of a lint-all --json answer (a bare array), sorted by line; a finding outside pUnit fails the test.</summary>
function FindingsOf(const pJson, pRule, pUnit: string): TArray<TFound>;
begin
  Result:= nil;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
      if F.GetValue<string>('rule', '') = pRule then
      begin
        Assert.EndsWith(pUnit + '.pas', F.GetValue<string>('file_path', ''), pRule + ': file of the finding');
        var At: Integer:= 0;
        while (At < Length(Result)) and (Result[At].Key < F.GetValue<Integer>('start_line', 0)) do Inc(At);
        Insert(TFound.Create(F.GetValue<Integer>('start_line', 0), F.GetValue<string>('message', '')), Result, At);
      end;
  finally
    Doc.Free;
  end;
end;

/// <summary>The lines of the findings as a comma list.</summary>
function LinesOf(const pFound: TArray<TFound>): string;
begin
  var Lines: TArray<string>:= nil;
  for var F: TFound in pFound do Lines:= Lines + [IntToStr(F.Key)];
  Result:= string.Join(',', Lines);
end;

/// <summary>The line numbers of the HIT marks of a fixture unit, as a comma list.</summary>
function HitLines(const pFixture, pUnit: string): string;
begin
  var Lines: TArray<string>:= nil;
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(pFixture + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].Contains(HIT_MARK) then Lines:= Lines + [IntToStr(I + 1)];
  Result:= string.Join(',', Lines);
  Assert.IsTrue(Result <> '', 'fixture has HIT marks');
end;

/// <summary>Indexes the fixture into a new work folder and runs lint-all; pRule adds --rule when it is not empty.</summary>
function LintFixture(const pFixture, pRule, pUnit, pWanted: string): TArray<TFound>;
begin
  var Work: string:= TDLWorkDir.New(AREA);
  try
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.Copy(TDLPaths.Repo(pFixture), Src);
    var Cfg: string:= TPath.Combine(Work, 'empty.json');
    TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
    var Db: string:= TPath.Combine(Work, 'm.sqlite');
    TDLEngine.Run(['index', Src, '--db', Db], Work);
    var Args: TArray<string>:= ['lint-all', '--db', Db, '--json', '--quiet', '--config', Cfg, '--rules-dir', TDLPaths.Repo('rules')];
    if pRule <> '' then Args:= Args + ['--rule', pRule];
    Result:= FindingsOf(TDLEngine.Run(Args, Work).StdOut, pWanted, pUnit);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

/// <summary>The message of the one finding on the first fixture line that holds pText; fails when there is none.</summary>
function MessageAt(const pFixture, pUnit, pText, pAfter: string; const pFound: TArray<TFound>): string;
begin
  Result:= '';
  var Seen: Boolean:= False;
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(pFixture + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
  begin
    Seen:= Seen or Text[I].StartsWith(pAfter);
    if not Seen or not Text[I].Contains(pText) then Continue;
    for var F: TFound in pFound do
      if F.Key = I + 1 then Exit(F.Value);
    Break;
  end;
  Assert.Fail('no finding at "' + pText + '" after "' + pAfter + '"');
end;

// positive-control: user-input-inside-transaction
procedure TDLTV270NewRule27bTest.TxDialogHitLinesOnly;
begin
  Assert.AreEqual(HitLines(FIX_TX, UNIT_TX), LinesOf(LintFixture(FIX_TX, RULE_TX, UNIT_TX, RULE_TX)), RULE_TX + ': finding lines vs HIT lines');
end;

procedure TDLTV270NewRule27bTest.TxDialogMessage;
begin
  var Found: TArray<TFound>:= LintFixture(FIX_TX, RULE_TX, UNIT_TX, RULE_TX);
  var Msg: string:= MessageAt(FIX_TX, UNIT_TX, 'Deep;', 'procedure TStore.ThroughCalls', Found);
  Assert.Contains(Msg, 'TStore.Deep > TStore.Progress > Application.ProcessMessages (uTxDialog.pas:113) lets the user click while a database transaction is open');
  Assert.Contains(Msg, 'FConn.StartTransaction at line ');
  Msg:= MessageAt(FIX_TX, UNIT_TX, 'ShowMessage(', 'procedure TStore.OpenedByHelper', Found);
  Assert.Contains(Msg, 'opened by TStore.OpenIt, called at line ');
  Assert.Contains(Msg, 'ShowMessage waits for the user while a database transaction is open');
  Msg:= MessageAt(FIX_TX, UNIT_TX, 'ShowMessage(''one'')', 'procedure TStore.OnePerTransaction', Found);
  Assert.Contains(Msg, 'again at line ');
end;

// positive-control: ui-handler-reaches-blocking-wait
procedure TDLTV270NewRule27bTest.UiWaitHitLinesOnly;
begin
  Assert.AreEqual(HitLines(FIX_WAIT, UNIT_WAIT), LinesOf(LintFixture(FIX_WAIT, RULE_WAIT, UNIT_WAIT, RULE_WAIT)), RULE_WAIT + ': finding lines vs HIT lines');
end;

procedure TDLTV270NewRule27bTest.UiWaitMessage;
begin
  var Found: TArray<TFound>:= LintFixture(FIX_WAIT, RULE_WAIT, UNIT_WAIT, RULE_WAIT);
  var Msg: string:= MessageAt(FIX_WAIT, UNIT_WAIT, 'RetryTwice;', 'procedure TfrmWait.btnTwoClick', Found);
  Assert.Contains(Msg, 'TfrmWait.btnTwoClick (btnTwo.OnClick) reaches Sleep(2000) at uUiWait.pas:');
  Assert.Contains(Msg, 'through RetryTwice > Pause -- ');
  Msg:= MessageAt(FIX_WAIT, UNIT_WAIT, 'Retry;', 'procedure TfrmWait.btnCopyClick', Found);
  Assert.Contains(Msg, 'through Retry (events that reach this wait: 2) -- ');
end;

procedure TDLTV270NewRule27bTest.DefaultState;
begin
  Assert.AreEqual('', LinesOf(LintFixture(FIX_TX, '', UNIT_TX, RULE_TX)), RULE_TX + ' is off until --rule or --enable names it');
  Assert.AreEqual('', LinesOf(LintFixture(FIX_WAIT, '', UNIT_WAIT, RULE_WAIT)), RULE_WAIT + ' is off until --rule or --enable names it');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270NewRule27bTest);

end.
