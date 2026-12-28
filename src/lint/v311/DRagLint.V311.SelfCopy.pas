unit DRagLint.V311.SelfCopy;

{ self-assignment, wider: both sides of an assignment are the same storage of the same object, although the names differ.

    with Dest as TCustomer do
      Name := FName;            // both names mean Dest: nothing is copied

  PROOF. One side is a property and the other the field it stands on, both of one class. Both names are looked up the way the compiler does:
  the with statements from the inside out, past a member that cannot be seen here, then locals and parameters, then the class of the method. Inside a with statement the property may have a
  getter that only returns the field, and any setter: the value comes from the object that gets it.

  SILENT when the type of a with statement is not known or may inherit the name from a class outside the project; for `Caption := FCaption`
  outside a with statement when a setter stands behind the property, because people write that to run the setter; and when both names are spelled alike:
  the pattern of self-assignment reports that. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V311.ClassMembers
  ;

const
  /// <summary>Rule id: a value is assigned to itself. The rule exists since 1.x as a pattern; this unit adds findings to it.</summary>
  RULE_SELF_ASSIGNMENT = 'self-assignment';

/// <summary>Finds assignments between a property and its own field of the same object.</summary>
/// <param name="AMembers">Properties and uses of the project.</param>
/// <returns>One finding for all assignments of a with statement, else one per assignment.</returns>
function CopiesToItself(AMembers: TClassMembers): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Math
  , System.RegularExpressions
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V270.CallPaths
  , DRagLint.Query.Flow.Scope
  ;

const
  PAIR = '([A-Za-z_][\w.]*)\s*:=\s*([A-Za-z_][\w.]*)';
  GETTER = '^begin result\s*:=\s*(\w+)\s*;? ?end$';
  WORD_SELF = 'self';
  WORD_RESULT = 'result';
  ANY_FIELD = '*';
  KIND_FIELD = 'field';
  { a method can be nested; the routine that holds the line starts at most so many routines before it }
  LOOK_BACK = 25;
  SQL_OPEN = 'SELECT id FROM symbols WHERE is_virtual = 1 OR directives LIKE ''%virtual%'' OR directives LIKE ''%dynamic%'' OR directives LIKE ''%override%''';
  SQL_HIDDEN = 'SELECT s.id, s.modifiers, f.path FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'WHERE s.kind IN (''field'', ''property'') AND s.modifiers IN (''private'', ''strict private'', ''protected'', ''strict protected'')';
  { classes without a member that somebody would copy }
  EMPTY_BASES: array[0..4] of string = ('', 'TObject', 'TPersistent', 'TInterfacedObject', 'TInterfacedPersistent');
  MSG_WITH = '%s := %s copies nothing%s: inside `with %s` both names mean that object. Take the other object by its name, e.g. Self.%s';
  MSG_PLAIN = '%s := %s changes nothing: %s is the field behind the property %s of the same object. Assign the value that was meant';
  MSG_MORE = ' (and %d more like it in this statement)';

type
  { One side of the assignment: which object, which field. }
  TPlace = record
    Holder: string;  { '' = not known }
    HolderText: string;
    FieldId: Int64;
    FieldName: string;
    IsWith: Boolean;
    IsProperty: Boolean;
    IsPlain: Boolean;  { writing it runs no code }
  end;

  { Who can see a member that is not public. }
  THidden = record
    Path: string;
    IsStrict: Boolean;
    IsProtected: Boolean;
  end;

  { The findings of one with statement. }
  TSelfCopy = record
    At: TMemberUse;
    Routine: TPathRoutine;
    Left, Right: string;
    Target, Source: TPlace;
    Count: Integer;
  end;

  TSelfRun = class
  strict private
    FMembers: TClassMembers;
    FScope: TFlowScope;
    FProperties: TDictionary<Int64, TClassProperty>;
    FNames: TDictionary<string, string>;  { property -> ;the fields it reads; or with ANY_FIELD: a getter }
    FHidden: TDictionary<Int64, THidden>;
    FOpen: TDictionary<Int64, Boolean>;  { a descendant can replace it }
    FFound: TList<TSelfCopy>;
    FIndexOf: TDictionary<string, Integer>;  { with statement -> its row in FFound }
    procedure LoadAccess;
    function IsVisible(ARoutine: TPathRoutine; const AMember: TFlowMember): Boolean;
    function MayPair(const AProperty, AField: string): Boolean;
    function BehindGetter(const AProperty: TClassProperty): TFlowMember;
    function PlaceOf(ARoutine: TPathRoutine; const ANode: TTSNode): TPlace;
    procedure SetField(const AMember: TFlowMember; var APlace: TPlace);
    function HolderOf(ARoutine: TPathRoutine; const ANode: TTSNode; const AName: string; out AMember: TFlowMember): TPlace;
    procedure Look(ARoutine: TPathRoutine; const ANode: TTSNode; ALine, ACol: Integer);
    procedure ScanFile(const APath: string; const ARoutines: TArray<TPathRoutine>);
  public
    constructor Create(AMembers: TClassMembers);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TSelfRun.Create(AMembers: TClassMembers);
begin
  inherited Create;
  FMembers:= AMembers;
  FScope:= AMembers.Scope;
  FProperties:= TDictionary<Int64, TClassProperty>.Create;
  FNames:= TDictionary<string, string>.Create;
  FHidden:= TDictionary<Int64, THidden>.Create;
  FOpen:= TDictionary<Int64, Boolean>.Create;
  FFound:= TList<TSelfCopy>.Create;
  FIndexOf:= TDictionary<string, Integer>.Create;
  for var LProperty: TClassProperty in AMembers.Properties do
  begin
    if LProperty.ReadId = 0 then Continue;
    FProperties.AddOrSetValue(LProperty.Id, LProperty);
    var LFields: string;
    if not FNames.TryGetValue(LowerCase(LProperty.Name), LFields) then LFields:= ';';
    var LField: string:= (if LProperty.ReadsField then LowerCase(LProperty.ReadName) else ANY_FIELD) + ';';
    if not LFields.Contains(';' + LField) then FNames.AddOrSetValue(LowerCase(LProperty.Name), LFields + LField);
  end;
  LoadAccess;
end;

destructor TSelfRun.Destroy;
begin
  FIndexOf.Free;
  FFound.Free;
  FOpen.Free;
  FHidden.Free;
  FNames.Free;
  FProperties.Free;
  inherited;
end;

procedure TSelfRun.LoadAccess;
begin
  PathQuery(FScope.Paths.Ctx, SQL_OPEN,
    procedure(ARow: TArray<string>)
    begin
      FOpen.AddOrSetValue(StrToInt64(ARow[0]), True);
    end);
  PathQuery(FScope.Paths.Ctx, SQL_HIDDEN,
    procedure(ARow: TArray<string>)
    var
      LHidden: THidden;
    begin
      LHidden.IsStrict:= ARow[1].StartsWith('strict');
      LHidden.IsProtected:= ARow[1].EndsWith('protected');
      LHidden.Path:= ARow[2];
      FHidden.AddOrSetValue(StrToInt64(ARow[0]), LHidden);
    end);
end;

{ The compiler passes over a member that the routine may not use. }
function TSelfRun.IsVisible(ARoutine: TPathRoutine; const AMember: TFlowMember): Boolean;
var
  LHidden: THidden;
begin
  if not FHidden.TryGetValue(AMember.Id, LHidden) then Exit(True);
  var LOwn: Int64:= FScope.ClassOf(ARoutine.Id);
  if (LOwn = AMember.ClassId) or (not LHidden.IsStrict and SameText(LHidden.Path, ARoutine.Path)) then Exit(True);
  Result:= LHidden.IsProtected and (LOwn <> 0) and FScope.DescendsFrom(LOwn, AMember.ClassId);
end;

{ By the names alone: can AProperty stand on AField? }
function TSelfRun.MayPair(const AProperty, AField: string): Boolean;
var
  LFields: string;
begin
  Result:= FNames.TryGetValue(AProperty, LFields) and (LFields.Contains(';' + AField + ';') or LFields.Contains(ANY_FIELD));
end;

{ The field a getter returns when it does nothing else. }
function TSelfRun.BehindGetter(const AProperty: TClassProperty): TFlowMember;
var
  LRoutine: TPathRoutine;
begin
  Result:= Default(TFlowMember);
  if FOpen.ContainsKey(AProperty.ReadId) or not FScope.Paths.Find(AProperty.ReadId, LRoutine) then Exit;
  var LBody: TTSNode:= FScope.Paths.Body(LRoutine);
  if LBody.IsNull then Exit;
  var LMatch: TMatch:= TRegEx.Match(FScope.Text(LRoutine, LBody), GETTER, [roIgnoreCase]);
  if not LMatch.Success or not FScope.FindMember(AProperty.ClassId, LMatch.Groups[1].Value, Result) or (Result.Kind <> KIND_FIELD) then
    Result:= Default(TFlowMember);
end;

{ The object a bare name belongs to. }
function TSelfRun.HolderOf(ARoutine: TPathRoutine; const ANode: TTSNode; const AName: string; out AMember: TFlowMember): TPlace;
var
  LLocal: TFlowLocal;
begin
  Result:= Default(TPlace);
  AMember:= Default(TFlowMember);
  for var LEntity: TTSNode in FScope.WithsAround(ARoutine, ANode) do
  begin
    var LType: TFlowType:= FScope.TypeOf(ARoutine, LEntity);
    if LType.ClassId = 0 then Exit;
    if FScope.FindMember(LType.ClassId, AName, AMember) and IsVisible(ARoutine, AMember) then
    begin
      Result.Holder:= 'with ' + UIntToStr(LEntity.StartByte);
      Result.HolderText:= FScope.Text(ARoutine, LEntity);
      Result.IsWith:= True;
      Exit;
    end;
    if not MatchText(FScope.OutsideOf(LType.ClassId), EMPTY_BASES) then Exit;
  end;
  if SameText(AName, WORD_RESULT) or FScope.FindLocal(ARoutine, AName, LLocal) then Exit;
  if FScope.FindMember(FScope.ClassOf(ARoutine.Id), AName, AMember) then Result.Holder:= WORD_SELF;
end;

function TSelfRun.PlaceOf(ARoutine: TPathRoutine; const ANode: TTSNode): TPlace;
var
  LMember: TFlowMember;
begin
  Result:= Default(TPlace);
  if ANode.IsNull then Exit;
  LMember:= Default(TFlowMember);
  if ANode.NodeType = V210_IDENT then Result:= HolderOf(ARoutine, ANode, FScope.Text(ARoutine, ANode), LMember)
  else if ANode.NodeType = V210_DOT then
  begin
    var LOwner: TTSNode:= ANode.ChildByField(V210_F_LHS);
    if not LOwner.IsNull and (LOwner.NodeType = V210_IDENT) and
      FScope.FindMember(FScope.TypeOf(ARoutine, LOwner).ClassId, FScope.Text(ARoutine, ANode.ChildByField(V210_F_RHS)), LMember) then
      Result.Holder:= LowerCase(FScope.Text(ARoutine, LOwner));
  end;
  if Result.Holder <> '' then SetField(LMember, Result);
end;

{ The field behind AMember; FieldId stays 0 when it is not known. }
procedure TSelfRun.SetField(const AMember: TFlowMember; var APlace: TPlace);
var
  LProperty: TClassProperty;
  LField: TFlowMember;
begin
  LField:= AMember;
  APlace.IsPlain:= True;
  if FProperties.TryGetValue(AMember.Id, LProperty) then
  begin
    APlace.IsProperty:= True;
    APlace.IsPlain:= LProperty.WritesField and (LProperty.WriteId = LProperty.ReadId);
    if LProperty.ReadsField then
    begin
      LField.Id:= LProperty.ReadId;
      LField.Name:= LProperty.ReadName;
    end
    else LField:= BehindGetter(LProperty);
  end
  else if AMember.Kind <> KIND_FIELD then LField:= Default(TFlowMember);
  APlace.FieldId:= LField.Id;
  APlace.FieldName:= LField.Name;
end;

{ ANode is the first name of an assignment. }
procedure TSelfRun.Look(ARoutine: TPathRoutine; const ANode: TTSNode; ALine, ACol: Integer);
var
  LRow: TSelfCopy;
  LIndex: Integer;
begin
  var LUp: TTSNode:= ANode.Parent;
  if LUp.NodeType = V210_DOT then LUp:= LUp.Parent;
  if LUp.IsNull or (LUp.NodeType <> V210_ASSIGN) then Exit;
  LRow:= Default(TSelfCopy);
  LRow.Target:= PlaceOf(ARoutine, LUp.ChildByField(V210_F_LHS));
  if (LRow.Target.Holder = '') or (LRow.Target.FieldId = 0) then Exit;
  LRow.Source:= PlaceOf(ARoutine, LUp.ChildByField(V210_F_RHS));
  var LSame: Boolean:= (LRow.Source.Holder = LRow.Target.Holder) and (LRow.Source.FieldId = LRow.Target.FieldId);
  { outside a with statement people write Caption:= FCaption to run the setter }
  var LMeant: Boolean:= not LRow.Target.IsWith and not LRow.Target.IsPlain;
  if not LSame or (LRow.Source.IsProperty = LRow.Target.IsProperty) or LMeant or FScope.Paths.IsDead(ARoutine, LUp) then Exit;
  var LKey: string:= ARoutine.Id.ToString + LRow.Target.Holder;
  if LRow.Target.IsWith and FIndexOf.TryGetValue(LKey, LIndex) then
  begin
    LRow:= FFound[LIndex];
    Inc(LRow.Count);
    FFound[LIndex]:= LRow;
    Exit;
  end;
  LRow.At:= Default(TMemberUse);
  LRow.At.Path:= ARoutine.Path;
  LRow.At.Line:= ALine;
  LRow.At.Col:= ACol;
  LRow.Routine:= ARoutine;
  LRow.Left:= FScope.Text(ARoutine, LUp.ChildByField(V210_F_LHS));
  LRow.Right:= FScope.Text(ARoutine, LUp.ChildByField(V210_F_RHS));
  LRow.Count:= 1;
  FIndexOf.AddOrSetValue(LKey, FFound.Add(LRow));
end;

{ Only the lines with a property name on one side are parsed. ARoutines: those of the file, in the order of their lines. }
procedure TSelfRun.ScanFile(const APath: string; const ARoutines: TArray<TPathRoutine>);
begin
  var LPair: TRegEx:= TRegEx.Create(PAIR, [roCompiled]);
  var LLines: TArray<string>:= FMembers.Lines(APath);
  var LNext: Integer:= 0;
  for var I: Integer:= 0 to High(LLines) do
  begin
    while (LNext <= High(ARoutines)) and (ARoutines[LNext].Line <= I + 1) do Inc(LNext);
    if (LNext = 0) or not LLines[I].Contains(':=') then Continue;
    for var LMatch: TMatch in LPair.Matches(LLines[I]) do
    begin
      var LLeft: string:= LowerCase(LMatch.Groups[1].Value);
      var LRight: string:= LowerCase(LMatch.Groups[2].Value);
      LLeft:= LLeft.Substring(LLeft.LastIndexOf('.') + 1);
      LRight:= LRight.Substring(LRight.LastIndexOf('.') + 1);
      if (LLeft = LRight) or not (MayPair(LLeft, LRight) or MayPair(LRight, LLeft)) then Continue;
      for var K: Integer:= LNext - 1 downto Max(0, LNext - LOOK_BACK) do
      begin
        var LNode: TTSNode:= FScope.Paths.NodeAt(ARoutines[K], I + 1, LMatch.Index);
        if LNode.IsNull then Continue;
        Look(ARoutines[K], LNode, I + 1, LMatch.Index);
        Break;
      end;
    end;
  end;
end;

function TSelfRun.Run: TArray<TLintFinding>;
begin
  Result:= nil;
  var LOfFile: TArray<TPathRoutine>:= nil;
  { sorted by file and line }
  for var LRoutine: TPathRoutine in FScope.Paths.Routines do
  begin
    if (LOfFile <> nil) and not SameText(LOfFile[0].Path, LRoutine.Path) then
    begin
      ScanFile(LOfFile[0].Path, LOfFile);
      LOfFile:= nil;
    end;
    LOfFile:= LOfFile + [LRoutine];
  end;
  if LOfFile <> nil then ScanFile(LOfFile[0].Path, LOfFile);
  for var LRow: TSelfCopy in FFound do
  begin
    var LMore: string:= if LRow.Count > 1 then Format(MSG_MORE, [LRow.Count - 1]) else '';
    var LProperty: string:= if LRow.Target.IsProperty then LRow.Left else LRow.Right;
    var LText: string:= if LRow.Target.IsWith then Format(MSG_WITH, [LRow.Left, LRow.Right, LMore, LRow.Target.HolderText, LRow.Right])
      else Format(MSG_PLAIN, [LRow.Left, LRow.Right, LRow.Target.FieldName, LProperty]);
    Result:= Result + [FMembers.Finding(RULE_SELF_ASSIGNMENT, V210_WARNING, LRow.At, LRow.Left, LRow.Routine.Name, LText)];
  end;
end;

function CopiesToItself(AMembers: TClassMembers): TArray<TLintFinding>;
begin
  var LRun: TSelfRun:= TSelfRun.Create(AMembers);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
