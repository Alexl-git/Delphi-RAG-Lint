unit DLT.V319trans.Names;

/// <summary>2.19 TRANS319: export-texts follows a text by names. Two units can have the same name; the uses clauses say which one is meant.</summary>
/// <remarks>Spec: docs\wiki\export-texts.md. Category v319trans.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Equal names in two units.</summary>
  [TestFixture]
  [Category('v319trans')]
  TDLV319NamesTest = class
  strict private
    FWork: string;
    function Reasons(const pUnits: TArray<string>): string;
  public
    /// <summary>A new folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Constants behind `implementation`: each is judged by its own unit.</summary>
    [Test] procedure Hidden;
    /// <summary>Constants two units export: each is judged by the units that use it.</summary>
    [Test] procedure Exported;
    /// <summary>A unit that uses both means the one named last; a name with its unit in front means that unit.</summary>
    [Test] procedure BothUsed;
    /// <summary>Routines of one name: one shows its parameter, the other opens a file with it.</summary>
    [Test] procedure Routines;
    /// <summary>A variable of one name in two units.</summary>
    [Test] procedure Variables;
    /// <summary>A password stays masked over an exported constant, a unit name in front, a unit with an include file and a name nobody can
    /// place.</summary>
    [Test] procedure PasswordsStayMasked;
    /// <summary>What belongs to a class is followed by its name alone, as before.</summary>
    [Test] procedure Members;
  end;

implementation

uses
  System.IOUtils, System.SysUtils, DLT.WorkDir, DRagLint.Diagnostics.ParseCache, DRagLint.Report.Texts, DRagLint.Report.TextsCode;

const
  SHOWS = 'procedure Go;'#10'begin'#10'  ShowMessage(S_ONE);'#10'end;'#10;
  OPENS = 'procedure Go;'#10'begin'#10'  OpenURL(S_ONE);'#10'end;'#10;
  LOGS_IN = 'procedure Go;'#10'begin'#10'  Conn.Password := S_ONE;'#10'end;'#10;
  ONE_IS = 'const S_ONE = ''The first list'';'#10;
  TWO_IS = 'const S_ONE = ''The second list'';'#10;
  HIDDEN_IS = 'const S_ONE = ''geheim99'';'#10;
  BEHIND = 'implementation'#10;
  FILE_REASON = 'file or address';
  MASKED_ROW = '<masked>=password or connection;';

procedure TDLV319NamesTest.Setup;
begin
  FWork:= TDLWorkDir.New('v319names');
end;

procedure TDLV319NamesTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The units uA, uB, uC .. from these bodies, and text=reason for each text that begins with `The ` or is masked. }
function TDLV319NamesTest.Reasons(const pUnits: TArray<string>): string;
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
  TAstParseCache.Clear; { a test writes the same file twice }
  Result:= '';
  var Texts: TTextList:= TTextList.Create;
  try
    CodeTextSource.Collect(Input, Texts);
    for var One: TUserText in Texts.Items do
      if One.Text.StartsWith('The ') or One.Text.Contains('<masked>') or One.Text.Contains('geheim') then
        Result:= Result + Format('%s=%s;', [One.Text, One.NoText]);
  finally
    Texts.Free;
  end;
end;

procedure TDLV319NamesTest.Hidden;
begin
  Assert.AreEqual('The first list=;The second list=' + FILE_REASON + ';', Reasons([BEHIND + ONE_IS + SHOWS, BEHIND + TWO_IS + OPENS]));
  Assert.AreEqual('The first list=;' + MASKED_ROW, Reasons([BEHIND + ONE_IS + SHOWS, BEHIND + HIDDEN_IS + LOGS_IN]), 'a password by its own use');
  Assert.AreEqual('The first list=;The second list=' + FILE_REASON + ';', Reasons([ONE_IS + BEHIND + SHOWS, BEHIND + TWO_IS + OPENS]), 'the other one is exported');
end;

