unit DRagLint.Diagnostics.UnassignedProof;

{ The proof behind the rule used-before-assignment. The definite-assignment lattice says that no path it knows assigns the
  variable. That is only as good as its knowledge of what a mention does: an argument may be filled by the callee, an
  address may be handed out, a record may set itself up in a method. This unit looks at every mention that can run before
  the read, and at the read itself, and accepts only what is a plain read of the value.

  "Before" means before the read is reached for the first time. `Sum := Sum + X` in a loop is assigned on the way back, but the
  first pass reads what was on the stack, and that is all the proof needs. }

interface

uses
  System.SysUtils,
  TreeSitter,
  DRagLint.Core.Interfaces,
  DRagLint.Analysis.Cfg,
  DRagLint.Analysis.Flow.Lattices;

type
  /// <summary>How a call passes the argument at a position; pmUnknown when the callee is not known.</summary>
  TArgModeOf = reference to function(const ACall: TTSNode; AIndex, ACount: Integer): TParamMode;

  /// <summary>What a routine of the compiler does with one of its arguments.</summary>
  TIntrinsicUse = (iuUnknown, iuReads, iuReadsAndWrites);

  /// <summary>One read the lattice calls unassigned, with what is needed to judge it.</summary>
  TUnassignedRead = record
    /// <summary>Flow graph of the routine.</summary>
    Cfg: TCfg;
    /// <summary>Variables of the routine.</summary>
    Vars: TRoutineVarTable;
    /// <summary>Source bytes of the unit.</summary>
    Src: TBytes;
    /// <summary>Block of the reading item.</summary>
    Block: Integer;
    /// <summary>Position of the reading item in its block.</summary>
    Item: Integer;
    /// <summary>Slot of the variable.</summary>
    Slot: Integer;
    /// <summary>Index of the project; nil without one.</summary>
    Store: ISymbolStore;
    /// <summary>Index of the platform library; nil without one.</summary>
    LibStore: ISymbolStore;
    /// <summary>The unit being checked, scope of the type names.</summary>
    FileId: Int64;
    /// <summary>Tells how an argument is passed; must be assigned.</summary>
    ArgMode: TArgModeOf;
  end;

/// <summary>True when the read takes the value of a variable that nothing before it can have set.</summary>
/// <param name="ARead">The read; the lattice must have found the variable unassigned on some path to it.</param>
/// <returns>False when a mention before it, or the read itself, may be something else than a plain read.</returns>
/// <remarks>Without an index a member of a variable whose type is not known is no proof.</remarks>
function UnassignedProved(const ARead: TUnassignedRead): Boolean;

/// <summary>What Write, Str, Val, Inc and the other routines without a declaration do with the argument at a position.</summary>
/// <param name="ACallee">Bare name of the called routine.</param>
/// <param name="AIndex">Position of the argument, 0 = the first.</param>
/// <returns>iuUnknown for every other routine and for a position that is only written (the S of Str).</returns>
/// <remarks>The name alone decides: the caller has to know that no routine of this name is declared.</remarks>
function IntrinsicUse(const ACallee: string; AIndex: Integer): TIntrinsicUse;

implementation

uses
  DRagLint.Core.DelphiName,
  DRagLint.Lint.InReach,
  DRagLint.Core.Model,
  DRagLint.Diagnostics.LeakProof,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.RegularExpressions, DRagLint.Core.NameRegEx;

const
  PLAIN_TYPE = '^\s*(?:System\s*\.\s*)?(?:(?:short|small|long|native|fixed)?int(?:eger|8|16|32|64)?|byte|word|(?:long|native|fixed)word|cardinal|(?:native|fixed)?uint(?:8|16|32|64)?|u?int64|dword|qword|(?:byte|word|long)?bool(?:ean)?|(?:ansi|wide)?char|p\w*char|pointer|real(?:48)?|single|double|extended|comp|currency|tdatetime|tdate|ttime|thandle|tobject)\s*;?\s*$'
    + '|^\s*(?:set\s+of|\^|\(|class\s+of|procedure|function|[-\w]+\s*\.\.)';
  PATH_STEPS: array[0..3] of string = ('exprDot', 'exprSubscript', 'exprDeref', 'exprParens');
  STATIC_ARRAY = '^\s*(?:packed\s+)?array\s*\[';
  ANY_ARRAY = '^\s*(?:packed\s+)?array\b';
  MANAGED_TYPE = '^\s*(?:(?:unicode|ansi|wide|short|utf8|rawbyte)?string|variant|olevariant|TBytes|TArray\s*<.*|array\s+of\s.*|reference\s+to\s.*|TFunc\b.*|TProc\b.*)\s*;?\s*$';
  INTERFACE_TYPE = '^\s*(?:\w+\.)*I[A-Z]\w*'; { read with the case as written }

