unit DRagLint.Report.TextsImport;

{ drag-lint 2.18, translation helper, step two (lane TRANSSTEP2): what an import of a table would do, row by row, without doing it. The verb
  prints this plan, and writes Entries only with --apply. }

interface

uses
  DRagLint.Report.Texts,
  DRagLint.Report.TextsMatch,
  DRagLint.Report.TextsStore,
  DRagLint.Report.TextsTable;

type
  /// <summary>What happens to a row.</summary>
  TImportOutcome = (
    /// <summary>The translation is new or another one than before.</summary>
    ioTaken,
    /// <summary>The same translation is kept already.</summary>
    ioUnchanged,
    /// <summary>The row has no translation.</summary>
    ioEmpty,
    /// <summary>An old or offered translation that nobody confirmed: the state still says so and the words are the same.</summary>
    ioWaiting,
    /// <summary>The empty row deletes the translation (option).</summary>
    ioCleared,
    /// <summary>Not taken; Reason says why.</summary>
    ioRefused);

  /// <summary>One row of the plan.</summary>
  TImportRow = record
    /// <summary>The row as a spreadsheet counts.</summary>
    RowNo: Integer;
    /// <summary>The key, without passwords.</summary>
    Key: string;
    /// <summary>The source text; '' when it is not known.</summary>
    Source: string;
    /// <summary>The translation; MASKED_VALUE when it holds a password.</summary>
    Translation: string;
    /// <summary>What happens to it.</summary>
    Outcome: TImportOutcome;
    /// <summary>Why it is refused.</summary>
    Reason: string;
    /// <summary>What the translator should look at.</summary>
    Warnings: TArray<string>;
  end;

  /// <summary>What was asked for.</summary>
  TImportOptions = record
    /// <summary>An empty translation deletes the kept one.</summary>
    ClearEmpty: Boolean;
    /// <summary>Delete the translations whose text is gone.</summary>
    RemoveGone: Boolean;
  end;

  /// <summary>The plan.</summary>
  TImportPlan = record
    /// <summary>One for each row of the table.</summary>
    Rows: TArray<TImportRow>;
    /// <summary>All translations after the import, sorted by key.</summary>
    Entries: TArray<TTranslation>;
    /// <summary>Translations that follow a renamed text to its new key.</summary>
    Moved: Integer;
    /// <summary>Translations that are deleted because their text is gone.</summary>
    Removed: Integer;
    /// <summary>How many rows have this outcome.</summary>
    /// <param name="pOutcome">The outcome.</param>
    /// <returns>The number.</returns>
    function Count(pOutcome: TImportOutcome): Integer;
  end;

/// <summary>Plans the import.</summary>
/// <param name="pTexts">The texts of today.</param>
/// <param name="pKnown">The kept translations.</param>
/// <param name="pMatches">Both compared.</param>
/// <param name="pTable">The table.</param>
/// <param name="pOptions">What was asked for.</param>
/// <returns>The plan.</returns>
/// <exception cref="ETextTable">Fewer than half of the keys are known: the table belongs to another project.</exception>
/// <remarks>Pure.</remarks>
function PlanImport(const pTexts: TArray<TUserText>; const pKnown: TArray<TTranslation>; const pMatches: TTextMatches; const pTable: TTextTable;
  const pOptions: TImportOptions): TImportPlan;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.StrUtils,
  System.SysUtils,
  DRagLint.Parser.SecretMask,
  DRagLint.Report.TextsRules,
  DRagLint.Report.TextsSecret;

const
  NONE = -1;
  { of 2 rows 1 must be known }
  LEAST_KNOWN_OF = 2;
  CAPTION_PROPS: array[0..3] of string = ('Caption', 'Title.Caption', 'Header.Caption', 'Text.Caption');

