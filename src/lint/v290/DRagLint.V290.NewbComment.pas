unit DRagLint.V290.NewbComment;

{ comment-names-missing-member: a comment says `TOrder.Post`, the project declares TOrder, and TOrder has no Post, usually after a rename
  or a move. The compiler reads no comment, so nobody is told.

  The question "does this type have that member" is the one of doc-cref-unresolved (DRagLint.V270.DocCref): both indexes have to rule the
  name out, ancestors and helpers included, and the name must not stand in the code of the unit that declares the type. That rule
  reads the crefs of doc comments; this one reads the plain text of all comments and leaves the crefs alone.

  SILENT for a type of the same name in the library that has the member, for a name with a gap (Get*, CheckXxx), for a file name (TOrder.pas), for
  a comment that says the member is gone or wanted (removed, renamed, no longer, TODO), for a list of changes, for a name two or more
  members begin with (a family), for code that was commented out, and for the blocks that `document` writes. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a comment names a member its class does not have.</summary>
  RULE_COMMENT_MEMBER = 'comment-names-missing-member';

/// <summary>Checks the names in the comments of one unit.</summary>
/// <param name="ACtx">The file being linted. Without a project index that holds the file there is no answer.</param>
/// <returns>One finding per name and place; nil when none.</returns>
function CheckCommentMembers(const ACtx: TV151FileCtx): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Math
  , System.RegularExpressions
  , System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Encoding
  , DRagLint.V270.DocCref
  , DRagLint.V270.Support
  ;

const
  SEVERITY = 'hint';
  DOT = '.';
  AUTO_BEGIN = 'drag-lint:auto BEGIN';
  AUTO_END   = 'drag-lint:auto END';
  TYPE_KINDS = [skClass, skInterface, skRecord];
  SQL_COMMENTS = 'SELECT line, text FROM comment_facts WHERE file_id = :p0 ORDER BY ordinal';
  { a dotted path and the character behind it }
  PATH_PATTERN = '(?<![\w.\\/@$])[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)+(?![\w\\/])(\*?)';
  TYPE_PATTERN = '^[TIE][A-Z]\w+$';
  { a place holder, not a name }
  GAP_PATTERN = '(?i:xxx|xyz|yyy)|Xx$|_$|(?<=[a-z])N$|^[a-z]|^(?:Method|Member|Property|Field|Event|Func|Proc|Name|Something)\d?$';
  EXAMPLE_TYPE = '^[TIE](?i:My)?(?i:Foo|Bar|Baz|Some)';
  FILE_PATTERN = '^(?i:pas|dfm|fmx|inc|dpr|dproj|dpk|res|dcu|md|txt|sql|json|xml|ini|log|exe|dll|html?|png|csv|ps1|bat)$';
  { the comment tells of a member that is gone, or of one that is wanted }
  HISTORY_PATTERN = '(?i)\b(removed?|renam\w+|formerly|former|no longer|used to|gone|deleted|dropped|replac\w+|previous(ly)?|was|were|retired|moved|obsolete|old|todo|' +
    'missing|does not exist|doesn''t exist|has no|there is no|there was|never had|would be|could be|planned|future|not yet|added|implemented|introduced|(bug)?fix(ed)?)\b';
  { two dates in one comment: a list of changes }
  DATE_PATTERN = '\b(\d{4}[-./]\d\d?[-./]\d\d?|\d\d?[-./]\d\d?[-./]\d{2,4})\b';
  MIN_DATES = 2;
  SQL_FAMILY = 'SELECT COUNT(DISTINCT m.name) FROM symbols t JOIN symbols m ON m.parent_id = t.id WHERE t.name = :p0 COLLATE NOCASE ' +
    'AND substr(m.name, 1, :p1) = :p2 COLLATE NOCASE';
  MIN_FAMILY = 2;
  CODE_PATTERN = ';\s*(\*\)|\})?\s*$|:=';

type
  { A name in a comment that its type does not declare. }
  TMissing = record
    Line: Integer;
    Name: string;
    Reason: string;
  end;

{ The type and the member a dotted path means: the last part that is spelled like a type, and the part behind it. }
function SplitPath(const APath: string; out AType, AMember: string): Boolean;
begin
  var LParts: TArray<string>:= APath.Split([DOT]);
  for var I: Integer:= High(LParts) - 1 downto 0 do
    if TRegEx.IsMatch(LParts[I], TYPE_PATTERN) then
    begin
      AType:= LParts[I];
      AMember:= LParts[I + 1];
      Exit(True);
    end;
  Result:= False;
end;

{ The project declares a type of that name; a helper of the type answers for the members it adds. }
function IsOpenQuestion(const AStore: ISymbolStore; const AType, AMember: string): Boolean;
begin
  Result:= False;
  for var LSymbol: TSymbol in AStore.FindSymbolsByNameAnyCase(AType) do Result:= Result or (LSymbol.Kind in TYPE_KINDS);
  if not Result then Exit;
  for var LEdge: THelperEdge in AStore.FindHelpersOfType(AType) do
    if AStore.FindChildSymbolByName(LEdge.HelperSymbolId, AMember).Id > 0 then Exit(False);
end;

{ Two members or more begin with the name: `TParams.SetAs` for SetAsInteger and SetAsString. }
function IsFamily(AReader: TIndexReader; const AType, AMember: string): Boolean;
begin
  var LQuery: TFDQuery:= AReader.Open(SQL_FAMILY, [AType, Length(AMember), AMember]);
  try
    Result:= LQuery.Fields[0].AsInteger >= MIN_FAMILY;
  finally
    LQuery.Free;
  end;
end;

{ ALines: the comment as written, one entry per line. }
procedure ReadComment(const ACtx: TV151FileCtx; AReader: TIndexReader; ACheck: TCrefCheck; const ALines: TArray<string>; AFirstLine: Integer; const AFound: TList<TMissing>);
var
  LType, LMember, LReason: string;
  LMissing: TMissing;
begin
  if TRegEx.Matches(string.Join(#10, ALines), DATE_PATTERN).Count >= MIN_DATES then Exit;
  for var I: Integer:= 0 to High(ALines) do
  begin
    var LLine: string:= ALines[I];
    if not LLine.Contains(DOT) or TRegEx.IsMatch(LLine, CODE_PATTERN) then Continue;
    for var LMatch: TMatch in TRegEx.Matches(LLine, PATH_PATTERN) do
    begin
      if not SplitPath(LMatch.Value.TrimRight(['*']), LType, LMember) or (LMatch.Groups[1].Value <> '') then Continue;
      if TRegEx.IsMatch(LMember, GAP_PATTERN) or TRegEx.IsMatch(LType, EXAMPLE_TYPE) or TRegEx.IsMatch(LMember, FILE_PATTERN) then Continue;
      if LLine.Substring(0, LMatch.Index - 1).EndsWith('cref="', True) then Continue;
      if not IsOpenQuestion(ACtx.Store, LType, LMember) or (ACheck.Ask('', LType + DOT + LMember, LReason) <> anNo) or IsFamily(AReader, LType, LMember) then Continue;
      { the sentence may begin on the line before and end on the line after }
      if TRegEx.IsMatch(string.Join(' ', Copy(ALines, Max(I - 1, 0), if I = 0 then 2 else 3)), HISTORY_PATTERN) then Continue;
      LMissing.Line:= AFirstLine + I;
      LMissing.Name:= LType + DOT + LMember;
      LMissing.Reason:= LReason;
      AFound.Add(LMissing);
    end;
  end;
end;

{ Each run of touching line comments is one text; a block comment is one of its own. }
procedure ReadComments(const ACtx: TV151FileCtx; ACheck: TCrefCheck; const AFound: TList<TMissing>);
begin
  var LReader: TIndexReader:= TIndexReader.Create(ACtx.Store);
  try
    if not LReader.Ready or not LReader.HasColumn('comment_facts', 'text') then Exit;
    var LQuery: TFDQuery:= LReader.Open(SQL_COMMENTS, [ACtx.FileId]);
    try
      var LRun: TArray<string>:= nil;
      var LFirst: Integer:= 0;
      var LIsAuto: Boolean:= False;
      while not LQuery.Eof do
      begin
        var LText: string:= LQuery.Fields[1].AsString;
        var LAt: Integer:= LQuery.Fields[0].AsInteger;
        if LText.Contains(AUTO_BEGIN) then LIsAuto:= True;
        if LAt <> LFirst + Length(LRun) then
        begin
          ReadComment(ACtx, LReader, ACheck, LRun, LFirst, AFound);
          LRun:= nil;
          LFirst:= LAt;
        end;
        if LIsAuto then LRun:= LRun + ['']
        else LRun:= LRun + LText.Replace(#13, '').Split([#10]);
        if LText.Contains(AUTO_END) then LIsAuto:= False;
        LQuery.Next;
      end;
      ReadComment(ACtx, LReader, ACheck, LRun, LFirst, AFound);
    finally
      LQuery.Free;
    end;
  finally
    LReader.Free;
  end;
end;

function CheckCommentMembers(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not Assigned(ACtx.Store) or (ACtx.FileId <= 0) then Exit;
  var LFound: TList<TMissing>:= TList<TMissing>.Create;
  var LCheck: TCrefCheck:= TCrefCheck.Create(ACtx);
  try
    ReadComments(ACtx, LCheck, LFound);
    if LFound.Count = 0 then Exit;
    var LSource: TArray<string>:= ReadSourceFileLines(ACtx.Path);
    for var LMissing: TMissing in LFound do
    begin
      { the file changed since it was indexed }
      if LMissing.Line > Length(LSource) then Continue;
      var LCol: Integer:= LSource[LMissing.Line - 1].IndexOf(LMissing.Name) + 1;
      if LCol = 0 then Continue;
      var LFinding: TLintFinding:= Default(TLintFinding);
      LFinding.RuleId:= RULE_COMMENT_MEMBER;
      LFinding.Severity:= ACtx.Cfg.ApplySeverity(RULE_COMMENT_MEMBER, SEVERITY);
      LFinding.FilePath:= ACtx.Path;
      LFinding.StartLine:= LMissing.Line;
      LFinding.StartCol:= LCol;
      LFinding.EndLine:= LMissing.Line;
      LFinding.EndCol:= LCol + Length(LMissing.Name);
      LFinding.SymbolName:= LMissing.Name;
      LFinding.Message:= Format('The comment names ''%s'': %s', [LMissing.Name, LMissing.Reason]);
      Result:= Result + [LFinding];
    end;
  finally
    LCheck.Free;
    LFound.Free;
  end;
end;

end.
