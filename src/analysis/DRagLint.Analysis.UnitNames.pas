unit DRagLint.Analysis.UnitNames;

{ 2.7 RULEFIX27. What one unit's own source says about a name: a variable of the unit, a field, a property, a routine, an
  enumeration value, a local of a routine. Read from the syntax tree, so it needs no index; a name it does not hold is
  "not declared here", never "does not exist". }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  ;

type
  /// <summary>Name to declared type text, both as sets of lower-case keys.</summary>
  TNameTypes = TDictionary<string, string>;

  /// <summary>The names one unit declares, by kind. All keys are lower case.</summary>
  /// <remarks>Built once from the tree; read-only afterwards. The caller owns it.</remarks>
  TUnitNames = class
  strict private
    FSource  : TBytes;
    FUnitVars: TNameTypes;
    FFields  : TNameTypes;
    FProps   : TNameTypes;
    FRoutines: TNameTypes;
    FEnums   : TDictionary<string, Boolean>;
    FWrites  : TObjectDictionary<string, TNameTypes>;
    FVarAt   : TDictionary<string, Cardinal>;
    FLocalsAt: TObjectDictionary<Cardinal, TNameTypes>; { start of a routine -> what AddLocals adds for it }
    procedure CollectLocals(const ANode: TTSNode; AInto: TNameTypes);
    function LocalsOf(const ARoutine: TTSNode): TNameTypes;
    procedure NoteNames(const ADecl: TTSNode; AInto: TNameTypes);
    procedure NoteWrites(const ANode: TTSNode; AInto: TNameTypes);
    procedure Visit(const ANode: TTSNode; AInRoutine: Boolean);
  public
    /// <summary>Reads every declaration under the tree root.</summary>
    /// <param name="ARoot">Root of the unit's tree.</param>
    /// <param name="ASrc">The bytes the tree was parsed from.</param>
    constructor Create(const ARoot: TTSNode; const ASrc: TBytes);
    /// <summary>Frees the name sets.</summary>
    destructor Destroy; override;
    /// <summary>Text of a node, trimmed.</summary>
    /// <param name="ANode">Any node of the tree.</param>
    /// <returns>'' for a null or empty node.</returns>
    function TextOf(const ANode: TTSNode): string;
    /// <summary>True when the unit declares a variable AName (not a local) above byte AAt.</summary>
    /// <param name="AName">The name, any case.</param>
    /// <param name="AAt">Byte offset of the use; a later var section is not visible there.</param>
    /// <returns>False for a constant, a local and a name of another unit.</returns>
    function IsUnitVar(const AName: string; AAt: Cardinal): Boolean;
    /// <summary>True when AName is a field of a type of this unit and no property or routine of this unit has that name.</summary>
    /// <param name="AName">The name, any case.</param>
    /// <returns>True = reading it runs no code of this unit.</returns>
    function IsPlainField(const AName: string): Boolean;
    /// <summary>True when the unit declares a routine or a property AName: reading the name may run code.</summary>
    /// <param name="AName">The name, any case, without a qualifier.</param>
    /// <returns>True for a routine, a method and a property.</returns>
    function RunsCode(const AName: string): Boolean;
    /// <summary>True when a routine of this unit called ARoutine assigns the name AName as a whole.</summary>
    /// <param name="ARoutine">Bare routine name, any case; every overload and class counts.</param>
    /// <param name="AName">The assigned name, any case.</param>
    /// <returns>False when the routine is not in this unit.</returns>
    function RoutineWrites(const ARoutine, AName: string): Boolean;
    /// <summary>Tells whether AName is an enumeration value of this unit with a value of its own.</summary>
    /// <param name="AName">The name, any case.</param>
    /// <param name="ADistinct">Out: False when the value is written as another name (`aLast = aSecond`).</param>
    /// <returns>True when the unit declares the value.</returns>
    function IsEnumValue(const AName: string; out ADistinct: Boolean): Boolean;
    /// <summary>Adds the locals and parameters visible in a routine: its own, its inline variables, those of the routines
    /// around it.</summary>
    /// <param name="ARoutine">A defProc or lambda node; null adds nothing.</param>
    /// <param name="AInto">Receives lower-case name and declared type text ('' when inferred).</param>
    procedure AddLocals(const ARoutine: TTSNode; AInto: TNameTypes);
    /// <summary>Declared type text of a field of this unit.</summary>
    /// <param name="AName">Field name, any case.</param>
    /// <returns>'' when unknown; the last declaration wins when two types have such a field.</returns>
    function FieldType(const AName: string): string;
    /// <summary>The bytes the tree was parsed from.</summary>
    property Source: TBytes read FSource;
    /// <summary>Type text of each variable of the unit.</summary>
    property UnitVars: TNameTypes read FUnitVars;
  end;

