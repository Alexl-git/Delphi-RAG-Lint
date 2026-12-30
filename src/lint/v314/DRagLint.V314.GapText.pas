unit DRagLint.V314.GapText;

{ Shared questions of the 2.13 rules about missed faults: the source between two places, the declared type of a name, what stands
  before a place in its routine. No rule of its own. }

interface

uses
  TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V210.NumFacts
  ;

const
  /// <summary>Node type of `X[I]`.</summary>
  GAP_SUBSCRIPT = 'exprSubscript';
  /// <summary>Field name: operator of an expression.</summary>
  GAP_F_OPERATOR = 'operator';
  /// <summary>Operator node of a subtraction.</summary>
  GAP_MINUS = 'kSub';
  /// <summary>Node type of a for loop.</summary>
  GAP_FOR = 'for';

type
  /// <summary>One parsed unit, asked by place.</summary>
  /// <remarks>Does not own the unit; must not outlive it. Not thread-safe.</remarks>
  TGapText = class
  strict private
    FSource: TV210Unit;
    FNum : TNumUnit;
    FText: string;
    function DeclaredHere(const AName: string): string;
  public
    /// <summary>Prepares the questions.</summary>
    /// <param name="AUnit">The unit being linted; owned by the caller.</param>
    constructor Create(const AUnit: TV210Unit);
    /// <summary>Frees the type lookup.</summary>
    destructor Destroy; override;
    /// <summary>Source between two byte offsets.</summary>
    /// <param name="AFrom">First byte.</param>
    /// <param name="AEnd">The byte after the last one.</param>
    /// <returns>Lower case, comments blanked out; '' for an empty range.</returns>
    function Slice(AFrom, AEnd: Cardinal): string;
    /// <summary>Source of the routine around a node, from the end of its heading to the node.</summary>
    /// <param name="ANode">Any node.</param>
    /// <returns>Lower case, comments blanked out; '' outside a routine.</returns>
    function Before(const ANode: TTSNode): string;
    /// <summary>Declared type of a name: a local variable, a parameter, a field or a variable of the unit.</summary>
    /// <param name="ANode">The name, or Self with a dot and a name.</param>
    /// <returns>Lower case without blanks; '' when unknown. A type name that this unit declares as an array gives the array.</returns>
    function TypeOf(const ANode: TTSNode): string;
    /// <summary>True when the expression has a value the compiler knows.</summary>
    /// <param name="ANode">The expression.</param>
    /// <returns>False when any part is not constant.</returns>
    function IsConstant(const ANode: TTSNode): Boolean;
    /// <summary>The unit being linted.</summary>
    property Source: TV210Unit read FSource;
  end;

/// <summary>True when a name stands in a text as a whole word and a pattern follows it.</summary>
/// <param name="AText">Lower-case source.</param>
/// <param name="ABefore">Pattern before the name; '' for none.</param>
/// <param name="AName">Lower-case name or dotted name; taken literally.</param>
/// <param name="AAfter">Pattern after the name; '' for none.</param>
/// <returns>The answer.</returns>
/// <remarks>Pure; thread-safe.</remarks>
function GapNamed(const AText, ABefore, AName, AAfter: string): Boolean;

/// <summary>True for a string type of the language.</summary>
/// <param name="AType">Lower-case type without blanks.</param>
/// <returns>False for an unknown type.</returns>
/// <remarks>Pure; thread-safe.</remarks>
function GapIsText(const AType: string): Boolean;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx  // TRegEx knows the letters of every alphabet
  , DRagLint.Diagnostics.ParseCache
  ;

