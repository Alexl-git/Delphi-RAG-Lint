unit DLT.V300rules.OwnFaults;

/// <summary>The five rules of 2.10 from faults of our own, on the project tests\lint-project\ownfaults.</summary>
/// <remarks>A line marked // HIT must carry the rule of its unit in lint-all; every other line must not. The unmarked routines are the
/// counter-cases. Category v300rules.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Finding lines of the rules.</summary>
  [TestFixture]
  [Category('v300rules')]
  TDLTV300OwnFaultsTest = class
  strict private
    var
      FWork: string;
      FAll : string;
    function Arguments(const pVerb: TArray<string>): TArray<string>;
    procedure CheckUnit(const pRule, pUnit: string);
    function FormRun(const pName, pForm: string): string;
    function CodePageRun(const pName: string; const pBytes: TArray<Byte>): string;
  public
    /// <summary>Copies and indexes the project once and runs lint-all with the rules named.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>result-record-field-not-set reports a field no way sets and one that one way sets; silent for Default, a hand-over of Result,
    /// Exit with a value, a raise, a record whose tag tells which fields count, a variant part, class operator Initialize, a method of the record and a field nobody reads.</summary>
    [Test]
    procedure RecordResult;
    /// <summary>The message names the fields, a reader, and tells never from sometimes.</summary>
    [Test]
    procedure RecordResultMessage;
    /// <summary>modal-window-in-synchronize reports a method two calls away, once in a routine, and an anonymous method; silent for queued code
    /// without a window and for ForceQueue.</summary>
    [Test]
    procedure QueuedWindow;
    /// <summary>dataset-event-reenters reports the call through a method, Edit with Post, a loop that moves, and Edit in OnCalcFields even
    /// under a condition; silent for a condition on the State there, for another dataset, Post without Edit, a flag, a condition and a handler taken off.</summary>
    [Test]
    procedure DatasetReenter;
    /// <summary>regex-compiled-per-call reports the constant pattern; silent for a pattern with a parameter and for a routine no loop calls.</summary>
    [Test]
    procedure RegexPerCall;
    /// <summary>non-ascii-literal-in-ansi-file reports the first literal and the number of literals; silent for a comment, for UTF-8 and for a
    /// file with a byte order mark.</summary>
    [Test]
    procedure CodePageText;
    /// <summary>comment-in-form-file reports the first of three comments; silent for the same marks in a text, for binary data and for a form without a comment.</summary>
    [Test]
    procedure FormComment;
    /// <summary>A lint-all without --enable reports the record and the window rule, which are on, and none of the two rules that are off.</summary>
    [Test]
    procedure DefaultsOfTheRules;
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
  AREA         = 'v300rules';
  FIXTURE      = 'tests\lint-project\ownfaults';
  RULE_RECORD  = 'result-record-field-not-set';
  RULE_WINDOW  = 'modal-window-in-synchronize';
  RULE_DATASET = 'dataset-event-reenters';
  RULE_REGEX   = 'regex-compiled-per-call';
  RULE_TEXT    = 'non-ascii-literal-in-ansi-file';
  RULE_FORM    = 'comment-in-form-file';
  ALL_RULES: array[0..4] of string = (RULE_RECORD, RULE_WINDOW, RULE_DATASET, RULE_REGEX, RULE_TEXT);
  OFF_RULES: array[0..1] of string = (RULE_DATASET, RULE_REGEX);
  MARK_HIT     = '// HIT';
  SHOWN_CHARS  = 200;
  UMLAUT_ANSI  = $FC;
  TEXT_HEAD    = 'unit uText;'#13#10'interface'#13#10'const'#13#10;
  TEXT_TAIL    = 'implementation'#13#10'end.'#13#10;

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
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].EndsWith(MARK_HIT) then Result:= Trim(Format('%s %s:%.4d', [Result, pUnit, I + 1]));
  Assert.IsTrue(Result <> '', pUnit + ' has marks');
end;

function TDLTV300OwnFaultsTest.Arguments(const pVerb: TArray<string>): TArray<string>;
begin
  Result:= pVerb + ['--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules')];
end;

procedure TDLTV300OwnFaultsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'm.sqlite')], FWork);
  FAll:= TDLEngine.Run(Arguments(['lint-all', '--quiet', '--enable', string.Join(',', ALL_RULES)]), FWork).StdOut;
end;

procedure TDLTV300OwnFaultsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV300OwnFaultsTest.CheckUnit(const pRule, pUnit: string);
begin
  var Messages: string;
  Assert.AreEqual(MarkedLines(pUnit), FindingLines(FAll, pRule, Messages), pRule + ': lint-all');
end;

procedure TDLTV300OwnFaultsTest.RecordResult;
begin
  // positive-control: result-record-field-not-set
  CheckUnit(RULE_RECORD, 'uRecord');
end;

procedure TDLTV300OwnFaultsTest.RecordResultMessage;
begin
  var Messages: string;
  FindingLines(FAll, RULE_RECORD, Messages);
  Assert.Contains(Messages, 'NeverSet returns a TAnswer and never sets Count:');
  Assert.Contains(Messages, 'SetOnOneWay returns a TAnswer and does not set on every way Count:');
  Assert.Contains(Messages, 'Count is read in uRecord.pas, line ');
end;

procedure TDLTV300OwnFaultsTest.QueuedWindow;
begin
  // positive-control: modal-window-in-synchronize
  CheckUnit(RULE_WINDOW, 'uQueue');
  var Messages: string;
  FindingLines(FAll, RULE_WINDOW, Messages);
  Assert.Contains(Messages, 'Synchronize runs AskUser > Confirm > ShowMessage:');
