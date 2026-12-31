unit DLT.V315preview.Rules;

/// <summary>2.14 PREVIEW315: the two pure parts of `repo preview-change`: which column a SQL text means, and what a change does to a
/// place.</summary>
/// <remarks>Spec: docs\wiki\repo-preview-change.md. Category v315preview.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>SqlColumnHits for the column TITLE of the table ORDERS.</summary>
  [TestFixture]
  [Category('v315preview')]
  TDLV315SqlTest = class
  public
    /// <summary>The uses in a text, written as r / w / i (INSERT without the column) / a (all columns), with ? when the text does not say
    /// the table.</summary>
    /// <param name="pSql">The text; ~ stands for a comma, # for a part the program computes.</param>
    /// <param name="pWanted">The uses in the order of the text; - = none.</param>
    [Test]
    [TestCase('one table', 'SELECT TITLE FROM ORDERS|r', '|')]
    [TestCase('any case', 'select title from orders|r', '|')]
    [TestCase('quoted name', 'SELECT "TITLE" FROM "ORDERS"|r', '|')]
    [TestCase('quoted other case', 'SELECT "Title" FROM ORDERS|-', '|')]
    [TestCase('other table', 'SELECT TITLE FROM BOOKS|-', '|')]
    [TestCase('longer name', 'SELECT SUBTITLE FROM ORDERS|-', '|')]
    [TestCase('only in a string', 'SELECT ID FROM ORDERS WHERE NAME = ''TITLE''|-', '|')]
    [TestCase('only a parameter', 'SELECT ID FROM ORDERS WHERE NAME = :TITLE|-', '|')]
    [TestCase('alias of the table', 'SELECT O.TITLE FROM ORDERS O JOIN BOOKS B ON B.ID = O.BOOK|r', '|')]
    [TestCase('alias of another table', 'SELECT B.TITLE FROM ORDERS O JOIN BOOKS B ON B.ID = O.BOOK|-', '|')]
    [TestCase('comma join', 'SELECT B.TITLE FROM ORDERS O~ BOOKS B|-', '|')]
    [TestCase('plain name in a join', 'SELECT TITLE FROM ORDERS O JOIN BOOKS B ON B.ID = O.BOOK|r', '|')]
    [TestCase('result name', 'SELECT ID AS TITLE FROM ORDERS|-', '|')]
    [TestCase('derived table', 'SELECT TITLE FROM (SELECT * FROM ORDERS) X|a,r?', '|')]
    [TestCase('inner select of another table', 'SELECT ID FROM ORDERS O WHERE EXISTS (SELECT 1 FROM BOOKS WHERE TITLE = 1)|r?', '|')]
    [TestCase('inner select of the table', 'SELECT ID FROM BOOKS WHERE ID IN (SELECT BOOK FROM ORDERS WHERE TITLE = 1)|r', '|')]
    [TestCase('star', 'SELECT * FROM ORDERS|a', '|')]
    [TestCase('star of the alias', 'SELECT B.ID~ O.* FROM ORDERS O JOIN BOOKS B ON B.ID = O.BOOK|a', '|')]
    [TestCase('star of another alias', 'SELECT B.* FROM ORDERS O JOIN BOOKS B ON B.ID = O.BOOK|-', '|')]
    [TestCase('count', 'SELECT COUNT(*) FROM ORDERS|-', '|')]
    [TestCase('insert with it', 'INSERT INTO ORDERS (ID~ TITLE) VALUES (:ID~ :TITLE)|w', '|')]
    [TestCase('insert without it', 'INSERT INTO ORDERS (ID~ QTY) VALUES (:ID~ :QTY)|i', '|')]
    [TestCase('insert without a list', 'INSERT INTO ORDERS VALUES (1~ 2)|a', '|')]
    [TestCase('insert with a computed list', 'INSERT INTO ORDERS (ID~ #) VALUES (1~ 2)|i?', '|')]
    [TestCase('insert into another table', 'INSERT INTO BOOKS (TITLE) VALUES (1)|-', '|')]
    [TestCase('insert from select', 'INSERT INTO BOOKS (TITLE) SELECT TITLE FROM ORDERS|r', '|')]
    [TestCase('update or insert', 'UPDATE OR INSERT INTO ORDERS (ID~ TITLE) VALUES (1~ 2) MATCHING (ID)|w', '|')]
    [TestCase('update', 'UPDATE ORDERS SET TITLE = 1 WHERE ID = 2|w', '|')]
    [TestCase('update second', 'UPDATE ORDERS O SET O.QTY = CASE WHEN O.QTY = 1 THEN 2 ELSE 3 END~ O.TITLE = 1|w', '|')]
    [TestCase('update reads', 'UPDATE ORDERS SET QTY = 1 WHERE TITLE = 2|r', '|')]
    [TestCase('update both', 'UPDATE ORDERS SET TITLE = 1 WHERE TITLE = 2|w,r', '|')]
    [TestCase('delete', 'DELETE FROM ORDERS WHERE TITLE = 1|r', '|')]
    [TestCase('piece', 'WHERE TITLE = 1|r?', '|')]
    [TestCase('computed table', 'SELECT TITLE FROM #|r?', '|')]
    [TestCase('ddl', 'ALTER TABLE ORDERS ADD TITLE INTEGER|r?', '|')]
    [TestCase('ddl of another table', 'CREATE TABLE BOOKS (TITLE INTEGER NOT NULL PRIMARY KEY)|-', '|')]
    [TestCase('ddl of a computed table', 'CREATE TABLE # (TITLE INTEGER)|r?', '|')]
    [TestCase('two statements', 'SELECT TITLE FROM BOOKS; DELETE FROM ORDERS WHERE TITLE = 1|r', '|')]
    procedure Uses_(const pSql, pWanted: string);
  end;

  /// <summary>JudgePlace, the order of the report and the verdict on the whole.</summary>
  [TestFixture]
  [Category('v315preview')]
  TDLV315RulesTest = class
  public
    /// <summary>One cell of the rules.</summary>
    /// <param name="pChange">caption, width, format, wider, narrower, other, bigint (wider with another Delphi type), notnull, nullable,
    /// check, nocheck, rename.</param>
    /// <param name="pRole">Name of the TPreviewRole.</param>
    /// <param name="pWanted">The verdict.</param>
    [Test]
    [TestCase('rename name', 'rename,prReadsByName,breaking')]
    [TestCase('rename field', 'rename,prReadsByField,harmless')]
    [TestCase('rename bound', 'rename,prControl,breaking')]
    [TestCase('rename sql', 'rename,prSqlReads,breaking')]
    [TestCase('rename insert without', 'rename,prSqlInsertWithout,not touched')]
    [TestCase('rename orm', 'rename,prOrmUse,breaking')]
    [TestCase('rename view', 'rename,prDbUse,breaking')]
    [TestCase('rename key', 'rename,prDbKey,breaking')]
    [TestCase('rename index', 'rename,prDbIndex,harmless')]
    [TestCase('wider object', 'wider,prFieldObject,check')]
    [TestCase('wider read', 'wider,prSqlReads,harmless')]
    [TestCase('bigint object', 'bigint,prFieldObject,breaking')]
    [TestCase('bigint code', 'bigint,prReadsByName,check')]
    [TestCase('narrower write', 'narrower,prSqlWrites,breaking')]
    [TestCase('narrower read', 'narrower,prSqlReads,harmless')]
    [TestCase('narrower object', 'narrower,prFieldObject,breaking')]
    [TestCase('other read', 'other,prReadsByField,breaking')]
    [TestCase('not null write', 'notnull,prWritesByName,check')]
    [TestCase('not null insert', 'notnull,prSqlInsertWithout,breaking')]
    [TestCase('not null read', 'notnull,prSqlReads,harmless')]
    [TestCase('nullable read', 'nullable,prReadsByName,check')]
    [TestCase('nullable insert', 'nullable,prSqlInsertWithout,harmless')]
    [TestCase('check write', 'check,prSqlWrites,check')]
    [TestCase('check read', 'check,prSqlReads,harmless')]
    [TestCase('no check read', 'nocheck,prSqlReads,check')]
    [TestCase('caption code', 'caption,prReadsByName,not touched')]
    [TestCase('caption sql', 'caption,prSqlReads,not touched')]
    [TestCase('caption view', 'caption,prDbUse,not touched')]
    [TestCase('format event', 'format,prTextEvent,check')]
    [TestCase('caption event', 'caption,prTextEvent,not touched')]
    [TestCase('rows', 'notnull,prRowsBreak,breaking')]
    [TestCase('no rows', 'notnull,prRowsNone,harmless')]
    [TestCase('rows not tested', 'notnull,prRowsNotTested,not clear')]
    procedure Verdict(const pChange, pRole, pWanted: string);
    /// <summary>Every rule gives a reason, unless the place is only counted; a place that is not sure is never harmless.</summary>
    [Test] procedure EveryCell;
    /// <summary>A default fills a row an INSERT does not name the field for.</summary>
    [Test] procedure DefaultFillsTheRow;
    /// <summary>The own caption of a form: another one is to check, the same one and none are harmless.</summary>
    [Test] procedure OwnCaption;
    /// <summary>The verdict on the whole: the change itself, then the worst place; a group nobody looked at is never harmless.</summary>
    [Test] procedure Overall;
  end;

