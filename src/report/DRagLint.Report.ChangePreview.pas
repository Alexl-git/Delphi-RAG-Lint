unit DRagLint.Report.ChangePreview;

{ drag-lint 2.15 -- lane PREVIEW315: the preview of a change to one field of the field repository. This unit holds what the
  readers and writers share: the change, the places it touches, and the rules that say what the change does to a place.

  Pure: no file, no index, no database. A place comes in as a fact (what it is, how sure it is that it means this column) and
  goes out with a verdict and a reason. When a fact is not sure the verdict is pvUnclear, never pvHarmless.

  The facts come from DRagLint.Report.ChangePreview.Index (project index) and DRagLint.Report.ChangePreview.Repo (field
  repository and database); DRagLint.Report.ChangePreview.Text and .Html write the answer. }

interface

type
  /// <summary>What is changed.</summary>
  TFieldChangeKind = (fcCaption, fcWidth, fcFormat, fcType, fcNotNull, fcNullable, fcCheck, fcNoCheck, fcRename);

  /// <summary>How the new type compares with the old one; tsNone for every other change.</summary>
  TTypeStep = (tsNone, tsSame, tsWider, tsNarrower, tsOther);

  /// <summary>One change of one field.</summary>
  TFieldChange = record
    /// <summary>What is changed.</summary>
    Kind: TFieldChangeKind;
    /// <summary>The table and the field, upper case.</summary>
    Table: string;
    Field: string;
    /// <summary>The value before, as the repository has it; '' = none.</summary>
    OldValue: string;
    /// <summary>The value after; '' for fcNoCheck, `yes` / `no` for NOT NULL.</summary>
    NewValue: string;
    /// <summary>For fcType.</summary>
    TypeStep: TTypeStep;
    /// <summary>For fcType: Delphi code handles the new type with another type than the old one (Integer, now Int64).</summary>
    NewDelphiType: Boolean;
    /// <summary>The field has a default value, which fills it in a row that does not name it.</summary>
    HasDefault: Boolean;
    /// <summary>The change as the reader wrote it.</summary>
    /// <returns>e.g. `type VARCHAR(20) -> VARCHAR(10)`.</returns>
    function Shown: string;
    /// <summary>True when the change alone can break something, whatever uses the field: a new name, a type that holds less or
    /// is another one, a new NOT NULL, a constraint that goes.</summary>
    /// <param name="pWhy">Receives the reason; '' for False.</param>
    /// <returns>False for a caption, a width, a format, a wider type, a new CHECK, and for NULL that is let in.</returns>
    function IsBreaking(out pWhy: string): Boolean;
    /// <summary>True for a caption, a width and a format: nothing outside the forms sees them.</summary>
    /// <returns>False for every other change.</returns>
    function IsLook: Boolean;
    /// <summary>True when rows of the table can stand in the way: NOT NULL, a new CHECK, a type that is not simply wider.</summary>
    /// <returns>False when no value of today can break the change.</returns>
    function CanMeetRows: Boolean;
  end;

  /// <summary>The heading a place is counted under, in the order of the report.</summary>
  TPreviewGroup = (pgField, pgControl, pgGrid, pgLookup, pgEvent, pgCode, pgSql, pgOrm, pgService, pgDatabase, pgRepository, pgRows);

  /// <summary>What a place does with the field; decides the verdict.</summary>
  TPreviewRole = (prFieldObject, prControl, prColumn, prLookup, prTextEvent, prEvent, prReadsByName, prWritesByName, prReadsByField,
    prWritesByField, prSaves, prSqlReads, prSqlWrites, prSqlInsertWithout, prSqlAll, prOrmProperty, prOrmUse, prService, prDbUse,
    prDbKey, prDbIndex, prDbPlan, prDbRefusal, prRepoName, prRepoLook, prRowsBreak, prRowsNone, prRowsNotTested);

  /// <summary>What the change does to a place.</summary>
  /// <remarks>pvUntouched: the change cannot be seen there; the place is counted, not listed.</remarks>
  TPreviewVerdict = (pvBreaking, pvCheck, pvUnclear, pvHarmless, pvUntouched);

  /// <summary>One place that uses the field.</summary>
  TPreviewPlace = record
    /// <summary>Where it is counted.</summary>
    Group: TPreviewGroup;
    /// <summary>What it does with the field.</summary>
    Role: TPreviewRole;
    /// <summary>False = it names a field like this one, but nothing shows that it is this column.</summary>
    Sure: Boolean;
    /// <summary>The component, routine, event, object.</summary>
    Name: string;
    /// <summary>What the source says there.</summary>
    Detail: string;
    /// <summary>File and 1-based line; '' and 0 for a place in a database or in the repository.</summary>
    FileName: string;
    Line: Integer;
    /// <summary>For the looks: the place has a value of its own (a caption, a width, a format).</summary>
    HasOwn: Boolean;
    OwnValue: string;
    /// <summary>Set by Judge.</summary>
    Verdict: TPreviewVerdict;
    Why: string;
    /// <summary>A sure place.</summary>
    /// <param name="pGroup">Where it is counted.</param>
    /// <param name="pRole">What it does with the field.</param>
    /// <param name="pName">Its name.</param>
    /// <param name="pDetail">What the source says there.</param>
    /// <param name="pFile">The file; '' = none.</param>
    /// <param name="pLine">The line.</param>
    /// <returns>The place, not judged yet.</returns>
    class function Make(pGroup: TPreviewGroup; pRole: TPreviewRole; const pName, pDetail: string; const pFile: string = '';
      pLine: Integer = 0): TPreviewPlace; static;
  end;

  /// <summary>Places per verdict.</summary>
  TPreviewCounts = array[TPreviewVerdict] of Integer;

  /// <summary>The answer.</summary>
  TChangePreview = record
    /// <summary>What was asked.</summary>
    Change: TFieldChange;
    /// <summary>The files that were read; '' = not given.</summary>
    RepoFile: string;
    IndexFile: string;
    /// <summary>The database that was read; '' = none.</summary>
    Database: string;
    /// <summary>Every place, judged; sorted by group, verdict, file and line.</summary>
    Places: TArray<TPreviewPlace>;
    /// <summary>Groups nobody looked at, because the index or the database was not given.</summary>
    NotLookedAt: set of TPreviewGroup;
    /// <summary>What this answer cannot see, one sentence each.</summary>
    Limits: TArray<string>;
    /// <summary>The number of places of one group.</summary>
    /// <param name="pGroup">The group.</param>
    /// <returns>Per verdict.</returns>
    function CountsOf(pGroup: TPreviewGroup): TPreviewCounts;
    /// <summary>The number of all places.</summary>
    /// <returns>Per verdict.</returns>
    function Totals: TPreviewCounts;
    /// <summary>The verdict on the whole change: breaking when the change itself or one place is, then to check, then not clear.</summary>
    /// <param name="pWhy">Receives the reason in one sentence.</param>
    /// <returns>pvHarmless only when every group was looked at and every place is harmless.</returns>
    function Overall(out pWhy: string): TPreviewVerdict;
    /// <summary>Judges every place and sorts.</summary>
    procedure Judge;
  end;

