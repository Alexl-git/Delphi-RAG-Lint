unit DLT.V317texts.Code;

/// <summary>2.17 TRANSB317. The texts written in the code: every string literal once, what the user reads without a reason, everything else
/// with one.</summary>
/// <remarks>RED on the base: the unit is new. Two units, so that a way through another unit is there. Category v317texts.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Report.Texts;

type
  /// <summary>Texts of the code of a small project.</summary>
  [TestFixture]
  [Category('v317texts')]
  TDLTV317CodeTextsTest = class
  strict private
    FWork: string;
    FTexts: TTextList;
    function Row(const pText: string): TUserText;
  public
    /// <summary>Writes two units and reads their texts.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>A text of the user: one row, no reason, and the note says what shows it.</summary>
    /// <param name="pText">The text; | is a line break.</param>
    /// <param name="pKey">The key without the hash of the text.</param>
    /// <param name="pNote">The note.</param>
    [Test]
    [TestCase('ResourceString', 'The order is gone;res:uTexts/SGone;', ';')]
    [TestCase('ResourceStringOfTwoPieces', 'The order was saved;res:uTexts/SSaved;', ';')]
    [TestCase('Placeholders', 'Order %s has %d lines;res:uTexts/SLines;keep %s, %d', ';')]
    [TestCase('ConstInAMessage', 'Save the order?;const:uTexts/CAsk;shown as: message', ';')]
    [TestCase('ConstOfAnotherUnit', 'Order book;const:uTexts/CTitle;shown as: Caption', ';')]
    [TestCase('ConstList', 'Monday;const:uTexts/CDays[]#;shown as: list', ';')]
    [TestCase('Message', 'It''s done|now;code:uMain/TMainForm.Go/#;shown as: message', ';')]
    [TestCase('OneWordInAMessage', 'done;code:uMain/TMainForm.Go/#;shown as: message', ';')]
    [TestCase('MessageWithTitle', 'Question;code:uMain/TMainForm.Go/#;shown as: message', ';')]
    [TestCase('Exception', 'No order %s!code:uMain/TMainForm.Go/#!shown as: exception; keep %s', '!')]
    [TestCase('Caption', 'Orders;code:uMain/TMainForm.Go/#;shown as: Caption', ';')]
    [TestCase('Hint', 'Opens the list;code:uMain/TMainForm.Go/#;shown as: Hint', ';')]
    [TestCase('Text', 'type here;code:uMain/TMainForm.Go/#;shown as: Text', ';')]
    [TestCase('DisplayLabel', 'Quantity;code:uMain/TMainForm.Go/#;shown as: DisplayLabel', ';')]
    [TestCase('Choice', 'open;code:uMain/TMainForm.Go/#;shown as: Caption', ';')]
    [TestCase('FileFilter', 'Images|*.bmp!code:uMain/TMainForm.Go/#!shown as: Filter', '!')]
    [TestCase('Variable', 'by a variable;code:uMain/TMainForm.Ways/#;shown as: message', ';')]
    [TestCase('OwnMessageRoutine', 'by a routine;code:uMain/TMainForm.Ways/#;shown as: message', ';')]
    [TestCase('ResultOfAFunction', 'ready;code:uMain/TMainForm.StateName/#;shown as: Caption', ';')]
    [TestCase('PropertyWithSetter', 'by a property;code:uMain/TMainForm.Ways/#;shown as: Caption', ';')]
    [TestCase('NotKnown', 'Nobody knows where;code:uMain/TMainForm.Ways/#;place on the screen not known', ';')]
    [TestCase('Manual', 'multi|line;code:uMain/TMainForm.Ways/#;shown as: message', ';')]
    procedure ShownText(const pText, pKey, pNote: string);
    /// <summary>A text that is none for the user: one row, with the reason.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pReason">The reason.</param>
    [Test]
    [TestCase('Field', 'QTY;name of a field or parameter', ';')]
    [TestCase('Sql', 'select ID from ORDERS;SQL', ';')]
    [TestCase('SqlPart', ' where a = 1;SQL', ';')]
    [TestCase('SqlLine', 'order it;SQL', ';')]
    [TestCase('File', 'orders.txt;file or address', ';')]
    [TestCase('Log', 'Started the program;log line', ';')]
    [TestCase('LogByVariable', 'Ended the program;log line', ';')]
    [TestCase('Key', 'Last user;key or setting', ';')]
    [TestCase('KeyConst', 'Window place;key or setting', ';')]
    [TestCase('Compared', 'yes please;compared, not shown', ';')]
    [TestCase('CaseLabel', 'x y;compared, not shown', ';')]
    [TestCase('Developer', 'Argument missing;exception for developers', ';')]
    [TestCase('OwnDeveloperClass', 'Wrong call;exception for developers', ';')]
    [TestCase('Font', 'Segoe UI;font', ';')]
    [TestCase('DateFormat', 'dd mmm yyyy;format of a number or date', ';')]
    [TestCase('NoLetters', ' - ;no letters', ';')]
    [TestCase('DataFilter', 'ID = 3;filter of data', ';')]
    [TestCase('Attribute', 'orders table;attribute', ';')]
    [TestCase('UnknownWord', 'abc;one word, seen nowhere on the screen', ';')]
    procedure MarkedText(const pText, pReason: string);
    /// <summary>A text put together is one row; the variables are {1}, {2} and stand in the note.</summary>
    [Test]
    procedure JoinedText;
    /// <summary>Each row has the text once, a key of its own, its line, and the rows go from top to bottom.</summary>
    [Test]
    procedure RowsInOrder;
    /// <summary>Place, property and place in a list are filled.</summary>
    [Test]
    procedure PlaceAndProperty;
    /// <summary>The default value of a parameter stands in the class and in the body, and is one text.</summary>
    [Test]
    procedure DefaultValueOnce;
    /// <summary>A line more above changes no key.</summary>
    [Test]
    procedure KeysStay;
    /// <summary>A file that is not there costs only its own texts.</summary>
    [Test]
    procedure MissingFile;
    /// <summary>2000 pieces in one chain are one text.</summary>
    [Test]
    procedure LongChain;
    /// <summary>A word with letters outside of ASCII is no name or key, so it stays a text in an unknown place.</summary>
    [Test]
    procedure OtherLetters;
  end;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DRagLint.Report.TextsCode,
  DLT.WorkDir;

