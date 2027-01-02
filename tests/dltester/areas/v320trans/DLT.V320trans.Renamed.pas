unit DLT.V320trans.Renamed;

/// <summary>2.20 TRANS320: a translation stays with its text after a unit, a form, a component or a routine was renamed, also when the words
/// stand at many places (`Cancel`), and a table written before the rename still fits.</summary>
/// <remarks>Spec: docs\wiki\import-texts.md. Category v320trans. No engine run.</remarks>

interface

uses
  DUnitX.TestFramework, DRagLint.Report.Texts, DRagLint.Report.TextsStore;

type
  /// <summary>Kept translations after a rename.</summary>
  [TestFixture]
  [Category('v320trans')]
  TDLV320RenamedTest = class
  strict private
    class function Now(const pLines: string): TArray<TUserText>;
    class function Kept(const pLines: string): TArray<TTranslation>;
    class function States(const pTexts, pKnown: string): string;
  public
    /// <summary>Two forms with `Cancel`, one is renamed: both its texts go along, and the other form is left alone.</summary>
    [Test] procedure RenamedForm;
    /// <summary>A text changed in the same step is offered the old translation, not given it; one without a name too.</summary>
    [Test] procedure RenamedAndChanged;
    /// <summary>One of several `Cancel` buttons, a class and a routine get another name.</summary>
    [Test] procedure RenamedComponent;
    /// <summary>Two that can be meant, a copy of a form and a form that stays: nothing is given.</summary>
    [Test] procedure NotCertain;
    /// <summary>A row of a table written before the rename goes to its text, and not to one with a translation of its own.</summary>
    [Test] procedure OldTable;
  end;

implementation

uses
  System.SysUtils, DRagLint.Report.TextsImport, DRagLint.Report.TextsMatch, DRagLint.Report.TextsTable;

{ 'key=words|key=words' }
class function TDLV320RenamedTest.Now(const pLines: string): TArray<TUserText>;
begin
  Result:= nil;
  for var Line: string in pLines.Split(['|']) do
  begin
    var One: TUserText:= Default(TUserText);
    One.Key:= Line.Split(['='])[0];
    One.Text:= Line.Split(['='])[1];
    if One.Key.EndsWith('/#') then
      One.Key:= One.Key + TextHash(One.Text);
    Result:= Result + [One];
  end;
end;

class function TDLV320RenamedTest.Kept(const pLines: string): TArray<TTranslation>;
begin
  Result:= nil;
  for var Text: TUserText in Now(pLines) do
  begin
    var One: TTranslation:= Default(TTranslation);
    One.Key:= Text.Key;
    One.Source:= Text.Text;
    One.Text:= 'x ' + Text.Key;
    Result:= Result + [One];
  end;
end;

{ `V0 M1 F2 N- | gone3`: valid, moved, offered, new, each with its translation; then the lost ones. }
class function TDLV320RenamedTest.States(const pTexts, pKnown: string): string;
const
  LETTERS: array[TTranslationState] of Char = ('N', 'V', 'O', 'M', 'F');
begin
  var Scope: TTextScope:= Default(TTextScope);
  Scope.HasRepo:= True;
  var Found: TTextMatches:= MatchTexts(Now(pTexts), Kept(pKnown), Scope);
  var Parts: TArray<string>:= nil;
  for var One: TTextMatch in Found.Texts do
    Parts:= Parts + [LETTERS[One.State] + (if One.Known < 0 then '-' else One.Known.ToString)];
  for var I: Integer in Found.Gone do
    Parts:= Parts + ['gone' + I.ToString];
  Result:= string.Join(' ', Parts);
end;

const
  OLD_FORM = 'form:uA/btnCancel/Caption=Cancel|form:uA/btnNo/Caption=Cancel|form:uA/btnSave/Caption=Save|form:uC/btnCancel/Caption=Cancel';

procedure TDLV320RenamedTest.RenamedForm;
begin
  Assert.AreEqual('M0 M1 M2 V3', States(OLD_FORM.Replace('uA/', 'uB/'), OLD_FORM));
  Assert.AreEqual('V0 V1 V2 V3', States(OLD_FORM, OLD_FORM), 'control: nothing renamed');
end;