function NodeStr(const N: TTSNode; const ASrc: TBytes): string;
begin
  Result := if N.IsNull then '' else TEncoding.UTF8.GetString(ASrc, Integer(N.StartByte), Integer(N.EndByte - N.StartByte));
end;

function IntrinsicUse(const ACallee: string; AIndex: Integer): TIntrinsicUse;
begin
  Result := iuUnknown;
  if AIndex < 0 then Exit;
  if MatchText(ACallee, ['Write', 'Writeln']) then Exit(iuReads);
  if MatchText(ACallee, ['Inc', 'Dec', 'Include', 'Exclude']) then Exit(if AIndex = 0 then iuReadsAndWrites else iuReads);
  if AIndex > 0 then Exit;
  if MatchText(ACallee, ['Str', 'Val', 'Ord', 'Chr', 'Abs', 'Sqr', 'Odd', 'Succ', 'Pred', 'Round', 'Trunc', 'Assigned']) then Exit(iuReads);
  if MatchText(ACallee, ['Dispose', 'FreeMem', 'FreeAndNil']) then Result := iuReadsAndWrites;
end;

function SameNode(const A, B: TTSNode): Boolean;
begin
  Result := not A.IsNull and not B.IsNull and (A.StartByte = B.StartByte) and (A.EndByte = B.EndByte);
end;

{ True when Delphi starts a variable of this type as empty. }
function StartsEmpty(const ATypeText: string): Boolean;
begin
  Result := TRegEx.IsMatch(ATypeText, MANAGED_TYPE, [roIgnoreCase]) or TRegEx.IsMatch(ATypeText, INTERFACE_TYPE);
end;

type
  TTypeRef = record
    Store: ISymbolStore;
    Sym  : TSymbol;
  end;

