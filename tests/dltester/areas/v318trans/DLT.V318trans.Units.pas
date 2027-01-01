unit DLT.V318trans.Units;

/// <summary>2.18 TRANSSTEP2: a translated table comes back: reading what Excel saved, the rules for one translation, the text file for one
/// language, the comparison with the program of today and the plan of an import.</summary>
/// <remarks>Spec: docs\wiki\import-texts.md. Category v318trans. The files in tests\fixtures\v318trans were saved by Excel 16.</remarks>

interface

uses
  DUnitX.TestFramework, DRagLint.Report.Texts, DRagLint.Report.TextsImport, DRagLint.Report.TextsMatch, DRagLint.Report.TextsRules,
  DRagLint.Report.TextsStore, DRagLint.Report.TextsTable;

type
  /// <summary>The table as a spreadsheet saves it.</summary>
  [TestFixture]
  [Category('v318trans')]
  TDLV318TableTest = class
  private
    class function Fixture(const pName: string): TArray<Byte>;
    class procedure Refused(const pBytes: TArray<Byte>; const pWhy: string);
    class function OfText(const pText: string): TArray<Byte>;
  public
    /// <summary>What Excel made of 24 typed cells arrives as it stands in the file; a cell of two lines is one row.</summary>
    [Test] procedure TypedInExcel;
    /// <summary>"Unicode Text" (UTF-16, tabs) has the same rows.</summary>
    [Test] procedure UnicodeText;
    /// <summary>Every text comes back from the table of export-texts, also one with quotes, tabs, line ends, blanks at the ends and apostrophes.</summary>
    [Test] procedure RoundTrip;
    /// <summary>Columns are found by name, in any order, beside others; an empty row is no row.</summary>
    [Test] procedure ColumnsByName;
    /// <summary>A workbook, a file in a Windows code page, a missing column, an open quote: refused, with the way out.</summary>
    [Test] procedure RefusedFiles;
  end;

  /// <summary>May this translation stand for this text?</summary>
  [TestFixture]
  [Category('v318trans')]
  TDLV318RulesTest = class
  private
    class function Judge(const pSource, pTranslation: string; pIsCaption: Boolean = False): TTranslationVerdict;
  public
    /// <summary>Taken without a word.</summary>
    [Test]
    [TestCase('Numbered', '%s of %d;%1:d von %0:s', ';')]
    [TestCase('SameOrder', '%s of %d;%s von %d', ';')]
    [TestCase('UpperCase', '%s;%S', ';')]
    [TestCase('OneTwice', '%s;%0:s und %0:s', ';')]
    [TestCase('Percent', '%d %%;%d %%', ';')]
    [TestCase('PercentWithoutFormat', '100% sure;100% sicher', ';')]
    [TestCase('Joined', '{1} of {2};{2} hat {1}', ';')]
    [TestCase('Star', '%*d;%*d', ';')]
    [TestCase('NameError', '#NAME?;#NAME?', ';')]
    [TestCase('Code', 'A1;B-12', ';')]
    procedure Taken(const pSource, pTranslation: string);
    /// <summary>Refused, and the reason names the way out.</summary>
    [Test]
    [TestCase('OtherOrder', '%s of %d;%d von %s;write %1:d von %0:s', ';')]
    [TestCase('CountsOn', '%s of %d;%1:d von %s;write %1:d von %0:s', ';')]
    [TestCase('ValueMissing', '%s of %d;nur %s;%d is missing', ';')]
    [TestCase('ValueTooMany', '%s;%s und %d;%d is not in the text', ';')]
    [TestCase('TextCut', '%s sure;100% sicher %s;write %%', ';')]
    [TestCase('PercentHalved', '100%% of %s;100% von %s;write %%', ';')]
    [TestCase('PercentAlone', '100%% full;100% voll;write %%', ';')]
    [TestCase('NewPlaceholder', '100 percent sure;100%sicher;put a blank behind %', ';')]
    [TestCase('JoinedMissing', '{1} of {2};nur {1};{2}', ';')]
    [TestCase('JoinedTwice', '{1};{1} und {1};{1}', ';')]
    [TestCase('Formula', '=Price;#NAME?;formula', ';')]
    [TestCase('FormulaGerman', '=Price;#WERT!;formula', ';')]
    [TestCase('Date', '3/4;04-Mar;date or number', ';')]
    [TestCase('Number', 'Number;1.23457E+19;date or number', ';')]
    procedure Refused(const pSource, pTranslation, pWhy: string);
    /// <summary>A caption has one key: two are refused, none is a warning, two signs are a sign on the screen.</summary>
    [Test] procedure Accelerators;
    /// <summary>Longer than the origin, another number of lines, other blanks at the ends, another width: taken with a warning.</summary>
    [Test] procedure Warnings;
    /// <summary>"50%discount" is a percentage before a word and no placeholder; every real placeholder is checked as before.</summary>
    [Test] procedure PercentBeforeAWord;
    /// <summary>A question mark the text does not have is a lost letter when the file does not say how it is stored.</summary>
    [Test] procedure LostLetters;
  end;

  /// <summary>The text file for one language.</summary>
  [TestFixture]
  [Category('v318trans')]
  TDLV318StoreTest = class
  private
    FWork: string;
    FFile: string;
    function Store: ITranslationStore;
    function One(const pKey, pSource, pText: string): TTranslation;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    /// <summary>What is written is read: umlauts, quotes, backslash, tab, all kinds of line ends, blanks at the ends.</summary>
    [Test] procedure RoundTrip;
    /// <summary>Written again it has the same bytes, whatever the order was; no date in it, sorted by key.</summary>
    [Test] procedure SameBytes;
    /// <summary>Comments of a person, a mark `fuzzy`, old entries (#~) and the kind of line ends stay.</summary>
    [Test] procedure ForeignLinesStay;
    /// <summary>A merge that was not finished, a key twice, a broken text: refused with the line, and the file is not touched.</summary>
    [Test] procedure DamagedFile;
    /// <summary>Undo brings back the bytes from before; after a first import there is no file again. It works once.</summary>
    [Test] procedure Undo;
    /// <summary>A file that changed since it was read, or since the import that is to be undone, is not written over.</summary>
    [Test] procedure ChangedBySomebodyElse;
  end;

  /// <summary>Kept translations against the program of today.</summary>
  [TestFixture]
  [Category('v318trans')]
  TDLV318MatchTest = class
  private
    function Now(const pKey, pText: string): TUserText;
    class function Kept(const pKey, pSource: string): TTranslation;
    class function States(const pTexts: TArray<TUserText>; const pKnown: TArray<TTranslation>; pHasRepo: Boolean = True; const pUnread: string = ''): string;
  public
    /// <summary>Same key: valid with the same words, else out of date. The kind of line end and the case of a name do not count.</summary>
    [Test] procedure ByKey;
    /// <summary>A renamed component keeps its translation when exactly one text is gone and one is new.</summary>
    [Test] procedure Moved;
    /// <summary>Two candidates are not taken; the translation is offered.</summary>
    [Test] procedure TwoCandidates;
    /// <summary>Only a text without a name was changed: its old translation is offered, the one most like it when there are several.</summary>
    [Test] procedure ChangedStatement;
    /// <summary>Without the repository its texts are not gone, and neither are the texts of a unit that was not read; nothing moves away from them.</summary>
    [Test] procedure NotSeenIsNotGone;
  end;

  /// <summary>The plan of an import.</summary>
  [TestFixture]
  [Category('v318trans')]
  TDLV318PlanTest = class
  private
    class function Plan(const pTexts: TArray<TUserText>; const pKnown: TArray<TTranslation>; const pRows: TArray<TTableRow>;
      pClearEmpty: Boolean = False; pRemoveGone: Boolean = False): TImportPlan;
    class function Row(const pText: TUserText; const pTranslation: string; const pState: string = ''): TTableRow;
    function Now(const pKey, pText: string): TUserText;
    class function Kept(const pKey, pSource, pText: string): TTranslation;
    function Refusal(const pText: TUserText; const pTranslation: string): string;
  public
    /// <summary>Good rows are taken although another row is refused; the refused one has row, reason and text.</summary>
    [Test] procedure GoodAndBad;
    /// <summary>A row without a translation changes nothing; with the option it deletes.</summary>
    [Test] procedure EmptyRow;
    /// <summary>An old or offered translation that came back as it was is not taken; changed, or with the state ok, it is.</summary>
    [Test] procedure NotConfirmed;
    /// <summary>A row for an older text is taken and stays out of date; when the older words cannot be read it is refused.</summary>
    [Test] procedure OlderTable;
    /// <summary>Two rows of one key with different translations are both refused, equal ones are one.</summary>
    [Test] procedure KeyTwice;
    /// <summary>An unknown key is refused; when its words stand at exactly one other place, the translation goes there.</summary>
    [Test] procedure UnknownKey;
    /// <summary>A table with other keys is the table of another project.</summary>
    [Test] procedure OtherProject;
    /// <summary>A password in a translation is refused and not repeated in the report; a masked text is not translated.</summary>
    [Test] procedure NoPassword;
    /// <summary>A word of the text with digits and signs may stand in the translation; a password beside it is refused all the same.</summary>
    [Test] procedure WordOfTheText;
    /// <summary>A text that probably is none for the user is taken with a warning.</summary>
    [Test] procedure MarkedText;
    /// <summary>Gone translations stay until they are to be deleted; moved ones get the new key.</summary>
    [Test] procedure GoneAndMoved;
  end;