type
  { Plans one import. }
  TImportPlanner = class
  strict private
    FTexts: TArray<TUserText>;
    FKnown: TArray<TTranslation>;
    FMatches: TTextMatches;
    FTable: TTextTable;
    FOptions: TImportOptions;
    FPlan: TImportPlan;
    FEntries: TDictionary<string, TTranslation>; { the translations after the import, by key }
    FTextByKey: TDictionary<string, Integer>;
    FTextByHash: TDictionary<string, Integer>;   { NONE = several texts have these words }
    FTwice: TDictionary<string, Integer>;        { keys with several translations, and their first row }
    FTextByOldKey: TDictionary<string, Integer>; { texts renamed after the table was written, by the key they have there }
    FSecrets: TTextSecrets;
    procedure ReadLists;
    procedure ReadRenamed;
    procedure CheckProject;
    procedure FollowMoved;
    procedure RemoveGone;
    function TextOf(const pRow: TTableRow): Integer;
    class function OldSource(const pRow: TTableRow; const pToday: TUserText; out pSource: string): Boolean;
    function IsWaiting(const pRow: TTableRow; pText: Integer): Boolean;
    class procedure Refuse(var pOut: TImportRow; const pReason: string);
    procedure Judge(const pRow: TTableRow; const pToday: TUserText; var pOut: TImportRow);
    procedure Take(const pRow: TTableRow; const pToday: TUserText; var pOut: TImportRow);
    procedure PlanGiven(const pRow: TTableRow; var pOut: TImportRow);
    procedure PlanEmpty(const pRow: TTableRow; var pOut: TImportRow);
    procedure RefuseTwice;
  public
    constructor Create(const pTexts: TArray<TUserText>; const pKnown: TArray<TTranslation>; const pMatches: TTextMatches; const pTable: TTextTable;
      const pOptions: TImportOptions);
    destructor Destroy; override;
    function Run: TImportPlan;
  end;

function TImportPlan.Count(pOutcome: TImportOutcome): Integer;
begin
  Result:= 0;
  for var Row in Rows do
    if Row.Outcome = pOutcome then
      Inc(Result);
end;

{ ---------- TImportPlanner ---------- }

constructor TImportPlanner.Create(const pTexts: TArray<TUserText>; const pKnown: TArray<TTranslation>; const pMatches: TTextMatches;
  const pTable: TTextTable; const pOptions: TImportOptions);
begin
  inherited Create;
  FTexts:= pTexts;
  FKnown:= pKnown;
  FMatches:= pMatches;
  FTable:= pTable;
  FOptions:= pOptions;
  FPlan:= Default(TImportPlan);
  FEntries:= TDictionary<string, TTranslation>.Create;
  FTextByKey:= TDictionary<string, Integer>.Create;
  FTextByHash:= TDictionary<string, Integer>.Create;
  FTwice:= TDictionary<string, Integer>.Create;
  FTextByOldKey:= TDictionary<string, Integer>.Create;
  FSecrets:= TTextSecrets.Create;
end;

destructor TImportPlanner.Destroy;
begin
  FSecrets.Free;
  FTextByOldKey.Free;
  FTwice.Free;
  FTextByHash.Free;
  FTextByKey.Free;
  FEntries.Free;
  inherited;
end;

procedure TImportPlanner.ReadLists;
begin
  for var I:= 0 to High(FTexts) do
  begin
    FTextByKey.AddOrSetValue(LowerCase(FTexts[I].Key), I);
    var Hash:= TextHash(FTexts[I].Text);
    if not FTextByHash.TryAdd(Hash, I) then
      FTextByHash[Hash]:= NONE;
  end;
  for var One in FKnown do
    FEntries.AddOrSetValue(LowerCase(One.Key), One);
end;

{ The rows against the texts of today, as the kept translations before. A text that has a translation of its own is not given away. }
procedure TImportPlanner.ReadRenamed;
begin
  var Rows: TArray<TTranslation>:= nil;
  for var Row in FTable.Rows do
    if TextHash(Row.Text) = Row.TextHash then
    begin
      var One:= Default(TTranslation);
      One.Key:= Row.Key;
      One.Source:= Row.Text;
      Rows:= Rows + [One];
    end;
  var Scope:= Default(TTextScope);
  Scope.HasRepo:= True;
  var Found:= MatchTexts(FTexts, Rows, Scope);
  for var I:= 0 to High(FTexts) do
    if (Found.Texts[I].State = tsMoved) and not (FMatches.Texts[I].State in [tsValid, tsOutdated]) then
      FTextByOldKey.AddOrSetValue(LowerCase(Rows[Found.Texts[I].Known].Key), I);
end;

{ A renamed unit changes many keys, but not the words. }
procedure TImportPlanner.CheckProject;
begin
  var Known:= 0;
  for var Row in FTable.Rows do
    if FTextByKey.ContainsKey(LowerCase(Row.Key)) or FTextByOldKey.ContainsKey(LowerCase(Row.Key)) or FTextByHash.ContainsKey(Row.TextHash) or FEntries.ContainsKey(LowerCase(Row.Key)) then
      Inc(Known);
  if Known * LEAST_KNOWN_OF < Length(FTable.Rows) then
    raise ETextTable.CreateFmt('only %d of %d rows belong to a text of this program. Is this the table of another project?', [Known, Length(FTable.Rows)]);