const
  /// <summary>Query predicate `(#reads-storage? @x)` / `(#reads-storage? @x "no-float")`, see ReadsStorage.</summary>
  PREDICATE_READS_STORAGE = 'reads-storage?';

/// <summary>Whether an expression only reads a stored value, so that reading it twice gives the same value and runs no code.</summary>
/// <param name="ANode">An identifier or a dotted name.</param>
/// <param name="ASource">The bytes the tree was parsed from.</param>
/// <param name="ANoFloat">True: a floating-point or Variant value does not count (X &lt;&gt; X is the test for NaN).</param>
/// <returns>True for a local, a parameter, a variable or field of this unit and a coordinate (R.Left); False for a name this
/// unit does not declare, a property, a function and every other expression.</returns>
/// <remarks>Reads the whole unit's declarations on each call: put the predicate behind one that seldom passes.</remarks>
function ReadsStorage(const ANode: TTSNode; const ASource: TBytes; ANoFloat: Boolean): Boolean;

implementation

uses
  System.StrUtils
  ;

const
  { members of TPoint, TRect, TSize: fields although the unit does not declare them }
  COORDINATES: array[0..7] of string = ('left', 'top', 'right', 'bottom', 'x', 'y', 'cx', 'cy');
  FLOAT_TYPES: array[0..11] of string = ('single', 'double', 'extended', 'real', 'real48', 'comp', 'tdatetime', 'tdate', 'ttime',
    'variant', 'olevariant', 'tfloat');

function ReadsStorage(const ANode: TTSNode; const ASource: TBytes; ANoFloat: Boolean): Boolean;
var
  Names : TUnitNames;
  Locals: TNameTypes;

  { ATop: ADot is the whole expression, so its type counts }
  function IsStored(const ADot: TTSNode; ATop: Boolean): Boolean;  // dl:ok too-many-exit-points@6b95 -- REVIEWED 2026-12-24 RULEFIX27: guard clauses, one per form that is no stored value
  var
    Name    : string;
    TypeText: string;
  begin
    if ADot.IsNull then Exit(False);
    TypeText:= '';
    if ADot.NodeType = 'identifier' then
    begin
      Name:= LowerCase(Names.TextOf(ADot));
      if not (Locals.TryGetValue(Name, TypeText) or SameText(Name, 'self')) then
      begin
        if Names.RunsCode(Name) then Exit(False);
        if Names.IsPlainField(Name) then TypeText:= Names.FieldType(Name)
        else if not (Names.IsUnitVar(Name, ADot.StartByte) and Names.UnitVars.TryGetValue(Name, TypeText)) then Exit(False);
      end;
    end
    else
    begin
      if ADot.NodeType <> 'exprDot' then Exit(False);
      var Last: TTSNode:= ADot.ChildByField('rhs');
      if Last.IsNull or (Last.NodeType <> 'identifier') or not IsStored(ADot.ChildByField('lhs'), False) then Exit(False);
      Name:= LowerCase(Names.TextOf(Last));
      if Names.IsPlainField(Name) then TypeText:= Names.FieldType(Name)
      else if Names.RunsCode(Name) or not MatchStr(Name, COORDINATES) then Exit(False);
    end;
    Result:= not (ATop and ANoFloat and MatchText(TypeText.Replace('System.', '', [rfIgnoreCase]), FLOAT_TYPES));
  end;