const
  TEXTS_UNIT = 'unit uTexts;'#10'interface'#10'resourcestring'#10'  SGone = ''The order is gone'';'#10'  SSaved = ''The order '' + ''was saved'';'#10 +
    '  SLines = ''Order %s has %d lines'';'#10'const'#10'  CAsk = ''Save the order?'';'#10'  CTitle = ''Order book'';'#10'  CPlace = ''Window place'';'#10 +
    '  CDays: array[0..1] of string = (''Monday'', ''Tuesday'');'#10'type'#10'  EWrongCall = class(EArgumentException);'#10'implementation'#10'end.'#10;
  MAIN_UNIT = 'unit uMain;'#10'interface'#10'uses Vcl.Forms, uTexts;'#10'type'#10'  [Table(''orders table'')]'#10'  TMainForm = class(TForm)'#10'  private'#10'    FHead: string;'#10 +
    '    procedure SetHead(const pHead: string);'#10'    procedure Tell(const pText: string; const pTitle: string = ''Order desk'');'#10'    function StateName: string;'#10'  public'#10 +
    '    procedure Go(const pName: string);'#10'    procedure Ways;'#10'    property Head: string read FHead write SetHead;'#10'  end;'#10'implementation'#10 +
    'procedure TMainForm.SetHead(const pHead: string);'#10'begin'#10'  Caption := pHead;'#10'end;'#10 +
    'procedure TMainForm.Tell(const pText: string; const pTitle: string = ''Order desk'');'#10'begin'#10'  Application.MessageBox(PChar(pText), PChar(pTitle), 0);'#10'end;'#10 +
    'function TMainForm.StateName: string;'#10'begin'#10'  Result := ''ready'';'#10'end;'#10 +
    'procedure TMainForm.Go(const pName: string);'#10'begin'#10'  ShowMessage(''It''''s done''#13#10''now'');'#10'  ShowMessage(''done'');'#10 +
    '  if MessageBox(0, CAsk, ''Question'', 4) = 6 then Exit;'#10'  if pName = ''yes please'' then raise Exception.CreateFmt(''No order %s'', [pName]);'#10 +
    '  Button1.Caption := ''Orders'';'#10'  Button1.Hint := ''Opens the list'';'#10'  Edit1.Text := ''type here'';'#10'  Query1QTY.DisplayLabel := ''Quantity'';'#10 +
    '  Caption := if pName = '''' then ''open'' else CTitle;'#10'  OpenDialog1.Filter := ''Images|*.bmp'';'#10'  Query1.Filter := ''ID = 3'';'#10'  ComboBox1.Items.Add(CDays[1]);'#10 +
    '  Query1.FieldByName(''QTY'').AsInteger := 1;'#10'  Query1.SQL.Text := ''select ID from ORDERS'';'#10'  Extra := '' where a = 1'';'#10'  Query1.SQL.Add(''order it'');'#10 +
    '  List.SaveToFile(''orders.txt'');'#10'  Log.Add(''Started the program'');'#10'  Ini.ReadString(CPlace, ''Last user'', '''');'#10'  Font.Name := ''Segoe UI'';'#10 +
    '  Label2.Caption := FormatDateTime(''dd mmm yyyy'', Now) + '' - '' + pName;'#10'  case pName of ''x y'': Exit; end;'#10'  Thing := ''abc'';'#10'end;'#10 +
    'procedure TMainForm.Ways;'#10'var'#10'  Msg, Line: string;'#10'begin'#10'  Msg := ''by a variable'';'#10'  ShowMessage(Msg);'#10'  Line := ''Ended the program'';'#10'  WriteLog(Line);'#10 +
    '  Tell(''by a routine'');'#10'  Head := ''by a property'';'#10'  Label1.Caption := StateName;'#10'  if Msg = '''' then raise EArgumentException.Create(''Argument missing'');'#10 +
    '  if Line = '''' then raise EWrongCall.Create(''Wrong call'');'#10'  Something.Handle(''Nobody knows where'');'#10'  ShowMessage(''multi'' + sLineBreak + ''line'');'#10 +
    '  ShowMessage(''Order '' + Msg + '' of '' + Format(''%d lines'', [Line.Length]) + '' for '' + UserOf(''KEY'') + ''.'');'#10'end;'#10'end.'#10;

{ The rows of some files. }
function TextsOf(const pFiles: TArray<string>): TTextList;
begin
  Result:= TTextList.Create;
  var Input:= Default(TTextInput);
  Input.BaseDir:= TPath.GetDirectoryName(pFiles[0]);
  Input.Files:= pFiles;
  var Source: ITextSource:= CodeTextSource;
  Source.Collect(Input, Result);
end;

procedure TDLTV317CodeTextsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v317texts');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uTexts.pas'), TEXTS_UNIT);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uMain.pas'), MAIN_UNIT);
  FTexts:= TextsOf([TPath.Combine(FWork, 'uTexts.pas'), TPath.Combine(FWork, 'uMain.pas')]);
end;

procedure TDLTV317CodeTextsTest.TearDownFixture;
begin
  FTexts.Free;
  TDLWorkDir.Drop(FWork);
end;

{ The one row with this text. }
function TDLTV317CodeTextsTest.Row(const pText: string): TUserText;
begin
  Result:= Default(TUserText);
  var Times:= 0;
  for var One in FTexts.Items do
    if One.Text = pText then
    begin
      Result:= One;
      Inc(Times);
    end;
  Assert.AreEqual(1, Times, 'rows with ' + pText);
end;

procedure TDLTV317CodeTextsTest.ShownText(const pText, pKey, pNote: string);
begin
  var Text:= if pText.Contains('*') then pText else pText.Replace('|', #13#10);
  var Found:= Row(Text);
  Assert.AreEqual('', Found.NoText, 'reason');
  Assert.AreEqual(if pKey.EndsWith('#') then pKey + TextHash(Text) else pKey, Found.Key);
  Assert.AreEqual(pNote, Found.Note);
end;

procedure TDLTV317CodeTextsTest.MarkedText(const pText, pReason: string);
begin
  if pText = ' - ' then
    Assert.AreEqual(pReason, Row('{1} - {2}').NoText)
  else
    Assert.AreEqual(pReason, Row(pText).NoText);
end;

procedure TDLTV317CodeTextsTest.JoinedText;
begin
  var Found:= Row('Order {1} of %d lines for {2}.');
  Assert.AreEqual('', Found.NoText);
  Assert.AreEqual('joined from parts: {1} = Msg, {2} = UserOf(''...''); shown as: message; keep %d', Found.Note);
  Assert.AreNotEqual('', Row('KEY').NoText, 'a text inside of a part is a row of its own');
end;

procedure TDLTV317CodeTextsTest.RowsInOrder;
begin
  Assert.IsTrue(FTexts.Items.Count > 40, 'texts are found');
  var Keys:= TDictionary<string, Boolean>.Create;
  try
    var Last:= 0;
    var LastFile:= '';
    for var One in FTexts.Items do
    begin
      Assert.IsFalse(Keys.ContainsKey(One.Key), One.Key);
      Keys.Add(One.Key, True);
      if One.FilePath <> LastFile then
        Last:= 0;
      LastFile:= One.FilePath;
      Assert.IsTrue(One.Line >= Last, One.Key);
      Last:= One.Line;
    end;
  finally
    Keys.Free;
  end;
  Assert.AreEqual(4, Row('The order is gone').Line);
end;

procedure TDLTV317CodeTextsTest.PlaceAndProperty;
begin
  Assert.AreEqual('TMainForm.Go', Row('Orders').Place);
  Assert.AreEqual('Button1.Caption', Row('Orders').Prop);
  Assert.AreEqual('uTexts', Row('Order book').Place);
  Assert.AreEqual('CTitle', Row('Order book').Prop);
  Assert.AreEqual(2, Row('Tuesday').ItemNo);
  Assert.AreEqual(TPath.Combine(FWork, 'uMain.pas'), Row('Orders').FilePath);
  Assert.IsTrue(Row('Orders').Kind = tkLiteral);
  Assert.IsTrue(Row('Order book').Kind = tkConst);
  Assert.IsTrue(Row('The order is gone').Kind = tkResourceString);
end;

procedure TDLTV317CodeTextsTest.DefaultValueOnce;
begin
  Assert.AreEqual('', Row('Order desk').NoText);
  Assert.AreEqual('shown as: message', Row('Order desk').Note);
end;

procedure TDLTV317CodeTextsTest.KeysStay;
begin
  var Moved:= TPath.Combine(FWork, 'moved');
  TDirectory.CreateDirectory(Moved);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Moved, 'uMain.pas'), MAIN_UNIT.Replace('begin'#10, 'begin'#10'  ShowMessage(''Something new'');'#10));
  var Later:= TextsOf([TPath.Combine(FWork, 'uTexts.pas'), TPath.Combine(Moved, 'uMain.pas')]);
  try
    var Keys: TArray<string>:= nil;
    for var One in Later.Items do
      Keys:= Keys + [One.Key];
    Assert.IsTrue(FTexts.Items.Count > 0);
    for var One in FTexts.Items do
      Assert.Contains<string>(Keys, One.Key);
  finally
    Later.Free;
  end;
end;

procedure TDLTV317CodeTextsTest.MissingFile;
begin
  var Found:= TextsOf([TPath.Combine(FWork, 'uGone.pas'), TPath.Combine(FWork, 'uTexts.pas')]);
  try
    Assert.AreEqual('The order is gone', Found.Items[0].Text);
  finally
    Found.Free;
  end;
end;

procedure TDLTV317CodeTextsTest.OtherLetters;
begin
  var Path:= TPath.Combine(FWork, 'uLetters.pas');
  TDLWorkDir.WriteAsciiCrlf(Path, 'unit uLetters;'#10'interface'#10'const'#10'  A = ''gr''#$F6#$DF''er'';'#10'  B = ''groesser'';'#10'implementation'#10'end.'#10);
  var Found:= TextsOf([Path]);
  try
    Assert.AreEqual(2, Integer(Found.Items.Count));
    Assert.AreEqual('gr'#$F6#$DF'er', Found.Items[0].Text);
    Assert.AreEqual('', Found.Items[0].NoText);
    Assert.AreEqual('one word, seen nowhere on the screen', Found.Items[1].NoText, 'control');
  finally
    Found.Free;
  end;
end;

procedure TDLTV317CodeTextsTest.LongChain;
const
  PIECES = 2000;
begin
  var Path:= TPath.Combine(FWork, 'uLong.pas');
  TDLWorkDir.WriteAsciiCrlf(Path, 'unit uLong;'#10'interface'#10'const'#10'  C = ''a''' + DupeString(#10'    + '' b''', PIECES) + ';'#10'implementation'#10'end.'#10);
  var Found:= TextsOf([Path]);
  try
    Assert.AreEqual(1, Integer(Found.Items.Count));
    Assert.AreEqual(1 + PIECES * Length(' b'), Found.Items[0].Text.Length);
  finally
    Found.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV317CodeTextsTest);

end.
