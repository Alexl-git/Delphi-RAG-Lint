unit DRagLint.Analysis.OutParams;

{ Which var parameters of a routine never bring a value in: every path to the end of the routine writes the whole parameter before
  anything reads it. The question is liveness: such a parameter is live where the routine returns (the caller looks at it) and is
  not live where it starts. }

interface

uses
  System.SysUtils
  , TreeSitter
  ;

type
  /// <summary>A var parameter whose value on entry no path reads.</summary>
  TOutParam = record
    /// <summary>The parameter as written.</summary>
    Name: string;
    /// <summary>The type as written.</summary>
    TypeText: string;
    /// <summary>1-based line of its declaration in the routine that has the body.</summary>
    Line: Integer;
    /// <summary>1-based line of the routine that has the body.</summary>
    RoutineLine: Integer;
  end;

/// <summary>The var parameters under ARoot that could be out parameters.</summary>
/// <param name="ARoot">The root of a parsed unit.</param>
/// <param name="ASrc">The bytes that were parsed.</param>
/// <returns>One row per parameter, in source order. A routine with assembler, with a with statement or whose control flow is not
/// understood gives none; neither does a parameter that a nested routine uses or that is passed on to another routine first.</returns>
/// <remarks>Answers for the body only. Whether the signature may change (virtual methods, interfaces, events) is the caller's question.</remarks>
function OutParamCandidates(const ARoot: TTSNode; const ASrc: TBytes): TArray<TOutParam>;

implementation

uses
  System.Generics.Collections
  , DRagLint.Analysis.Cfg
  , DRagLint.Analysis.DataFlow
  , DRagLint.Analysis.Flow.Lattices
  ;

const
  N_ROUTINE = 'defProc';
  N_ASSIGN  = 'assignment';

{ True when a statement of the routine gives the whole variable a value; a routine that only raises has none. False also when a
  with statement hides what is read. }
function IsWritten(ACfg: TCfg; AVars: TRoutineVarTable; const ASrc: TBytes; ASlot: Integer): Boolean;
begin
  Result:= False;
  for var LBlock: TCfgBlock in ACfg.Blocks do
    for var LItem: TCfgItem in LBlock.Items do
    begin
      if LItem.Opaque then Exit(False);
      if (LItem.Node.NodeType = N_ASSIGN) and (AssignmentTargetIndex(LItem.Node, ASrc, AVars) = ASlot) then Result:= True;
    end;
end;

procedure CheckRoutine(const ARoutine: TTSNode; const ASrc: TBytes; AInto: TList<TOutParam>);
var
  LIn, LOut: TArray<TArray<Boolean>>;
begin
  var LVars: TRoutineVarTable:= nil;
  var LCfg: TCfg:= TCfgBuilder.Build(ARoutine, ASrc, True);
  try
    LVars:= TRoutineVarTable.Build(ARoutine, ASrc);
    var LAsked: Boolean:= False;
    for var LSlot: Integer:= 0 to LVars.Count - 1 do
      if LVars.Get(LSlot).Kind = vkParamVar then LAsked:= True;
    if LCfg.Skipped or not LAsked then Exit;
    if not TDataFlowSolver<TArray<Boolean>>.Solve(LCfg, TLiveness.Create(LVars, ASrc), LIn, LOut) then Exit;
    for var LSlot: Integer:= 0 to LVars.Count - 1 do
    begin
      var LVar: TRoutineVar:= LVars.Get(LSlot);
      if (LVar.Kind <> vkParamVar) or LVar.Captured or (LVar.TypeText = '') or LIn[LCfg.EntryIdx][LSlot] then Continue;
      if not IsWritten(LCfg, LVars, ASrc, LSlot) then Continue;
      var LRow: TOutParam;
      LRow.Name:= LVar.Display;
      LRow.TypeText:= LVar.TypeText;
      LRow.Line:= LVar.DeclLine;
      LRow.RoutineLine:= Integer(ARoutine.StartPoint.Row) + 1;
      AInto.Add(LRow);
    end;
  finally
    LVars.Free;
    LCfg.Free;
  end;
end;

procedure Walk(const ANode: TTSNode; const ASrc: TBytes; AInto: TList<TOutParam>);
begin
  if ANode.NodeType = N_ROUTINE then CheckRoutine(ANode, ASrc, AInto);
  for var LChild: Integer:= 0 to ANode.NamedChildCount - 1 do
    Walk(ANode.NamedChild(LChild), ASrc, AInto);
end;

function OutParamCandidates(const ARoot: TTSNode; const ASrc: TBytes): TArray<TOutParam>;
begin
  var LRows: TList<TOutParam>:= TList<TOutParam>.Create;
  try
    if not ARoot.IsNull then Walk(ARoot, ASrc, LRows);
    Result:= LRows.ToArray;
  finally
    LRows.Free;
  end;
end;

end.