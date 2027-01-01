unit DLT.V317texts.Secrets;

/// <summary>2.17 TRANSA317: the table of export-texts goes to other people, so no cell of it may hold a password; and the rules for the
/// texts a spreadsheet or Format would spoil.</summary>
/// <remarks>Spec: docs\wiki\export-texts.md. Category v317texts. Each case hides the word geheim99 at one place and looks for it in the
/// whole table.</remarks>

interface

uses
  DUnitX.TestFramework, DRagLint.Report.Texts;

type
  /// <summary>Passwords, protected cells and numbered texts, on the sources of the texts directly.</summary>
  [TestFixture]
  [Category('v317texts')]
  TDLV317SecretsTest = class
  strict private
    FWork: string;
    function P(const pName: string): string;
    procedure WriteUnit(const pStatement: string);
    function Table(const pTexts: TTextList): string;
    function CodeTexts(const pStatement: string): TTextList;
    function FormTexts(const pLines: string): TTextList;
    function RoutineTexts(const pBody: string): TTextList;
    procedure NoSecret(const pTexts: TTextList; const pWhat: string);
  public
    /// <summary>A new folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A password in a statement reaches no cell: text, key, property, place, note.</summary>
    [Test]
    [TestCase('NoteOfAVariable', 'ShowMessage(''Login of '' + Decrypt(''Password=geheim99'') + '' failed'');')]
    [TestCase('NoteWithoutTheWord', 'ShowMessage(''Login of '' + Decrypt(''geheim99'') + '' failed'');')]
    [TestCase('NoteWithComment', 'ShowMessage(''Login of '' + UserOf({Password=geheim99} 1) + '' failed'');')]
    [TestCase('PropertyIndex', 'Boxes[Decrypt(''geheim99'')].Caption := ''Open'';')]
    [TestCase('Target', 'Conn.Password := ''geheim99'';')]
    [TestCase('IndexedTarget', 'Conn.Params.Values[''Password''] := ''geheim99'';')]
    [TestCase('ParameterByName', 'Q.ParamByName(''PASSWORD'').AsString := ''geheim99'';')]
    [TestCase('TextOfAnEdit', 'edtPassword.Text := ''geheim99'';')]
    [TestCase('Pair', 'Conn.Params.Add(''Password=geheim99'');')]
    [TestCase('NameThenValue', 'Settings.Handle(''Password''#44 ''geheim99'');')]
    [TestCase('DefaultOfASetting', 'S := Ini.ReadString(''Login''#44 ''Password''#44 ''geheim99'');')]
    [TestCase('Compared', 'if Pwd = ''geheim99'' then Exit;')]
    [TestCase('ComparedByCall', 'if SameText(edtPassword.Text#44 ''geheim99'') then Exit;')]
    [TestCase('NamedParameter', 'Login(''bob''#44 ''geheim99'');')]
    [TestCase('RoutineName', 'SetPassword(''geheim99'');')]
    [TestCase('Constant', 'Handle(DB_PASSWORD);')]
    [TestCase('ConstantByItsUse', 'Conn.Password := START_WORD;')]
    [TestCase('ConstantByParameter', 'Login(''bob''#44 START_WORD);')]
    [TestCase('Formatted', 'S := Format(''User=%s;Password=%s''#44 [''bob''#44 ''geheim99'']);')]
    [TestCase('Sentence', 'ShowMessage(''Use the password geheim99 for the first login'');')]
    [TestCase('CommandLine', 'Run(''isql -user sysdba -password geheim99'');')]
    [TestCase('Address', 'ShowMessage(''See http://bob' + ':geheim99@host/x for more'');')]
    procedure Code(const pStatement: string);
    /// <summary>Constants of records, a variable and a parameter with a default value.</summary>
    [Test] procedure Declarations;
    /// <summary>A password in a form reaches no cell.</summary>
    [Test]
    [TestCase('NameOfAnItem', 'Columns = <|item|Value = ''Server=x;Password=geheim99''|Caption = ''First''|end>')]
    [TestCase('ValueOfAnItem', 'Params = <|item|Key = ''Password''|Value = ''geheim99''|Caption = ''First''|end>')]
    [TestCase('ValueOfANamedItem', 'Params = <|item|Name = ''DB_PASSWORD''|Value = ''geheim99''|end>')]
    [TestCase('Line', 'Items.Strings = (|''User=bob''|''Password=geheim99'')')]
    [TestCase('Property', 'Connection.Password = ''geheim99''')]
    [TestCase('Caption', 'Caption = ''The first password: geheim99''')]
    procedure Form(const pLines: string);
    /// <summary>The start text of a password box, and the text an heir replaces.</summary>
    [Test] procedure FormsTogether;
    /// <summary>Texts that only speak of a password stay as they are.</summary>
    [Test] procedure WordsAboutPasswords;
    /// <summary>The end of a sentence that begins in another constant is a text for the user like the sentence itself.</summary>
    [Test] procedure ContinuedSentence;
    /// <summary>A constant behind `implementation` has nothing to do with one of the same name in another unit.</summary>
    [Test] procedure EqualNamesInTwoUnits;
    /// <summary>What only looks like a key: the names of the months of a parser, the digits of a hexadecimal number, a name beside LAST_KEY=%d.</summary>
    [Test] procedure NoPasswordAtAll;
    /// <summary>The same shapes, when they can be a password, stay masked.</summary>
    [Test]
    [TestCase('TokenOfAList', 'const Tokens: array[1..2] of string = (''geheim99''#44 ''geheim99''); var Token: string; begin Token := Tokens[1] + ''|'';')]
    [TestCase('WordsForAPassword', 'const START = ''geheim99|horse|battery''; begin Conn.Password := START;')]
    [TestCase('KeyAsText', 'begin S := Format(''LAST_KEY=%d;Key=%s''#44 [1#44 ''geheim99'']);')]
    [TestCase('PairWithANumber', 'begin S := Format(''Password=%d;%s''#44 [1#44 ''geheim99'']);')]
    [TestCase('EndOfASentence', 'const S1 = ''Please send us this report''; S2 = S1 + '' or password=geheim99 %s''; begin OpenURL(S2);')]
    procedure StaysMasked(const pBody: string);
    /// <summary>The digits of a hexadecimal number under another name can be a key.</summary>
    [Test]
    [TestCase('KeyByName', 'CRYPT_KEY')]
    [TestCase('UnknownName', 'IV')]
    [TestCase('KeyInHex', 'HexKey')]
    procedure DigitsAsKey(const pName: string);
    /// <summary>Every text that a spreadsheet makes a number or a date of has an apostrophe in front; the others have none.</summary>
    [Test] procedure ProtectedCells;
    /// <summary>TextOfCell gives the text back, also when the spreadsheet took the apostrophe away.</summary>
    [Test] procedure ReadBack;
    /// <summary>What Format replaces is named, a doubled percent sign as such, in the texts of forms too.</summary>
    [Test] procedure KeptPlaceholders;
    /// <summary>The key without its hash and the item name one text only, and a changed text keeps both.</summary>
    [Test] procedure PlaceOfATextWithoutName;
    /// <summary>The same for lists inside of items that have no name.</summary>
    [Test] procedure PlaceInAForm;
  end;