var
  Root   : TTSNode;
  Routine: TTSNode;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  Root:= ANode;
  Routine:= Default(TTSNode);
  while not Root.Parent.IsNull do
  begin
    Root:= Root.Parent;
    if Routine.IsNull and MatchStr(Root.NodeType, ['defProc', 'lambda']) then Routine:= Root;
  end;
  Names := TUnitNames.Create(Root, ASource);
  Locals:= TNameTypes.Create;
  try
    Names.AddLocals(Routine, Locals);
    Result:= IsStored(ANode, True);
  finally
    Locals.Free;
    Names.Free;
  end;
end;

{ `A, B: T` -- the identifiers in front of the type }
procedure TUnitNames.NoteNames(const ADecl: TTSNode; AInto: TNameTypes);
var
  TypeN: TTSNode;
begin
  TypeN:= ADecl.ChildByField('type');
  for var I: Integer:= 0 to ADecl.NamedChildCount - 1 do
  begin
    var Kid: TTSNode:= ADecl.NamedChild(I);
    if Kid.NodeType <> 'identifier' then Continue;
    if (not TypeN.IsNull) and (Kid.StartByte >= TypeN.StartByte) then Break;
    AInto.AddOrSetValue(LowerCase(TextOf(Kid)), TextOf(TypeN));
    if TypeN.IsNull then Break;   { an inferred inline variable: what follows is its value }
  end;
end;

{ The names assigned as a whole under ANode, nested routines included. }
procedure TUnitNames.NoteWrites(const ANode: TTSNode; AInto: TNameTypes);
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'assignment' then
  begin
    var Lhs: TTSNode:= ANode.ChildByField('lhs');
    if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') then AInto.AddOrSetValue(LowerCase(TextOf(Lhs)), '');
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do NoteWrites(ANode.NamedChild(I), AInto);
end;

procedure TUnitNames.Visit(const ANode: TTSNode; AInRoutine: Boolean);  // dl:ok boolean-flag-parameter@3a82 -- REVIEWED 2026-12-24 RULEFIX27: where the walk is, not a mode

  { last part of a dotted routine name }
  function RoutineKey(const AHeader: TTSNode): string;
  begin
    Result:= LowerCase(TextOf(AHeader.ChildByField('name')));
    Result:= Result.Substring(Result.LastIndexOf('.') + 1);
  end;

var
  Kind: string;
begin
  if ANode.IsNull then Exit;
  Kind:= ANode.NodeType;
  if Kind = 'declVar' then
  begin
    if AInRoutine then Exit;
    var Own: TNameTypes:= TNameTypes.Create;
    try
      NoteNames(ANode, Own);
      for var P: TPair<string, string> in Own do
      begin
        FUnitVars.AddOrSetValue(P.Key, P.Value);
        if not FVarAt.ContainsKey(P.Key) then FVarAt.Add(P.Key, ANode.StartByte);
      end;
    finally
      Own.Free;
    end;
    Exit;
  end;
  if Kind = 'declField' then NoteNames(ANode, FFields)  // dl:ok string-if-chain@ce7b -- REVIEWED 2026-12-24 RULEFIX27: one arm per node type, each with its own work
  else if Kind = 'declProp' then FProps.AddOrSetValue(LowerCase(TextOf(ANode.ChildByField('name'))), '')
  else if Kind = 'declProc' then FRoutines.AddOrSetValue(RoutineKey(ANode), '')
  else if Kind = 'declEnumValue' then
  begin
    var Dv: string:= TextOf(ANode.ChildByField('value')).TrimLeft(['=', ' ']);
    FEnums.AddOrSetValue(LowerCase(TextOf(ANode.ChildByField('name'))), (Dv = '') or CharInSet(Dv[1], ['0'..'9', '$', '-']));
  end
  else if Kind = 'defProc' then
  begin
    var Hdr: TTSNode:= ANode.ChildByField('header');
    if not Hdr.IsNull then
    begin
      var Key: string:= RoutineKey(Hdr);
      var Names: TNameTypes;
      if not FWrites.TryGetValue(Key, Names) then
      begin
        Names:= TNameTypes.Create;
        FWrites.Add(Key, Names);
      end;
      NoteWrites(ANode.ChildByField('body'), Names);
    end;
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Visit(ANode.NamedChild(I), AInRoutine or (Kind = 'defProc'));
end;

