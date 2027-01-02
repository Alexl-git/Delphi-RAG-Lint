unit DLT.V320trans.Passwords;

/// <summary>2.20 TRANS320: a password reaches the table of export-texts masked, or the end of the answer names it; on no way does it get there
/// without a word. Equal member names of two classes are not mixed.</summary>
/// <remarks>Spec: docs\wiki\export-texts.md. Category v320trans. The word is a plain one, so only the way it takes can give it away.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The ways of a password.</summary>
  [TestFixture]
  [Category('v320trans')]
  TDLV320PasswordsTest = class
  strict private
    FWork: string;
    function Seen(const pUnits: TArray<string>): string;
    function OnWay(const pDeclared, pStatements: string): string;
    function GivenTo(const pDeclared, pFirst, pValue: string): string;
  public
    /// <summary>A new folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A field of a class: over a variable, a parameter, a cast, a pointer, another object, an ancestor.</summary>
    [Test] procedure Fields;
    /// <summary>A property with a field, with a getter, of an interface; a method without brackets; a constant of a class.</summary>
    [Test] procedure PropertiesAndMethods;
    /// <summary>A record that is a variable, a constant, an item of an array, and one in a `with`.</summary>
    [Test] procedure Records;
    /// <summary>An item of a constant array, by its number and with for..in.</summary>
    [Test] procedure Lists;
    /// <summary>The same member given to Params, to a setter, into a pair, compared, trimmed.</summary>
    [Test] procedure Receivers;
    /// <summary>What nobody can know is named: an object without a type, a string list, a dictionary, a default value, a login call, a long way.</summary>
    [Test] procedure Doubts;
    /// <summary>A resourcestring, a text with blanks and a word about passwords are named and not masked.</summary>
    [Test] procedure GivenButNotMasked;
    /// <summary>Controls: another class with a member of this name, a message, a key of a settings file are neither masked nor named.</summary>
    [Test] procedure Harmless;
    /// <summary>A member of one class is shown, the one of the other class is a file name; in one unit and in two.</summary>
    [Test] procedure EqualMembers;
    /// <summary>An overridden method and a method of an interface are one with the first one.</summary>
    [Test] procedure VirtualMethods;
    /// <summary>Five suspects of one file share a line with their number; four have one each.</summary>
    [Test] procedure ManyInOneLine;
  end;

implementation

uses
  System.IOUtils, System.SysUtils, DLT.Engine, DLT.WorkDir, DRagLint.Diagnostics.ParseCache, DRagLint.Report.Texts, DRagLint.Report.TextsCode, DRagLint.Report.TextsSuspect;

const
  WORD_IS = 'herbstwind';
  MASKED = 'masked';
  NAMED = 'named';
  BOX = 'type TSet = class'#10'  DbWord: string;'#10'end;'#10'var Settings: TSet;'#10;
  PUT_IN = '  Settings.DbWord := ''herbstwind'';'#10;

procedure TDLV320PasswordsTest.Setup;
begin
  FWork:= TDLWorkDir.New('v320pass');
end;