end;

procedure TImportPlanner.FollowMoved;
begin
  for var I:= 0 to High(FTexts) do
    if FMatches.Texts[I].State = tsMoved then
    begin
      var One:= FKnown[FMatches.Texts[I].Known];
      FEntries.Remove(LowerCase(One.Key));
      One.Key:= FTexts[I].Key;
      One.Place:= FTexts[I].Place;
      FEntries.AddOrSetValue(LowerCase(One.Key), One);
      Inc(FPlan.Moved);
    end;
end;

procedure TImportPlanner.RemoveGone;
begin
  if FOptions.RemoveGone then
    for var I in FMatches.Gone do
    begin
      FEntries.Remove(LowerCase(FKnown[I].Key));
      Inc(FPlan.Removed);
    end;
end;

{ The text of today a row belongs to: by its key, else by the key it had before a rename, else by its words when only one text has them. }
function TImportPlanner.TextOf(const pRow: TTableRow): Integer;
begin
  if not FTextByKey.TryGetValue(LowerCase(pRow.Key), Result) and not FTextByOldKey.TryGetValue(LowerCase(pRow.Key), Result) and not FTextByHash.TryGetValue(pRow.TextHash, Result) then
    Result:= NONE;
end;

{ The words the translator saw. The cell can have been changed by the spreadsheet, so its hash must fit. }
class function TImportPlanner.OldSource(const pRow: TTableRow; const pToday: TUserText; out pSource: string): Boolean;
begin
  pSource:= if TextHash(pToday.Text) = pRow.TextHash then pToday.Text else pRow.Text;
  Result:= TextHash(pSource) = pRow.TextHash;
end;

{ export-texts put an old or offered translation into the row, and it came back as it was. }
function TImportPlanner.IsWaiting(const pRow: TTableRow; pText: Integer): Boolean;
begin
  var Known:= FMatches.Texts[pText].Known;
  Result:= MatchText(pRow.State, [TRANSLATION_STATES[tsOutdated], TRANSLATION_STATES[tsOffered]]) and (Known >= 0) and
    (TextHash(FKnown[Known].Text) = TextHash(pRow.Translation));
end;

class procedure TImportPlanner.Refuse(var pOut: TImportRow; const pReason: string);
begin
  pOut.Outcome:= ioRefused;
  pOut.Reason:= pReason;
end;

procedure TImportPlanner.Judge(const pRow: TTableRow; const pToday: TUserText; var pOut: TImportRow);
begin
  var Text:= Default(TTranslationToJudge);
  Text.Source:= pOut.Source;
  Text.Translation:= pRow.Translation;
  Text.IsCaption:= (pToday.Kind = tkForm) and (MatchText(pToday.Prop, CAPTION_PROPS) or EndsText('.Caption', pToday.Prop));
  Text.CanLoseLetters:= not FTable.HasMark;
  Text.MaxLength:= pToday.MaxLength;
  var Verdict:= JudgeTranslation(Text);
  pOut.Warnings:= Verdict.Warnings;
  if pToday.NoText <> '' then
    pOut.Warnings:= pOut.Warnings + ['probably no text for the user: ' + pToday.NoText];
  if TextHash(pToday.Text) <> pRow.TextHash then
    pOut.Warnings:= pOut.Warnings + ['the text was changed after this table was written: the translation is out of date'];
  if Verdict.Refusal <> '' then
    Refuse(pOut, Verdict.Refusal);
end;

procedure TImportPlanner.Take(const pRow: TTableRow; const pToday: TUserText; var pOut: TImportRow);
begin
  var One: TTranslation;
  if not FEntries.TryGetValue(LowerCase(pToday.Key), One) then
    One:= Default(TTranslation);
  var IsSame:= (One.Text <> '') and (TextHash(One.Text) = TextHash(pRow.Translation)) and (TextHash(One.Source) = pRow.TextHash) and not One.IsUnsure;
  pOut.Outcome:= if IsSame then ioUnchanged else ioTaken;
  if IsSame then
    Exit;
  One.Key:= pToday.Key;
  One.Place:= pToday.Place;
  One.Source:= pOut.Source;
  One.Text:= pRow.Translation;
  One.IsUnsure:= False;
  FEntries.AddOrSetValue(LowerCase(One.Key), One);
end;

procedure TImportPlanner.PlanGiven(const pRow: TTableRow; var pOut: TImportRow);
var
  Kept: TTranslation;