implementation

uses
  System.Generics.Collections, System.IOUtils, System.SysUtils, DRagLint.Parser.SecretMask, DLT.Paths, DLT.WorkDir;

const
  HEAD = 'key,text,text_hash,translation_de'#13#10;
  BASE = 'form:uA/B1/Caption';

{ ---------- table ---------- }

class function TDLV318TableTest.Fixture(const pName: string): TArray<Byte>;
begin
  Result:= TFile.ReadAllBytes(TPath.Combine(TDLPaths.Repo('tests\fixtures\v318trans'), pName));
end;

class function TDLV318TableTest.OfText(const pText: string): TArray<Byte>;
begin
  Result:= TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(pText);
end;

class procedure TDLV318TableTest.Refused(const pBytes: TArray<Byte>; const pWhy: string);
begin
  try
    ReadTextTable(pBytes, 'de');
  except
    on E: ETextTable do
    begin
      Assert.Contains(E.Message, pWhy);
      Exit;
    end;
  end;
  Assert.Fail('taken, expected: ' + pWhy);
end;

procedure TDLV318TableTest.TypedInExcel;
begin
  var Table: TTextTable:= ReadTextTable(Fixture('excel-typed.csv'), 'de');
  Assert.IsTrue(Table.HasMark);
  Assert.AreEqual('#NAME?', Table.Rows[0].Translation);
  Assert.AreEqual('=Price', Table.Rows[0].Text, 'the apostrophe is not part of the text');
  Assert.AreEqual('h2ee4120a6857', Table.Rows[0].TextHash);
  Assert.AreEqual('''s avonds', Table.Rows[3].Translation, 'typed with two apostrophes');
  Assert.AreEqual('Zeile1'#10'Zeile2', Table.Rows[18].Translation);
  Assert.AreEqual('res:uX/S20', Table.Rows[19].Key);
  Assert.AreEqual(21, Table.Rows[19].RowNo, 'as Excel counts');
  Assert.AreEqual(' Text ', Table.Rows[22].Translation);
  Assert.AreEqual('"zitiert"', Table.Rows[23].Translation);
end;

procedure TDLV318TableTest.UnicodeText;
begin
  var Table: TTextTable:= ReadTextTable(Fixture('excel-unicode.txt'), 'de');
  Assert.AreEqual('res:uX/S01', Table.Rows[0].Key);
  Assert.AreEqual('=Price', Table.Rows[0].Text);
end;

procedure TDLV318TableTest.RoundTrip;
const
  TEXTS: array[0..15] of string = ('Save', '=Price', '007', '3/4', '''s avonds', '''''x', ' both ends ', 'say "yes"', 'a;b,c'#9'd', 'one'#13#10'two', 'one'#10'two'#10,
    'K'#$E4'se '#$20AC' '#$4E2D, 'TRUE', '-', '"', 'Sept 5');
begin
  var List: TTextList:= TTextList.Create;
  try
    for var I: Integer:= 0 to High(TEXTS) do
    begin
      var One: TUserText:= Default(TUserText);
      One.Key:= Format('res:uA/S%d', [I]);
      One.Text:= TEXTS[I];
      List.Add(One);
    end;
    for var Separator: Char in [',', ';', #9] do
    begin
      { the column text stands in for a translation: both are written by the same rule }
      var Csv: string:= TextsToCsv(List, 'C:\x', Separator, False).Replace(Separator + 'text' + Separator, Separator + 'translation_de' + Separator);
      var Rows: TArray<TTableRow>:= ReadTextTable(OfText(Csv), 'de').Rows;
      Assert.AreEqual<Integer>(Length(TEXTS), Length(Rows));
      for var I: Integer:= 0 to High(TEXTS) do
        Assert.AreEqual(TEXTS[I], Rows[I].Translation);
    end;
  finally
    List.Free;
  end;
end;

procedure TDLV318TableTest.ColumnsByName;
begin
  var Table: TTextTable:= ReadTextTable(OfText('remark;Translation_DE;text_hash;key'#13#10'x;Sichern;h1;k1'#13#10';;;'#13#10';Zu;h2;k2'#13#10), 'de');
  Assert.AreEqual<Integer>(2, Length(Table.Rows));
  Assert.AreEqual('Sichern', Table.Rows[0].Translation);
  Assert.AreEqual('k2', Table.Rows[1].Key);
  Assert.AreEqual(4, Table.Rows[1].RowNo);
end;

procedure TDLV318TableTest.RefusedFiles;
begin
  Refused(TEncoding.ANSI.GetBytes('PK'#3#4'xxxx'), 'CSV UTF-8');
  Refused(TEncoding.GetEncoding(1252).GetBytes(HEAD + 'k,t,h,K'#$E4'se'#13#10), 'CSV UTF-8');
  Refused(OfText('key,text,text_hash,translation_fr'#13#10), 'translation_fr');
  Refused(OfText('key,text,translation_de'#13#10), 'text_hash');
  Refused(OfText('name,text'#13#10), 'key');
  Refused(OfText(''), 'empty');
  Refused(OfText('key,text_hash,translation_de,translation_de'#13#10), 'twice');
  Refused(OfText(HEAD + 'k1,t,h,a'#13#10'k2,"t,h,b'#13#10), 'row 3');
end;

{ ---------- rules ---------- }

class function TDLV318RulesTest.Judge(const pSource, pTranslation: string; pIsCaption: Boolean): TTranslationVerdict;
begin
  var Text: TTranslationToJudge:= Default(TTranslationToJudge);
  Text.Source:= pSource;
  Text.Translation:= pTranslation;
  Text.IsCaption:= pIsCaption;
  Result:= JudgeTranslation(Text);
end;

procedure TDLV318RulesTest.Taken(const pSource, pTranslation: string);
begin
  var Verdict: TTranslationVerdict:= Judge(pSource, pTranslation);
  Assert.AreEqual('', Verdict.Refusal);
  Assert.AreEqual('', string.Join('|', Verdict.Warnings));
end;

procedure TDLV318RulesTest.Refused(const pSource, pTranslation, pWhy: string);
begin
  Assert.Contains(Judge(pSource, pTranslation).Refusal, pWhy);
end;

procedure TDLV318RulesTest.Accelerators;
begin
  Assert.AreEqual('', Judge('&Save', '&Sichern', True).Refusal);
  Assert.AreEqual('', string.Join('|', Judge('&Save', '&Sichern', True).Warnings));
  Assert.Contains(Judge('&Save', '&Si&chern', True).Refusal, 'two keys');
  Assert.Contains(Judge('&Save', 'Sichern&', True).Refusal, 'end');
  Assert.Contains(string.Join('|', Judge('&Save', 'Sichern', True).Warnings), '&');
  Assert.AreEqual('', Judge('Search && replace', 'Suchen && Ersetzen', True).Refusal);
  Assert.AreEqual('', string.Join('|', Judge('Search && replace', 'Suchen && Ersetzen', True).Warnings));
  Assert.AreEqual('', Judge('Jack & Jill & Co', 'Jack & Jill & Co', False).Refusal, 'control: a text of a message');
end;

procedure TDLV318RulesTest.Warnings;
begin
  var Text: TTranslationToJudge:= Default(TTranslationToJudge);
  Text.Source:= 'Pieces';
  Text.Translation:= 'Anzahl der Teile';
  Text.MaxLength:= 10;
  Assert.Contains(string.Join('|', JudgeTranslation(Text).Warnings), '16 letters, 10 fit');
  Assert.AreEqual('', JudgeTranslation(Text).Refusal);
  Assert.Contains(string.Join('|', Judge('a'#13#10'b', 'a b').Warnings), 'lines');
  Assert.AreEqual('', string.Join('|', Judge('a'#13#10'b', 'a'#10'b').Warnings), 'the kind of line end does not count');
  Assert.Contains(string.Join('|', Judge('Total: ', 'Summe:').Warnings), 'blanks');
  Assert.Contains(string.Join('|', Judge('%.2f', '%.1f').Warnings), '%.2f');
end;

procedure TDLV318RulesTest.PercentBeforeAWord;
begin
  Assert.AreEqual('', Judge('50%discount', '50 % Rabatt').Refusal);
  Assert.AreEqual('', Judge('50%discount', '50%duurder').Refusal);
  Assert.Contains(string.Join('|', Judge('50%discount', '50 % Rabatt').Warnings), '%d', 'the translator can look');
  Assert.AreEqual('', string.Join('|', Judge('50%discount', '50%duurder').Warnings));
  { controls }
  Assert.Contains(Judge('50%discount', '%s Rabatt').Refusal, '%s');
  Assert.Contains(Judge('50%discount for %s', '50 % Rabatt auf %s').Refusal, 'is missing', 'Format reads this text');
  Assert.Contains(Judge('50%discount, 10%% off', '50 % Rabatt, 10%% weniger').Refusal, '%d is missing', 'Format reads this text');
  Assert.Contains(Judge('%discount', 'Rabatt').Refusal, '%d is missing');
  Assert.Contains(Judge('0%d pieces', 'Teile').Refusal, '%d is missing');
  Assert.Contains(Judge('Nr 5%s', 'Nr 5').Refusal, '%s is missing');
  Assert.Contains(Judge('5%1:sizes', '5').Refusal, '%1:s is missing');
  Assert.Contains(Judge('100%% of it', '100% davon').Refusal, 'write %%');
end;

procedure TDLV318RulesTest.LostLetters;
begin
  var Text: TTranslationToJudge:= Default(TTranslationToJudge);
  Text.Source:= 'Save';
  Text.Translation:= '?????????';
  Assert.AreEqual('', JudgeTranslation(Text).Refusal, 'control: a file that says how it is stored');
  Text.CanLoseLetters:= True;
  Assert.Contains(JudgeTranslation(Text).Refusal, 'CSV UTF-8');
  Text.Source:= 'Save?';
  Text.Translation:= 'Sichern?';
  Assert.AreEqual('', JudgeTranslation(Text).Refusal);
end;

{ ---------- store ---------- }

procedure TDLV318StoreTest.Setup;
begin
  FWork:= TDLWorkDir.New('v318store');
  FFile:= TPath.Combine(FWork, 'sub\App.de.po');
end;

procedure TDLV318StoreTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLV318StoreTest.Store: ITranslationStore;
begin
  Result:= TextFileStore(FFile, 'de');
end;

function TDLV318StoreTest.One(const pKey, pSource, pText: string): TTranslation;
begin
  Result:= Default(TTranslation);
  Result.Key:= pKey;
  Result.Place:= 'TMain > B: TButton';
  Result.Source:= pSource;
  Result.Text:= pText;
end;

procedure TDLV318StoreTest.RoundTrip;
const
  TEXTS: array[0..8] of string = ('Sichern', 'K'#$E4'se '#$20AC' '#$4E2D, 'sag "ja"', 'C:\neu\x', 'a'#9'b', 'eins'#13#10'zwei', 'eins'#10'zwei'#10, 'a'#13'b', ' beide Enden ');
begin
  Assert.IsFalse(Store.Exists);
  Assert.AreEqual<Integer>(0, Length(Store.Load));
  var All: TArray<TTranslation>:= nil;
  for var I: Integer:= 0 to High(TEXTS) do
    All:= All + [One(Format('res:uA/S%d', [I]), 'Source ' + TEXTS[I], TEXTS[I])];
  Store.Save(All);
  Assert.IsTrue(Store.Exists);
  var Back: TArray<TTranslation>:= Store.Load;
  Assert.AreEqual<Integer>(Length(TEXTS), Length(Back));
  for var I: Integer:= 0 to High(TEXTS) do
  begin
    Assert.AreEqual(TEXTS[I], Back[I].Text);
    Assert.AreEqual('Source ' + TEXTS[I], Back[I].Source);
    Assert.AreEqual(Format('res:uA/S%d', [I]), Back[I].Key);
    Assert.AreEqual('TMain > B: TButton', Back[I].Place);
  end;
end;

procedure TDLV318StoreTest.SameBytes;
begin
  Store.Save([One('b', 'B', 'BB'), One('a', 'A', 'AA'), One('B1', 'C', 'CC')]);
  var First: string:= TFile.ReadAllText(FFile, TEncoding.UTF8);
  Store.Save([One('a', 'A', 'AA'), One('B1', 'C', 'CC'), One('b', 'B', 'BB')]);
  Assert.AreEqual(First, TFile.ReadAllText(FFile, TEncoding.UTF8));
  Assert.IsTrue(First.IndexOf('msgctxt "a"') < First.IndexOf('msgctxt "b"'));
  Assert.AreNotEqual<Integer>(-1, First.IndexOf('msgctxt "a"'));
  Assert.DoesNotContain(First, FormatDateTime('yyyy', System.SysUtils.Now));
  Assert.AreEqual($23, Integer(TFile.ReadAllBytes(FFile)[0]), 'no byte order mark');
end;

procedure TDLV318StoreTest.ForeignLinesStay;
const
  FOREIGN = '# my file'#10'msgid ""'#10'msgstr ""'#10'"Language: de\n"'#10'"Last-Translator: Ann\n"'#10#10'# ask Bob'#10'#. TMain'#10'#, fuzzy'#10'msgctxt "a"'#10'msgid "A"'#10'msgstr "AA"'#10#10 +
    '#~ msgctxt "old"'#10'#~ msgid "O"'#10'#~ msgstr "OO"'#10;
begin
  TDirectory.CreateDirectory(ExtractFileDir(FFile));
  TFile.WriteAllBytes(FFile, TEncoding.UTF8.GetBytes(FOREIGN));
  var Kept: ITranslationStore:= Store;
  var All: TArray<TTranslation>:= Kept.Load;
  Assert.AreEqual<Integer>(1, Length(All), 'an old entry is no translation');
  Assert.IsTrue(All[0].IsUnsure);
  Kept.Save(All);
  Assert.AreEqual(FOREIGN, TEncoding.UTF8.GetString(TFile.ReadAllBytes(FFile)));
end;

procedure TDLV318StoreTest.DamagedFile;

  procedure Refused(const pText, pWhy: string);
  begin
    TDirectory.CreateDirectory(ExtractFileDir(FFile));
    TFile.WriteAllBytes(FFile, TEncoding.UTF8.GetBytes(pText));
    try
      Store.Load;
    except
      on E: ETranslationStore do
      begin
        Assert.Contains(E.Message, pWhy);
        Assert.Contains(E.Message, 'App.de.po');
        Exit;
      end;
    end;
    Assert.Fail('taken, expected: ' + pWhy);
  end;

const
  GOOD = 'msgctxt "a"'#10'msgid "A"'#10'msgstr "AA"'#10#10;
begin
  Refused(GOOD + '<<<<<<< HEAD'#10, 'line 5');
  Refused(GOOD + GOOD, 'twice');
  Refused(GOOD + 'msgctxt "b"'#10'msgid "B'#10, 'line 6');
  Refused(GOOD + 'msgctxt "b"'#10'msgstr "x"'#10, 'line 6');
  Refused(GOOD + 'msgctxt "b"'#10'msgid "\q"'#10'msgstr ""'#10, 'line 6');
end;

procedure TDLV318StoreTest.Undo;
begin
  Assert.AreNotEqual('', Store.UndoProblem, 'nothing to undo');
  Store.Save([One('a', 'A', 'AA')]);
  var First: string:= TFile.ReadAllText(FFile, TEncoding.UTF8);
  Store.Save([One('a', 'A', 'other')]);
  Assert.AreEqual('', Store.UndoProblem);
  Store.Undo;
  Assert.AreEqual(First, TFile.ReadAllText(FFile, TEncoding.UTF8));
  Assert.AreNotEqual('', Store.UndoProblem, 'one step');
  TFile.Delete(FFile);
  Store.Save([One('a', 'A', 'AA')]);
  Store.Undo;
  Assert.IsFalse(TFile.Exists(FFile), 'there was no file before');
  Assert.AreEqual<Integer>(0, Length(TDirectory.GetFiles(ExtractFileDir(FFile))), 'nothing is left behind');
end;

procedure TDLV318StoreTest.ChangedBySomebodyElse;
begin
  Store.Save([One('a', 'A', 'AA')]);
  var Mine: ITranslationStore:= Store;
  Mine.Load;
  Store.Save([One('a', 'A', 'theirs')]);
  Assert.WillRaise(
    procedure
    begin
      Mine.Save([One('a', 'A', 'mine')]);
    end, ETranslationStore);
  Assert.AreEqual('theirs', Store.Load[0].Text);
  TFile.AppendAllText(FFile, '# by hand'#10);
  Assert.Contains(Store.UndoProblem, 'changed');
  Assert.WillRaise(
    procedure
    begin
      Store.Undo;
    end, ETranslationStore);
  Assert.AreEqual('theirs', Store.Load[0].Text);
end;

{ ---------- comparison ---------- }

function TDLV318MatchTest.Now(const pKey, pText: string): TUserText;
begin
  Result:= Default(TUserText);
  Result.Key:= pKey;
  Result.Text:= pText;
end;

class function TDLV318MatchTest.Kept(const pKey, pSource: string): TTranslation;
begin
  Result:= Default(TTranslation);
  Result.Key:= pKey;
  Result.Source:= pSource;
  Result.Text:= 'x';
end;

{ `V0 N- | gone 1 | not seen 2`: state and translation of each text, then the lost ones. }
class function TDLV318MatchTest.States(const pTexts: TArray<TUserText>; const pKnown: TArray<TTranslation>; pHasRepo: Boolean; const pUnread: string): string;
const
  LETTERS: array[TTranslationState] of Char = ('N', 'V', 'O', 'M', 'F');
begin
  var Scope: TTextScope:= Default(TTextScope);
  Scope.HasRepo:= pHasRepo;
  if pUnread <> '' then Scope.UnreadUnits:= [pUnread];
  var Found: TTextMatches:= MatchTexts(pTexts, pKnown, Scope);
  var Words: TArray<string>:= nil;
  for var One: TTextMatch in Found.Texts do
    Words:= Words + [LETTERS[One.State] + (if One.Known < 0 then '-' else One.Known.ToString)];
  for var I: Integer in Found.Gone do Words:= Words + ['gone' + I.ToString];
  for var I: Integer in Found.NotSeen do Words:= Words + ['unseen' + I.ToString];
  Result:= string.Join(' ', Words);
end;

procedure TDLV318MatchTest.ByKey;
begin
  Assert.AreEqual('V1 O0 N-', States([Now('form:uA/B/Caption', 'Save'), Now('res:uA/S', 'New words'), Now('res:uA/T', 'Third')],
    [Kept('res:uA/S', 'Old words'), Kept('form:UA/b/Caption', 'Save')]));
  Assert.AreEqual('V0', States([Now('res:uA/S', 'a'#13#10'b')], [Kept('res:uA/S', 'a'#10'b')]));
  var Unsure: TTranslation:= Kept('res:uA/S', 'a');
  Unsure.IsUnsure:= True;
  Assert.AreEqual('O0', States([Now('res:uA/S', 'a')], [Unsure]));
end;

procedure TDLV318MatchTest.Moved;
begin
  Assert.AreEqual('M0', States([Now('form:uA/btnSave/Caption', 'Save')], [Kept('form:uA/Button1/Caption', 'Save')]));
end;

procedure TDLV318MatchTest.TwoCandidates;
begin
  Assert.AreEqual('F0 F0 gone0', States([Now('form:uA/B1/Caption', 'Save'), Now('form:uA/B2/Caption', 'Save')], [Kept('form:uA/Button1/Caption', 'Save')]));
  Assert.AreEqual('V0 F0', States([Now('form:uA/B1/Caption', 'Save'), Now('form:uA/B2/Caption', 'Save')], [Kept('form:uA/B1/Caption', 'Save')]), 'the same words elsewhere');
end;

procedure TDLV318MatchTest.ChangedStatement;

  function Key(const pText: string): string;
  begin
    Result:= CodeTextKey(tkLiteral, 'uA', 'TA.Go', pText);
  end;

begin
  Assert.AreEqual('code:uA/TA.Go/', PlaceOfKey(Key('x') + '~2'));
  Assert.AreEqual('', PlaceOfKey('form:uA/B#h/Caption'));
  Assert.AreEqual('F0 gone0', States([Now(Key('Order was not sent'), 'Order was not sent')], [Kept(Key('Order was sent'), 'Order was sent')]));
  Assert.AreEqual('F1 F0 N- gone0 gone1', States([Now(Key('Customer is not known'), 'Customer is not known'), Now(Key('Order was not sent'), 'Order was not sent'),
    Now(Key('Zip'), 'Zip')], [Kept(Key('Order was sent'), 'Order was sent'), Kept(Key('Customer is unknown'), 'Customer is unknown')]));
  Assert.AreEqual('N- gone0', States([Now(CodeTextKey(tkLiteral, 'uA', 'TA.Other', 'Order was not sent'), 'Order was not sent')], [Kept(Key('Order was sent'), 'Order was sent')]), 'control: another routine');
end;

procedure TDLV318MatchTest.NotSeenIsNotGone;
begin
  Assert.AreEqual('N- unseen0', States([Now('res:uA/S', 'x')], [Kept('repo:field/A.B/HINT', 'Old')], False));
  Assert.AreEqual('N- gone0', States([Now('res:uA/S', 'x')], [Kept('repo:field/A.B/HINT', 'Old')], True), 'control');
  Assert.AreEqual('F0 unseen0', States([Now('form:uA/B2/Caption', 'Save')], [Kept('form:uB/B1/Caption', 'Save')], True, 'UB'));
end;

{ ---------- plan ---------- }

function TDLV318PlanTest.Now(const pKey, pText: string): TUserText;
begin
  Result:= Default(TUserText);
  Result.Key:= pKey;
  Result.Text:= pText;
  Result.Place:= 'TMain';
  Result.Prop:= 'Caption';
end;

class function TDLV318PlanTest.Kept(const pKey, pSource, pText: string): TTranslation;
begin
  Result:= Default(TTranslation);
  Result.Key:= pKey;
  Result.Source:= pSource;
  Result.Text:= pText;
end;

class function TDLV318PlanTest.Row(const pText: TUserText; const pTranslation, pState: string): TTableRow;
begin
  Result:= Default(TTableRow);
  Result.RowNo:= 2;
  Result.Key:= pText.Key;
  Result.Text:= pText.Text;
  Result.TextHash:= TextHash(pText.Text);
  Result.Translation:= pTranslation;
  Result.State:= pState;
end;

class function TDLV318PlanTest.Plan(const pTexts: TArray<TUserText>; const pKnown: TArray<TTranslation>; const pRows: TArray<TTableRow>;
  pClearEmpty, pRemoveGone: Boolean): TImportPlan;
begin
  var Scope: TTextScope:= Default(TTextScope);
  Scope.HasRepo:= True;
  var Table: TTextTable:= Default(TTextTable);
  Table.HasMark:= True;
  Table.Rows:= pRows;
  var Options: TImportOptions:= Default(TImportOptions);
  Options.ClearEmpty:= pClearEmpty;
  Options.RemoveGone:= pRemoveGone;
  Result:= PlanImport(pTexts, pKnown, MatchTexts(pTexts, pKnown, Scope), Table, Options);
end;

function TDLV318PlanTest.Refusal(const pText: TUserText; const pTranslation: string): string;
begin
  var Found: TImportPlan:= Plan([pText], [], [Row(pText, pTranslation)]);
  Assert.AreEqual(1, Found.Count(ioRefused));
  Assert.AreEqual<Integer>(0, Length(Found.Entries));
  Result:= Found.Rows[0].Reason;
end;

procedure TDLV318PlanTest.GoodAndBad;
begin
  var Good: TUserText:= Now(BASE, 'Save');
  var Bad: TUserText:= Now('res:uA/S', '%s of %d');
  var Found: TImportPlan:= Plan([Good, Bad], [], [Row(Good, 'Sichern'), Row(Bad, '%d von %s')]);
  Assert.AreEqual(1, Found.Count(ioTaken));
  Assert.AreEqual(1, Found.Count(ioRefused));
  Assert.AreEqual<Integer>(1, Length(Found.Entries));
  Assert.AreEqual('Sichern', Found.Entries[0].Text);
  Assert.AreEqual('Save', Found.Entries[0].Source);
  Assert.AreEqual('TMain', Found.Entries[0].Place);
  Assert.AreEqual('%s of %d', Found.Rows[1].Source);
  Assert.AreEqual('%d von %s', Found.Rows[1].Translation);
  Assert.AreEqual(2, Found.Rows[1].RowNo);
  Assert.Contains(Found.Rows[1].Reason, '%1:d von %0:s');
end;

procedure TDLV318PlanTest.EmptyRow;
begin
  var Text: TUserText:= Now(BASE, 'Save');
  var Known: TArray<TTranslation>:= [Kept(BASE, 'Save', 'Sichern')];
  var Found: TImportPlan:= Plan([Text], Known, [Row(Text, '')]);
  Assert.AreEqual(1, Found.Count(ioEmpty));
  Assert.AreEqual<Integer>(1, Length(Found.Entries));
  Found:= Plan([Text], Known, [Row(Text, '')], True);
  Assert.AreEqual(1, Found.Count(ioCleared));
  Assert.AreEqual<Integer>(0, Length(Found.Entries));
  Assert.AreEqual(1, Plan([Text], Known, [Row(Text, 'Sichern')]).Count(ioUnchanged));
end;

procedure TDLV318PlanTest.NotConfirmed;
begin
  var Text: TUserText:= Now(BASE, 'Save all');
  var Known: TArray<TTranslation>:= [Kept(BASE, 'Save', 'Sichern')];
  var Found: TImportPlan:= Plan([Text], Known, [Row(Text, 'Sichern', 'outdated')]);
  Assert.AreEqual(1, Found.Count(ioWaiting));
  Assert.AreEqual('Save', Found.Entries[0].Source, 'still out of date');
  Assert.AreEqual('Save all', Plan([Text], Known, [Row(Text, 'Sichern', 'ok')]).Entries[0].Source);
  Assert.AreEqual('Alles sichern', Plan([Text], Known, [Row(Text, 'Alles sichern', 'outdated')]).Entries[0].Text);
  { offered: the statement was changed }
  var Old: string:= CodeTextKey(tkLiteral, 'uA', 'TA.Go', 'Order was sent');
  Text:= Now(CodeTextKey(tkLiteral, 'uA', 'TA.Go', 'Order was not sent'), 'Order was not sent');
  Known:= [Kept(Old, 'Order was sent', 'Auftrag gesendet')];
  Found:= Plan([Text], Known, [Row(Text, 'Auftrag gesendet', 'offered')]);
  Assert.AreEqual(1, Found.Count(ioWaiting));
  Assert.AreEqual<Integer>(1, Length(Found.Entries));
  Assert.AreEqual(Old, Found.Entries[0].Key);
  Assert.AreEqual(1, Plan([Text], Known, [Row(Text, 'Auftrag nicht gesendet', 'offered')]).Count(ioTaken));
end;

procedure TDLV318PlanTest.OlderTable;
begin
  var Today: TUserText:= Now(BASE, 'Save all');
  var Old: TTableRow:= Row(Now(BASE, 'Save'), 'Sichern');
  var Found: TImportPlan:= Plan([Today], [], [Old]);
  Assert.AreEqual(1, Found.Count(ioTaken));
  Assert.AreEqual('Save', Found.Entries[0].Source);
  Assert.Contains(string.Join('|', Found.Rows[0].Warnings), 'out of date');
  Old.Text:= 'Saved';
  Assert.Contains(Plan([Today], [], [Old]).Rows[0].Reason, 'export');
end;

procedure TDLV318PlanTest.KeyTwice;
begin
  var Text: TUserText:= Now(BASE, 'Save');
  Assert.AreEqual(2, Plan([Text], [], [Row(Text, 'Sichern'), Row(Text, 'Speichern')]).Count(ioRefused));
  var Found: TImportPlan:= Plan([Text], [], [Row(Text, 'Sichern'), Row(Text, 'Sichern')]);
  Assert.AreEqual(0, Found.Count(ioRefused));
  Assert.AreEqual<Integer>(1, Length(Found.Entries));
end;

procedure TDLV318PlanTest.UnknownKey;
begin
  var Text: TUserText:= Now(BASE, 'Save');
  var Lost: TTableRow:= Row(Now('form:uA/Gone/Caption', 'Never seen'), 'Nie gesehen');
  var Found: TImportPlan:= Plan([Text], [], [Row(Text, 'Sichern'), Lost]);
  Assert.AreEqual(1, Found.Count(ioRefused));
  Assert.Contains(Found.Rows[1].Reason, 'not in the program');
  Found:= Plan([Text], [], [Row(Now('form:uA/Button1/Caption', 'Save'), 'Sichern')]);
  Assert.AreEqual(1, Found.Count(ioTaken));
  Assert.AreEqual(BASE, Found.Entries[0].Key);
end;

procedure TDLV318PlanTest.OtherProject;
begin
  Assert.WillRaise(
    procedure
    begin
      var Text: TUserText:= Now(BASE, 'Save');
      Plan([Text], [], [Row(Text, 'a'), Row(Now('res:uX/A', 'A'), 'a'), Row(Now('res:uX/B', 'B'), 'b')]);
    end, ETextTable);
end;

procedure TDLV318PlanTest.NoPassword;
begin
  var Text: TUserText:= Now(BASE, 'Login');
  var Found: TImportPlan:= Plan([Text], [], [Row(Text, 'User=bob;Password=geheim99')]);
  Assert.AreEqual(1, Found.Count(ioRefused));
  Assert.Contains(Found.Rows[0].Reason, 'password');
  Assert.AreEqual(MASKED_VALUE, Found.Rows[0].Translation);
  Assert.AreEqual(1, Plan([Text], [], [Row(Text, 'Passwort eingeben:')]).Count(ioTaken), 'control: words about a password');
  Text.Text:= MASKED_VALUE;
  Text.NoText:= 'password or connection';
  Assert.Contains(Refusal(Text, 'x'), 'password');
end;

procedure TDLV318PlanTest.WordOfTheText;
begin
  var Text: TUserText:= Now(BASE, 'The column was not loaded (BLOBS=1?)');
  for var Good: string in ['(BLOBS=1?)x', 'Spalte nicht geladen (Blobs=1?)', 'Spalte "(BLOBS=1?)" fehlt'] do
    Assert.AreEqual(1, Plan([Text], [], [Row(Text, Good)]).Count(ioTaken), Good);
  for var Bad: string in ['(BLOBS=1?) Geheim99!x', '(BLOBS=1?)Geheim99!x', 'Password=(BLOBS=1?)Geheim99!x', 'Password=geheim99 (BLOBS=1?)', '(Felder=1?)x'] do
    Assert.Contains(Refusal(Text, Bad), 'password', Bad);
  Text.Text:= 'Room 1';
  for var Bad: string in ['Geheim1!x', '(BLOBS=1?)x'] do
    Assert.Contains(Refusal(Text, Bad), 'password', 'not in the text: ' + Bad);
end;

procedure TDLV318PlanTest.MarkedText;
begin
  var Text: TUserText:= Now('const:uA/FONT', 'Tahoma');
  Text.NoText:= 'font';
  var Found: TImportPlan:= Plan([Text], [], [Row(Text, 'Arial')]);
  Assert.AreEqual(1, Found.Count(ioTaken));
  Assert.Contains(string.Join('|', Found.Rows[0].Warnings), 'font');
end;

procedure TDLV318PlanTest.GoneAndMoved;
begin
  var Text: TUserText:= Now(BASE, 'Save');
  var Known: TArray<TTranslation>:= [Kept('form:uA/Button1/Caption', 'Save', 'Sichern'), Kept('res:uA/OLD', 'Old', 'Alt')];
  var Found: TImportPlan:= Plan([Text], Known, [Row(Text, 'Sichern')]);
  Assert.AreEqual(1, Found.Moved);
  Assert.AreEqual(0, Found.Removed);
  Assert.AreEqual<Integer>(2, Length(Found.Entries));
  Assert.AreEqual(BASE, Found.Entries[0].Key);
  Found:= Plan([Text], Known, [Row(Text, 'Sichern')], False, True);
  Assert.AreEqual(1, Found.Removed);
  Assert.AreEqual<Integer>(1, Length(Found.Entries));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV318TableTest);
  TDUnitX.RegisterTestFixture(TDLV318RulesTest);
  TDUnitX.RegisterTestFixture(TDLV318StoreTest);
  TDUnitX.RegisterTestFixture(TDLV318MatchTest);
  TDUnitX.RegisterTestFixture(TDLV318PlanTest);

end.
