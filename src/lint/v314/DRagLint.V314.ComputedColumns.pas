unit DRagLint.V314.ComputedColumns;

{ drag-lint 2.14, rule schema-computed-column-written: an INSERT, an UPDATE or a field assignment that sets a COMPUTED BY column. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  , DRagLint.FieldRepo.SchemaFactsEx
  , DRagLint.V314.ColumnWrites
  ;

const
  RULE_COMPUTED = 'schema-computed-column-written';

/// <summary>The places that give a computed column a value.</summary>
/// <param name="ACtx">The file being linted.</param>
/// <param name="AFacts">The repository facts.</param>
/// <param name="AWrites">What the unit or its form stores.</param>
/// <param name="AOut">Receives the findings.</param>
/// <remarks>A field the unit makes writable (ReadOnly := False) is left out: it is filled for display.</remarks>
procedure CheckComputedColumns(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts; const AWrites: TArray<TColumnWrite>; const AOut: TList<TLintFinding>);

implementation

uses
  System.SysUtils
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V154.SCHEMA.Support
  , DRagLint.V314.SqlLiterals
  ;

const
  MOST_CHARS = 60;
  WRITABLE = '\s*\.\s*ReadOnly\s*:=\s*False\b';
  ANY_FIELD = '\bFields\s*\[[^\]]*\]';

{ The unit makes the field writable. }
function IsMadeWritable(const ACtx: TV151FileCtx; const AWrite: TColumnWrite): Boolean;
begin
  var LText: string:= TEncoding.UTF8.GetString(TAstParseCache.Get(ACtx.Path).Src);
  var LField: string:= Format('''%s''\s*\)', [TRegEx.Escape(AWrite.Fact.Column)]);
  if AWrite.Field.Component <> '' then LField:= LField + '|\b' + TRegEx.Escape(AWrite.Field.Component);
  Result:= TRegEx.IsMatch(LText, Format('(?:%s|%s)%s', [LField, ANY_FIELD, WRITABLE]), [roIgnoreCase]);
end;

{ The expression on one line, cut when it is long. }
function ShownExpression(const AExpression: string): string;
begin
  Result:= TRegEx.Replace(AExpression.Trim, '\s+', ' ');
  if Result.Length > MOST_CHARS then Result:= Result.Substring(0, MOST_CHARS) + '...';
end;

{ The statement itself says it; a parameter of the statement is not reported a second time. }
function IsStored(const AWrite: TColumnWrite): Boolean;
begin
  Result:= (AWrite.Fact.ComputedSource <> '') and (AWrite.Way <> cwParam) and (AWrite.Value.Kind <> slkDefault) and not AWrite.Field.Memory;
end;

procedure CheckComputedColumns(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts; const AWrites: TArray<TColumnWrite>; const AOut: TList<TLintFinding>);
begin
  for var LWrite: TColumnWrite in AWrites do
  begin
    if not IsStored(LWrite) or Excepted(AFacts, RULE_COMPUTED, LWrite.Dataset, LWrite.Fact.Table, LWrite.Fact.Column) then Continue;
    if (LWrite.Way = cwField) and IsMadeWritable(ACtx, LWrite) then Continue;
    if not LWrite.IsSure then Continue;
    AOut.Add(FindingAt(RULE_COMPUTED, Format('%s is a computed column, %s (field repository): no value can be stored in it',
      [LWrite.Name, ShownExpression(LWrite.Fact.ComputedSource)]), LWrite.Path, LWrite.Line, LWrite.Col, LWrite.EndCol));
  end;
end;

end.