constructor TUnitNames.Create(const ARoot: TTSNode; const ASrc: TBytes);
begin
  inherited Create;
  FSource  := ASrc;
  FUnitVars:= TNameTypes.Create;
  FFields  := TNameTypes.Create;
  FProps   := TNameTypes.Create;
  FRoutines:= TNameTypes.Create;
  FEnums   := TDictionary<string, Boolean>.Create;
  FWrites  := TObjectDictionary<string, TNameTypes>.Create([doOwnsValues]);
  FVarAt   := TDictionary<string, Cardinal>.Create;
  FLocalsAt:= TObjectDictionary<Cardinal, TNameTypes>.Create([doOwnsValues]);
  Visit(ARoot, False);
end;

destructor TUnitNames.Destroy;
begin
  FVarAt.Free;
  FLocalsAt.Free;
  FWrites.Free;
  FEnums.Free;
  FRoutines.Free;
  FProps.Free;
  FFields.Free;
  FUnitVars.Free;
  inherited;
end;

function TUnitNames.TextOf(const ANode: TTSNode): string;
begin
  Result:= '';
  if ANode.IsNull or (ANode.EndByte <= ANode.StartByte) or (Integer(ANode.EndByte) > Length(FSource)) then Exit;
  Result:= Trim(TEncoding.UTF8.GetString(FSource, Integer(ANode.StartByte), Integer(ANode.EndByte) - Integer(ANode.StartByte)));
end;

function TUnitNames.IsUnitVar(const AName: string; AAt: Cardinal): Boolean;
var
  At: Cardinal;
begin
  Result:= FVarAt.TryGetValue(LowerCase(AName), At) and (At < AAt);
end;

function TUnitNames.IsPlainField(const AName: string): Boolean;
begin
  Result:= FFields.ContainsKey(LowerCase(AName)) and not RunsCode(AName);
end;

function TUnitNames.RunsCode(const AName: string): Boolean;
begin
  Result:= FProps.ContainsKey(LowerCase(AName)) or FRoutines.ContainsKey(LowerCase(AName));
end;

function TUnitNames.RoutineWrites(const ARoutine, AName: string): Boolean;
var
  Names: TNameTypes;
begin
  Result:= FWrites.TryGetValue(LowerCase(ARoutine), Names) and Names.ContainsKey(LowerCase(AName));
end;

function TUnitNames.IsEnumValue(const AName: string; out ADistinct: Boolean): Boolean;
begin
  Result:= FEnums.TryGetValue(LowerCase(AName), ADistinct);
end;

procedure TUnitNames.CollectLocals(const ANode: TTSNode; AInto: TNameTypes);
begin
  if ANode.IsNull then Exit;
  if MatchStr(ANode.NodeType, ['declVar', 'declArg', 'varDef', 'varAssignDef']) then
  begin
    NoteNames(ANode, AInto);
    Exit;
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if ANode.NamedChild(I).NodeType <> 'defProc' then CollectLocals(ANode.NamedChild(I), AInto);
end;

{ Kept: 300 anonymous methods inside each other asked for the names of all routines around them again and again. }
function TUnitNames.LocalsOf(const ARoutine: TTSNode): TNameTypes;
begin
  if FLocalsAt.TryGetValue(ARoutine.StartByte, Result) then Exit;
  Result:= TNameTypes.Create;
  FLocalsAt.Add(ARoutine.StartByte, Result);
  { the outer routines first: an inner name replaces an outer one }
  var Outer: TTSNode:= ARoutine.Parent;
  while (not Outer.IsNull) and (Outer.NodeType <> 'defProc') and (Outer.NodeType <> 'lambda') do Outer:= Outer.Parent;
  AddLocals(Outer, Result);
  CollectLocals(ARoutine, Result);
end;

procedure TUnitNames.AddLocals(const ARoutine: TTSNode; AInto: TNameTypes);
begin
  if ARoutine.IsNull then Exit;
  for var Item in LocalsOf(ARoutine) do AInto.AddOrSetValue(Item.Key, Item.Value);
end;

function TUnitNames.FieldType(const AName: string): string;
begin
  if not FFields.TryGetValue(LowerCase(AName), Result) then Result:= '';
end;

end.