implementation

uses
  System.Generics.Collections, System.IOUtils, System.SysUtils, DRagLint.Diagnostics.ParseCache, DRagLint.Parser.SecretMask, DRagLint.Report.TextsCode, DRagLint.Report.TextsForm, DLT.WorkDir;

const
  HIDDEN_WORD = 'geheim99';
  UNIT_HEAD = 'unit uK;'#10'interface'#10'type'#10'  TK = class(TForm)'#10'    procedure Go;'#10'  end;'#10'const'#10'  START_WORD = ''%w'';'#10'  %c = ''%s'';'#10 +
    'implementation'#10'procedure Login(const pUser, pPassword: string);'#10'begin'#10'end;'#10'procedure TK.Go;'#10'begin'#10'  ShowMessage(''Order was saved'');'#10'  ';
  UNIT_END = #10'end;'#10'end.'#10;

function TDLV317SecretsTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLV317SecretsTest.Setup;
begin
  FWork:= TDLWorkDir.New('v317secrets');
end;

procedure TDLV317SecretsTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function Collected(const pSource: ITextSource; const pFiles: TArray<string>): TTextList;
begin
  Result:= TTextList.Create;
  var Input: TTextInput:= Default(TTextInput);
  Input.BaseDir:= TPath.GetDirectoryName(pFiles[0]);
  Input.Files:= pFiles;
  TAstParseCache.Clear; { one test can write the same file twice }
  pSource.Collect(Input, Result);
