unit DRagLint.Diagnostics.UnassignedProof;

{ The proof behind the rule used-before-assignment. The definite-assignment lattice says that no path it knows assigns the
  variable. That is only as good as its knowledge of what a mention does: an argument may be filled by the callee, an
  address may be handed out, a record may set itself up in a method. This unit looks at every mention that can run before
  the read, and at the read itself, and accepts only what is a plain read of the value. }

interface

uses
  System.SysUtils,
  TreeSitter,
  DRagLint.Core.Model,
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
/// <param name="ARead">The read; the lattice must have found the variable unassigned on every path to it.</param>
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
  System.StrUtils,
  System.Generics.Collections,
  System.RegularExpressions;

const
  PATH_STEPS: array[0..3] of string = ('exprDot', 'exprSubscript', 'exprDeref', 'exprParens');
  STATIC_ARRAY = '^\s*(?:packed\s+)?array\s*\[';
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

function UnassignedProved(const ARead: TUnassignedRead): Boolean;
var
  Seen    : TDictionary<Cardinal, Boolean>; { start of every mention inside the graph }
  VarText : string;                         { declared type }
  Pattern : string;                         { the name as a word }
  IsArray : Boolean;                        { a static array: its name alone may stand for its address }

  function IsVar(const N: TTSNode): Boolean;
  begin
    if N.IsNull or (N.NodeType <> 'identifier') then Exit(False);
    { &Name is Name }
    Result := ARead.Vars.IndexOfAt(NodeText(N, ARead.Src).TrimLeft(['&']), Integer(N.StartByte)) = ARead.Slot;
  end;

  { The declarations a type name can mean: the project's own, else the library's. }
  function TypesOf(const AText: string): TArray<TTypeRef>;
  begin
    Result := nil;
    if ARead.Store = nil then Exit;
    var Bare: string := TRegEx.Replace(AText, '<.*$', '', [roSingleLine]).Trim;
    Bare := Bare.Substring(Bare.LastIndexOf('.') + 1);
    if not IsValidIdent(Bare) then Exit;
    for var From: ISymbolStore in [ARead.Store, ARead.LibStore] do
    begin
      if (From = nil) or (Result <> nil) then Continue;
      for var Sym: TSymbol in From.FindSymbolsByNameAnyCase(Bare) do
        if (Sym.Kind in [skClass, skRecord, skInterface, skEnum, skTypeAlias, skClassRef]) and not Sym.IsHelper then
        begin
          var Ref: TTypeRef;
          Ref.Store := From;
          Ref.Sym   := Sym;
          Result := Result + [Ref];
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
      if not (T.Kind in [skClass, skRecord]) then Exit(False);
      var Member: TSymbol := Ref.Store.FindChildSymbolByName(T.Id, AMember);
      if T.Kind = skClass then
      begin
        { a class method or a constant does not look at the object }
        if (Member.Id > 0) and (Member.IsClassMethod or not (Member.Kind in [skMethod, skProperty, skField])) then Exit(False);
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
        if (Callee.NodeType = 'identifier') and (IntrinsicUse(NodeText(Callee, ARead.Src), I) <> iuUnknown) and not IsDeclared(Callee) then Exit(True);
        Exit(ARead.ArgMode(Call, I, Args.NamedChildCount) in [pmValue, pmConst]);
      end;
    Result := False;
  end;

  { One mention of the variable. }
  function PlainRead(const N: TTSNode): Boolean;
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
        Through := (Types = nil) or (Types[0].Sym.Kind <> skRecord);
        First := False;
      end
      else if First and (Up.NodeType = 'exprSubscript') then
      begin
        { an element of an own array of plain values; anything else in brackets is not judged }
        if not IsArray or StartsEmpty(TRegEx.Replace(VarText, '^.*\bof\s+', '', [roIgnoreCase, roSingleLine])) then Exit(False);
        First := False;
      end
      else if First and (Up.NodeType = 'exprDeref') then
      begin
        Through := True;
        First := False;
      end;
      Path := Up;
    end;
    if First and IsArray then Exit(False);
    if Through then Exit(True);
    var Around: TTSNode := Path.Parent;
    if Around.NodeType = 'exprArgs' then Exit(PassedByValue(Path));
    if (Around.NodeType = 'exprUnary') and (Around.ChildByField('operator').NodeType = 'kAt') then Exit(False);
    if (Around.NodeType = 'with') or (Around.NodeType = 'exprArgNamed') then Exit(False);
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
    if (K = 'lambda') or (K = 'defProc') then Exit(not TRegEx.IsMatch(NodeStr(N, ARead.Src), Pattern, [roIgnoreCase]));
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
      Exit(not TRegEx.IsMatch(NodeStr(AItem.Node, ARead.Src), Pattern, [roIgnoreCase]));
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
        if TRegEx.IsMatch(NodeStr(Sub, ARead.Src), Pattern, [roIgnoreCase]) then Exit(True);
      end
      else if MentionedElsewhere(Sub) then Exit(True);
    end;
  end;

  { The blocks from which the block of the read can be reached. }
  function BlocksBefore: TArray<Boolean>;
  begin
    SetLength(Result, ARead.Cfg.BlockCount);
    var Work: TStack<Integer> := TStack<Integer>.Create;
    try
      Work.Push(ARead.Block);
      while Work.Count > 0 do
        for var P: Integer in ARead.Cfg.Blocks[Work.Pop].Pred do
          if not Result[P] then
          begin
            Result[P] := True;
            Work.Push(P);
          end;
    finally
      Work.Free;
    end;
  end;

begin
  Result := False;
  if ARead.Cfg.Skipped or ARead.Vars.Get(ARead.Slot).Captured then Exit;
  VarText := ARead.Vars.Get(ARead.Slot).TypeText;
  Pattern := '(?<![\w.])&?' + TRegEx.Escape(ARead.Vars.Get(ARead.Slot).Name) + '\b';
  IsArray := TRegEx.IsMatch(VarText, STATIC_ARRAY, [roIgnoreCase]);
  if not IsArray then
    for var T: TTypeRef in TypesOf(VarText) do
      if (T.Sym.Kind = skTypeAlias) and TRegEx.IsMatch(T.Sym.Signature, '^\s*(?:packed\s+)?array\b', [roIgnoreCase]) then Exit;
  Seen := TDictionary<Cardinal, Boolean>.Create;
  try
    var Before: TArray<Boolean> := BlocksBefore;
    var InLoop: Boolean := Before[ARead.Block];
    for var B: Integer := 0 to ARead.Cfg.BlockCount - 1 do
      for var I: Integer := 0 to ARead.Cfg.Blocks[B].Items.Count - 1 do
      begin
        var Reads: Boolean := ItemOnlyReads(ARead.Cfg.Blocks[B].Items[I]);
        var Matters: Boolean := if B = ARead.Block then InLoop or (I <= ARead.Item) else Before[B];
        if Matters and not Reads then Exit;
      end;
    Result := not MentionedElsewhere(ARead.Cfg.RoutineNode);
  finally
    Seen.Free;
  end;
end;

end.