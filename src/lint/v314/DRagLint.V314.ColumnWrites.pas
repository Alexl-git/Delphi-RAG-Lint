unit DRagLint.V314.ColumnWrites;

{ drag-lint 2.14, repository rules: every place of a unit and its form that gives a known table column a value.
  Four ways are read: a field (FieldByName, a persistent field), a parameter that a statement stores, a statement in the
  code, and a statement in the form. What column or what value it is must be stated in the source; anything else is left out
  or has a value of kind slkOther. }

interface

uses
  System.SysUtils
  , DRagLint.V151.Api
  , DRagLint.V154.SqlText
  , DRagLint.V154.SCHEMA.Support
  , DRagLint.FieldRepo.SchemaFactsEx
  , DRagLint.V314.SqlLiterals
  ;

type
  /// <summary>How the value gets to the column.</summary>
  TColumnWriteWay = (cwField, cwParam, cwInsert, cwUpdate);

  /// <summary>One column that gets a value.</summary>
  TColumnWrite = record
    /// <summary>How.</summary>
    Way: TColumnWriteWay;
    /// <summary>The column, as the repository describes it.</summary>
    Fact: TSchemaColumn;
    /// <summary>What it gets; slkOther when the source does not say it as one literal or constant.</summary>
    Value: TSqlLiteral;
    /// <summary>The field, for cwField; for cwParam only DatasetName, Accessor, Node and Sure are set.</summary>
    Field: TFieldWrite;
    /// <summary>The parameter's name, for cwParam.</summary>
    Param: string;
    /// <summary>The file and the 1-based position.</summary>
    Path: string;
    Line: Integer;
    Col: Integer;
    EndCol: Integer;
    /// <summary>The DL_EXCEPTIONS key of the dataset.</summary>
    Dataset: string;
    /// <summary>TABLE.COLUMN for a message.</summary>
    /// <returns>Upper case.</returns>
    function Name: string;
    /// <summary>False when other code may give the dataset another table or statement.</summary>
    /// <returns>True for a statement in the source: it says itself what it writes.</returns>
    /// <remarks>Costs a query of the index for a field and a parameter; ask it last.</remarks>
    function IsSure: Boolean;
  end;

/// <summary>True when the unit names a member that can store a value.</summary>
/// <param name="AFile">The .pas file.</param>
/// <returns>False: ColumnWritesOf finds nothing in it.</returns>
function MayStoreValues(const AFile: string): Boolean;

/// <summary>The values the unit's code gives to table columns.</summary>
/// <param name="ACtx">The file.</param>
/// <param name="AScan">Its datasets; must live as long as the result.</param>
/// <param name="AFacts">The repository facts; not nil.</param>
/// <returns>Only columns the repository knows.</returns>
function ColumnWritesOf(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts): TArray<TColumnWrite>;

/// <summary>The values the statements in the unit's form give to table columns.</summary>
/// <param name="ACtx">The file.</param>
/// <param name="AFacts">The repository facts; not nil.</param>
/// <returns>Only columns the repository knows; nil without a form.</returns>
function FormColumnWritesOf(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts): TArray<TColumnWrite>;

implementation

uses
  System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  STORING_MEMBERS = '\b(SQL|CommandText|ExecSQL|FieldByName|FindField|ParamByName|FindParam|As[A-Z]\w+|Value|Clear)\b';
  N_NUMBER = 'literalNumber';
  NO_VALUES: array[0..1] of string = ('null', 'unassigned');
  HEX_MARK = '$';
  MINUS = '-';

function TColumnWrite.Name: string;
begin
  Result:= Fact.Table + '.' + Fact.Column;
end;

function TColumnWrite.IsSure: Boolean;
begin
  Result:= (not Assigned(Field.Sure)) or Field.Sure();
end;

function MayStoreValues(const AFile: string): Boolean;
begin
  Result:= TRegEx.IsMatch(TEncoding.UTF8.GetString(TAstParseCache.Get(AFile).Src), STORING_MEMBERS, [roIgnoreCase]);