begin
  var At:= TextOf(pRow);
  pOut.Source:= if At = NONE then FSecrets.Clean(pRow.Text) else FTexts[At].Text;
  if FSecrets.IsSecretTranslation(if At = NONE then '' else FTexts[At].Text, pRow.Translation) then
  begin
    pOut.Translation:= MASKED_VALUE;
    Refuse(pOut, 'it looks like a password: if it is none, write it in other words');
    Exit;
  end;
  if At = NONE then
  begin
    var IsKept:= FEntries.TryGetValue(LowerCase(pRow.Key), Kept) and (TextHash(Kept.Text) = TextHash(pRow.Translation));
    if IsKept then
      pOut.Outcome:= ioUnchanged
    else
      Refuse(pOut, 'this text is not in the program of today');
    Exit;
  end;
  var Today:= FTexts[At];
  if Today.Text = MASKED_VALUE then
    Refuse(pOut, 'the text is a password or connection and is not translated')
  else if not OldSource(pRow, Today, pOut.Source) then
  begin
    pOut.Source:= Today.Text;
    Refuse(pOut, 'the text was changed after this table was written, and its old words cannot be read: export the table again');
  end
  else if IsWaiting(pRow, At) then
    pOut.Outcome:= ioWaiting
  else
  begin
    Judge(pRow, Today, pOut);
    if pOut.Outcome <> ioRefused then
      Take(pRow, Today, pOut);
  end;
end;

procedure TImportPlanner.PlanEmpty(const pRow: TTableRow; var pOut: TImportRow);
begin
  pOut.Outcome:= ioEmpty;
  if FOptions.ClearEmpty and FEntries.ContainsKey(LowerCase(pRow.Key)) then
  begin
    FEntries.Remove(LowerCase(pRow.Key));
    pOut.Outcome:= ioCleared;
  end;
end;

{ Two rows of one key with different words: nobody knows which one is meant. }
procedure TImportPlanner.RefuseTwice;
begin
  var First:= TDictionary<string, Integer>.Create;
  try
    for var I:= 0 to High(FTable.Rows) do
    begin
      var Row:= FTable.Rows[I];
      if (Row.Translation = '') or First.TryAdd(LowerCase(Row.Key), I) then
        Continue;
      var Before:= First[LowerCase(Row.Key)];
      if TextHash(FTable.Rows[Before].Translation) = TextHash(Row.Translation) then
        Continue;
      FTwice.AddOrSetValue(LowerCase(Row.Key), FTable.Rows[Before].RowNo);
    end;
  finally
    First.Free;
  end;
end;

function TImportPlanner.Run: TImportPlan;
begin
  ReadLists;
  ReadRenamed;
  CheckProject;
  FollowMoved;
  RemoveGone;
  RefuseTwice;
  SetLength(FPlan.Rows, Length(FTable.Rows));
  for var I:= 0 to High(FTable.Rows) do
  begin
    var Row:= FTable.Rows[I];
    var Planned:= Default(TImportRow);
    Planned.RowNo:= Row.RowNo;
    Planned.Key:= FSecrets.Clean(Row.Key);
    Planned.Translation:= Row.Translation;
    if Row.Translation = '' then
      PlanEmpty(Row, Planned)
    else if FTwice.ContainsKey(LowerCase(Row.Key)) then
    begin
      if FSecrets.IsSecret(Row.Translation, True) then
        Planned.Translation:= MASKED_VALUE;
      Refuse(Planned, Format('this key has several rows with different translations, the first is row %d', [FTwice[LowerCase(Row.Key)]]));
    end
    else
      PlanGiven(Row, Planned);
    FPlan.Rows[I]:= Planned;
  end;
  FPlan.Entries:= FEntries.Values.ToArray;
  TArray.Sort<TTranslation>(FPlan.Entries, TComparer<TTranslation>.Construct(
    function(const pOne, pOther: TTranslation): Integer
    begin
      Result:= CompareStr(LowerCase(pOne.Key), LowerCase(pOther.Key));
    end));
  Result:= FPlan;
end;

function PlanImport(const pTexts: TArray<TUserText>; const pKnown: TArray<TTranslation>; const pMatches: TTextMatches; const pTable: TTextTable;
  const pOptions: TImportOptions): TImportPlan;
begin
  var Planner:= TImportPlanner.Create(pTexts, pKnown, pMatches, pTable, pOptions);
  try
    Result:= Planner.Run;
  finally
    Planner.Free;
  end;
end;

end.
