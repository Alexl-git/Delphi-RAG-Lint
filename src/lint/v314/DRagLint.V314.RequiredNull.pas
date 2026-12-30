unit DRagLint.V314.RequiredNull;

{ drag-lint 2.14, rule schema-required-set-null: NULL given to a NOT NULL column by Clear, by := Null or by a statement.
  Clear alone is no fault: the user or later code may fill the field. A field counts only when the same routine posts the
  dataset afterwards and touches the field no more; a parameter only when the routine then runs the statement. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  , DRagLint.FieldRepo.SchemaFactsEx
  , DRagLint.V314.ColumnWrites
  ;

const
  RULE_REQUIRED_NULL = 'schema-required-set-null';

/// <summary>The places that store NULL in a required column.</summary>
/// <param name="ACtx">The file being linted.</param>
/// <param name="AFacts">The repository facts.</param>
/// <param name="AWrites">What the unit or its form stores.</param>
/// <param name="AOut">Receives the findings.</param>
/// <remarks>Silent for a column that a trigger, a sequence or a generator fills, and for a field also when the column has a default.</remarks>
procedure CheckRequiredNulls(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts; const AWrites: TArray<TColumnWrite>; const AOut: TList<TLintFinding>);

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V154.SCHEMA.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V314.SqlLiterals
  ;

const
  { a member of the dataset, or a bare name inside a with block }
  STORES_ROW = '(?:\b%s\s*\.\s*|(?<![\w.]))(?:Post|ExecSQL|Execute|ExecProc)\b';
  HANDED_ON = '\b%s\s*[,)]';
  BEFORE_POST = 'BeforePost';

function PartOf(const ASource: TBytes; AFrom, ATo: Cardinal): string;
begin
  Result:= if (ATo > AFrom) and (Integer(ATo) <= Length(ASource)) then TEncoding.UTF8.GetString(ASource, Integer(AFrom), Integer(ATo - AFrom)) else '';
end;

{ The dataset as the code names it. }
function DatasetOf(const AWrite: TColumnWrite): string;
begin
  Result:= AWrite.Field.DatasetName;
  if Result = '' then Result:= AWrite.Dataset;
  Result:= Result.Substring(Result.LastIndexOf('.') + 1);
end;

{ The field or parameter as the code names it. }
function NamePattern(const AWrite: TColumnWrite): string;
begin
  Result:= '''' + TRegEx.Escape(if AWrite.Way = cwParam then AWrite.Param else AWrite.Fact.Column) + '''';
  if AWrite.Field.Component <> '' then Result:= Format('(?:%s|\b%s\b)', [Result, TRegEx.Escape(AWrite.Field.Component)]);
end;

{ The rest of the routine stores the row and nothing in it can fill the field before. }
function StaysNull(const AWrite: TColumnWrite; const ASource: TBytes): Boolean;
begin
  var LRoutine: TTSNode:= V210Routine(AWrite.Field.Node);
  if LRoutine.IsNull then Exit(False);
  var LRest: string:= PartOf(ASource, AWrite.Field.Node.EndByte, LRoutine.EndByte);
  var LData: string:= TRegEx.Escape(DatasetOf(AWrite));
  var LStore: TMatch:= TRegEx.Match(LRest, Format(STORES_ROW, [LData]), [roIgnoreCase]);
  if not LStore.Success then Exit(False);
  var LBetween: string:= LRest.Substring(0, LStore.Index - 1);
  Result:= not TRegEx.IsMatch(LBetween, NamePattern(AWrite), [roIgnoreCase]) and not TRegEx.IsMatch(LBetween, Format(HANDED_ON, [LData]), [roIgnoreCase]);
end;

{ A BeforePost handler of the unit names the field. }
function IsFilledBeforePost(const AWrite: TColumnWrite; const AParsed: TParsedFile): Boolean;
begin
  Result:= False;
  var LRoutines: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(AParsed.Tree.RootNode, V210_ROUTINE, LRoutines);
    for var LRoutine: TTSNode in LRoutines do
    begin
      var LText: string:= PartOf(AParsed.Src, LRoutine.StartByte, LRoutine.EndByte);
      var LHeader: string:= LText.Substring(0, LText.IndexOf(';') + 1);
      if ContainsText(LHeader, BEFORE_POST) and TRegEx.IsMatch(LText, NamePattern(AWrite), [roIgnoreCase]) then Exit(True);
    end;
  finally
    LRoutines.Free;
  end;
end;

{ The database gets NULL and has nothing to put in its place. }
function IsNullStored(const AWrite: TColumnWrite; const AParsed: TParsedFile): Boolean;
begin
  if AWrite.Way in [cwInsert, cwUpdate] then Exit(True);
  if not StaysNull(AWrite, AParsed.Src) then Exit(False);
  Result:= (AWrite.Way = cwParam) or not IsFilledBeforePost(AWrite, AParsed);
end;

{ A required column that only the code can fill. }
function IsOpen(const AWrite: TColumnWrite): Boolean;
begin
  var LFact: TSchemaColumn:= AWrite.Fact;
  if (AWrite.Value.Kind <> slkNull) or not LFact.NotNull or LFact.Generated or (LFact.ComputedSource <> '') then Exit(False);
  { FireDAC leaves an empty field out of the INSERT, and then a default counts }
  Result:= (AWrite.Way <> cwField) or not (LFact.HasDefault or AWrite.Field.Memory);
end;

procedure CheckRequiredNulls(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts; const AWrites: TArray<TColumnWrite>; const AOut: TList<TLintFinding>);
begin
  for var LWrite: TColumnWrite in AWrites do
  begin
    if not IsOpen(LWrite) or Excepted(AFacts, RULE_REQUIRED_NULL, LWrite.Dataset, LWrite.Fact.Table, LWrite.Fact.Column) then Continue;
    if not IsNullStored(LWrite, TAstParseCache.Get(ACtx.Path)) or not LWrite.IsSure then Continue;
    AOut.Add(FindingAt(RULE_REQUIRED_NULL, Format('%s is NOT NULL and nothing in the database fills it (field repository), but NULL is stored in it here',
      [LWrite.Name]), LWrite.Path, LWrite.Line, LWrite.Col, LWrite.EndCol));
  end;
end;

end.