const
  /// <summary>The word `--change` takes for each kind; NOT NULL and CHECK have two kinds each.</summary>
  CHANGE_WORDS: array[TFieldChangeKind] of string = ('caption', 'width', 'format', 'type', 'not-null', 'not-null', 'check', 'check', 'rename');
  /// <summary>Headings of the groups.</summary>
  GROUP_TITLES: array[TPreviewGroup] of string = ('fields in forms', 'controls', 'grid columns', 'lookups', 'events', 'code', 'SQL texts',
    'ORM units', 'data services', 'database objects', 'field repository', 'rows in the way');
  /// <summary>Names of the groups in the JSON.</summary>
  GROUP_NAMES: array[TPreviewGroup] of string = ('fields', 'controls', 'grid_columns', 'lookups', 'events', 'code', 'sql', 'orm', 'data_services',
    'database', 'repository', 'rows');
  /// <summary>The verdicts in words.</summary>
  VERDICT_TEXTS: array[TPreviewVerdict] of string = ('breaking', 'check', 'not clear', 'harmless', 'not touched');
  /// <summary>Names of the verdicts in the JSON.</summary>
  VERDICT_NAMES: array[TPreviewVerdict] of string = ('breaking', 'check', 'not_clear', 'harmless', 'not_touched');

/// <summary>What a change does to a place.</summary>
/// <param name="pChange">The change.</param>
/// <param name="pPlace">The place; Verdict and Why are not read.</param>
/// <param name="pWhy">Receives the reason.</param>
/// <returns>pvUnclear for a place that is not sure, unless the change cannot be seen there anyway.</returns>
function JudgePlace(const pChange: TFieldChange; const pPlace: TPreviewPlace; out pWhy: string): TPreviewVerdict;