implementation

uses
  System.SysUtils, System.StrUtils, System.TypInfo, DRagLint.V200.SqlShape, DRagLint.Report.ChangePreview, DRagLint.Report.ChangePreview.Sql;

const
  USE_MARKS: array[TSqlColumnUse] of string = ('r', 'w', 'i', 'a');
  CHANGES: array[0..11] of string = ('caption', 'width', 'format', 'wider', 'narrower', 'other', 'bigint', 'notnull', 'nullable', 'check', 'nocheck', 'rename');

procedure TDLV315SqlTest.Uses_(const pSql, pWanted: string);
begin
  var Found: TArray<string>:= nil;
  for var Hit: TSqlColumnHit in SqlColumnHits(pSql.Replace('~', ',').Replace('#', SQL_HOLE), 'ORDERS', 'TITLE') do
    Found:= Found + [USE_MARKS[Hit.Use] + (if Hit.Sure then '' else '?')];
  Assert.AreEqual(pWanted, if Found = nil then '-' else string.Join(',', Found));
end;

function ChangeOf(const pName: string): TFieldChange;
begin
  Result:= Default(TFieldChange);
  Result.Table:= 'ORDERS';
  Result.Field:= 'TITLE';
  Result.OldValue:= 'old';
  Result.NewValue:= 'new';
  case IndexStr(pName, CHANGES) of
    0: Result.Kind:= fcCaption;
    1: Result.Kind:= fcWidth;
    2: Result.Kind:= fcFormat;
    3, 4, 5, 6: Result.Kind:= fcType;
    7: Result.Kind:= fcNotNull;
    8: Result.Kind:= fcNullable;
    9: Result.Kind:= fcCheck;
    10: Result.Kind:= fcNoCheck;
    11: Result.Kind:= fcRename;
  else
    raise EArgumentException.Create(pName);
  end;
  if pName = 'narrower' then Result.TypeStep:= tsNarrower
  else if pName = 'other' then Result.TypeStep:= tsOther
  else if Result.Kind = fcType then Result.TypeStep:= tsWider;
  Result.NewDelphiType:= pName = 'bigint';