procedure TDLV320PasswordsTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The units uA, uB ..: for each text with the word, or that begins with `The `, what becomes of it. }
function TDLV320PasswordsTest.Seen(const pUnits: TArray<string>): string;
begin
  var Input: TTextInput:= Default(TTextInput);
  Input.BaseDir:= FWork;
  for var I: Integer:= 0 to High(pUnits) do
  begin
    var Name: string:= 'u' + Char(Ord('A') + I);
    var Path: string:= TPath.Combine(FWork, Name + '.pas');
    TDLWorkDir.WriteAsciiCrlf(Path, 'unit ' + Name + ';'#10'interface'#10 + pUnits[I] + 'end.'#10);
    Input.Files:= Input.Files + [Path];
  end;
  TAstParseCache.Clear; { a test writes the same file many times }
  Result:= '';
  var Texts: TTextList:= TTextList.Create;
  try
    CodeTextSource.Collect(Input, Texts);
    var Suspects: TArray<TSuspect>:= SuspiciousTexts(Texts.Items.ToArray);
    for var I: Integer:= 0 to Texts.Items.Count - 1 do
    begin
      var One: TUserText:= Texts.Items[I];
      var IsNamed: Boolean:= False;
      for var Suspect: TSuspect in Suspects do
        IsNamed:= IsNamed or (Suspect.Index = I);
      if One.Text.Contains('<masked>') then
        Result:= Result + MASKED + ';'
      else if One.Text.Contains(WORD_IS) then
        Result:= Result + (if IsNamed then NAMED else 'not seen') + ';'
      else if One.Text.StartsWith('The ') then
        Result:= Result + Format('%s=%s%s;', [One.Text, One.NoText, if IsNamed then ' ' + NAMED else '']);
    end;
  finally
    Texts.Free;
  end;
end;

function TDLV320PasswordsTest.OnWay(const pDeclared, pStatements: string): string;
begin
  Result:= Seen([pDeclared + 'implementation'#10'procedure Go;'#10'begin'#10 + pStatements + 'end;'#10]);
end;

{ After pFirst, pValue is the password of a connection. }
function TDLV320PasswordsTest.GivenTo(const pDeclared, pFirst, pValue: string): string;
begin
  Result:= OnWay(pDeclared, pFirst + '  Conn.Password := ' + pValue + ';'#10);
end;

procedure TDLV320PasswordsTest.Fields;
begin
  Assert.AreEqual('masked;', GivenTo(BOX, PUT_IN, 'Settings.DbWord'), 'a variable of the unit');
  Assert.AreEqual('masked;', GivenTo(BOX + 'type TOther = class'#10'  DbWord: string;'#10'end;'#10, PUT_IN, 'Settings.DbWord'), 'another class has the name too');
  Assert.AreEqual('masked;', Seen([BOX + 'implementation'#10'procedure Fill(pSet: TSet);'#10'begin'#10'  pSet.DbWord := ''herbstwind'';'#10'end;'#10 +
    'procedure Go(pSet: TSet);'#10'begin'#10'  Conn.Password := pSet.DbWord;'#10'end;'#10]), 'a parameter');
  Assert.AreEqual('masked;', GivenTo(BOX, '  TSet(Sender).DbWord := ''herbstwind'';'#10, '(Sender as TSet).DbWord'), 'two casts');
  Assert.AreEqual('masked;', GivenTo('type PRec = ^TRec;'#10'  TRec = record'#10'  DbWord: string;'#10'end;'#10'var Rec: PRec;'#10, '  Rec^.DbWord := ''herbstwind'';'#10, 'Rec.DbWord'), 'a pointer');
  Assert.AreEqual('masked;', GivenTo(BOX + 'type TMain = class'#10'  Inner: TSet;'#10'end;'#10'var Main: TMain;'#10, '  Main.Inner.DbWord := ''herbstwind'';'#10, 'Main.Inner.DbWord'),
    'an object in an object');
  Assert.AreEqual('masked;', GivenTo(BOX + 'type TMore = class(TSet)'#10'end;'#10'var More: TMore;'#10, PUT_IN, 'More.DbWord'), 'an ancestor');
  Assert.AreEqual('masked;', GivenTo('type TSet = class'#10'  Value: string;'#10'end;'#10'var Settings: TSet;'#10, '  Settings.Value := ''herbstwind'';'#10, 'Settings.Value'),
    'a name many classes have');
  Assert.AreEqual('masked;', Seen([BOX + 'implementation'#10, 'implementation'#10'uses uA;'#10'procedure Go;'#10'begin'#10 + PUT_IN + 'end;'#10,
    'implementation'#10'uses uA;'#10'procedure Go;'#10'begin'#10'  Conn.Password := Settings.DbWord;'#10'end;'#10]), 'three units');
end;

procedure TDLV320PasswordsTest.PropertiesAndMethods;
const
  HEAD = 'type TSet = class'#10;
  ENDS = 'end;'#10'var Settings: TSet;'#10;
  GIVES = 'implementation'#10'function TSet.GetWord: string;'#10'begin'#10'  Result := ''herbstwind'';'#10'end;'#10;
  GO = 'procedure Go;'#10'begin'#10'  Conn.Password := %s;'#10'end;'#10;
begin
  Assert.AreEqual('masked;', Seen([HEAD + '  FWord: string;'#10'  constructor Create;'#10'  property DbWord: string read FWord;'#10 + ENDS +
    'implementation'#10'constructor TSet.Create;'#10'begin'#10'  FWord := ''herbstwind'';'#10'end;'#10 + Format(GO, ['Settings.DbWord'])]), 'a property with a field');
  Assert.AreEqual('masked;', Seen([HEAD + '  function GetWord: string;'#10'  property DbWord: string read GetWord;'#10 + ENDS + GIVES + Format(GO, ['Settings.DbWord'])]), 'a getter');
  Assert.AreEqual('masked;', Seen([HEAD + '  function GetWord: string;'#10 + ENDS + GIVES + Format(GO, ['Settings.GetWord'])]), 'a method');
  Assert.AreEqual('masked;', Seen([HEAD + '  function GetWord: string;'#10 + ENDS + GIVES + Format(GO, ['Settings.GetWord()'])]), 'a method with brackets');
  Assert.AreEqual('masked;', Seen(['type ISet = interface'#10'  function GetWord: string;'#10'  property DbWord: string read GetWord;'#10'end;'#10 +
    'TSet = class(TInterfacedObject, ISet)'#10'  function GetWord: string;'#10'end;'#10'var Settings: ISet;'#10 + GIVES + Format(GO, ['Settings.DbWord'])]), 'an interface');
  Assert.AreEqual('masked;', GivenTo(HEAD + '  const DB_WORD = ''herbstwind'';'#10 + ENDS, '', 'TSet.DB_WORD'), 'a constant of the class');
end;

procedure TDLV320PasswordsTest.Records;
const
  REC = 'type TRec = record'#10'  Who, DbWord: string;'#10'end;'#10;
begin
  Assert.AreEqual('masked;', GivenTo(REC + 'var One: TRec;'#10, '  One.DbWord := ''herbstwind'';'#10, 'One.DbWord'), 'a variable');
  Assert.AreEqual('masked;', GivenTo(REC + 'var One: TRec;'#10, '  with One do DbWord := ''herbstwind'';'#10, 'One.DbWord'), 'with');
  Assert.AreEqual('masked;', GivenTo(REC + 'const ONE: TRec = (Who: ''Maria''; DbWord: ''herbstwind'');'#10, '', 'ONE.DbWord'), 'a constant');
  Assert.AreEqual('masked;', GivenTo(REC + 'const ALL: array[0..1] of TRec = ((Who: ''Maria''; DbWord: ''herbstwind''), (Who: ''Anna''; DbWord: ''''));'#10, '', 'ALL[0].DbWord'), 'an array');
end;

procedure TDLV320PasswordsTest.Lists;
const
  WORDS = 'const ALL: array[0..1] of string = (''herbstwind'', '''');'#10;
begin
  Assert.AreEqual('masked;', GivenTo(WORDS, '', 'ALL[0]'), 'by number');
  Assert.AreEqual('masked;', OnWay(WORDS, '  for var One in ALL do'#10'    Conn.Password := One;'#10), 'for var');
  Assert.AreEqual('masked;', GivenTo('', '  var All: TArray<string> := [''herbstwind'', ''''];'#10, 'All[0]'), 'a dynamic array');
end;

procedure TDLV320PasswordsTest.Receivers;
begin
  Assert.AreEqual('masked;', OnWay(BOX, PUT_IN + '  Conn.Params.Values[''Password''] := Settings.DbWord;'#10), 'Values');
  Assert.AreEqual('masked;masked;', OnWay(BOX, PUT_IN + '  Conn.Params.Add(''Password='' + Settings.DbWord);'#10), 'a pair, masked too');
  Assert.AreEqual('masked;', OnWay(BOX, PUT_IN + '  Conn.SetPassword(Settings.DbWord);'#10), 'a setter');
  Assert.AreEqual('masked;', OnWay(BOX, PUT_IN + '  if edtPassword.Text = Settings.DbWord then Beep;'#10), 'compared');
  Assert.AreEqual('masked;', GivenTo(BOX, PUT_IN, 'Trim(Settings.DbWord)'), 'Trim(x)');
  Assert.AreEqual('masked;', GivenTo(BOX, PUT_IN, 'Settings.DbWord.Trim'), 'x.Trim');
end;

procedure TDLV320PasswordsTest.Doubts;
begin
  Assert.AreEqual('named;', GivenTo('', '  Foo.DbWord := ''herbstwind'';'#10, 'Foo.DbWord'), 'an object nobody declares');
  Assert.AreEqual('named;', GivenTo('', '  var All := TStringList.Create;'#10'  All.Add(''herbstwind'');'#10, 'All[0]'), 'a string list');
  Assert.AreEqual('named;', GivenTo('', '  Dict.Add(''db'', ''herbstwind'');'#10, 'Dict[''db'']'), 'a dictionary');
  Assert.AreEqual('named;', GivenTo('', '', 'Ini.ReadString(''Db'', ''Login'', ''herbstwind'')'), 'a default value');
  Assert.AreEqual('named;', OnWay('', '  Conn.Open(''Maria'', ''herbstwind'');'#10), 'a login');
  Assert.AreEqual('named;', GivenTo('', '  var A := ''herbstwind'';'#10'  var B := A;'#10'  var C := B;'#10'  var D := C;'#10'  var E := D;'#10, 'E'), 'a long way');
end;

procedure TDLV320PasswordsTest.GivenButNotMasked;
begin
  Assert.AreEqual('named;', GivenTo('resourcestring S_ONE = ''herbstwind'';'#10, '', 'S_ONE'), 'a resourcestring');
  Assert.AreEqual('named;', GivenTo('', '', '''herbstwind am see'''), 'blanks');
  Assert.AreEqual('named;', GivenTo('const S_ONE = ''herbstwind am see'';'#10, '', 'S_ONE'), 'a constant with blanks');
  Assert.AreEqual('named;', GivenTo('const S_ONE = ''passwordherbstwind'';'#10, '', 'S_ONE'), 'a word about passwords');
end;

procedure TDLV320PasswordsTest.Harmless;
begin
  Assert.AreEqual('not seen;', OnWay(BOX + 'type TOther = class'#10'  DbWord: string;'#10'end;'#10'var Other: TOther;'#10, PUT_IN + '  Conn.Password := Other.DbWord;'#10), 'the field of another class');
  Assert.AreEqual('The list=;', OnWay('', '  ShowMessage(''The list'');'#10'  Conn.Password := Ask(Name);'#10), 'a message');
  Assert.AreEqual('not seen;', GivenTo('', '', 'Ini.ReadString(''Db'', ''herbstwind'', '''')'), 'the key of a setting');
  Assert.AreEqual('not seen;', OnWay('', '  All.Add(''herbstwind'');'#10), 'a list that holds no password');
end;

procedure TDLV320PasswordsTest.EqualMembers;
const
  CLASSES = 'type TOne = class'#10'  TheNote: string;'#10'end;'#10'TTwo = class'#10'  TheNote: string;'#10'end;'#10'var One: TOne;'#10'  Two: TTwo;'#10;
  SHOWS = 'procedure Show%0:s;'#10'begin'#10'  %0:s.TheNote := ''The note of %0:s'';'#10'  ShowMessage(%0:s.TheNote);'#10'end;'#10;
  OPENS = 'procedure Open%0:s;'#10'begin'#10'  %0:s.TheNote := ''The note of %0:s'';'#10'  OpenURL(%0:s.TheNote);'#10'end;'#10;
  WANTED = 'The note of One=;The note of Two=file or address;';
  INSIDE = 'type T%0:s = class'#10'  TheNote: string;'#10'  procedure Fill;'#10'end;'#10'implementation'#10'procedure T%0:s.Fill;'#10'begin'#10'  TheNote := ''The note of %0:s'';'#10'  %1:s(TheNote);'#10'end;'#10;
begin
  Assert.AreEqual(WANTED, Seen([CLASSES + 'implementation'#10 + Format(SHOWS, ['One']) + Format(OPENS, ['Two'])]), 'one unit');
  Assert.AreEqual(WANTED, Seen([Format(INSIDE, ['One', 'ShowMessage']), Format(INSIDE, ['Two', 'OpenURL'])]), 'two units, without a dot');
  Assert.AreEqual('The note of One=file or address;The note of Two=;', Seen([CLASSES + 'implementation'#10 + Format(OPENS, ['One']) + Format(SHOWS, ['Two'])]), 'control: turned round');
end;

procedure TDLV320PasswordsTest.VirtualMethods;
const
  TELLS = 'procedure %s.Tell(const pWhat: string);'#10'begin'#10'  %s;'#10'end;'#10;
  CALLS = 'procedure Go(pOne: %s);'#10'begin'#10'  pOne.Tell(''The list'');'#10'end;'#10;
  METHOD = '  procedure Tell(const pWhat: string);%s'#10'end;'#10;
begin
  Assert.AreEqual('The list=;', Seen(['type TBase = class'#10 + Format(METHOD, [' virtual;']) + 'TMore = class(TBase)'#10 + Format(METHOD, [' override;']) + 'implementation'#10 +
    Format(TELLS, ['TBase', 'Beep']) + Format(TELLS, ['TMore', 'ShowMessage(pWhat)']) + Format(CALLS, ['TBase'])]), 'override');
  Assert.AreEqual('The list=;', Seen(['type ITeller = interface'#10 + Format(METHOD, ['']) + 'TMore = class(TInterfacedObject, ITeller)'#10 + Format(METHOD, ['']) + 'implementation'#10 +
    Format(TELLS, ['TMore', 'ShowMessage(pWhat)']) + Format(CALLS, ['ITeller'])]), 'an interface');
  Assert.AreEqual('The list=file or address;', Seen(['type TBase = class'#10 + Format(METHOD, ['']) + 'TMore = class'#10 + Format(METHOD, ['']) + 'implementation'#10 +
    Format(TELLS, ['TBase', 'OpenURL(pWhat)']) + Format(TELLS, ['TMore', 'ShowMessage(pWhat)']) + Format(CALLS, ['TBase'])]), 'control: two classes');
end;

procedure TDLV320PasswordsTest.ManyInOneLine;
const
  WORDS: array[0..4] of string = ('herbstwind', 'winterwald', 'sommertag', 'regenbogen', 'nebelbank');

  function Answer(pCount: Integer): string;
  begin
    var Calls: TArray<string>:= nil;
    for var I: Integer:= 0 to pCount - 1 do
      Calls:= Calls + [Format('  List.Add(''%s'');'#10, [WORDS[I]])];
    var Body: string:= string.Join('', Calls);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uA.pas'), 'unit uA;'#10'interface'#10'implementation'#10'procedure Go;'#10'var'#10'  List: TStringList;'#10'begin'#10 + Body +
      '  Conn.Password := List[0];'#10'end;'#10'end.'#10);
    Result:= TDLEngine.Run(['export-texts', '--root', FWork, '--output', TPath.Combine(FWork, 'texts.csv')], FWork).StdErr;
  end;

begin
  var Four: string:= Answer(4);
  Assert.Contains(Four, '4 text(s) of the table');
  Assert.Contains(Four, '  uA.pas:11  it ', 'the last of four has its own line');
  var Five: string:= Answer(5);
  Assert.Contains(Five, '5 text(s) of the table', 'all are counted');
  Assert.Contains(Five, '  uA.pas:8  5 texts of this file, this is the first: it ');
  Assert.DoesNotContain(Four + Five, 'characters');
  Assert.DoesNotContain(Five, 'uA.pas:9');
  Assert.DoesNotContain(Five, WORDS[0], 'never in full');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320PasswordsTest);
end.