function UnassignedProved(const ARead: TUnassignedRead): Boolean;  // dl:ok routine-nesting-depth@484e -- REVIEWED 2026-12-25: FLOWPREC29: the nested routines share the graph, the slot and what was seen so far; outside they would each take the same six parameters
var
  Seen    : TDictionary<Cardinal, Boolean>; { start of every mention inside the graph }
  VarText : string;                         { declared type }
  NameWord: TRegEx;                         { the name as a word }
  ElementMayBeEmpty: Boolean;               { of an own array: an element holds no garbage }
  WholeMayBeEmpty: Boolean;                 { the variable as a whole may hold no garbage }
  IsRecord: Boolean;                        { the declared type is a record }
  Changed : Boolean;                        { the item being looked at changes the variable from its old value: Inc(X) }
  Passable: Boolean;                        { the read may be left out where it stands }
  IsArray : Boolean;                        { a static array: its name alone may stand for its address }

  function IsVar(const N: TTSNode): Boolean;
  begin
    if N.IsNull or (N.NodeType <> 'identifier') then Exit(False);
    { &Name is Name }
    Result := ARead.Vars.IndexOfAt(NodeText(N, ARead.Src).TrimLeft(['&']), Integer(N.StartByte)) = ARead.Slot;
  end;

  { The declarations a type name can mean: the project's own, else the library's. A name with its unit means the one there. }
  function TypesOf(const AText: string): TArray<TTypeRef>;
  begin
    Result := nil;
    if ARead.Store = nil then Exit;
    var Bare: string := TRegEx.Replace(AText, '<.*$', '', [roSingleLine]).Trim;
    if not HasNameForm(Bare, True) then Exit;
    var Home: string := if Bare.Contains('.') then Bare.Substring(0, Bare.LastIndexOf('.')) else '';
    Bare := Bare.Substring(Bare.LastIndexOf('.') + 1);
    for var From: ISymbolStore in [ARead.Store, ARead.LibStore] do
    begin
      if (From = nil) or (Result <> nil) then Continue;
      for var Sym: TSymbol in From.FindSymbolsByNameAnyCase(Bare) do
        if (Sym.Kind in [skClass, skRecord, skInterface, skEnum, skTypeAlias, skClassRef]) and not Sym.IsHelper
           and not IsHiddenFrom(Sym, if From = ARead.Store then ARead.FileId else IN_LIBRARY)
           and (if Home = '' then UnitIsSeen(ARead.Store, ARead.FileId, From.GetFilePath(Sym.FileId))
                else SameText(TPath.GetFileNameWithoutExtension(From.GetFilePath(Sym.FileId)), Home)) then
        begin
          var Ref: TTypeRef;
          Ref.Store := From;
          Ref.Sym   := Sym;
          Result := Result + [Ref];
        end;
    end;
  end;

  { The type that a name like TABC = _ABC stands for. The second name is looked for in the unit of the first: the unit of the
    variable may see another type of that name. }
  function BehindName(const ATypeText: string): string;
  const
    MAX_NAMES = 8;
  begin
    Result := ATypeText;
    var Plain: TRegEx := TRegEx.Create(PLAIN_TYPE, [roIgnoreCase]);
    for var I: Integer := 1 to MAX_NAMES do
    begin
      var Types: TArray<TTypeRef> := TypesOf(Result);
      if (Length(Types) <> 1) or (Types[0].Sym.Kind <> skTypeAlias) then Exit;
      var Target: string := Types[0].Sym.Signature.Trim;
      if StartsText('type ', Target) then Target := Target.Substring(Length('type ')).Trim;
      if Plain.IsMatch(Target) then Exit(Target);
      if not Target.Contains('.') then
        Target := TPath.GetFileNameWithoutExtension(Types[0].Store.GetFilePath(Types[0].Sym.FileId)) + '.' + Target;
      if TypesOf(Target) = nil then Exit;
      Result := Target;
    end;
  end;

  { True when a variable of the type holds nothing but what Delphi starts as empty, or when the type is not known well enough to say no. }
  function MayStartEmpty(const ATypeText: string): Boolean;  // dl:ok too-many-exit-points@fdf1 -- REVIEWED 2026-12-25 FLOWPREC29: one guard per kind of node or symbol; each answers the question, a single exit would only nest them
  begin
    if StartsEmpty(ATypeText) then Exit(True);
    if TRegEx.IsMatch(ATypeText, PLAIN_TYPE, [roIgnoreCase]) then Exit(False);
    var Types: TArray<TTypeRef> := TypesOf(ATypeText);
    if Types = nil then Exit(True);
    Result := False;
    for var Ref: TTypeRef in Types do
      case Ref.Sym.Kind of
        skInterface: Exit(True);
        skTypeAlias: if StartsEmpty(Ref.Sym.Signature) or (Ref.Sym.Signature.Trim = '') then Exit(True);
        skRecord:
        begin
          var Garbage: Boolean := False;
          for var Member: TSymbol in Ref.Store.FindAllChildSymbols(Ref.Sym.Id) do
            if (Member.Kind = skField) and (Member.Signature.Trim <> '') and not StartsEmpty(Member.Signature) then Garbage := True;
          if not Garbage then Exit(True);
        end;
      end;
  end;

  { True when reading AMember of a variable of this type reads what the variable itself holds: a member of an object or of
    a pointer (the reference is garbage), or a field of a record that Delphi does not start as empty. }
  function MemberIsRead(const AMember: string): Boolean;
  begin
    if TRegEx.IsMatch(VarText, '^\s*\^') then Exit(True);
    var Types: TArray<TTypeRef> := TypesOf(VarText);
    Result := Types <> nil;
    for var Ref: TTypeRef in Types do
    begin
      var T: TSymbol := Ref.Sym;
      if T.Kind = skTypeAlias then
      begin
        if not T.Signature.Trim.StartsWith('^') then Exit(False);
        Continue;
      end;
      if T.Kind not in [skClass, skRecord] then Exit(False);
      var Member: TSymbol := Ref.Store.FindChildSymbolByName(T.Id, AMember);
      if T.Kind = skClass then
      begin
        { a class method or a constant does not look at the object }
        if (Member.Id > 0) and (Member.IsClassMethod or (Member.Kind not in [skMethod, skProperty, skField])) then Exit(False);
      end
      else if (Member.Id <= 0) or (Member.Kind <> skField) or (Member.Signature.Trim = '') or StartsEmpty(Member.Signature) then Exit(False);
    end;
  end;

  { The index binds this name to a declaration of the project: it is no routine of the compiler. }
  function IsDeclared(const AName: TTSNode): Boolean;
  begin
    Result := (ARead.Store <> nil) and (ARead.FileId > 0)
      and (ARead.Store.FindReferenceAt(ARead.FileId, Integer(AName.StartPoint.Row) + 1, Integer(AName.StartPoint.Column) + 1).SymbolId > 0);
  end;

  { ACallee is a bare name inside a method and a method of that name is in reach: it may be the one of the class or of an
    ancestor, which no lookup by name tells from a routine of a unit. The same goes for a variable of that name: a routine of a
    DLL that is bound at run time. }
  function MayBeOther(const ACallee: TTSNode): Boolean;
  begin
    if (ACallee.NodeType <> 'identifier') or (ARead.Store = nil) then Exit(False);
    for var From: ISymbolStore in [ARead.Store, ARead.LibStore] do
      if From <> nil then
      begin
        var Named: TArray<TSymbol> := From.FindSymbolsByNameAnyCase(NodeText(ACallee, ARead.Src));
        if From = ARead.Store then Named := BareInReach(ARead.Store, ARead.FileId, Named);
        for var Sym: TSymbol in Named do
          if Sym.Kind in [skMethod, skVarDecl] then Exit(True);
      end;
    Result := False;
  end;

  { AArg is argument of a call: does the callee take its value? }
  function PassedByValue(const AArg: TTSNode): Boolean;
  begin
    var Call: TTSNode := AArg.Parent.Parent;
    if Call.IsNull or (Call.NodeType <> 'exprCall') then Exit(False);
    var Args: TTSNode := Call.ChildByField('args');
    for var I: Integer := 0 to Args.NamedChildCount - 1 do
      if SameNode(Args.NamedChild(I), AArg) then
      begin
        var Callee: TTSNode := Call.ChildByField('entity');
        var Use: TIntrinsicUse := if Callee.NodeType = 'identifier' then IntrinsicUse(NodeText(Callee, ARead.Src), I) else iuUnknown;
        if (Use <> iuUnknown) and not IsDeclared(Callee) then
        begin
          if Use = iuReadsAndWrites then Changed := True;
          Exit(True);
        end;
        Exit(not MayBeOther(Callee) and (ARead.ArgMode(Call, I, Args.NamedChildCount) in [pmValue, pmConst]));
      end;
    Result := False;
  end;

  { False for two types of one name, a record and a class: which one it is decides whether a part is the variable's own. }
  function AreOneKind(const ATypes: TArray<TTypeRef>): Boolean;
  begin
    Result := True;
    for var T: TTypeRef in ATypes do
      if T.Sym.Kind <> ATypes[0].Sym.Kind then Exit(False);
  end;

  { One mention of the variable. }
  function PlainRead(const N: TTSNode): Boolean;  // dl:ok too-many-exit-points@802b -- REVIEWED 2026-12-25 FLOWPREC29: one guard per kind of node or symbol; each answers the question, a single exit would only nest them
  begin
    var Path: TTSNode := N;
    var First: Boolean := True;
    var Through: Boolean := False; { the path goes through a reference, so what stands at its end is not the variable's own storage }
    while MatchStr(Path.Parent.NodeType, PATH_STEPS) do
    begin
      var Up: TTSNode := Path.Parent;
      if (Up.NodeType = 'exprDot') and SameNode(Up.ChildByField('rhs'), Path) then Break;
      if (Up.NodeType = 'exprSubscript') and not SameNode(Up.ChildByField('entity'), Path) then Break;
      if First and (Up.NodeType = 'exprDot') then
      begin
        if not MemberIsRead(NodeStr(Up.ChildByField('rhs'), ARead.Src).Trim) then Exit(False);
        var Types: TArray<TTypeRef> := TypesOf(VarText);
        if not AreOneKind(Types) then Exit(False);
        Through := (Types <> nil) and (Types[0].Sym.Kind <> skRecord);
        First := False;
      end
      else if First and (Up.NodeType = 'exprSubscript') then
      begin
        { an element of an own array of plain values; anything else in brackets is not judged }
        if not IsArray or ElementMayBeEmpty then Exit(False);
        First := False;
      end
      else if First and (Up.NodeType = 'exprDeref') then
      begin
        Through := True;
        First := False;
      end;
      Path := Up;
    end;
    if First and (IsArray or WholeMayBeEmpty) then Exit(False);
    if Through then Exit(True);
    var Around: TTSNode := Path.Parent;
    { a record goes to a const parameter as its address, and an API behind it writes there }
    if Around.NodeType = 'exprArgs' then Exit(not (First and IsRecord) and PassedByValue(Path));
    if (Around.NodeType = 'exprUnary') and (Around.ChildByField('operator').NodeType = 'kAt') then Exit(False);
    if MatchStr(Around.NodeType, ['with', 'exprArgNamed']) then Exit(False);
    if (Around.NodeType = 'exprCall') and not First then Exit(False);
    { a part of the variable that is written }
    Result := (Around.NodeType <> 'assignment') or not SameNode(Around.ChildByField('lhs'), Path);
  end;

  { Every mention of the variable below N is a plain read; the variable itself as target of an assignment is none. }
  function OnlyReads(const N: TTSNode): Boolean;
  begin
    if N.IsNull then Exit(True);
    var K: string := N.NodeType;
    if K = 'identifier' then
    begin
      if not IsVar(N) then Exit(True);
      Seen.AddOrSetValue(N.StartByte, True);
      if (N.Parent.NodeType = 'assignment') and SameNode(N.Parent.ChildByField('lhs'), N) then Exit(True);
      Exit(PlainRead(N));
    end;
    if (K = 'lambda') or (K = 'defProc') then Exit(not NameWord.IsMatch(NodeStr(N, ARead.Src)));
    Result := True;
    for var I: Integer := 0 to N.NamedChildCount - 1 do
    begin
      var Sub: TTSNode := N.NamedChild(I);
      if (K = 'exprDot') and SameNode(N.ChildByField('rhs'), Sub) and (Sub.NodeType = 'identifier') then Continue;
      if (K = 'exprArgNamed') and not SameNode(N.ChildByField('value'), Sub) then Continue;
      if not OnlyReads(Sub) then Result := False;
    end;
  end;

  function ItemOnlyReads(const AItem: TCfgItem): Boolean;
  begin
    if AItem.Opaque or AItem.WithEntity then
    begin
      OnlyReads(AItem.Node);
      Exit(not NameWord.IsMatch(NodeStr(AItem.Node, ARead.Src)));
    end;
    Result := OnlyReads(AItem.Node);
    { `inherited;` passes on every parameter, an out parameter included }
    if Result and (ARead.Vars.Get(ARead.Slot).Kind = vkParamOut) then
      Result := not TRegEx.IsMatch(NodeStr(AItem.Node, ARead.Src), '\binherited\s*(?:;|\)|$)', [roIgnoreCase]);
  end;

  { True when the routine mentions the variable where the graph has no item. }
  function MentionedElsewhere(const N: TTSNode): Boolean;
  begin
    var K: string := N.NodeType;
    if K = 'identifier' then Exit(IsVar(N) and not Seen.ContainsKey(N.StartByte));
    if StartsText('decl', K) or (K = 'varAssignDef') then Exit(False);
    Result := False;
    for var I: Integer := 0 to N.NamedChildCount - 1 do
    begin
      var Sub: TTSNode := N.NamedChild(I);
      if (K = 'exprDot') and SameNode(N.ChildByField('rhs'), Sub) then Continue;
      if (K = 'exprArgNamed') and not SameNode(N.ChildByField('value'), Sub) then Continue;
      if (Sub.NodeType = 'defProc') or (Sub.NodeType = 'lambda') or (Sub.NodeType = 'asm') or Sub.IsError then
      begin
        if NameWord.IsMatch(NodeStr(Sub, ARead.Src)) then Exit(True);
      end
      else if MentionedElsewhere(Sub) then Exit(True);
    end;
  end;

  { AItem gives the variable a value, as a whole or in part, other than through a call. }
  function Assigns(const AItem: TCfgItem): Boolean;
  begin
    Result := (AItem.Node.NodeType = 'assignment')
      and ((AssignmentTargetIndex(AItem.Node, ARead.Src, ARead.Vars) = ARead.Slot) or (AssignmentBaseIndex(AItem.Node, ARead.Src, ARead.Vars) = ARead.Slot));
  end;

  { ABlock starts with a value in the variable: it is the control variable of a for..in. }
  function EntersAssigned(ABlock: Integer): Boolean;
  var
    Must, May: TArray<Boolean>;
  begin
    SetLength(Must, ARead.Vars.Count);
    SetLength(May, ARead.Vars.Count);
    ApplyEntryDefs(ARead.Cfg.Blocks[ABlock], ARead.Vars, Must, May, True);
    Result := May[ARead.Slot];
  end;

  { The variable stands where N evaluates it whatever the rest of N says: not behind `and` or `or` and in no branch of an if
    expression. }
  function ReadAtOnce(const N: TTSNode): Boolean;
  begin
    if N.IsNull then Exit(False);
    if N.NodeType = 'identifier' then Exit(IsVar(N));
    var Op: TTSNode := N.ChildByField('operator');
    var StopsEarly: Boolean := not Op.IsNull and MatchStr(Op.NodeType, ['kAnd', 'kOr']);
    Result := False;
    for var I: Integer := 0 to N.NamedChildCount - 1 do
    begin
      var Sub: TTSNode := N.NamedChild(I);
      if StopsEarly and SameNode(N.ChildByField('rhs'), Sub) then Continue;
      if (N.NodeType = 'exprIf') and not SameNode(N.ChildByField('condition'), Sub) then Continue;
      if ReadAtOnce(Sub) then Exit(True);
    end;
  end;

  { The blocks that AFrom leads to, forwards or backwards, on ways without the read: through its block only when the read
    can be left out there, as in `(I > 0) and (Last < X)`. }
  function LeadsTo(AFrom: Integer; ABack: Boolean): TArray<Boolean>;
  begin
    SetLength(Result, ARead.Cfg.BlockCount);
    var Work: TStack<Integer> := TStack<Integer>.Create;
    try
      Work.Push(AFrom);
      while Work.Count > 0 do
      begin
        var B: TCfgBlock := ARead.Cfg.Blocks[Work.Pop];
        for var P: Integer in (if ABack then B.Pred else B.Succ) do
          if not Result[P] and (Passable or (P <> ARead.Block)) then
          begin
            Result[P] := True;
            Work.Push(P);
          end;
      end;
    finally
      Work.Free;
    end;
  end;

  { The blocks that can run before the read is reached for the first time: a way back from behind the read does not count. }
  function BlocksBefore: TArray<Boolean>;
  begin
    Result := LeadsTo(ARead.Block, True);
    var After: TArray<Boolean> := LeadsTo(ARead.Cfg.EntryIdx, False);
    After[ARead.Cfg.EntryIdx] := True;
    for var B: Integer := 0 to High(Result) do Result[B] := Result[B] and After[B];
  end;

begin
  Result := False;
  if ARead.Cfg.Skipped or ARead.Vars.Get(ARead.Slot).Captured then Exit;
  VarText := BehindName(ARead.Vars.Get(ARead.Slot).TypeText);
  NameWord := TRegEx.Create('(?<![\w.])&?' + TRegEx.Escape(ARead.Vars.Get(ARead.Slot).Name) + '\b', [roIgnoreCase]);
  IsArray := TRegEx.IsMatch(VarText, STATIC_ARRAY, [roIgnoreCase]);
  ElementMayBeEmpty := StartsEmpty(TRegEx.Replace(VarText, '^.*\bof\s+', '', [roIgnoreCase, roSingleLine]));
  WholeMayBeEmpty := MayStartEmpty(VarText);
  IsRecord := False;
  for var T: TTypeRef in TypesOf(VarText) do
    if T.Sym.Kind = skRecord then IsRecord := True;
  var AnyArray: TRegEx := TRegEx.Create(ANY_ARRAY, [roIgnoreCase]);
  if not IsArray then
    for var T: TTypeRef in TypesOf(VarText) do
      if (T.Sym.Kind = skTypeAlias) and AnyArray.IsMatch(T.Sym.Signature) then Exit;
  Passable := not ReadAtOnce(ARead.Cfg.Blocks[ARead.Block].Items[ARead.Item].Node);
  Seen := TDictionary<Cardinal, Boolean>.Create;
  try
    var Before: TArray<Boolean> := BlocksBefore;
    for var B: Integer := 0 to ARead.Cfg.BlockCount - 1 do
    begin
      if (Before[B] or (B = ARead.Block)) and EntersAssigned(B) then Exit;
      for var I: Integer := 0 to ARead.Cfg.Blocks[B].Items.Count - 1 do
      begin
        Changed := False;
        var Reads: Boolean := ItemOnlyReads(ARead.Cfg.Blocks[B].Items[I]);
        var IsRead: Boolean := (B = ARead.Block) and (I = ARead.Item);
        var Earlier: Boolean := (Before[B] and not IsRead) or (B = ARead.Block) and (I < ARead.Item);
        if (IsRead or Earlier) and not Reads then Exit;
        if Earlier and (Changed or Assigns(ARead.Cfg.Blocks[B].Items[I])) then Exit;
      end;
    end;
    Result := not MentionedElsewhere(ARead.Cfg.RoutineNode);
  finally
    Seen.Free;
  end;
end;

end.