end;

procedure TDLTV300OwnFaultsTest.DatasetReenter;
begin
  // positive-control: dataset-event-reenters
  CheckUnit(RULE_DATASET, 'uData');
  var Messages: string;
  FindingLines(FAll, RULE_DATASET, Messages);
  Assert.Contains(Messages, 'TDataForm.OrdersBeforePost (Orders.BeforePost) calls SaveOrders > Orders.Post, and that fires BeforePost again');
  Assert.Contains(Messages, 'calls DataSet.Edit while the dataset reads a record');
end;

procedure TDLTV300OwnFaultsTest.RegexPerCall;
begin
  // positive-control: regex-compiled-per-call
  CheckUnit(RULE_REGEX, 'uRegex');
end;

/// <summary>The findings of the code page rule in a file with these bytes, as `unit:line`, followed by the messages.</summary>
function TDLTV300OwnFaultsTest.CodePageRun(const pName: string; const pBytes: TArray<Byte>): string;
begin
  var Folder: string:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(Folder);
  TFile.WriteAllBytes(TPath.Combine(Folder, 'uText.pas'), pBytes);
  var Messages: string;
  Result:= FindingLines(TDLEngine.Run(['lint', TPath.Combine(Folder, 'uText.pas'), '--rule', RULE_TEXT, '--json', '--db', TPath.Combine(FWork, 'm.sqlite'), '--library-db', 'none',
    '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut, RULE_TEXT, Messages);
  Result:= Result + '|' + Messages;
end;

/// <summary>The finding of comment-in-form-file in a unit with this form file, as `unit:line (count)`; '' for none.</summary>
function TDLTV300OwnFaultsTest.FormRun(const pName, pForm: string): string;
begin
  var Folder: string:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(Folder);
  TFile.WriteAllText(TPath.Combine(Folder, 'uNote.dfm'), pForm, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Folder, 'uNote.pas'), 'unit uNote;'#13#10'interface'#13#10'implementation'#13#10'{$R *.dfm}'#13#10'end.'#13#10, TEncoding.ASCII);
  var Messages: string;
  Result:= FindingLines(TDLEngine.Run(['lint', TPath.Combine(Folder, 'uNote.pas'), '--rule', RULE_FORM, '--json', '--db', TPath.Combine(FWork, 'm.sqlite'), '--library-db', 'none',
    '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut, RULE_FORM, Messages);
  if Messages <> '' then Result:= Format('%s (%s line(s))', [Result, Messages.Substring(Messages.IndexOf(' line(s)') - 1, 1)]);
end;

procedure TDLTV300OwnFaultsTest.CodePageText;
begin
  // positive-control: non-ascii-literal-in-ansi-file
  var Head: TBytes:= TEncoding.ASCII.GetBytes(TEXT_HEAD);
  var Tail: TBytes:= TEncoding.ASCII.GetBytes(TEXT_TAIL);
  var Comment: TBytes:= TEncoding.ASCII.GetBytes('  // it''s ') + [UMLAUT_ANSI] + TEncoding.ASCII.GetBytes(#13#10);
  var Literals: TBytes:= TEncoding.ASCII.GetBytes('  A = ''gr') + [UMLAUT_ANSI] + TEncoding.ASCII.GetBytes('n'';'#13#10'  B = ''') + [UMLAUT_ANSI] +
    TEncoding.ASCII.GetBytes(''';'#13#10);
  var Found: string:= CodePageRun('ansi', Head + Comment + Literals + Tail);
  Assert.StartsWith('uText:0005|', Found);
  Assert.Contains(Found, '(2 such texts in this file)');
  Assert.AreEqual('|', CodePageRun('comment', Head + Comment + Tail), 'comment only');
  var Utf8: TBytes:= Head + TEncoding.UTF8.GetBytes('  A = ''' + Char(UMLAUT_ANSI) + ''';'#13#10) + Tail;
  Assert.AreEqual('|', CodePageRun('utf8', Utf8), 'UTF-8 belongs to source-utf8-without-bom');
  Assert.AreEqual('|', CodePageRun('marked', TEncoding.UTF8.GetPreamble + Utf8), 'byte order mark');
end;

procedure TDLTV300OwnFaultsTest.FormComment;
begin
  // positive-control: comment-in-form-file
  Assert.AreEqual('uNote:0003 (3 line(s))', FormRun('noted', 'object Note: TNote'#13#10'  Caption = ''// {no} (*'''#13#10'  Width = 8 // wide'#13#10'  Height = 9 { high }'#13#10' (* end *)'#13#10'end'#13#10));
  Assert.AreEqual('', FormRun('clean', 'object Note: TNote'#13#10'  Caption = ''// {no} (*'''#13#10'  Icon.Data = {'#13#10'    0000010001}'#13#10'  Tag = 1'#13#10'  Mask.Data = {00FF}'#13#10'end'#13#10));
end;

// positive-control: the other tests see the findings of the same project with the rules named
procedure TDLTV300OwnFaultsTest.DefaultsOfTheRules;
begin
  var Messages: string;
  var Plain: string:= TDLEngine.Run(Arguments(['lint-all', '--quiet']), FWork).StdOut;
  for var R: string in OFF_RULES do Assert.AreEqual('', FindingLines(Plain, R, Messages), R);
  Assert.AreEqual(MarkedLines('uRecord'), FindingLines(Plain, RULE_RECORD, Messages), RULE_RECORD);
  Assert.AreEqual(MarkedLines('uQueue'), FindingLines(Plain, RULE_WINDOW, Messages), RULE_WINDOW);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300OwnFaultsTest);

end.