end;

function PlaceOf(pRole: TPreviewRole): TPreviewPlace;
begin
  Result:= TPreviewPlace.Make(pgCode, pRole, 'N', 'D');
end;

procedure TDLV315RulesTest.Verdict(const pChange, pRole, pWanted: string);
var
  Why: string;
begin
  var Role: Integer:= GetEnumValue(TypeInfo(TPreviewRole), pRole);
  Assert.IsTrue(Role >= 0, pRole);
  Assert.AreEqual(pWanted, VERDICT_TEXTS[JudgePlace(ChangeOf(pChange), PlaceOf(TPreviewRole(Role)), Why)], Why);
end;

procedure TDLV315RulesTest.EveryCell;
var
  Why: string;
begin
  var Unclear: Integer:= 0;
  for var Name: string in CHANGES do
    for var Role: TPreviewRole:= Low(TPreviewRole) to High(TPreviewRole) do
    begin
      var Cell: string:= Name + ' ' + GetEnumName(TypeInfo(TPreviewRole), Ord(Role));
      var Place: TPreviewPlace:= PlaceOf(Role);
      var Sure: TPreviewVerdict:= JudgePlace(ChangeOf(Name), Place, Why);
      Assert.AreEqual(Sure = pvUntouched, Why = '', Cell);
      if Role in [prDbPlan, prDbRefusal, prRowsBreak, prRowsNone, prRowsNotTested] then Continue;
      Place.Sure:= False;
      var Doubt: TPreviewVerdict:= JudgePlace(ChangeOf(Name), Place, Why);
      Assert.AreEqual(VERDICT_TEXTS[if Sure = pvUntouched then pvUntouched else pvUnclear], VERDICT_TEXTS[Doubt], Cell);
      if Doubt = pvUnclear then Inc(Unclear);
    end;
  Assert.IsTrue(Unclear > 100, 'the loop saw ' + Unclear.ToString);