implementation

uses
  System.SysUtils, System.Math, System.Generics.Collections, System.Generics.Defaults;

type
  { One cell of the rules: what happens, and why. }
  TRuling = record
    Verdict: TPreviewVerdict;
    Why: string;
  end;

const
  WRITE_ROLES = [prControl, prColumn, prWritesByName, prWritesByField, prSaves, prSqlWrites];
  { places whose verdict is a measured fact, whatever the change is }
  FACT_ROLES = [prDbPlan, prDbRefusal, prRowsBreak, prRowsNone, prRowsNotTested];
  STEP_REASONS: array[TTypeStep] of string = ('', '', '', 'the new type holds less than the old one', 'the new type is another kind of value');

function Ruling(pVerdict: TPreviewVerdict; const pWhy: string = ''): TRuling;
begin
  Result.Verdict:= pVerdict;
  Result.Why:= pWhy;
end;

function TFieldChange.Shown: string;
begin
  case Kind of
    fcNotNull: Result:= 'NOT NULL added';
    fcNullable: Result:= 'NOT NULL removed';
    fcCheck: Result:= 'CHECK added: ' + NewValue;
    fcNoCheck: Result:= 'CHECK removed' + (if OldValue = '' then '' else ': ' + OldValue);
  else
    Result:= Format('%s %s -> %s', [CHANGE_WORDS[Kind], if OldValue = '' then '(none)' else OldValue, NewValue]);
  end;
end;

function TFieldChange.IsBreaking(out pWhy: string): Boolean;
begin
  case Kind of
    fcRename: pWhy:= 'everything that names the field by its old name fails';
    fcNotNull: pWhy:= 'a row without a value is refused from then on';
    fcNoCheck: pWhy:= 'values the rule kept out can get in';
    fcType:
      begin
        pWhy:= STEP_REASONS[TypeStep];
        if (pWhy = '') and NewDelphiType then pWhy:= 'Delphi code needs another type for the new values';
      end;
  else
    pWhy:= '';
  end;
  Result:= pWhy <> '';
end;

function TFieldChange.IsLook: Boolean;
begin
  Result:= Kind in [fcCaption, fcWidth, fcFormat];
end;

function TFieldChange.CanMeetRows: Boolean;
begin
  Result:= (Kind in [fcNotNull, fcCheck]) or ((Kind = fcType) and (TypeStep in [tsNarrower, tsOther]));
end;

class function TPreviewPlace.Make(pGroup: TPreviewGroup; pRole: TPreviewRole; const pName, pDetail, pFile: string; pLine: Integer): TPreviewPlace;
begin
  Result:= Default(TPreviewPlace);
  Result.Group:= pGroup;
  Result.Role:= pRole;
  Result.Sure:= True;
  Result.Name:= pName;
  Result.Detail:= pDetail;
  Result.FileName:= pFile;
  Result.Line:= pLine;
  Result.Verdict:= pvUnclear;
end;

{ ---- the rules, one function per change ---- }

{ A caption, a width, a format: only what shows the field. The forms hold their own copy; repo write-dfm and write-grid bring it. }
function JudgeLook(const pChange: TFieldChange; const pPlace: TPreviewPlace): TRuling;
const
  WRITERS: array[Boolean] of string = ('repo write-dfm', 'repo write-grid');
begin
  Result:= Ruling(pvUntouched);
  case pPlace.Role of
    prFieldObject, prControl, prColumn, prRepoLook:
      if not pPlace.HasOwn then
      begin
        if pPlace.Role <> prControl then Result:= Ruling(pvHarmless, Format('has no %s of its own', [CHANGE_WORDS[pChange.Kind]]));
      end
      else if SameStr(pPlace.OwnValue, pChange.NewValue) then
        Result:= Ruling(pvHarmless, 'has the new ' + CHANGE_WORDS[pChange.Kind] + ' already')
      else if pPlace.Role = prRepoLook then
        Result:= Ruling(pvCheck, Format('keeps its own %s: %s', [CHANGE_WORDS[pChange.Kind], pPlace.OwnValue]))
      else
        Result:= Ruling(pvCheck, Format('shows its own %s until %s brings the new one: %s', [CHANGE_WORDS[pChange.Kind],
          WRITERS[pPlace.Role = prColumn], pPlace.OwnValue]));
    prTextEvent:
      if pChange.Kind = fcFormat then Result:= Ruling(pvCheck, 'this event makes the text itself: the format may have no effect');
  end;
