unit DRagLint.V315.SensitiveFields;

{ drag-lint 2.15, rule schema-sensitive-field-exposed: the value of a field marked as sensitive (repo sensitive) is an argument of
  a call that writes a log or a file, fills a list on the screen or builds JSON. Only a value that the call gets as it is counts:
  Format, a concatenation, a cast and the like keep it, an unknown function (a mask, a hash) or a comparison does not. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id.</summary>
  RULE_SENSITIVE_EXPOSED = 'schema-sensitive-field-exposed';

type
  /// <summary>The rule and its declaration. OFF by default: it needs a field repository with marks.</summary>
  TV315SensitiveRules = class
  public
    /// <summary>Adds the rule to the catalog.</summary>
    /// <param name="ADecls">Receives the declaration; not owned.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>The findings of one unit.</summary>
    /// <param name="ACtx">The file.</param>
    /// <returns>nil without a repository, without marks, or before schema 15.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.FieldRepo.SchemaFactsEx
  , DRagLint.V154.SqlText
  , DRagLint.V154.SCHEMA.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  READING_MEMBERS = '\b(?:As[A-Z]\w+|Value|Text|DisplayText)\b';
  { routine names that write a log, and methods that do on something named a log }
  LOG_ROUTINE = '^(?:OutputDebugString[AW]?|(?:(?:Add|Write|Append|Send)(?:To)?)?Log(?:ger)?(?:Info|Warn|Warning|Error|Debug|Trace|Event|Entry|Line|Msg|Message|Text|Fmt)?)$';
  LOG_OBJECT = '(?<!dia|cata|pro|ana|b)log(?:ger|ging|file|s)?$';
  LOG_METHOD = '^(?:Info|Warn|Warning|Error|Fatal|Debug|Trace|Add|Append|Write|WriteLn|WriteLine|Msg|Message|Send)$';
  FILE_CLASS = '^(?:TFile)$';
  FILE_METHOD = '^(?:WriteAllText|AppendAllText|WriteAllLines)$';
  FILE_ROUTINE = '^(?:Write|WriteLn)$';
  LIST_OBJECT = '^(?:Items|Lines|Strings)$';
  LIST_METHOD = '^(?:Add|AddObject|AddItem|Append|Insert)$';
  JSON_CLASS = '^TJSON(?:String|Number)$';
  JSON_METHOD = '^AddPair$';
  { what gives its argument back in another form }
  KEEPS_VALUE = '^(?:Format|FormatFloat|FormatDateTime|FormatCurr|QuotedStr|AnsiQuotedStr|Trim|TrimLeft|TrimRight|UpperCase|LowerCase|AnsiUpperCase|AnsiLowerCase|' +
    'ToUpper|ToLower|ToString|QuotedString|IntToStr|FloatToStr|CurrToStr|DateToStr|TimeToStr|DateTimeToStr|VarToStr|VarToStrDef|Copy|Substring|Concat|' +
    'string|AnsiString|WideString|UTF8String|PChar|PWideChar|Variant)$';
  T_ADD = 'kAdd';
  F_OPERATOR = 'operator';
  N_PARENS = 'exprParens';
  N_ARGS = 'exprArgs';
  N_BRACKET = 'exprBrackets';
  WHAT_LOG = 'a log';
  WHAT_FILE = 'a text file or the console';
  WHAT_LIST = 'a list on the screen';
  WHAT_JSON = 'JSON';

class procedure TV315SensitiveRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_SENSITIVE_EXPOSED, 'field-repo', 'warning', 'The value of a field marked as sensitive goes into a log, a text file, a list or ' +
    'JSON (field repository)', False));
end;

function TextOf(const ANode: TTSNode; const ASource: TBytes): string;
begin
  Result:= '';
  if (not ANode.IsNull) and (Integer(ANode.EndByte) <= Length(ASource)) then
    Result:= TEncoding.UTF8.GetString(ASource, Integer(ANode.StartByte), Integer(ANode.EndByte - ANode.StartByte));
end;

