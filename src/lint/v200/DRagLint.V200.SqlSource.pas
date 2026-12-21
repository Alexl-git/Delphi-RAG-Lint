unit DRagLint.V200.SqlSource;

{ 2.0 lane RULESQL -- finds the SQL texts of one file and knows where each character of them stands in the file.
    Pascal : string literals joined with + (a constant of the unit is followed), and the texts a statement list builds
             step by step: S := '..'; S := S + '..'  and  SQL.Clear; SQL.Add('..'); SQL.Add('..').
    forms  : string and string-list properties of a text .dfm.
    .sql   : the whole file.
  A value the program computes becomes one SQL_HOLE. Read only; no index. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  ;

type
  /// <summary>One source literal (or form line) of a SQL text.</summary>
  TSqlPiece = record
    /// <summary>1-based position of its first character in the SQL text.</summary>
    Start: Integer;
    /// <summary>Number of characters it gives to the SQL text.</summary>
    Size : Integer;
    /// <summary>1-based source line.</summary>
    Line : Integer;
    /// <summary>1-based source column.</summary>
    Col  : Integer;
    /// <summary>The literal as written; '' = the text stands in the file as it is.</summary>
    Raw  : string;
  end;

  /// <summary>A SQL text put together from pieces of one source file.</summary>
  TSqlSourceText = record
    /// <summary>The text; SQL_HOLE stands for each computed part.</summary>
    Sql   : string;
    /// <summary>Its pieces in text order.</summary>
    Pieces: TArray<TSqlPiece>;
    /// <summary>The position of the right piece of every join of two literals.</summary>
    Seams : TArray<Integer>;
    /// <summary>Appends a piece; marks a seam when a literal stands directly before it.</summary>
    /// <param name="AText">The piece's text.</param>
    /// <param name="APiece">Where it stands; Start and Size are filled here.</param>
    procedure AddPiece(const AText: string; const APiece: TSqlPiece);
    /// <summary>Appends a computed part.</summary>
    procedure AddHole;
    /// <summary>Starts a new line of the text (SQL.Add).</summary>
    procedure AddLineBreak;
    /// <summary>Where a character of the text stands in the file.</summary>
    /// <param name="APos">1-based position in Sql.</param>
    /// <param name="ALine">1-based source line; 0 when the character comes from no piece.</param>
    /// <param name="ACol">1-based source column; for an escaped literal the column of the literal.</param>
    procedure Locate(APos: Integer; out ALine, ACol: Integer);
  end;

  /// <summary>One text a statement list builds: the variable or string list, the text so far and the expressions in it.</summary>
  TSqlChain = class
  public
    /// <summary>The variable or string list, in lower case.</summary>
    Key  : string;  // dl:ok public-field@94a4 -- REVIEWED 2026-12-20 RULESQL: a plain holder private to the statement-list walk
    /// <summary>The text so far.</summary>
    Text : TSqlSourceText;  // dl:ok public-field@4e85 -- REVIEWED 2026-12-20 RULESQL: a plain holder private to the statement-list walk
    /// <summary>The expressions put into it since it was last set or cleared.</summary>
    Nodes: TArray<TTSNode>;  // dl:ok public-field@9d5e -- REVIEWED 2026-12-20 RULESQL: a plain holder private to the statement-list walk
  end;

  /// <summary>What one statement does to a text: nothing known, S := X, S := S + X, L.Add(X), L.Clear.</summary>
  TSqlStepKind = (stNone, stSet, stAppend, stAddLine, stClear);

  /// <summary>One statement that builds a text.</summary>
  TSqlStep = record
    /// <summary>What it does.</summary>
    Kind : TSqlStepKind;
    /// <summary>The variable or string list, in lower case.</summary>
    Key  : string;
    /// <summary>The expressions it adds.</summary>
    Parts: TArray<TTSNode>;
  end;

  /// <summary>The SQL texts of one Pascal unit.</summary>
  /// <remarks>
  /// One use per file. The parse tree belongs to TAstParseCache.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V200.SqlRules.TV200SqlRules.CheckFile (DRagLint.V200.SqlRules.pas), DRagLint.V210.SchemaRules.TV210SchemaRules.CheckFile (DRagLint.V210.SchemaRules.pas)</para>
  /// <para>Used in units: DRagLint.V200.SqlRules, DRagLint.V210.SchemaRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPasSqlTexts = class  // dl:ok high-response@4de4 -- RULESQL: one walk over one unit; constants, consumed nodes and statement lists share its state
  strict private
    FFile    : string;
    FParsed  : TParsedFile;
    FConsts  : TDictionary<string, TTSNode>;    // value node; a null node = declared twice, not followed
    FConsumed: TDictionary<Cardinal, Boolean>;  // start bytes of the expressions a statement list has taken
    FFound   : TList<TSqlSourceText>;
    function Txt(const ANode: TTSNode): string;
    procedure CollectConsts(const ANode: TTSNode);
    function IsText(const ANode: TTSNode): Boolean;
    function IsOperandText(const ANode: TTSNode): Boolean;
    procedure Append(const ANode: TTSNode; ADepth: Integer; var AText: TSqlSourceText);
    procedure AppendName(const ANode: TTSNode; ADepth: Integer; var AText: TSqlSourceText);
    procedure Keep(const AText: TSqlSourceText; const ANodes: TArray<TTSNode>);
    procedure Visit(const ANode: TTSNode);
    procedure VisitComputed(const ANode: TTSNode);
    procedure VisitList(const AList: TTSNode);
    function AssignStep(const ANode: TTSNode): TSqlStep;
    function CallStep(const ANode: TTSNode): TSqlStep;
    procedure Flush(AChain: TSqlChain);
    procedure Apply(const AStep: TSqlStep; AChain: TSqlChain);
  public
    /// <summary>Prepares the reader.</summary>
    /// <param name="AFile">The .pas file.</param>
    constructor Create(const AFile: string);
    destructor Destroy; override;
    /// <summary>Reads every text of the unit that looks like SQL.</summary>
    /// <returns>The texts in source order; nil when the file has none or does not parse.</returns>
    function Read: TArray<TSqlSourceText>;
  end;

/// <summary>The SQL texts of a text .dfm.</summary>
/// <param name="ADfm">The form file.</param>
/// <returns>One text per string or string-list property that looks like SQL; nil for a binary form.</returns>
function ReadDfmSqlTexts(const ADfm: string): TArray<TSqlSourceText>;

/// <summary>A .sql file as one text.</summary>
/// <param name="AFile">The file.</param>
/// <returns>The text; Sql is '' when the file is too large to check.</returns>
function ReadSqlFileText(const AFile: string): TSqlSourceText;

implementation

uses
  System.SysUtils
  , System.IOUtils
  , System.StrUtils
  , DRagLint.Core.Model
  , DRagLint.Core.Encoding
  , DRagLint.Parser.DFM
  , DRagLint.V154.SqlText
  , DRagLint.V200.SqlShape  // dl:ok uses-global-census@337c -- RULESQL: the units of the SQL text rules travel together; the constant is their shared mark
  ;

const
  LF = #10;
  QUOTE = '''';
  TEXT_SUFFIX = '.text';
  MAX_CONST_DEPTH = 8;                  // a constant built from constants
  MAX_SQL_FILE_BYTES = 8 * 1024 * 1024;
  BINARY_DFM_BYTE = $FF;
  KIND_LIST = 'list';
  LIST_NODES: array[0..1] of string = ('block', 'statements');

{ ---- TSqlSourceText ---- }

procedure TSqlSourceText.AddPiece(const AText: string; const APiece: TSqlPiece);
begin
  if AText = '' then Exit;
  var Piece: TSqlPiece:= APiece;
  Piece.Start:= Length(Sql) + 1;
  Piece.Size := Length(AText);
  if (Sql <> '') and (Sql[Length(Sql)] <> SQL_HOLE) then Seams:= Seams + [Piece.Start];
  Sql   := Sql + AText;
  Pieces:= Pieces + [Piece];
end;

procedure TSqlSourceText.AddHole;
begin
  Sql:= Sql + SQL_HOLE;
end;

procedure TSqlSourceText.AddLineBreak;
begin
  if Sql <> '' then Sql:= Sql + LF;
end;

{ Where character AOffset (0-based) of a literal's text stands in the literal, 0-based; -1 = its form is not followed. }
function OffsetInLiteral(const ARaw: string; AOffset: Integer): Integer;
begin
  if not ARaw.StartsWith(QUOTE) then Exit(-1);
  Result:= 1;
  for var I: Integer:= 1 to AOffset do
  begin
    if Result >= Length(ARaw) then Exit(-1);
    if ARaw[Result + 1] = QUOTE then
    begin
      { a doubled quote is one character; a single one ends the quoted part }
      Inc(Result);
      if (Result >= Length(ARaw)) or (ARaw[Result + 1] <> QUOTE) then Exit(-1);
    end;
    Inc(Result);
  end;
end;

procedure TSqlSourceText.Locate(APos: Integer; out ALine, ACol: Integer);
begin
  ALine:= 0;
  ACol := 0;
  for var Piece: TSqlPiece in Pieces do
    if (APos >= Piece.Start) and (APos < Piece.Start + Piece.Size) then
    begin
      ALine:= Piece.Line;
      ACol := Piece.Col;
      var Before: string:= Copy(Sql, Piece.Start, APos - Piece.Start);
      var Lines: Integer:= Before.CountChar(LF);
      if Piece.Raw = '' then
      begin
        Inc(ALine, Lines);
        ACol:= if Lines = 0 then ACol + Length(Before) else Length(Before) - Before.LastIndexOf(LF);
      end
      else if Piece.Raw.Contains(LF) then
      begin
        { a multi-line literal: the text begins on the line after the opening quotes }
        Inc(ALine, Lines + 1);
        ACol:= 1;
      end
      else
      begin
        var Inner: Integer:= OffsetInLiteral(Piece.Raw, Length(Before));
        if Inner > 0 then Inc(ACol, Inner);
      end;
      Exit;
    end;
end;

{ ---- TPasSqlTexts ---- }

constructor TPasSqlTexts.Create(const AFile: string);
begin
  inherited Create;
  FFile    := AFile;
  FConsts  := TDictionary<string, TTSNode>.Create;
  FConsumed:= TDictionary<Cardinal, Boolean>.Create;
  FFound   := TList<TSqlSourceText>.Create;
end;

destructor TPasSqlTexts.Destroy;
begin
  FFound.Free;
  FConsumed.Free;
  FConsts.Free;
  inherited;
end;

function TPasSqlTexts.Txt(const ANode: TTSNode): string;
begin
  Result:= if ANode.IsNull then '' else
    TEncoding.UTF8.GetString(FParsed.Src, Integer(ANode.StartByte), Integer(ANode.EndByte - ANode.StartByte));
end;

procedure TPasSqlTexts.CollectConsts(const ANode: TTSNode);
begin
  if ANode.NodeType = 'declConst' then
  begin
    var Value: TTSNode:= ANode.NamedChild(ANode.NamedChildCount - 1);
    if Value.IsNull or (Value.NodeType <> 'defaultValue') then Exit;
    Value:= Value.NamedChild(Value.NamedChildCount - 1);
    var Key: string:= LowerCase(Txt(ANode.NamedChild(0)));
    if FConsts.ContainsKey(Key) then Value:= Default(TTSNode);
    FConsts.AddOrSetValue(Key, Value);
    Exit;
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do CollectConsts(ANode.NamedChild(I));
end;

{ By field, not by position: a comment between the parts is a child as well. }
function IsSum(const ANode: TTSNode): Boolean;
begin
  if ANode.NodeType <> 'exprBinary' then Exit(False);
  var Sign: TTSNode:= ANode.ChildByField('operator');
  Result:= (not Sign.IsNull) and (Sign.NodeType = 'kAdd');
end;

function LeftOf(const ASum: TTSNode): TTSNode;
begin
  Result:= ASum.ChildByField('lhs');
end;

function RightOf(const ASum: TTSNode): TTSNode;
begin
  Result:= ASum.ChildByField('rhs');
end;

{ A literal, or a sum with a literal in it. }
function TPasSqlTexts.IsText(const ANode: TTSNode): Boolean;
begin
  if ANode.IsNull then Exit(False);
  if ANode.NodeType = 'literalString' then Exit(True);
  if ANode.NodeType = 'exprParens' then Exit(IsText(ANode.NamedChild(0)));
  Result:= IsSum(ANode) and (IsOperandText(LeftOf(ANode)) or IsOperandText(RightOf(ANode)));
end;

{ In a sum the name of a string constant counts as its literal. }
function TPasSqlTexts.IsOperandText(const ANode: TTSNode): Boolean;
var
  Value: TTSNode;
begin
  Result:= IsText(ANode) or ((ANode.NodeType = 'identifier') and FConsts.TryGetValue(LowerCase(Txt(ANode)), Value) and
    (not Value.IsNull) and (Value.NodeType = 'literalString'));
end;

procedure TPasSqlTexts.AppendName(const ANode: TTSNode; ADepth: Integer; var AText: TSqlSourceText);
var
  Value: TTSNode;
begin
  var Name: string:= LowerCase(Txt(ANode));
  if Name = 'slinebreak' then AText.AddLineBreak
  else if (ADepth < MAX_CONST_DEPTH) and FConsts.TryGetValue(Name, Value) and (not Value.IsNull) then Append(Value, ADepth + 1, AText)
  else AText.AddHole;
end;

procedure TPasSqlTexts.Append(const ANode: TTSNode; ADepth: Integer; var AText: TSqlSourceText);
var
  Value: string;
begin
  if ANode.NodeType = 'literalString' then
  begin
    var Piece: TSqlPiece:= Default(TSqlPiece);
    Piece.Raw := Txt(ANode);
    Piece.Line:= Integer(ANode.StartPoint.Row) + 1;
    Piece.Col := TAstParseCache.CharCol(FFile, ANode.StartPoint);
    if LiteralText(Piece.Raw, Value) then AText.AddPiece(Value, Piece)
    else AText.AddHole;
  end
  else if ANode.NodeType = 'exprParens' then Append(ANode.NamedChild(0), ADepth, AText)
  else if IsSum(ANode) then
  begin
    Append(LeftOf(ANode), ADepth, AText);
    Append(RightOf(ANode), ADepth, AText);
  end
  else if ANode.NodeType = 'identifier' then AppendName(ANode, ADepth, AText)
  else AText.AddHole;
end;

{ The text with a blank at every join: two words that ran together must not hide that this is SQL. }
function Spaced(const AText: TSqlSourceText): string;
begin
  Result:= AText.Sql;
  for var I: Integer:= High(AText.Seams) downto 0 do Insert(' ', Result, AText.Seams[I]);
end;

{ Keeps a text that is SQL. When the steps of a statement list give no SQL together (a log, a menu), each is asked alone. }
procedure TPasSqlTexts.Keep(const AText: TSqlSourceText; const ANodes: TArray<TTSNode>);
begin
  if Length(AText.Pieces) = 0 then Exit;
  if LooksLikeSql(Spaced(AText)) then
  begin
    FFound.Add(AText);
    Exit;
  end;
  if Length(ANodes) <= 1 then Exit;
  for var Node: TTSNode in ANodes do
  begin
    var One: TSqlSourceText:= Default(TSqlSourceText);
    Append(Node, 0, One);
    Keep(One, nil);
  end;
end;

{ The parts of a text expression that are no text themselves may hold other texts (arguments of a call). }
procedure TPasSqlTexts.VisitComputed(const ANode: TTSNode);
begin
  if ANode.NodeType = 'literalString' then Exit;
  if ANode.NodeType = 'exprParens' then VisitComputed(ANode.NamedChild(0))
  else if IsSum(ANode) then
  begin
    VisitComputed(LeftOf(ANode));
    VisitComputed(RightOf(ANode));
  end
  else Visit(ANode);
end;

procedure TPasSqlTexts.Visit(const ANode: TTSNode);
begin
  if IsText(ANode) then
  begin
    if not FConsumed.ContainsKey(ANode.StartByte) then
    begin
      var Text: TSqlSourceText:= Default(TSqlSourceText);
      Append(ANode, 0, Text);
      Keep(Text, nil);
    end;
    VisitComputed(ANode);
    Exit;
  end;
  if MatchStr(ANode.NodeType, LIST_NODES) then VisitList(ANode);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Visit(ANode.NamedChild(I));
end;

{ 'Q.SQL.Text' and 'Q.SQL' name one text. }
function ChainKey(const AText: string): string;
begin
  Result:= LowerCase(AText).Replace(' ', '');
  if Result.EndsWith(TEXT_SUFFIX) then Result:= Result.Substring(0, Result.Length - Length(TEXT_SUFFIX));
end;

{ The right side of S := S + X without its leading S: the operands to append, in order. False when S does not lead. }
function SplitSelfAppend(const ARhs: TTSNode; const AIsSelf: TPredicate<TTSNode>; var AParts: TArray<TTSNode>): Boolean;
begin
  if not IsSum(ARhs) then Exit(False);
  Result:= AIsSelf(LeftOf(ARhs)) or SplitSelfAppend(LeftOf(ARhs), AIsSelf, AParts);
  if Result then AParts:= AParts + [RightOf(ARhs)];
end;

{ S := X and S := S + X }
function TPasSqlTexts.AssignStep(const ANode: TTSNode): TSqlStep;
begin
  Result:= Default(TSqlStep);
  var Lhs: TTSNode:= ANode.ChildByField('lhs');
  var Rhs: TTSNode:= ANode.ChildByField('rhs');
  if Lhs.IsNull or Rhs.IsNull then Exit;
  if Lhs.NodeType = 'varAssignDef' then Lhs:= Lhs.NamedChild(1);
  var Key: string:= ChainKey(Txt(Lhs));
  Result.Key:= Key;
  if SplitSelfAppend(Rhs, function(ASelf: TTSNode): Boolean begin Result:= ChainKey(Txt(ASelf)) = Key; end, Result.Parts) then
    Result.Kind:= stAppend
  else
  begin
    Result.Kind := stSet;
    Result.Parts:= if IsText(Rhs) then [Rhs] else nil;
  end;
end;

{ L.Add(X) and L.Clear }
function TPasSqlTexts.CallStep(const ANode: TTSNode): TSqlStep;
begin
  Result:= Default(TSqlStep);
  var IsCall: Boolean:= ANode.NodeType = 'exprCall';
  var Entity: TTSNode:= if IsCall then ANode.ChildByField('entity') else ANode;
  if Entity.IsNull or (Entity.NodeType <> 'exprDot') then Exit;
  var Member: string:= Txt(Entity.ChildByField('rhs'));
  Result.Key:= ChainKey(Txt(Entity.ChildByField('lhs')));
  if SameText(Member, 'Clear') then Result.Kind:= stClear
  else if IsCall and SameText(Member, 'Add') then
  begin
    var Args: TTSNode:= ANode.ChildByField('args');
    if Args.IsNull or (Args.NamedChildCount <> 1) then Exit;
    Result.Parts:= [Args.NamedChild(0)];
    Result.Kind := stAddLine;
  end;
end;

procedure TPasSqlTexts.Flush(AChain: TSqlChain);
begin
  Keep(AChain.Text, AChain.Nodes);
  AChain.Text := Default(TSqlSourceText);
  AChain.Nodes:= nil;
end;

procedure TPasSqlTexts.Apply(const AStep: TSqlStep; AChain: TSqlChain);
begin
  if AStep.Kind in [stSet, stClear] then Flush(AChain)
  { the text before the first step is not known }
  else if AChain.Text.Sql = '' then AChain.Text.AddHole;
  if AStep.Kind = stAddLine then AChain.Text.AddLineBreak;
  if (AStep.Kind = stSet) and (AStep.Parts = nil) then AChain.Text.AddHole;
  for var Part: TTSNode in AStep.Parts do
  begin
    Append(Part, 0, AChain.Text);
    AChain.Nodes:= AChain.Nodes + [Part];
    FConsumed.AddOrSetValue(Part.StartByte, True);
  end;
end;

{ Follows every text the statements of one list build. A statement that names the text in any other way may change it: a hole. }
procedure TPasSqlTexts.VisitList(const AList: TTSNode);
var
  Chains: TObjectList<TSqlChain>;

  function ChainOf(const AKey: string): TSqlChain;
  begin
    for Result in Chains do
      if Result.Key = AKey then Exit;
    Result:= TSqlChain.Create;
    Chains.Add(Result);
    Result.Key:= AKey;
  end;

  procedure Mention(const ANode: TTSNode; const AExcept: string);
  begin
    if Chains.Count = 0 then Exit;
    var Text: string:= LowerCase(Txt(ANode));
    for var Chain: TSqlChain in Chains do
      if (Chain.Key <> AExcept) and (Chain.Text.Sql <> '') and Text.Contains(Chain.Key) then Chain.Text.AddHole;
  end;

begin
  Chains:= TObjectList<TSqlChain>.Create;
  try
    for var I: Integer:= 0 to AList.NamedChildCount - 1 do
    begin
      var Node: TTSNode:= AList.NamedChild(I);
      if (Node.NodeType = 'statement') and (Node.NamedChildCount > 0) then Node:= Node.NamedChild(0);
      var Step: TSqlStep:= if Node.NodeType = 'assignment' then AssignStep(Node) else CallStep(Node);
      Mention(Node, if Step.Kind = stNone then '' else Step.Key);
      if Step.Kind <> stNone then Apply(Step, ChainOf(Step.Key));
    end;
    for var Chain: TSqlChain in Chains do Flush(Chain);
  finally
    Chains.Free;
  end;
end;

function TPasSqlTexts.Read: TArray<TSqlSourceText>;
begin
  FParsed:= TAstParseCache.Get(FFile);
  if FParsed.Tree = nil then Exit(nil);
  CollectConsts(FParsed.Tree.RootNode);
  Visit(FParsed.Tree.RootNode);
  Result:= FFound.ToArray;
end;

{ ---- forms and .sql files ---- }

{ One property row as a piece; the parser gives the value, so a quote in it counts twice in the source. }
procedure AddRow(var AText: TSqlSourceText; const ARow: TDfmPropertyRow);
begin
  var Piece: TSqlPiece:= Default(TSqlPiece);
  Piece.Line:= ARow.StartLine;
  Piece.Col := ARow.StartCol;
  Piece.Raw := QUOTE + ARow.ValueText.Replace(QUOTE, QUOTE + QUOTE) + QUOTE;
  AText.AddPiece(ARow.ValueText, Piece);
end;

{ The text of the property AHead, the row at ARow: its value, or the lines of a string list. }
function PropertyText(const ARows: TArray<TDfmPropertyRow>; ARow: Integer; const AHead: TDfmPropertyRow): TSqlSourceText;
begin
  Result:= Default(TSqlSourceText);
  if AHead.ValueKind <> KIND_LIST then AddRow(Result, AHead)
  else
    for var I: Integer:= ARow + 1 to High(ARows) do
    begin
      if ARows[I].Depth = 0 then Break;
      if ARows[I].Parent <> ARow then Continue;
      { 'a '#39'b' stands as three rows that touch: one line of the text }
      if (ARows[I].StartLine <> ARows[I - 1].EndLine) or (ARows[I].StartCol <> ARows[I - 1].EndCol) then Result.AddLineBreak;
      AddRow(Result, ARows[I]);
    end;
  Result.Seams:= nil;  // each row is a line of its own
end;

function ReadDfmSqlTexts(const ADfm: string): TArray<TSqlSourceText>;
begin
  Result:= nil;
  var Bytes: TBytes:= TFile.ReadAllBytes(ADfm);
  if (Length(Bytes) = 0) or (Bytes[0] = BINARY_DFM_BYTE) or (Bytes[0] = Ord('T')) then Exit;
  var Rows: TArray<TDfmPropertyRow>:= ExtractDfmPropertyRowsFromBytes(EnsureUtf8Bytes(Bytes));
  for var I: Integer:= 0 to High(Rows) do
    if Rows[I].Depth = 0 then
    begin
      var Text: TSqlSourceText:= PropertyText(Rows, I, Rows[I]);
      if (Text.Sql <> '') and LooksLikeSql(Text.Sql) then Result:= Result + [Text];
    end;
end;

function ReadSqlFileText(const AFile: string): TSqlSourceText;
begin
  Result:= Default(TSqlSourceText);
  if TFile.GetSize(AFile) > MAX_SQL_FILE_BYTES then Exit;
  var Piece: TSqlPiece:= Default(TSqlPiece);
  Piece.Line:= 1;
  Piece.Col := 1;
  Result.AddPiece(ReadSourceFileText(AFile), Piece);
end;

end.