end;

function JudgeRename(const pPlace: TPreviewPlace): TRuling;
begin
  case pPlace.Role of
    prReadsByField, prWritesByField: Result:= Ruling(pvHarmless, 'goes through the component, not through the name of the field');
    prSaves: Result:= Ruling(pvHarmless, 'saves the row and does not name the field');
    prTextEvent, prEvent: Result:= Ruling(pvCheck, 'its code may hold the old name');
    prSqlAll: Result:= Ruling(pvCheck, 'takes every column: the field comes back under its new name');
    prOrmProperty: Result:= Ruling(pvBreaking, 'the property has the old name: repo update-orm writes the unit anew');
    prOrmUse: Result:= Ruling(pvBreaking, 'uses the property with the old name');
    prService: Result:= Ruling(pvCheck, 'has to be generated anew');
    prDbKey: Result:= Ruling(pvBreaking, 'Firebird gives no new name to a column of a key');
    prDbIndex: Result:= Ruling(pvHarmless, 'the index takes the new name');
    prDbUse: Result:= Ruling(pvBreaking, 'names the field: Firebird refuses the new name while it is there');
    prRepoName, prRepoLook: Result:= Ruling(pvCheck, 'is stored under the old name');
    prSqlInsertWithout: Result:= Ruling(pvUntouched);
  else
    Result:= Ruling(pvBreaking, 'names the field by its old name');
  end;
end;

{ The new type holds everything the old one did. }
function JudgeWider(const pChange: TFieldChange; const pPlace: TPreviewPlace): TRuling;
begin
  if pChange.NewDelphiType then
  begin
    if pPlace.Role = prFieldObject then Exit(Ruling(pvBreaking, 'its field class does not fit the new type: the dataset does not open'));
    if pPlace.Role = prOrmProperty then Exit(Ruling(pvBreaking, 'the property gets another type: repo update-orm writes the unit anew'));
    if pPlace.Role in [prReadsByName, prWritesByName, prReadsByField, prWritesByField, prOrmUse] then
      Exit(Ruling(pvCheck, 'handles the value with the old Delphi type: a larger one does not fit in there'));
  end;
  case pPlace.Role of
    prFieldObject: Result:= Ruling(pvCheck, 'keeps the old size: a longer value is cut or refused there until repo write-dfm brings the new one');
    prDbUse: Result:= Ruling(pvCheck, 'is not compiled anew by Firebird: a variable or an expression keeps the old size');
    prDbKey: Result:= Ruling(pvBreaking, 'Firebird gives no other type to a column of a key');
    prDbIndex: Result:= Ruling(pvCheck, 'a wider column makes its key longer');
    prOrmProperty: Result:= Ruling(pvHarmless, 'the type of the property stays');
    prSqlInsertWithout: Result:= Ruling(pvUntouched);
  else
    Result:= Ruling(pvHarmless, 'the new type holds every value of the old one');
  end;
end;

function JudgeNarrower(const pPlace: TPreviewPlace): TRuling;
begin
  if pPlace.Role in WRITE_ROLES then
    Exit(Ruling(if pPlace.Role in [prControl, prColumn, prSaves] then pvCheck else pvBreaking, 'a value that fitted before may not fit any more'));
  case pPlace.Role of
    prFieldObject: Result:= Ruling(pvBreaking, 'keeps the old size and lets values in that the database refuses');
    prDbUse, prDbKey, prDbIndex: Result:= Ruling(pvBreaking, 'depends on the field: Firebird refuses the change while it is there');
    prTextEvent, prEvent: Result:= Ruling(pvCheck, 'may count on the old size');
    prOrmProperty, prService: Result:= Ruling(pvCheck, 'its checks of the size have to be generated anew');
    prOrmUse: Result:= Ruling(pvCheck, 'may write a value that does not fit any more');
    prSqlInsertWithout: Result:= Ruling(pvUntouched);
  else
    Result:= Ruling(pvHarmless, 'reads only: every value of the new type was possible before');
  end;