end;

function TextOf(const ANode: TTSNode; const ASource: TBytes): string;
begin
  Result:= '';
  if (not ANode.IsNull) and (Integer(ANode.EndByte) <= Length(ASource)) then
    Result:= TEncoding.UTF8.GetString(ASource, Integer(ANode.StartByte), Integer(ANode.EndByte - ANode.StartByte));
end;

{ 12, $0C, 1_000 or 1.5 as SQL writes it; '' for a hexadecimal number that does not fit. }
function NumberText(const ASource: string): string;
begin
  Result:= ASource.Replace('_', '');
  if not Result.StartsWith(HEX_MARK) then Exit;
  var LNumber: Int64;
  Result:= if TryStrToInt64(Result, LNumber) then LNumber.ToString else '';
end;

{ What an expression of the code stands for. }
function ValueOf(const AScan: TSqlTextScan; const AExpression: TTSNode; const ASource: TBytes): TSqlLiteral;
begin
  Result:= SqlLiteral(slkOther);
  var LNode: TTSNode:= V210Unwrap(AExpression);
  if LNode.IsNull then Exit;
  var LText: string;
  if LNode.NodeType = N_NUMBER then
  begin
    LText:= NumberText(TextOf(LNode, ASource));
    if LText <> '' then Result:= SqlLiteral(slkNumber, LText);
  end
  else if (LNode.NodeType = V210_UNARY) and TextOf(LNode, ASource).StartsWith(MINUS) then
  begin
    LText:= NumberText(TextOf(LNode, ASource).Substring(1).Trim);
    var LNumber: Double;
    if LiteralNumber(SqlLiteral(slkNumber, LText), LNumber) then Result:= SqlLiteral(slkNumber, MINUS + LText);
  end
  else if (LNode.NodeType <> V210_CALL) and MatchText(TextOf(V210Leaf(LNode), ASource), NO_VALUES) then Result:= SqlLiteral(slkNull)
  else if AScan.Eval(LNode, LText) then Result:= SqlLiteral(slkText, LText);
end;

{ The value an accessor gets: the right side of its assignment, or NULL for Clear. }
function AssignedValue(const AScan: TSqlTextScan; const AAccessor: TTSNode; const AName: string; const ASource: TBytes): TSqlLiteral;
begin
  if SameText(AName, MEMBER_CLEAR) then Exit(SqlLiteral(slkNull));
  Result:= ValueOf(AScan, AAccessor.Parent.Parent.ChildByField(V210_F_RHS), ASource);
end;

function FieldColumnWrites(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts; const ASource: TBytes): TArray<TColumnWrite>;
begin
  Result:= nil;
  for var LField: TFieldWrite in FieldWritesOf(ACtx, AScan, AFacts) do
  begin
    var LWrite: TColumnWrite:= Default(TColumnWrite);
    LWrite.Way:= cwField;
    LWrite.Fact:= LField.Fact;
    LWrite.Field:= LField;
    LWrite.Value:= AssignedValue(AScan, LField.Node, LField.Accessor, ASource);
    LWrite.Path:= ACtx.Path;
    LWrite.Line:= LField.Line;
    LWrite.Col:= LField.Col;
    LWrite.EndCol:= LField.EndCol;
    LWrite.Dataset:= LField.Dataset;
    Result:= Result + [LWrite];
  end;
end;

{ A function of its own, so that each item keeps its own dataset. }
function SureOf(const AScan: TSqlTextScan; const AData: TSqlDataset): TFunc<Boolean>;
begin
  Result:=
    function: Boolean
    begin
      Result:= AScan.OutsideReason(AData, False) = '';
    end;
end;

{ The columns that ParamByName('X') of one site stores into. }
function ParamSiteWrites(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts; const AData: TSqlDataset;
  const ASite: TSqlSite; const ASource: TBytes): TArray<TColumnWrite>;