end;

procedure TDLV315RulesTest.DefaultFillsTheRow;
var
  Why: string;
begin
  var Change: TFieldChange:= ChangeOf('notnull');
  Change.HasDefault:= True;
  Assert.AreEqual(VERDICT_TEXTS[pvHarmless], VERDICT_TEXTS[JudgePlace(Change, PlaceOf(prSqlInsertWithout), Why)]);
end;

procedure TDLV315RulesTest.OwnCaption;
var
  Why: string;
begin
  var Place: TPreviewPlace:= PlaceOf(prColumn);
  Assert.AreEqual(VERDICT_TEXTS[pvHarmless], VERDICT_TEXTS[JudgePlace(ChangeOf('caption'), Place, Why)], 'none of its own');
  Place.HasOwn:= True;
  Place.OwnValue:= 'Order';
  Assert.AreEqual(VERDICT_TEXTS[pvCheck], VERDICT_TEXTS[JudgePlace(ChangeOf('caption'), Place, Why)], 'another one');
  Assert.Contains(Why, 'Order');
  Assert.Contains(Why, 'repo write-grid');
  Place.OwnValue:= 'new';
  Assert.AreEqual(VERDICT_TEXTS[pvHarmless], VERDICT_TEXTS[JudgePlace(ChangeOf('caption'), Place, Why)], 'the same one');
end;

procedure TDLV315RulesTest.Overall;
var
  Preview: TChangePreview;
  Why: string;

  procedure Overall(pWanted: TPreviewVerdict; const pCase: string);
  begin
    Preview.Judge;
    Assert.AreEqual(VERDICT_TEXTS[pWanted], VERDICT_TEXTS[Preview.Overall(Why)], pCase + ': ' + Why);
    Assert.IsNotEmpty(Why, pCase);
  end;

begin
  Preview:= Default(TChangePreview);
  Preview.Change:= ChangeOf('wider');
  Overall(pvHarmless, 'nothing found, all looked at');
  Preview.NotLookedAt:= [pgSql];
  Overall(pvUnclear, 'a group not looked at');
  Preview.NotLookedAt:= [];
  Preview.Places:= [PlaceOf(prSqlReads)];
  Overall(pvHarmless, 'a reader');
  Preview.Places[0].Sure:= False;
  Overall(pvUnclear, 'a reader that is not sure');
  Preview.Places:= Preview.Places + [PlaceOf(prFieldObject)];
  Overall(pvCheck, 'a field object');
  Preview.Places:= Preview.Places + [PlaceOf(prDbRefusal)];
  Overall(pvBreaking, 'a refusal');
  Assert.AreEqual(VERDICT_TEXTS[pvBreaking], VERDICT_TEXTS[Preview.Places[0].Verdict], 'the worst one first');
  Preview.Places:= nil;
  Preview.Change:= ChangeOf('notnull');
  Overall(pvBreaking, 'the change itself');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315SqlTest);
  TDUnitX.RegisterTestFixture(TDLV315RulesTest);

end.