end;

function JudgeOtherType(const pPlace: TPreviewPlace): TRuling;
begin
  case pPlace.Role of
    prFieldObject: Result:= Ruling(pvBreaking, 'its field class does not fit the new type: the dataset does not open');
    prOrmProperty: Result:= Ruling(pvBreaking, 'the property gets another type: repo update-orm writes the unit anew');
    prReadsByField, prWritesByField, prReadsByName, prWritesByName, prOrmUse: Result:= Ruling(pvBreaking, 'handles a value of the old type');
    prDbUse, prDbKey, prDbIndex: Result:= Ruling(pvBreaking, 'depends on the field: Firebird refuses the change while it is there');
    prSqlInsertWithout: Result:= Ruling(pvUntouched);
  else
    Result:= Ruling(pvCheck, 'was made for a value of the old type');
  end;
end;

function JudgeType(const pChange: TFieldChange; const pPlace: TPreviewPlace): TRuling;
begin
  case pChange.TypeStep of
    tsWider: Result:= JudgeWider(pChange, pPlace);
    tsNarrower: Result:= JudgeNarrower(pPlace);
    tsOther: Result:= JudgeOtherType(pPlace);
  else
    Result:= Ruling(pvHarmless, 'the type stays the same');
  end;
end;

function JudgeNotNull(const pChange: TFieldChange; const pPlace: TPreviewPlace): TRuling;
begin
  if pPlace.Role in WRITE_ROLES then Exit(Ruling(pvCheck, 'has to give a value every time'));
  case pPlace.Role of
    prSqlInsertWithout: Result:= if pChange.HasDefault then Ruling(pvHarmless, 'adds a row without this field: its default fills it')
      else Ruling(pvBreaking, 'adds a row without this field, and the field has no default');
    prFieldObject: Result:= Ruling(pvCheck, 'Required is as before: the user hears of an empty value only when the row is saved');
    prTextEvent, prEvent, prDbUse: Result:= Ruling(pvCheck, 'may leave the field empty or set it to NULL');
    prOrmProperty, prService: Result:= Ruling(pvCheck, 'has to be generated anew: the property can be empty today');
    prOrmUse: Result:= Ruling(pvCheck, 'may leave the property empty');
  else
    Result:= Ruling(pvHarmless, 'reads only: no value is new to it');
  end;
end;

function JudgeNullable(const pPlace: TPreviewPlace): TRuling;
begin
  case pPlace.Role of
    prReadsByName, prReadsByField, prSqlReads, prSqlAll, prTextEvent, prEvent, prOrmUse, prDbUse, prLookup:
      Result:= Ruling(pvCheck, 'can meet NULL from now on');
    prOrmProperty, prService: Result:= Ruling(pvCheck, 'has to be generated anew: the property must be able to be empty');
    prDbKey: Result:= Ruling(pvCheck, 'a primary key needs NOT NULL, another key takes NULL');
    prSqlInsertWithout: Result:= Ruling(pvHarmless, 'adds a row without this field: that is allowed now');
  else
    Result:= Ruling(pvHarmless, 'gives a value, as before');
  end;
end;

function JudgeCheck(const pPlace: TPreviewPlace): TRuling;
begin
  if pPlace.Role in WRITE_ROLES + [prTextEvent, prEvent, prOrmUse, prDbUse] then
    Exit(Ruling(pvCheck, 'may give a value the new rule refuses'));
  Result:= if pPlace.Role = prSqlInsertWithout then Ruling(pvUntouched) else Ruling(pvHarmless, 'gives no value to the field');
end;

function JudgeNoCheck(const pPlace: TPreviewPlace): TRuling;
begin
  if pPlace.Role in [prReadsByName, prReadsByField, prSqlReads, prSqlAll, prTextEvent, prEvent, prOrmUse, prDbUse, prLookup] then
    Exit(Ruling(pvCheck, 'can meet a value the rule kept out'));
  Result:= if pPlace.Role = prSqlInsertWithout then Ruling(pvUntouched) else Ruling(pvHarmless, 'does not count on the rule');