begin
  Result:= nil;
  var LAccessor: TTSNode:= AccessorOf(ASite.Node);
  var LName: string:= LowerCase(TextOf(LAccessor, ASource));
  if LAccessor.IsNull or not (IsWritten(LAccessor) or (LName = MEMBER_CLEAR)) then Exit;
  for var LItem: TSqlWrite in SqlWritesOf(AData.Facts.Sql) do
  begin
    if (LItem.Value.Kind <> slkParam) or not SameText(LItem.Value.Text, ASite.Text) then Continue;
    var LWrite: TColumnWrite:= Default(TColumnWrite);
    if not AFacts.FindColumn(AData.Facts.TargetTable, LItem.Column, LWrite.Fact) or LWrite.Fact.Calculated then Continue;
    LWrite.Way:= cwParam;
    LWrite.Param:= ASite.Text;
    LWrite.Value:= AssignedValue(AScan, LAccessor, LName, ASource);
    LWrite.Field.DatasetName:= AData.Name;
    LWrite.Field.Accessor:= LName;
    LWrite.Field.Node:= LAccessor;
    LWrite.Field.Sure:= SureOf(AScan, AData);
    LWrite.Path:= ACtx.Path;
    LWrite.Line:= ASite.Line;
    LWrite.Col:= ASite.Col;
    LWrite.EndCol:= ASite.EndCol;
    LWrite.Dataset:= DatasetKeyOf(ACtx, AData);
    Result:= Result + [LWrite];
  end;
end;

function ParamColumnWrites(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts; const ASource: TBytes): TArray<TColumnWrite>;
begin
  Result:= nil;
  for var LData: TSqlDataset in AScan.Datasets do
  begin
    if not (LData.Facts.Verb in [svInsert, svUpdate]) or not AFacts.KnowsTable(LData.Facts.TargetTable) then Continue;
    for var LSite: TSqlSite in LData.Sites do
    begin
      if (LSite.Kind = sskParam) and LSite.Known then Result:= Result + ParamSiteWrites(ACtx, AScan, AFacts, LData, LSite, ASource);
    end;
  end;
end;

{ The columns a statement writes. }
function StatementWrites(const ASql: TStatedSql; const AFacts: ISchemaFacts): TArray<TColumnWrite>;
begin
  Result:= nil;
  if not (ASql.Facts.Verb in [svInsert, svUpdate]) or not AFacts.KnowsTable(ASql.Facts.TargetTable) then Exit;
  for var LItem: TSqlWrite in SqlWritesOf(ASql.Facts.Sql) do
  begin
    var LWrite: TColumnWrite:= Default(TColumnWrite);
    if not AFacts.FindColumn(ASql.Facts.TargetTable, LItem.Column, LWrite.Fact) or LWrite.Fact.Calculated then Continue;
    LWrite.Way:= if ASql.Facts.Verb = svInsert then cwInsert else cwUpdate;
    LWrite.Value:= LItem.Value;
    LWrite.Path:= ASql.Path;
    LWrite.Line:= ASql.Line;
    LWrite.Col:= ASql.Col;
    LWrite.EndCol:= ASql.EndCol;
    LWrite.Dataset:= ASql.Dataset;
    Result:= Result + [LWrite];
  end;
end;

function ColumnWritesOf(const ACtx: TV151FileCtx; const AScan: TSqlTextScan; const AFacts: ISchemaFacts): TArray<TColumnWrite>;
begin
  var LSource: TBytes:= TAstParseCache.Get(ACtx.Path).Src;
  Result:= FieldColumnWrites(ACtx, AScan, AFacts, LSource) + ParamColumnWrites(ACtx, AScan, AFacts, LSource);
  for var LSql: TStatedSql in StatedInUnit(ACtx, AScan) do Result:= Result + StatementWrites(LSql, AFacts);
end;

function FormColumnWritesOf(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts): TArray<TColumnWrite>;
begin
  Result:= nil;
  for var LSql: TStatedSql in StatedInForm(ACtx) do Result:= Result + StatementWrites(LSql, AFacts);
end;

end.
