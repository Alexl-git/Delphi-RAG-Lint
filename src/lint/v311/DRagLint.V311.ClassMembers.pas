unit DRagLint.V311.ClassMembers;

{ The properties of the project's classes together with the fields and methods behind them, and every use of such a member. Shared by the
  rules of 2.11 that ask what a class does with a property: property-replaces-owned-object, event-never-fired, assign-misses-property.

  The index stores the names after `read` and `write` as references of the kind property-spec. Which of the two it is stands in the source. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V270.CallPaths
  , DRagLint.Query.Flow.Scope
  ;

type
  /// <summary>One property of a class.</summary>
  TClassProperty = record
    Id: Int64;
    Name: string;
    TypeName: string;
    ClassId: Int64;
    ClassName: string;
    Path: string;
    Line: Integer;
    Col: Integer;
    /// <summary>private, protected, public or published.</summary>
    Visibility: string;
    /// <summary>Symbol after `read`, 0 = none or not known.</summary>
    ReadId: Int64;
    ReadName: string;
    /// <summary>True when that symbol is a field.</summary>
    ReadsField: Boolean;
    /// <summary>Symbol after `write`, 0 = none or not known.</summary>
    WriteId: Int64;
    WriteName: string;
    /// <summary>True when that symbol is a field.</summary>
    WritesField: Boolean;
  end;

  /// <summary>One use of a member.</summary>
  TMemberUse = record
    Path: string;
    Line: Integer;
    Col: Integer;
    /// <summary>Kind of the reference: read, write, write-through, call, property-spec ...</summary>
    Kind: string;
    /// <summary>read, write, readwrite, var, addr; empty when the index does not say.</summary>
    Mode: string;
    /// <summary>The routine around it; 0 outside a routine.</summary>
    RoutineId: Int64;
    /// <summary>False when the index could not tell what the name means.</summary>
    IsBound: Boolean;
    /// <summary>True for the plain left side of an assignment.</summary>
    function IsWrite: Boolean;
    /// <summary>True for a name in the declaration of a property.</summary>
    function IsDeclaration: Boolean;
  end;

  /// <summary>A routine of a class.</summary>
  TClassRoutine = record
    Id: Int64;
    Name: string;
    /// <summary>constructor, destructor, method ...</summary>
    Kind: string;
  end;

  /// <summary>Reads properties and uses on demand.</summary>
  /// <remarks>Not thread-safe. Holds the source lines it has read until it is freed.</remarks>
  TClassMembers = class
  strict private
    FScope: TFlowScope;
    FLines: TDictionary<string, TArray<string>>;
    FCode: TDictionary<string, string>;
    FProperties: TArray<TClassProperty>;
    FRoutines: TObjectDictionary<Int64, TList<TClassRoutine>>;
    FParams: TDictionary<Int64, TArray<string>>;
    procedure LoadProperties;
    procedure LoadAccessors;
    procedure LoadRoutines;
    procedure LoadParams;
    function IsAfterWord(const APath: string; ALine, ACol: Integer; const AWord: string): Boolean;
  public
    /// <summary>Reads the properties and routines of all classes of the project.</summary>
    /// <param name="AScope">Types and names of the project; must outlive this object.</param>
    constructor Create(AScope: TFlowScope);
    destructor Destroy; override;
    /// <summary>The lines of a source file.</summary>
    /// <param name="APath">The file.</param>
    /// <returns>nil when it cannot be read.</returns>
    function Lines(const APath: string): TArray<string>;
    /// <summary>The text of a source file in lower case, without comments and literals; code of branches that are not compiled is in it.</summary>
    /// <param name="APath">The file.</param>
    /// <returns>'' when it cannot be read.</returns>
    function Code(const APath: string): string;
    /// <summary>The uses of a member.</summary>
    /// <param name="AId">Symbol id of the field, method or property.</param>
    /// <param name="AName">Its name. Uses of the name that the index could not bind are added with IsBound = False; '' = leave them out.</param>
    /// <returns>All uses in the project, in the order of the index.</returns>
    function UsesOf(AId: Int64; const AName: string = ''): TArray<TMemberUse>;
    /// <summary>The routines of a class.</summary>
    /// <param name="AClassId">Symbol id of the class.</param>
    /// <returns>Rows for the declared routines; empty when it has none.</returns>
    function RoutinesOf(AClassId: Int64): TArray<TClassRoutine>;
    /// <summary>The parameter names of a routine, in order.</summary>
    /// <param name="ARoutineId">Symbol id of the routine.</param>
    /// <returns>Name and type of each parameter as `name:type`.</returns>
    function ParamsOf(ARoutineId: Int64): TArray<string>;
    /// <summary>A finding on a line of a file.</summary>
    /// <param name="ARule">Rule id.</param>
    /// <param name="ASeverity">Severity before the settings of the user.</param>
    /// <param name="AAt">Position: file, line and column.</param>
    /// <param name="AName">Name that stands there; it gives the length.</param>
    /// <param name="ASymbol">Name of the symbol for the report.</param>
    /// <param name="AMessage">The message.</param>
    /// <returns>The filled finding.</returns>
    function Finding(const ARule, ASeverity: string; const AAt: TMemberUse; const AName, ASymbol, AMessage: string): TLintFinding;
    property Properties: TArray<TClassProperty> read FProperties;
    property Scope: TFlowScope read FScope;
  end;

/// <summary>Whether a text holds a word.</summary>
/// <param name="AText">Text in lower case.</param>
/// <param name="AWord">Word in lower case.</param>
/// <param name="AFrom">0-based place to start at.</param>
/// <returns>0-based place of the word, or -1.</returns>
function FindWord(const AText, AWord: string; AFrom: Integer = 0): Integer;

/// <summary>Whether something decides if a node runs.</summary>
/// <param name="AScope">Reads the text of conditions.</param>
/// <param name="ARoutine">The routine the node stands in.</param>
/// <param name="ANode">The node.</param>
/// <param name="AIgnore">A condition with this word does not count: `if Assigned(FList)`.</param>
/// <returns>True below an `if`, a `case`, a loop or an except part.</returns>
function IsConditional(AScope: TFlowScope; ARoutine: TPathRoutine; const ANode: TTSNode; const AIgnore: string): Boolean;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.Core.Encoding
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  KIND_SPEC = 'property-spec';
  KIND_FIELD = 'field';
  KIND_WRITE = 'write';
  WORD_READ = 'read';
  DECIDING: array[0..7] of string = ('if', 'ifElse', 'case', 'while', 'for', 'foreach', 'repeat', 'exceptionHandler');
  SQL_PROPERTIES =
    'SELECT p.id, p.name, COALESCE(p.signature, ''''), c.id, c.name, f.path, p.start_line, p.start_col, COALESCE(p.modifiers, '''') ' +
    'FROM symbols p JOIN symbols c ON c.id = p.parent_id JOIN files f ON f.id = p.file_id ' +
    'WHERE p.kind = ''property'' AND c.kind = ''class'' ORDER BY f.path, p.start_line, p.start_col';
  SQL_ACCESSORS =
    'SELECT f.path, r.start_line, r.start_col, s.id, s.name, s.kind FROM refs r JOIN symbols s ON s.id = r.symbol_id ' +
    'JOIN files f ON f.id = r.file_id WHERE r.kind = ''property-spec'' ORDER BY f.path, r.start_line, r.start_col';
  SQL_ROUTINES =
    'SELECT s.parent_id, s.id, s.name, s.kind FROM symbols s JOIN symbols c ON c.id = s.parent_id ' +
    'WHERE c.kind = ''class'' AND s.kind IN (''constructor'', ''destructor'', ''method'', ''procedure'', ''function'') ORDER BY s.id';
  SQL_PARAMS =
    'SELECT s.parent_id, s.name, COALESCE(s.signature, '''') FROM symbols s JOIN symbol_extras x ON x.symbol_id = s.id ' +
    'WHERE s.kind = ''param'' AND x.param_index >= 0 ORDER BY s.parent_id, x.param_index';
  SQL_USES =
    'SELECT f.path, r.start_line, r.start_col, r.kind, COALESCE(r.access_mode, ''''), COALESCE(r.enclosing_symbol_id, 0), COALESCE(r.symbol_id, 0) ' +
    'FROM refs r JOIN files f ON f.id = r.file_id WHERE r.symbol_id = %d';
  SQL_UNBOUND =
    'SELECT f.path, r.start_line, r.start_col, r.kind, COALESCE(r.access_mode, ''''), COALESCE(r.enclosing_symbol_id, 0), 0 ' +
    'FROM refs r JOIN files f ON f.id = r.file_id WHERE r.name_text = ''%s'' COLLATE NOCASE AND r.symbol_id IS NULL';

{ ---------- functions ---------- }

function FindWord(const AText, AWord: string; AFrom: Integer): Integer;
begin
  Result:= AText.IndexOf(AWord, AFrom);
  while Result >= 0 do
  begin
    var LEnd: Integer:= Result + Length(AWord);
    if ((Result = 0) or not IsNameChar(AText.Chars[Result - 1])) and ((LEnd >= Length(AText)) or not IsNameChar(AText.Chars[LEnd])) then Exit;
    Result:= AText.IndexOf(AWord, LEnd);
  end;
end;

function IsConditional(AScope: TFlowScope; ARoutine: TPathRoutine; const ANode: TTSNode; const AIgnore: string): Boolean;
begin
  Result:= False;
  var LBody: TTSNode:= AScope.Paths.Body(ARoutine);
  var LNode: TTSNode:= ANode;
  while not (LNode.IsNull or V210Same(LNode, LBody)) do
  begin
    var LUp: TTSNode:= LNode.Parent;
    if LUp.IsNull then Exit(True);
    if MatchStr(LUp.NodeType, DECIDING) then
    begin
      var LCondition: string:= LowerCase(AScope.Text(ARoutine, LUp.ChildByField(V210_F_CONDITION)));
      if (AIgnore = '') or (FindWord(LCondition, LowerCase(AIgnore)) < 0) then Exit(True);
    end;
    LNode:= LUp;
  end;
end;

{ The text without comments and literals, each replaced by blanks of the same length; line ends stay. }
function BlankOut(const AText: string): string;
var
  I: Integer;

  procedure Blank(const AEnd: string);
  begin
    var LStop: Integer:= Pos(AEnd, AText, I + 1);
    LStop:= if LStop = 0 then Length(AText) else LStop + Length(AEnd) - 1;
    while I <= LStop do
    begin
      if not CharInSet(AText[I], [#10, #13]) then Result[I]:= ' ';
      Inc(I);
    end;
  end;

  procedure BlankLine;
  begin
    while (I <= Length(AText)) and not CharInSet(AText[I], [#10, #13]) do
    begin
      Result[I]:= ' ';
      Inc(I);
    end;
  end;

begin
  Result:= AText;
  UniqueString(Result);
  I:= 1;
  while I <= Length(AText) do
    case AText[I] of
      '{': Blank('}');
      '''':
        begin
          { a text ends on its line }
          var LStop: Integer:= I + 1;
          while (LStop <= Length(AText)) and not CharInSet(AText[LStop], ['''', #10, #13]) do Inc(LStop);
          while (I <= LStop) and (I <= Length(AText)) do
          begin
            if not CharInSet(AText[I], [#10, #13]) then Result[I]:= ' ';
            Inc(I);
          end;
        end;
      '(': if AText.Substring(I, 1) = '*' then Blank('*)') else Inc(I);
      '/': if AText.Substring(I, 1) = '/' then BlankLine else Inc(I);
    else
      Inc(I);
    end;
end;

{ ---------- TMemberUse ---------- }

function TMemberUse.IsWrite: Boolean;
begin
  Result:= (Kind = KIND_WRITE) or (Mode = KIND_WRITE);
end;

function TMemberUse.IsDeclaration: Boolean;
begin
  Result:= Kind = KIND_SPEC;
end;

{ ---------- TClassMembers ---------- }

constructor TClassMembers.Create(AScope: TFlowScope);
begin
  inherited Create;
  FScope:= AScope;
  FLines:= TDictionary<string, TArray<string>>.Create;
  FCode:= TDictionary<string, string>.Create;
  FRoutines:= TObjectDictionary<Int64, TList<TClassRoutine>>.Create([doOwnsValues]);
  FParams:= TDictionary<Int64, TArray<string>>.Create;
  LoadProperties;
  LoadAccessors;
  LoadRoutines;
  LoadParams;
end;

destructor TClassMembers.Destroy;
begin
  FParams.Free;
  FRoutines.Free;
  FCode.Free;
  FLines.Free;
  inherited Destroy;
end;

function TClassMembers.Lines(const APath: string): TArray<string>;
begin
  if FLines.TryGetValue(APath, Result) then Exit;
  Result:= ReadSourceFileLines(APath);
  FLines.Add(APath, Result);
end;

function TClassMembers.Code(const APath: string): string;
begin
  if FCode.TryGetValue(APath, Result) then Exit;
  Result:= LowerCase(BlankOut(ReadSourceFileText(APath)));
  FCode.Add(APath, Result);
end;

procedure TClassMembers.LoadProperties;
begin
  var LRows: TList<TClassProperty>:= TList<TClassProperty>.Create;
  try
    PathQuery(FScope.Paths.Ctx, SQL_PROPERTIES,
      procedure(ARow: TArray<string>)
      begin
        var LRow: TClassProperty:= Default(TClassProperty);
        LRow.Id:= StrToInt64(ARow[0]);
        LRow.Name:= ARow[1];
        LRow.TypeName:= ARow[2].Substring(ARow[2].LastIndexOf(':') + 1).Trim;
        LRow.ClassId:= StrToInt64(ARow[3]);
        LRow.ClassName:= ARow[4];
        LRow.Path:= ARow[5];
        LRow.Line:= StrToInt(ARow[6]);
        LRow.Col:= StrToInt(ARow[7]);
        LRow.Visibility:= LowerCase(ARow[8]);
        LRows.Add(LRow);
      end);
    FProperties:= LRows.ToArray;
  finally
    LRows.Free;
  end;
end;

{ The word before the name at ALine, ACol. }
function TClassMembers.IsAfterWord(const APath: string; ALine, ACol: Integer; const AWord: string): Boolean;
begin
  var LLines: TArray<string>:= Lines(APath);
  if (ALine < 1) or (ALine > Length(LLines)) then Exit(False);
  var LBefore: string:= LLines[ALine - 1].Substring(0, ACol - 1).TrimRight;
  var LAt: Integer:= ALine - 1;
  while (LBefore = '') and (LAt > 0) do
  begin
    Dec(LAt);
    LBefore:= LLines[LAt].TrimRight;
  end;
  Result:= EndsText(AWord, LBefore) and ((Length(LBefore) = Length(AWord)) or not IsNameChar(LBefore.Chars[Length(LBefore) - Length(AWord) - 1]));
end;

{ Both lists are sorted by file and place: an accessor belongs to the last property that starts before it. }
procedure TClassMembers.LoadAccessors;
var
  LAt: Integer;
begin
  LAt:= -1;
  PathQuery(FScope.Paths.Ctx, SQL_ACCESSORS,
    procedure(ARow: TArray<string>)
    begin
      var LLine: Integer:= StrToInt(ARow[1]);
      var LCol: Integer:= StrToInt(ARow[2]);
      while LAt + 1 < Length(FProperties) do
      begin
        var LOrder: Integer:= CompareStr(FProperties[LAt + 1].Path, ARow[0]);
        if LOrder = 0 then LOrder:= FProperties[LAt + 1].Line - LLine;
        if LOrder = 0 then LOrder:= FProperties[LAt + 1].Col - LCol;
        if LOrder > 0 then Break;
        Inc(LAt);
      end;
      if (LAt < 0) or (FProperties[LAt].Path <> ARow[0]) then Exit;
      if IsAfterWord(ARow[0], LLine, LCol, WORD_READ) then
      begin
        FProperties[LAt].ReadId:= StrToInt64(ARow[3]);
        FProperties[LAt].ReadName:= ARow[4];
        FProperties[LAt].ReadsField:= ARow[5] = KIND_FIELD;
      end
      else if IsAfterWord(ARow[0], LLine, LCol, KIND_WRITE) then
      begin
        FProperties[LAt].WriteId:= StrToInt64(ARow[3]);
        FProperties[LAt].WriteName:= ARow[4];
        FProperties[LAt].WritesField:= ARow[5] = KIND_FIELD;
      end;
    end);
end;

procedure TClassMembers.LoadRoutines;
begin
  PathQuery(FScope.Paths.Ctx, SQL_ROUTINES,
    procedure(ARow: TArray<string>)
    var
      LList: TList<TClassRoutine>;
      LRow: TClassRoutine;
    begin
      var LClass: Int64:= StrToInt64(ARow[0]);
      if not FRoutines.TryGetValue(LClass, LList) then
      begin
        LList:= TList<TClassRoutine>.Create;
        FRoutines.Add(LClass, LList);
      end;
      LRow.Id:= StrToInt64(ARow[1]);
      LRow.Name:= ARow[2];
      LRow.Kind:= ARow[3];
      LList.Add(LRow);
    end);
end;

procedure TClassMembers.LoadParams;
begin
  PathQuery(FScope.Paths.Ctx, SQL_PARAMS,
    procedure(ARow: TArray<string>)
    var
      LNames: TArray<string>;
    begin
      var LRoutine: Int64:= StrToInt64(ARow[0]);
      if not FParams.TryGetValue(LRoutine, LNames) then LNames:= nil;
      FParams.AddOrSetValue(LRoutine, LNames + [ARow[1] + ':' + ARow[2]]);
    end);
end;

function TClassMembers.RoutinesOf(AClassId: Int64): TArray<TClassRoutine>;
var
  LList: TList<TClassRoutine>;
begin
  Result:= if FRoutines.TryGetValue(AClassId, LList) then LList.ToArray else nil;
end;

function TClassMembers.ParamsOf(ARoutineId: Int64): TArray<string>;
begin
  if not FParams.TryGetValue(ARoutineId, Result) then Result:= nil;
end;

function TClassMembers.UsesOf(AId: Int64; const AName: string): TArray<TMemberUse>;
begin
  var LRows: TList<TMemberUse>:= TList<TMemberUse>.Create;
  try
    var LSql: string:= Format(SQL_USES, [AId]);
    if AName <> '' then LSql:= LSql + ' UNION ALL ' + Format(SQL_UNBOUND, [AName]);
    PathQuery(FScope.Paths.Ctx, LSql,
      procedure(ARow: TArray<string>)
      var
        LUse: TMemberUse;
      begin
        LUse.Path:= ARow[0];
        LUse.Line:= StrToInt(ARow[1]);
        LUse.Col:= StrToInt(ARow[2]);
        LUse.Kind:= ARow[3];
        LUse.Mode:= ARow[4];
        LUse.RoutineId:= StrToInt64(ARow[5]);
        LUse.IsBound:= ARow[6] <> '0';
        LRows.Add(LUse);
      end);
    Result:= LRows.ToArray;
  finally
    LRows.Free;
  end;
end;

function TClassMembers.Finding(const ARule, ASeverity: string; const AAt: TMemberUse; const AName, ASymbol, AMessage: string): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId:= ARule;
  Result.Severity:= FScope.Paths.Ctx.Cfg.ApplySeverity(ARule, ASeverity);
  Result.FilePath:= AAt.Path;
  Result.StartLine:= AAt.Line;
  Result.StartCol:= AAt.Col;
  Result.EndLine:= AAt.Line;
  Result.EndCol:= AAt.Col + Length(AName);
  Result.SymbolName:= ASymbol;
  Result.Message:= AMessage;
end;

end.
