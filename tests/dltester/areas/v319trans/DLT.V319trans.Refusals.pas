unit DLT.V319trans.Refusals;

/// <summary>2.19 TRANS319: good translations that 2.18.0 refused as a password or a placeholder are taken; a password beside them, and a
/// real placeholder, are refused as before.</summary>
/// <remarks>Spec: docs\wiki\import-texts.md. Category v319trans.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One text and its translation, planned like a row of the table.</summary>
  [TestFixture]
  [Category('v319trans')]
  TDLV319RefusalsTest = class
  strict private
    class function Refusal(const pSource, pTranslation: string): string;
  public
    /// <summary>Refused by 2.18.0, and right.</summary>
    [Test]
    [TestCase('NumberAndWord', 'Password (8 digits);Passwort (8-stellig)', ';')]
    [TestCase('WordOfTheText', 'Token 2FA code;Token: 2FA-Code', ';')]
    [TestCase('ShortWordOfTheText', 'API key for v2 is missing;API-Key: V2-Zugang fehlt', ';')]
    [TestCase('NameOfTheText', 'Enter the password for SQL2019;Passwort: SQL2019 eingeben', ';')]
    [TestCase('LongCompound', 'Three month average;3-Monats-Durchschnitt', ';')]
    [TestCase('SameSigns', 'The column is empty (BLOBS=1?);Die Spalte ist leer (Felder=1?)', ';')]
    [TestCase('PercentHyphen', '5% steps;5%-Schritte', ';')]
    [TestCase('PercentHyphenUpper', '100% SCALING;100%-SKALIERUNG', ';')]
    [TestCase('PercentEnding', '20% notes;20%er-Scheine', ';')]
    [TestCase('PercentWithoutNumber', '% used;%-Nutzung', ';')]
    [TestCase('PercentHyphenInTheText', '50%-discount;Rabatt von 50 %', ';')]
    procedure Taken(const pSource, pTranslation: string);
    /// <summary>A password beside or in such a word is refused.</summary>
    [Test]
    [TestCase('BesideTheNumber', 'Password (8 digits);Passwort (8-stellig) hunter22', ';')]
    [TestCase('NumberBehind', 'Password 2;Passwort: hunter2', ';')]
    [TestCase('NumberBehindHyphen', 'Password 2;Passwort: hunter-2', ';')]
    [TestCase('OtherNumber', 'Password (8 digits);Passwort: 7-hunter', ';')]
    [TestCase('WordWithNewDigits', 'Token 2FA code;Token: 2FA-77x', ';')]
    [TestCase('InsideAWord', 'Token 2FA code;Token: geheim2FA', ';')]
    [TestCase('OtherSigns', 'The column is empty (BLOBS=1?);Leer Felder=1?x', ';')]
    [TestCase('OneSign', 'Step2! is done;Schritt2!', ';')]
    [TestCase('Random', 'Three month average;3-Monats-Xk7Rtzbvwq9Lm', ';')]
    procedure Password(const pSource, pTranslation: string);
    /// <summary>What Format would read is refused.</summary>
    [Test]
    [TestCase('NoPercentInTheText', 'Half of it;50%-Steuer', ';')]
    [TestCase('RealOne', '100% sure;100% sicher, %s', ';')]
    [TestCase('RealOneBehindHyphen', '5% steps;5%-Schritte %-5s', ';')]
    [TestCase('FormatReadsIt', '%d of 100%%;%d von 100%-Schritten', ';')]
    [TestCase('ShortWord', '5% steps;5%-d', ';')]
    procedure Placeholder(const pSource, pTranslation: string);
    /// <summary>The refusal says what to do when it is no password.</summary>
    [Test] procedure WayOut;
  end;

implementation

uses
  System.SysUtils, DRagLint.Report.Texts, DRagLint.Report.TextsImport, DRagLint.Report.TextsMatch, DRagLint.Report.TextsTable;

{ '' = taken }
class function TDLV319RefusalsTest.Refusal(const pSource, pTranslation: string): string;
begin
  var Text: TUserText:= Default(TUserText);
  Text.Key:= 'res:uA/S';
  Text.Kind:= tkResourceString;
  Text.Text:= pSource;
  var Row: TTableRow:= Default(TTableRow);
  Row.RowNo:= 2;
  Row.Key:= Text.Key;
  Row.Text:= pSource;
  Row.TextHash:= TextHash(pSource);
  Row.Translation:= pTranslation;
  var Table: TTextTable:= Default(TTextTable);
  Table.HasMark:= True;
  Table.Rows:= [Row];
  var Plan: TImportPlan:= PlanImport([Text], [], MatchTexts([Text], [], Default(TTextScope)), Table, Default(TImportOptions));
  Result:= Plan.Rows[0].Reason;
  Assert.AreEqual(if Result = '' then ioTaken else ioRefused, Plan.Rows[0].Outcome);
end;

procedure TDLV319RefusalsTest.Taken(const pSource, pTranslation: string);
begin
  Assert.AreEqual('', Refusal(pSource, pTranslation));
end;

procedure TDLV319RefusalsTest.Password(const pSource, pTranslation: string);
begin
  Assert.Contains(Refusal(pSource, pTranslation), 'looks like a password');
end;

procedure TDLV319RefusalsTest.Placeholder(const pSource, pTranslation: string);
begin
  Assert.Contains(Refusal(pSource, pTranslation), '%');
end;

procedure TDLV319RefusalsTest.WayOut;
begin
  Assert.Contains(Refusal('Password 2', 'Passwort: hunter2'), 'if it is none');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV319RefusalsTest);
end.