procedure TDLV319NamesTest.Exported;
begin
  Assert.AreEqual('The first list=;The second list=' + FILE_REASON + ';',
    Reasons([ONE_IS + BEHIND, TWO_IS + BEHIND, BEHIND + 'uses SysUtils, uA;'#10 + SHOWS, 'uses uB, Classes;'#10 + BEHIND + OPENS]));
  { control: turned round }
  Assert.AreEqual('The first list=' + FILE_REASON + ';The second list=;',
    Reasons([ONE_IS + BEHIND, TWO_IS + BEHIND, BEHIND + 'uses SysUtils, uB;'#10 + SHOWS, 'uses uA, Classes;'#10 + BEHIND + OPENS]));
end;

procedure TDLV319NamesTest.BothUsed;
begin
  var Other: string:= BEHIND + 'uses uA;'#10 + OPENS;
  Assert.AreEqual('The first list=' + FILE_REASON + ';The second list=;',
    Reasons([ONE_IS + BEHIND, TWO_IS + BEHIND, 'uses uA;'#10 + BEHIND + 'uses uB;'#10 + SHOWS, Other]));
  Assert.AreEqual('The first list=;The second list=;',
    Reasons([ONE_IS + BEHIND, TWO_IS + BEHIND, BEHIND + 'uses uA, uB;'#10 + SHOWS + SHOWS.Replace('S_ONE', 'uA.S_ONE').Replace('Go', 'Go2'), BEHIND]));
  Assert.AreEqual('The first list=' + FILE_REASON + ';The second list=;',
    Reasons([ONE_IS + BEHIND, TWO_IS + BEHIND, BEHIND + 'uses uA, uB;'#10 + SHOWS + OPENS.Replace('S_ONE', 'uA.S_ONE').Replace('Go', 'Go2')]), 'the unit in front');
end;

procedure TDLV319NamesTest.Routines;
const
  TELL = 'procedure Tell(const pWhat: string);'#10'begin'#10'  %s(pWhat);'#10'end;'#10;
  CALL = 'procedure Go;'#10'begin'#10'  Tell(''The %s list'');'#10'end;'#10;
  HEAD = 'procedure Tell(const pWhat: string);'#10;
begin
  Assert.AreEqual('The first list=;The second list=' + FILE_REASON + ';',
    Reasons([BEHIND + Format(TELL + CALL, ['ShowMessage', 'first']), BEHIND + Format(TELL + CALL, ['OpenURL', 'second'])]), 'hidden');
  Assert.AreEqual('The first list=;The second list=' + FILE_REASON + ';',
    Reasons([HEAD + BEHIND + Format(TELL, ['ShowMessage']), HEAD + BEHIND + Format(TELL, ['OpenURL']), BEHIND + 'uses uA;'#10 + Format(CALL, ['first']),
      BEHIND + 'uses uB;'#10 + Format(CALL, ['second'])]), 'exported');
  Assert.AreEqual('The first list=;', Reasons([HEAD + BEHIND + Format(TELL, ['ShowMessage']), BEHIND + 'uses uA;'#10 + Format(CALL, ['first'])]), 'control: one of them');
end;

procedure TDLV319NamesTest.Variables;
const
  BODY = BEHIND + 'var LastNote: string;'#10'procedure Go;'#10'begin'#10'  LastNote := ''The %s list'';'#10'  %s(LastNote);'#10'end;'#10;
begin
  Assert.AreEqual('The first list=;The second list=' + FILE_REASON + ';', Reasons([Format(BODY, ['first', 'ShowMessage']), Format(BODY, ['second', 'OpenURL'])]));
end;

procedure TDLV319NamesTest.PasswordsStayMasked;
begin
  Assert.AreEqual('The first list=;' + MASKED_ROW, Reasons([BEHIND + ONE_IS + SHOWS, HIDDEN_IS + BEHIND, BEHIND + 'uses uB;'#10 + LOGS_IN]), 'exported');
  Assert.AreEqual('The first list=;' + MASKED_ROW,
    Reasons([ONE_IS + BEHIND, HIDDEN_IS + BEHIND, BEHIND + 'uses uB, uA;'#10 + LOGS_IN.Replace('S_ONE', 'uB.S_ONE')]), 'the unit in front');
  Assert.Contains(Reasons([BEHIND + HIDDEN_IS + '{$I uses.inc}'#10, BEHIND + LOGS_IN]), '<masked>', 'an include file can use it');
  Assert.Contains(Reasons([HIDDEN_IS + BEHIND, TWO_IS + BEHIND, BEHIND + LOGS_IN]), '<masked>', 'the uses clause does not say which one');
  Assert.Contains(Reasons([HIDDEN_IS + BEHIND, TWO_IS + BEHIND, BEHIND + 'uses uA, uB;'#10'{$I more.inc}'#10 + LOGS_IN]), '<masked>', 'the include file can use a unit');
  Assert.Contains(Reasons([BEHIND + HIDDEN_IS + 'procedure Connect(const pPassword: string);'#10'begin'#10'end;'#10'procedure Go;'#10'begin'#10'  Connect(S_ONE);'#10'end;'#10]), '<masked>',
    'a routine of its own unit');
  Assert.Contains(Reasons(['procedure Connect(const pPassword: string);'#10 + BEHIND + 'procedure Connect(const pPassword: string);'#10'begin'#10'end;'#10,
    BEHIND + 'uses uA;'#10 + HIDDEN_IS + 'procedure Go;'#10'begin'#10'  uA.Connect(S_ONE);'#10'end;'#10]), '<masked>', 'a routine with its unit in front');
end;

procedure TDLV319NamesTest.Members;
const
  CLASS_HEAD = 'type TBox = class'#10'  Note_One: string;'#10'  procedure Put(const pWhat: string);'#10'end;'#10;
begin
  Assert.AreEqual('The first list=' + FILE_REASON + ';', Reasons([CLASS_HEAD + BEHIND + 'procedure TBox.Put(const pWhat: string);'#10'begin'#10'  OpenURL(pWhat);'#10'end;'#10,
    BEHIND + 'uses uA;'#10'procedure Go;'#10'begin'#10'  Box.Put(''The first list'');'#10'end;'#10]), 'a method');
  Assert.AreEqual(MASKED_ROW, Reasons([CLASS_HEAD + BEHIND + 'procedure Fill;'#10'begin'#10'  Box.Note_One := ''geheim99'';'#10'end;'#10,
    'const Note_One = 1;'#10 + BEHIND, BEHIND + 'uses uA, uB;'#10'procedure Go;'#10'begin'#10'  with Box do Conn.Password := Note_One;'#10'end;'#10]), 'a field with the name of a constant');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV319NamesTest);
end.