function Fits(const AName, APattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(AName, APattern, [roIgnoreCase]);
end;

{ What a call does with its arguments; '' when it is none of the places. AOwner = the last name before the dot. }
function PlaceOf(const AOwner, AName: string): string;
begin
  if (Fits(AName, LOG_ROUTINE)) or (Fits(AOwner, LOG_OBJECT) and Fits(AName, LOG_METHOD)) then Exit(WHAT_LOG);
  if (Fits(AOwner, FILE_CLASS) and Fits(AName, FILE_METHOD)) or ((AOwner = '') and Fits(AName, FILE_ROUTINE)) then Exit(WHAT_FILE);
  if Fits(AOwner, LIST_OBJECT) and Fits(AName, LIST_METHOD) then Exit(WHAT_LIST);
  Result:= if Fits(AName, JSON_METHOD) or (Fits(AOwner, JSON_CLASS) and SameText(AName, 'Create')) then WHAT_JSON else '';
end;

{ Where the value of the member AMember goes; '' when it is changed on the way or stays in the routine. }
function DestinationOf(const AMember: TTSNode; const ASource: TBytes): string;
begin
  Result:= '';
  var LNode: TTSNode:= AMember.Parent;
  while not LNode.IsNull do
  begin
    var LOuter: TTSNode:= LNode.Parent;
    if LOuter.IsNull then Exit;
    if LOuter.NodeType = V210_CALL then
    begin
      var LCallee: TTSNode:= LOuter.ChildByField(V210_F_ENTITY);
      if not V210Same(LCallee, LNode) then
      begin
        var LName: string:= TextOf(V210Leaf(LCallee), ASource);
        var LOwner: string:= if LCallee.NodeType = V210_DOT then TextOf(V210Leaf(LCallee.ChildByField(V210_F_LHS)), ASource) else '';
        Result:= PlaceOf(LOwner, LName);
        if (Result <> '') or not Fits(LName, KEEPS_VALUE) then Exit;
      end;
    end
    else if LOuter.NodeType = V210_DOT then
    begin
      if V210Same(LOuter.ChildByField(V210_F_LHS), LNode) and not Fits(TextOf(LOuter.ChildByField(V210_F_RHS), ASource), KEEPS_VALUE) then Exit;
    end
    else if LOuter.NodeType = V210_BINARY then
    begin
      if LOuter.ChildByField(F_OPERATOR).NodeType <> T_ADD then Exit;
    end
    else if not MatchStr(LOuter.NodeType, [N_PARENS, N_ARGS, N_BRACKET]) then Exit;
    LNode:= LOuter;
  end;
end;

procedure CheckReads(const ACtx: TV151FileCtx; const AFacts: ISchemaFacts; const AScan: TSqlTextScan; const AOut: TList<TLintFinding>);
begin
  var LSource: TBytes:= TAstParseCache.Get(ACtx.Path).Src;
  for var LRead: TFieldWrite in FieldReadsOf(ACtx, AScan, AFacts) do
  begin
    if LRead.Fact.Sensitive = '' then Continue;
    var LPlace: string:= DestinationOf(LRead.Node, LSource);
    if (LPlace = '') or Excepted(AFacts, RULE_SENSITIVE_EXPOSED, LRead.Dataset, LRead.Fact.Table, LRead.Fact.Column) or not LRead.Sure() then Continue;
    AOut.Add(FindingAt(RULE_SENSITIVE_EXPOSED, Format('%s.%s is marked as sensitive (%s) in the field repository, and its value goes into %s',
      [LRead.Fact.Table, LRead.Fact.Column, LRead.Fact.Sensitive, LPlace]), ACtx.Path, LRead.Line, LRead.Col, LRead.EndCol));
  end;
end;

class function TV315SensitiveRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ACtx.Wants(RULE_SENSITIVE_EXPOSED) then Exit;
  var LFacts: ISchemaFacts:= FactsOf(ACtx);
  if (LFacts = nil) or not LFacts.HasSensitive then Exit;
  if not TRegEx.IsMatch(TEncoding.UTF8.GetString(TAstParseCache.Get(ACtx.Path).Src), READING_MEMBERS, [roIgnoreCase]) then Exit;
  var LFound: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    var LScan: TSqlTextScan:= TSqlTextScan.Create(ACtx.Path, ACtx.Store, ACtx.FileId);
    try
      CheckReads(ACtx, LFacts, LScan, LFound);
    finally
      LScan.Free;
    end;
    Result:= LFound.ToArray;
  finally
    LFound.Free;
  end;
end;

end.
