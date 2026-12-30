unit DRagLint.V314.OrmDrift;

{ drag-lint 2.14, repository rule repo-orm-unit-drift: a generated unit i<T>.PAS or u<T>.PAS does not have the properties the field
  repository generates today. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>A generated unit that is out of date.</summary>
  RULE_ORM_DRIFT = 'repo-orm-unit-drift';

/// <summary>Compares a generated unit with the repository.</summary>
/// <param name="ACtx">The unit.</param>
/// <returns>One finding that names every difference; nil for a unit without generated regions, for one whose table the repository does not
/// have, and without a repository.</returns>
/// <remarks>Compared are names and types of the properties, not the text: a unit written by an older version of the generator is not out of date
/// for that.</remarks>
function CheckOrmUnit(const ACtx: TV151FileCtx): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx
  , FireDAC.Comp.Client
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.FieldRepo.OrmReadBack
  , DRagLint.FieldRepo.Schema
  , DRagLint.FieldRepo.SchemaFactsEx
  , DRagLint.Lint.SchemaRules
  , DRagLint.V154.SCHEMA.Support
  ;

const
  { the numbered region with the properties }
  GENERATED_MARK = '\{\$REGION\s+''(?:DB-RADa?|DLFR)\s+2\b';
  TYPE_HEAD = '^[ \t]*(?:\[[^\]\r\n]*\][ \t]*)?[TI]mc\w+\s*=\s*(?:class|interface)\b(?!\s*;)';
  UNIT_NAME = '^[iu]\w+\.pas$';
  MOST_NAMES = 8;
  KIND_TEXTS: array[TFrOrmDriftKind] of string = ('missing: ', 'of another type: ', 'without a column: ');
  MESSAGE_TEXT = '%s does not match table %s of the field repository -- %s; repo update-orm brings it up to date';

function ShownDrift(const ADrift: TFrOrmDrift): string;
begin
  Result:= if ADrift.Kind = odType then Format('%s (%s, now %s)', [ADrift.Name, ADrift.Declared, ADrift.Generated]) else ADrift.Name;
end;

{ missing: A, B; of another type: C (Integer, now Int64) }
function DriftText(const ADrifts: TArray<TFrOrmDrift>): string;
begin
  var LParts: TArray<string>:= nil;
  for var LKind: TFrOrmDriftKind:= Low(TFrOrmDriftKind) to High(TFrOrmDriftKind) do
  begin
    var LNames: TArray<string>:= nil;
    var LCount: Integer:= 0;
    for var LDrift: TFrOrmDrift in ADrifts do
    begin
      if LDrift.Kind <> LKind then Continue;
      Inc(LCount);
      if LCount <= MOST_NAMES then LNames:= LNames + [ShownDrift(LDrift)];
    end;
    if LCount > MOST_NAMES then LNames:= LNames + [Format('%d more', [LCount - MOST_NAMES])];
    if LCount > 0 then LParts:= LParts + [KIND_TEXTS[LKind] + string.Join(', ', LNames)];
  end;
  Result:= string.Join('; ', LParts);
end;

{ The first property that differs, else the declaration of the type. }
function LineOf(const ADrifts: TArray<TFrOrmDrift>; const AText: string): Integer;
begin
  for var LDrift: TFrOrmDrift in ADrifts do
  begin
    if LDrift.Line > 0 then Exit(LDrift.Line);
  end;
  Result:= 1;
  var LMatch: TMatch:= TRegEx.Match(AText, TYPE_HEAD, [roIgnoreCase, roMultiLine]);
  if not LMatch.Success then Exit;
  for var I: Integer:= 1 to LMatch.Index - 1 do
  begin
    if AText[I] = #10 then Inc(Result);
  end;
end;

function CheckOrmUnit(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LName: string:= ExtractFileName(ACtx.Path);
  if not TRegEx.IsMatch(LName, UNIT_NAME, [roIgnoreCase]) then Exit;
  var LText: string:= TEncoding.UTF8.GetString(TAstParseCache.Get(ACtx.Path).Src);
  if not TRegEx.IsMatch(LText, GENERATED_MARK, [roIgnoreCase]) then Exit;
  var LFacts: ISchemaFacts:= FactsOf(ACtx);
  if LFacts = nil then Exit;
  var LNote: string;
  var LRepo: TFDConnection:= OpenSchemaRepository(SchemaRepositoryOf(ACtx.Store), LNote);
  if LRepo = nil then Exit;
  try
    try
      var LTable: string;
      var LDrifts: TArray<TFrOrmDrift>:= OrmUnitDrift(LRepo, ACtx.Path, LTable);
      if (Length(LDrifts) = 0) or (not LFacts.KnowsTable(LTable)) or Excepted(LFacts, RULE_ORM_DRIFT, '', LTable, '') then Exit;
      Result:= [FindingAt(RULE_ORM_DRIFT, Format(MESSAGE_TEXT, [LName, LTable, DriftText(LDrifts)]), ACtx.Path, LineOf(LDrifts, LText), 1, 1)];
    except
      on ERepoError do Result:= nil;  // too old for the generator: nothing is known
    end;
  finally
    LRepo.Free;
  end;
end;

end.