procedure TDLV320RenamedTest.RenamedAndChanged;
begin
  Assert.AreEqual('M0 M1 F2 V3 gone2', States(OLD_FORM.Replace('uA/', 'uB/').Replace('=Save', '=Store'), OLD_FORM));
  Assert.AreEqual('M0 M1 F2 gone2', States('form:uB/B1/Caption=One|form:uB/B2/Caption=Two|code:uB/TA.Go/#=Order was not sent',
    'form:uA/B1/Caption=One|form:uA/B2/Caption=Two|code:uA/TA.Go/#=Order was sent'));
end;

procedure TDLV320RenamedTest.RenamedComponent;
begin
  Assert.AreEqual('M0 V1 N-', States('form:uA/btnQuit/Caption=Cancel|form:uC/btnCancel/Caption=Cancel|form:uD/btnNo/Caption=Cancel',
    'form:uA/btnCancel/Caption=Cancel|form:uC/btnCancel/Caption=Cancel').Replace('F0', 'N-').Replace('F1', 'N-'), 'another form has a new one');
  Assert.AreEqual('M0 M1', States('code:uA/TNew.Go/#=Not found|code:uA/TNew.Run/#=Not found', 'code:uA/TOld.Go/#=Not found|code:uA/TOld.Run/#=Not found'), 'a class');
end;

procedure TDLV320RenamedTest.NotCertain;
begin
  Assert.AreEqual('F0 F0 gone0', States('form:uA/B1/Caption=Cancel|form:uA/B2/Caption=Cancel', 'form:uA/btnCancel/Caption=Cancel'), 'two new ones');
  Assert.AreEqual('V0 V1 F0 F1', States('form:uA/B1/Caption=One|form:uA/B2/Caption=Two|form:uB/B1/Caption=One|form:uB/B2/Caption=Two',
    'form:uA/B1/Caption=One|form:uA/B2/Caption=Two'), 'a copy of a form');
  Assert.AreEqual('F0 F1 F0 F1 gone0 gone1', States('form:uB/B1/Caption=One|form:uB/B2/Caption=Two|form:uC/B1/Caption=One|form:uC/B2/Caption=Two',
    'form:uA/B1/Caption=One|form:uA/B2/Caption=Two'), 'two forms can be the old one');
end;

procedure TDLV320RenamedTest.OldTable;

  function Given(const pTexts, pKnown, pRows: string): string;
  begin
    var Scope: TTextScope:= Default(TTextScope);
    Scope.HasRepo:= True;
    var Table: TTextTable:= Default(TTextTable);
    Table.HasMark:= True;
    for var Text: TUserText in Now(pRows) do
    begin
      var Row: TTableRow:= Default(TTableRow);
      Row.RowNo:= Length(Table.Rows) + 2;
      Row.Key:= Text.Key;
      Row.Text:= Text.Text;
      Row.TextHash:= TextHash(Text.Text);
      Row.Translation:= 'Neu ' + Row.RowNo.ToString;
      Table.Rows:= Table.Rows + [Row];
    end;
    var Known: TArray<TTranslation>:= nil;
    if pKnown <> '' then
      Known:= Kept(pKnown);
    Result:= '';
    for var One: TTranslation in PlanImport(Now(pTexts), Known, MatchTexts(Now(pTexts), Known, Scope), Table, Default(TImportOptions)).Entries do
      Result:= Result + One.Key + '=' + One.Text + '|';
  end;

begin
  Assert.AreEqual('form:uB/btnCancel/Caption=Neu 2|form:uB/btnNo/Caption=Neu 3|form:uB/btnSave/Caption=Neu 4|form:uC/btnCancel/Caption=Neu 5|',
    Given(OLD_FORM.Replace('uA/', 'uB/'), '', OLD_FORM));
  Assert.AreEqual('form:uA/B2/Caption=x form:uA/B2/Caption|form:uC/B3/Caption=Neu 3|', Given('form:uA/B2/Caption=Save|form:uC/B3/Caption=New|form:uD/B9/Caption=Save',
    'form:uA/B2/Caption=Save', 'form:uA/B1/Caption=Save|form:uC/B3/Caption=New'), 'B2 has its own translation');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320RenamedTest);
end.