const
  TEXT_TYPES: array[0..9] of string = ('string', 'ansistring', 'unicodestring', 'widestring', 'rawbytestring', 'utf8string', 'tcaption',
    'tfilename', 'tcomponentname', 'system.string');
  BLANK = ' ';
  { stands for the characters of a string literal }
  FILLER = '_';
  QUOTE = '''';

{ Overwrites comments and the inside of string literals with blanks; the length stays, so offsets stay valid. A directive stays. }
function WithoutComments(const AText: string): string;
begin
  Result:= AText;
  for var LPart: TMatch in TRegEx.Matches(AText, '(?s)''[^''\r\n]*''|//[^\r\n]*|\{(?!\$).*?\}|\(\*.*?\*\)') do
  begin
    var LIsText: Boolean:= LPart.Value[1] = QUOTE;
    var LEdge: Integer:= if LIsText then 1 else 0;
    for var I: Integer:= LPart.Index + LEdge to LPart.Index + LPart.Length - 1 - LEdge do Result[I]:= if LIsText then FILLER else BLANK;
  end;
end;

constructor TGapText.Create(const AUnit: TV210Unit);
begin
  inherited Create;
  FSource:= AUnit;
  var LParsed: TParsedFile:= TAstParseCache.Get(AUnit.Ctx.Path);
  FNum:= TNumUnit.Create(AUnit.Ctx.Path, LParsed.Src, AUnit.Root, AUnit.Ctx.Store);
  FText:= WithoutComments(TNumUnit.TextOf(LParsed.Src));
end;

destructor TGapText.Destroy;
begin
  FNum.Free;
  inherited;
end;

function TGapText.Slice(AFrom, AEnd: Cardinal): string;
begin
  Result:= if AEnd > AFrom then Copy(FText, Integer(AFrom) + 1, Integer(AEnd - AFrom)) else '';
end;

function TGapText.Before(const ANode: TTSNode): string;
begin
  var LRoutine: TTSNode:= V210Routine(ANode);
  if LRoutine.IsNull then Exit('');
  { the heading looks at nothing: IsEmptyLine(S) is a name and a parameter }
  var LHeading: TTSNode:= LRoutine.ChildByField('header');
  Result:= Slice(if LHeading.IsNull then LRoutine.StartByte else LHeading.EndByte, ANode.StartByte);
end;

{ The type after AName in the interface section; '' when it is not there or stands there with two types. For a run without an index. }
function TGapText.DeclaredHere(const AName: string): string;
begin
  Result:= '';
  var LEnd: TMatch:= TRegEx.Match(FText, '(?m)^\s*implementation\b');
  var LInterface: string:= if LEnd.Success then Copy(FText, 1, LEnd.Index) else FText;
  var LBlanks: TRegEx:= TRegEx.Create('\s+');
  for var LPlace: TMatch in TRegEx.Matches(LInterface, '(?<![\w.])' + TRegEx.Escape(AName) + '\s*(?:,[\w\s,]*)?:\s*([^;:=()]+);') do
  begin
    var LType: string:= LBlanks.Replace(LPlace.Groups[1].Value, '');
    if (Result <> '') and (Result <> LType) then Exit('');
    Result:= LType;
  end;
end;

function TGapText.TypeOf(const ANode: TTSNode): string;
begin
  Result:= TRegEx.Replace(LowerCase(FNum.TypeOf(ANode)), '\s+', '');
  if (Result = '') and (not ANode.IsNull) and (ANode.NodeType = V210_IDENT) then Result:= DeclaredHere(FSource.Low(ANode));
  if not TRegEx.IsMatch(Result, '^[a-z_]\w*$') then Exit;
  var LDeclared: TMatch:= TRegEx.Match(FText, '\b' + Result + '\s*=\s*((?:packed\s+)?array\b[^;]*);');
  if LDeclared.Success then Result:= TRegEx.Replace(LDeclared.Groups[1].Value, '\s+', '');
end;

function TGapText.IsConstant(const ANode: TTSNode): Boolean;
var
  LValue: TNumValue;
begin
  Result:= FNum.Eval(ANode, Default(TNumState), LValue);
end;

function GapNamed(const AText, ABefore, AName, AAfter: string): Boolean;
begin
  Result:= (AName <> '') and TRegEx.IsMatch(AText, ABefore + '(?<![\w.])' + TRegEx.Escape(AName) + '(?!\w)' + AAfter);
end;

function GapIsText(const AType: string): Boolean;
begin
  Result:= MatchStr(AType, TEXT_TYPES) or AType.StartsWith('string[');
end;

end.