end;

function JudgeFact(const pPlace: TPreviewPlace): TRuling;
begin
  case pPlace.Role of
    prDbPlan: Result:= Ruling(pvHarmless, 'Firebird can do this');
    prDbRefusal: Result:= Ruling(pvBreaking, 'Firebird refuses this, or values would be lost');
    prRowsBreak: Result:= Ruling(pvBreaking, 'the database refuses the change while they are there');
    prRowsNone: Result:= Ruling(pvHarmless, 'no row is in the way');
  else
    Result:= Ruling(pvUnclear, 'could not be tested');
  end;
end;

function JudgePlace(const pChange: TFieldChange; const pPlace: TPreviewPlace; out pWhy: string): TPreviewVerdict;
var
  Answer: TRuling;
begin
  if pPlace.Role in FACT_ROLES then
    Answer:= JudgeFact(pPlace)
  else
  begin
    case pChange.Kind of
      fcRename: Answer:= JudgeRename(pPlace);
      fcType: Answer:= JudgeType(pChange, pPlace);
      fcNotNull: Answer:= JudgeNotNull(pChange, pPlace);
      fcNullable: Answer:= JudgeNullable(pPlace);
      fcCheck: Answer:= JudgeCheck(pPlace);
      fcNoCheck: Answer:= JudgeNoCheck(pPlace);
    else
      Answer:= JudgeLook(pChange, pPlace);
    end;
    if (not pPlace.Sure) and (Answer.Verdict <> pvUntouched) then
      Answer:= Ruling(pvUnclear, 'names a field like this one; if it is this field: ' + VERDICT_TEXTS[Answer.Verdict] + ', ' + Answer.Why);
  end;
  pWhy:= Answer.Why;
  Result:= Answer.Verdict;
end;

{ ---- the answer ---- }

function TChangePreview.CountsOf(pGroup: TPreviewGroup): TPreviewCounts;
begin
  Result:= Default(TPreviewCounts);
  for var Place: TPreviewPlace in Places do
  begin
    if Place.Group = pGroup then Inc(Result[Place.Verdict]);
  end;
end;

function TChangePreview.Totals: TPreviewCounts;
begin
  Result:= Default(TPreviewCounts);
  for var Place: TPreviewPlace in Places do Inc(Result[Place.Verdict]);
end;

function TChangePreview.Overall(out pWhy: string): TPreviewVerdict;
begin
  var Counts: TPreviewCounts:= Totals;
  if Change.IsBreaking(pWhy) then Exit(pvBreaking);
  if Counts[pvBreaking] > 0 then
  begin
    pWhy:= Format('%d place(s) break', [Counts[pvBreaking]]);
    Exit(pvBreaking);
  end;
  if Counts[pvCheck] > 0 then
  begin
    pWhy:= Format('%d place(s) to look at', [Counts[pvCheck]]);
    Exit(pvCheck);
  end;
  if Counts[pvUnclear] > 0 then
  begin
    pWhy:= Format('%d place(s) that may or may not mean this field', [Counts[pvUnclear]]);
    Exit(pvUnclear);
  end;
  if NotLookedAt <> [] then
  begin
    pWhy:= 'not everything was looked at';
    Exit(pvUnclear);
  end;
  pWhy:= 'no place found that it breaks';
  Result:= pvHarmless;
end;

procedure TChangePreview.Judge;
begin
  for var I: Integer:= 0 to High(Places) do Places[I].Verdict:= JudgePlace(Change, Places[I], Places[I].Why);
  TArray.Sort<TPreviewPlace>(Places, TComparer<TPreviewPlace>.Construct(
    function(const pLeft, pRight: TPreviewPlace): Integer
    begin
      Result:= CompareValue(Ord(pLeft.Group), Ord(pRight.Group));
      if Result = 0 then Result:= CompareValue(Ord(pLeft.Verdict), Ord(pRight.Verdict));
      if Result = 0 then Result:= CompareText(pLeft.FileName, pRight.FileName);
      if Result = 0 then Result:= CompareValue(pLeft.Line, pRight.Line);
      if Result = 0 then Result:= CompareText(pLeft.Name, pRight.Name);
      if Result = 0 then Result:= CompareText(pLeft.Detail, pRight.Detail);
    end));
end;

end.