end;

procedure TDLV317SecretsTest.WriteUnit(const pStatement: string);
begin
  { a constant nobody uses for a password is a word like others }
  TDLWorkDir.WriteAsciiCrlf(P('uK.pas'), UNIT_HEAD.Replace('%w', if pStatement.Contains('START_WORD') then HIDDEN_WORD else 'harmless')
    .Replace('%s', if pStatement.Contains('DB_PASSWORD') then HIDDEN_WORD else 'harmless')
    .Replace('%c', if pStatement.Contains('DB_PASSWORD') then 'DB_PASSWORD' else 'DB_NAME') + pStatement + UNIT_END);
end;

function TDLV317SecretsTest.CodeTexts(const pStatement: string): TTextList;
begin
  WriteUnit(pStatement);
  Result:= Collected(CodeTextSource, [P('uK.pas')]);
end;

function TDLV317SecretsTest.FormTexts(const pLines: string): TTextList;
begin
  TDLWorkDir.WriteAsciiCrlf(P('uK.dfm'), 'object K: TK'#10'  Caption = ''Main window'''#10'  object Grid: TMyGrid'#10'    ' + pLines.Replace('|', #10'    ') + #10'  end'#10'end'#10);
  Result:= Collected(FormTextSource, [P('uK.dfm')]);
end;

function TDLV317SecretsTest.Table(const pTexts: TTextList): string;
begin
  Result:= TextsToCsv(pTexts, FWork, ',', False);
end;

procedure TDLV317SecretsTest.NoSecret(const pTexts: TTextList; const pWhat: string);
begin
  var Text: string:= Table(pTexts);
  Assert.DoesNotContain(Text, HIDDEN_WORD, pWhat);
  Assert.DoesNotContain(Text, TextHash(HIDDEN_WORD), 'a hash of a short word can be guessed');
  Assert.Contains(Text, pWhat, 'control: the other texts are there');
end;

{ ---------- passwords ---------- }

procedure TDLV317SecretsTest.Code(const pStatement: string);
begin
  var Found: TTextList:= CodeTexts(pStatement.Replace('#44', ','));
  try
    NoSecret(Found, 'Order was saved');
  finally
    Found.Free;
  end;
end;

procedure TDLV317SecretsTest.Declarations;
begin
  TDLWorkDir.WriteAsciiCrlf(P('uD.pas'), 'unit uD;'#10'interface'#10'type'#10'  TPair = record Name, Value: string; end;'#10'const'#10'  PAIRS: array[0..1] of TPair = ('#10 +
    '    (Name: ''Title''; Value: ''Order book''),'#10'    (Name: ''Password''; Value: ''geheim99''));'#10'var'#10'  Password: string = ''geheim99'';'#10 +
    'procedure Login(const pPassword: string = ''geheim99'');'#10'implementation'#10'procedure Login(const pPassword: string = ''geheim99'');'#10'begin'#10'end;'#10'end.'#10);
  var Found: TTextList:= Collected(CodeTextSource, [P('uD.pas')]);
  try
    NoSecret(Found, 'Order book');
  finally
    Found.Free;
  end;
end;

procedure TDLV317SecretsTest.Form(const pLines: string);
begin
  var Found: TTextList:= FormTexts(pLines);
  try
    NoSecret(Found, 'Main window');
  finally
    Found.Free;
  end;
end;

procedure TDLV317SecretsTest.FormsTogether;
begin
  TDLWorkDir.WriteAsciiCrlf(P('uBase.dfm'), 'object Base: TBase'#10'  Caption = ''Main window'''#10'  object lblA: TLabel'#10'    Caption = ''Password=geheim99'''#10'  end'#10 +
    '  object edtPassword: TEdit'#10'    Text = ''geheim99'''#10'  end'#10'end'#10);
  TDLWorkDir.WriteAsciiCrlf(P('uHeir.dfm'), 'inherited Heir: THeir'#10'  inherited lblA: TLabel'#10'    Caption = ''Say it'''#10'  end'#10'end'#10);
  TDLWorkDir.WriteAsciiCrlf(P('uBase.pas'), 'unit uBase;'#10'interface'#10'type'#10'  TBase = class(TForm)'#10'  end;'#10'implementation'#10'{$R *.dfm}'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(P('uHeir.pas'), 'unit uHeir;'#10'interface'#10'uses uBase;'#10'type'#10'  THeir = class(TBase)'#10'  end;'#10'implementation'#10'{$R *.dfm}'#10'end.'#10);
  var Found: TTextList:= Collected(FormTextSource, [P('uBase.dfm'), P('uHeir.dfm'), P('uBase.pas'), P('uHeir.pas')]);
  try
    NoSecret(Found, 'Say it');
  finally
    Found.Free;
  end;
end;

procedure TDLV317SecretsTest.WordsAboutPasswords;
begin
  for var Text: string in ['Password', 'Enter your password:', 'The password must have 8 characters', 'Password: %s', 'Old password', 'Password 2', 'The token of {1} has expired',
    'Basic functions', 'Rechtschreibpruefung einschalten', 'Pass 12 of 30', 'Exit to &Blueprint4', 'Order AB-12345 was saved'] do
  begin
    var Texts: TTextList:= CodeTexts('ShowMessage(' + QuotedStr(Text) + ');');
    try
      Assert.Contains(Table(Texts), ',' + Text + ',,', Text);
    finally
      Texts.Free;
    end;
  end;
  var OfParser: TTextList:= CodeTexts('if SameText(Tokens[1], ''channel'') then Exit;');
  try
    Assert.Contains(Table(OfParser), ',channel,');
  finally
    OfParser.Free;
  end;
  var OfForm: TTextList:= FormTexts('Caption = ''Password''|Columns = <|item|FieldName = ''PASSWORD''|Title.Caption = ''Your password''|end>');
  try
    Assert.Contains(Table(OfForm), 'form:uK/Grid/Caption,form,Password,,');
    Assert.Contains(Table(OfForm), 'form:uK/Grid/Columns[FieldName=PASSWORD].Title.Caption,form,Your password,,');
  finally
    OfForm.Free;
  end;
end;

{ The texts of a routine with declarations of its own. }
function TDLV317SecretsTest.RoutineTexts(const pBody: string): TTextList;
begin
  TDLWorkDir.WriteAsciiCrlf(P('uR.pas'), 'unit uR;'#10'interface'#10'procedure Go;'#10'implementation'#10'procedure Go;'#10 + pBody + #10'  ShowMessage(''Order was saved'');'#10'end;'#10'end.'#10);
  Result:= Collected(CodeTextSource, [P('uR.pas')]);
end;

procedure TDLV317SecretsTest.ContinuedSentence;
const
  BODY = 'const S_BASE = ''%s''; S_FULL = S_BASE + ''%s''; begin OpenURL(S_FULL);';

  function ReasonOfEnd(const pStart, pEnd: string): string;
  begin
    Result:= 'not found';
    var Texts: TTextList:= RoutineTexts(Format(BODY, [pStart, pEnd]));
    try
      for var One: TUserText in Texts.Items do
        if One.Text = '{1}' + pEnd then Result:= One.NoText;
    finally
      Texts.Free;
    end;
  end;

begin
  Assert.AreEqual('', ReasonOfEnd('Please report this on the web site', ' or attach %s'));
  { controls }
  Assert.AreEqual('file or address', ReasonOfEnd('http://example.com', ' or attach %s'));
  Assert.AreEqual('file or address', ReasonOfEnd('Please report this on the web site', '?x=1'));
  Assert.AreEqual('file or address', ReasonOfEnd('Please report this on the web site', ' in data\old files'));
end;

procedure TDLV317SecretsTest.EqualNamesInTwoUnits;

  function Reasons(const pSecond, pThird: string): string;
  begin
    TDLWorkDir.WriteAsciiCrlf(P('uA.pas'), 'unit uA;'#10'interface'#10'implementation'#10'const S_ONE = ''The first list'';'#10'procedure Go;'#10'begin'#10'  ShowMessage(S_ONE);'#10'end;'#10'end.'#10);
    TDLWorkDir.WriteAsciiCrlf(P('uB.pas'), 'unit uB;'#10 + pSecond + #10'end.'#10);
    TDLWorkDir.WriteAsciiCrlf(P('uC.pas'), 'unit uC;'#10'interface'#10'implementation'#10'uses uB;'#10 + pThird + #10'end.'#10);
    var Texts: TTextList:= Collected(CodeTextSource, [P('uA.pas'), P('uB.pas'), P('uC.pas')]);
    try
      Result:= '';
      for var One: TUserText in Texts.Items do
        if One.Key.EndsWith('/S_ONE') then Result:= Result + Format('%s=%s;', [One.Text, One.NoText]);
    finally
      Texts.Free;
    end;
  end;

begin
  Assert.AreEqual('The first list=;The second list=file or address;',
    Reasons('interface'#10'implementation'#10'const S_ONE = ''The second list'';'#10'procedure Go;'#10'begin'#10'  OpenURL(S_ONE);'#10'end;', ''));
  Assert.AreEqual('The first list=;<masked>=password or connection;',
    Reasons('interface'#10'implementation'#10'const S_ONE = ''geheim99'';'#10'procedure Go;'#10'begin'#10'  Conn.Password := S_ONE;'#10'end;', ''), 'a password by its own use');
  { controls: a name other units can use is followed into them }
  Assert.AreEqual('The first list=;The second list=;',
    Reasons('interface'#10'const S_ONE = ''The second list'';'#10'implementation'#10'procedure Go;'#10'begin'#10'  OpenURL(S_ONE);'#10'end;', 'procedure Go;'#10'begin'#10'  ShowMessage(S_ONE);'#10'end;'));
  Assert.AreEqual('The first list=;<masked>=password or connection;',
    Reasons('interface'#10'const S_ONE = ''geheim99'';'#10'implementation', 'procedure Go;'#10'begin'#10'  Conn.Password := S_ONE;'#10'end;'));
  Assert.Contains(Reasons('interface'#10'implementation'#10'const S_ONE = ''geheim99'';'#10'{$I uses.inc}', 'procedure Go;'#10'begin'#10'  Conn.Password := S_ONE;'#10'end;'), '<masked>',
    'an include file can use it');
end;

procedure TDLV317SecretsTest.NoPasswordAtAll;
begin
  var Texts: TTextList:= RoutineTexts('const Tokens: array[1..2] of string = (''JAN|JANUARY|ENERO'', ''FEB|FEBRUARY''); Hex: array [0 .. 17] of Char = ''0123456789ABCDEF >'';'#10 +
    'OUT_NAME = ''QPC_OUT=''; var Token: string; begin Token := Tokens[1] + ''|''; S := Format(''|IN=%d|'' + OUT_NAME + ''%.*d|LAST_KEY=%d'', [1, 2, 3, 4]);');
  try
    for var Text: string in ['JAN|JANUARY|ENERO', 'FEB|FEBRUARY', '0123456789ABCDEF >', 'QPC_OUT='] do
      Assert.Contains(Table(Texts), ',' + Text + ',', Text);
    Assert.Contains(Table(Texts), ',0123456789ABCDEF >,code or switch,', 'nobody translates digits');
  finally
    Texts.Free;
  end;
end;

procedure TDLV317SecretsTest.StaysMasked(const pBody: string);
begin
  var Texts: TTextList:= RoutineTexts(pBody.Replace('#44', ','));
  try
    NoSecret(Texts, 'Order was saved');
  finally
    Texts.Free;
  end;
end;

procedure TDLV317SecretsTest.DigitsAsKey(const pName: string);
begin
  var Texts: TTextList:= RoutineTexts('const ' + pName + ' = ''0123456789ABCDEF''; begin Handle(' + pName + ');');
  try
    Assert.DoesNotContain(Table(Texts), '0123456789ABCDEF');
    Assert.Contains(Table(Texts), MASKED_VALUE);
  finally
    Texts.Free;
  end;
end;

{ ---------- cells ---------- }

function CellOf(const pText: string): string;
begin
  var Texts: TTextList:= TTextList.Create;
  try
    var One: TUserText:= Default(TUserText);
    One.Key:= 'k';
    One.Text:= pText;
    Texts.Add(One);
    Result:= TextsToCsv(Texts, '', #9, False).Split([#10])[1].Split([#9])[2];
  finally
    Texts.Free;
  end;
end;

procedure TDLV317SecretsTest.ProtectedCells;
begin
  for var Text: string in ['Sept 5', 'SEPT1', '12 a', '3 p', '5 Juni', '1 Mai', '3 mars', '007', '3/4', 'Jan 5', '=Price', 'TRUE', '''s avonds'] do
    Assert.AreEqual('''' + Text, CellOf(Text));
  for var Text: string in ['Save', 'Order 5', 'Panel 2', '5 pieces', 'May', 'a', 'Page %d of %d'] do
    Assert.AreEqual(Text, CellOf(Text));
end;

procedure TDLV317SecretsTest.ReadBack;
begin
  for var Text: string in ['Save', '''s avonds', '''Twas', '=Price', '007', '-', 'Sept 5'] do
  begin
    var Cell: string:= CellOf(Text);
    Assert.AreEqual(Text, TextOfCell(Cell), 'the file as it was written');
    if Cell <> Text then Assert.AreEqual(Text, TextOfCell(Cell.Substring(1)), 'Excel took the apostrophe away: ' + Text);
  end;
end;

procedure TDLV317SecretsTest.KeptPlaceholders;
begin
  var Texts: TTextList:= CodeTexts('ShowMessage(Format(''%d files, 100%%sure'', [1]));');
  try
    Assert.Contains(Table(Texts), 'keep %d, %%');
    Assert.DoesNotContain(Table(Texts), ', %s');
  finally
    Texts.Free;
  end;
  Texts:= FormTexts('Caption = ''Page %d of %d''|Hint = ''100 % sure''');
  try
    Assert.AreEqual('keep %d, %d', Texts.Items[1].Note);
    Assert.AreEqual('', Texts.Items[2].Note);
  finally
    Texts.Free;
  end;
  Texts:= FormTexts('Caption = ''50%discount''|Hint = ''50%discount for %s''');
  try
    Assert.AreEqual('', Texts.Items[1].Note, 'a percentage before a word');
    Assert.AreEqual('keep %d, %s', Texts.Items[2].Note);
  finally
    Texts.Free;
  end;
end;

{ ---------- the place of a text without a name ---------- }

{ The key up to its hash and the item. }
function Places(const pTexts: TTextList): string;
begin
  var Found: TArray<string>:= nil;
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var One: TUserText in pTexts.Items do
    begin
      var Cut: Integer:= One.Key.IndexOf('#h');
      if Cut < 0 then Continue;
      Assert.IsTrue(One.ItemNo > 0, 'no item: ' + One.Key);
      var Place: string:= Format('%s %d', [One.Key.Substring(0, Cut), One.ItemNo]);
      Assert.IsTrue(Seen.TryAdd(Place, True), 'twice: ' + Place);
      Found:= Found + [Place];
    end;
  finally
    Seen.Free;
  end;
  Result:= string.Join(#10, Found);
  Assert.AreNotEqual('', Result);
end;

procedure TDLV317SecretsTest.PlaceOfATextWithoutName;
const
  STATEMENTS = 'ShowMessage(''Please wait''); ShowMessage(''Please wait''); Log(''x y''); ShowMessage(''Order was sent'');';
begin
  var Before: TTextList:= CodeTexts(STATEMENTS);
  var After: TTextList:= nil;
  try
    After:= CodeTexts(STATEMENTS.Replace('was sent', 'was not sent'));
    Assert.AreEqual(Places(Before), Places(After));
    Assert.Contains(Places(Before), 'code:uK/TK.Go/ 5');
  finally
    After.Free;
    Before.Free;
  end;
  TDLWorkDir.WriteAsciiCrlf(P('uD.pas'), 'unit uD;'#10'interface'#10'const'#10'  NAMES: array[0..1, 0..1] of string = ((''Red wine'', ''White wine''), (''Red beer'', ''White beer''));'#10'implementation'#10'end.'#10);
  Before:= Collected(CodeTextSource, [P('uD.pas')]);
  try
    Assert.AreEqual(4, Integer(Before.Items.Count));
    Assert.Contains(Places(Before), ' 4');
  finally
    Before.Free;
  end;
end;

procedure TDLV317SecretsTest.PlaceInAForm;
begin
  var Texts: TTextList:= FormTexts('Bars = <|item|Buttons = <|item|Caption = ''One''|end|item|Caption = ''Two''|end>|end|item|Buttons = <|item|Caption = ''Three''|end>|Items.Strings = (|''A b''|''C d'')|end|item|Items.Strings = (|''E f'')|end>');
  try
    Assert.AreEqual(7, Integer(Texts.Items.Count));
    Places(Texts);
  finally
    Texts.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV317SecretsTest);

end.
