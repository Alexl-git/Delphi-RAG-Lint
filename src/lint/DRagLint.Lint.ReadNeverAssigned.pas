unit DRagLint.Lint.ReadNeverAssigned;

{ The `read-never-assigned` project rule (owner request #5b, 1.40 lane flow).

  A field or a global variable that something READS but that nothing anywhere
  in the project ever assigns or creates: every read sees the default value
  (0 / nil / empty). The per-file `referenced-never-set` covers private fields
  inside one unit; this rule covers every field and every global, project-wide,
  so it runs only where the whole index is in scope (lint-all / lint-project).

  Evidence of a write, any one of which silences the symbol:
    * a 'write' ref bound to it (`X := v`, `Self.X := v`, `with O do X := v`,
      an initialization-section assignment);
    * a bound read / member-access ref whose source text is followed by `:=`
      (after any `[..]` / `.member` / `^` chain): `O.X := v` and the ref-gap G5
      hard cast `T(P).X := v`;
    * the symbol passed as an argument where the callee may take it by var /
      out: an RTL intrinsic (SetLength, Inc, Val, ...), a routine of the project
      or the platform library with a var / out parameter at that position, a
      field / variable / parameter of a procedural type (`reference to
      function(out ..)`, `procedure(var ..) of object`, inline or named) with a
      var / out parameter at that position (152b DC), or a
      callee the indexes do not know at all. A call the resolver bound to a
      routine answers from THAT routine's overload set only (owner ruling D6);
      the bare-name merge across project + library is the fallback for an
      unbound call;
    * its address taken (`@X`), also as an array of Char passed to a PChar parameter (2.8);
    * a field of a class without routines read through a cast to that class (`TLayout(X).F`,
      2.8): the class describes the memory of another one, which fills it;    * a method called on it while its type is a RECORD (`FLock.BeginRead`, 1.69
      LINT-FP2): the method gets the record itself as Self and may fill it. Also on
      an element of a static array of records and on a record inside the record.
      Not a class method (no Self) or a field read; a field of a class, pointer or unresolved
      type is never changed by a call through it. Since 2.20 also a property whose getter is a
      method, a conversion by an operator with a var parameter, and a method on a member of a
      record without a name (RunsRecordCode);
    * .InjectField('FName') in a container registration (2.20), for every field of that name;
    * the same field of a class of the same name in the same file, TInner and TInner<T> (2.20): one
      describes the memory of the other;
    * an UNBOUND ref of the same name that writes by any of the shapes above
      (the resolver left it unbound -- a write through it may be this symbol);
    * a property naming it as its `write` accessor;
    * its name in a branch of its own file that this build leaves out (2.12): the index holds no refs from there, and the
      other build may assign it;
    * a global declared with an initialiser (`G: Integer = 7`), declared
      `absolute`, or the target of an `absolute` alias.
  Never candidates: typed constants (they are initialised), record fields (a
  record is filled whole -- `R := F()`, a stream read, FillChar), published
  fields and the fields of a class's default-visibility section (the form
  loader streams them from the DFM). }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.SharedScope { TSharedScope -- a shared unit is judged by every project that lists it }
  ;

const
  /// <summary>The rule id, as `rules --json`, `--rule` and dl:ok markers spell it.</summary>
  READ_NEVER_ASSIGNED_RULE = 'read-never-assigned';

/// <summary>Runs the rule over a project index.</summary>
/// <param name="AStore">The project index; nil yields no findings.</param>
/// <param name="ALibStore">The platform library index, or nil. It answers
/// whether a library callee takes an argument by var / out; with nil a callee
/// the project does not declare counts as a possible write (no finding).</param>
/// <param name="AShared">v154 FPBATCH2: SHARED-UNIT-SCOPE. A field or global declared in a unit that other projects
/// also list is silenced when ANY of those sibling indexes holds a write ref of the same name, or (1.69 EXT-FP) a ref
/// of the symbol that writes by any shape the own project accepts -- a var / out argument, an address, SetLength; a listing
/// project whose index is missing or stale withholds the finding (it is noted as undecided). nil: the own
/// index alone decides, as before.</param>
/// <returns>One 'read-never-assigned' warning per field or global variable
/// that a ref READS and that has no write evidence anywhere in the project (see
/// the unit comment for the evidence and the exempt shapes), anchored at the
/// symbol's declaration.</returns>
/// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem</exception>
/// <remarks>
/// An UNBOUND write of a field's name (a receiver the resolver could not bind) silences the name
/// project-wide, except that when ref_receivers and ref_types give the receiver a known static type
/// that is neither the field's class nor a relative of it (type_ancestors, both directions), that
/// write no longer counts. An unknown receiver, an undecidable ancestry, a global, or an index
/// without those tables keeps the name-only rule.
/// Reads refs file by file (one query per file), and the source text
/// only of the files that hold a still-undecided ref or a would-be finding's
/// declaration. A source file that cannot be read, or whose text no longer
/// matches the index at a ref, counts as a write: the rule errs towards
/// silence.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: CategoryInReach, Copy, Default, DRagLint.Core.Encoding.TSourceFile.WasUnreadable, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByKind, DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile, DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.AddCandidate, DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.GlobalExempt (+48 more)</para>
/// <para>Returns: nil; Findings.ToArray</para>
/// <para>Complexity: 33 (cyclomatic, outer body), 385 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.WasUnreadable"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByKind"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectReadNeverAssigned(const AStore, ALibStore: ISymbolStore; const AShared: TSharedScope = nil): TArray<TLintFinding>;

implementation

uses
  DRagLint.Lint.InReach,
  DRagLint.Lint.DirectiveNames,
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils
  , System.Math
  , System.IOUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Generics.Collections
  , System.Generics.Defaults
  , FireDAC.Comp.Client
  , FireDAC.Stan.Param  { expands the inline TFDParam setters (removing it gives H2443) }
  , DRagLint.Storage.SQLite
  , DRagLint.Lint.RefTypeRules
  , DRagLint.Hover.Renderer  { ParseSignatureParams }
  ;

const
  REF_WRITE        = 'write';
  REF_READ          = 'read';
  REF_MEMBER_ACCESS = 'member-access';
  REF_CALL          = 'call';
  KIND_FIELD        = 'field';
  KIND_VAR          = 'var';
  KIND_PROPERTY     = 'property';
  VIS_PUBLISHED     = 'published';
  ANY_ARG           = -1;
  MAX_ALIAS_HOPS    = 8;     { type A = B; B = C; ..: a cycle ends here }
  NO_POS            = -1;    { BeforeReceiver: the brackets do not balance }
  CALLEE_UNKNOWN    = 0;     { nothing declares the name }
  CALLEE_ROUTINE    = 1;
  CALLEE_OTHER      = 2;     { a type (a cast) or another non-routine }
  MAX_CHAIN         = 200;   { characters read behind a name for .Member.Member or ('FName') }
  DECL_LOOKAHEAD    = 3;     { lines a declaration may span to its ';' }
  WS                = [' ', #9, #10, #13];

  { The compiler intrinsics / RTL routines that take an argument by var / out,
    as 'name:index' (index ANY_ARG: every argument). They have no declaration
    an index could answer from. }
  VAR_INTRINSICS: array[0..31] of string = (
    'setlength:0', 'inc:0', 'dec:0', 'include:0', 'exclude:0', 'initialize:0', 'finalize:0',
    'fillchar:0', 'move:1', 'str:1', 'val:1', 'val:2', 'insert:1', 'delete:0', 'new:0', 'getmem:0',
    'reallocmem:0', 'setstring:0', 'read:-1', 'readln:-1', 'blockread:-1', 'assignfile:0', 'reset:0',
    'rewrite:0', 'atomicincrement:0', 'atomicdecrement:0', 'atomicexchange:0', 'atomiccmpexchange:0', 'settextbuf:0', 'settextbuf:1',
    'getdir:1', 'createform:1'); { 2.10: Application.CreateForm(TF, F) writes F, also without a library and beside an own routine CreateForm }

  { A word before `(` that makes it a grouping, not a call. }
  NOT_CALLEES: array[0..18] of string = (
    'if', 'while', 'until', 'and', 'or', 'not', 'xor', 'div', 'mod', 'in', 'case', 'of', 'then',
    'do', 'to', 'downto', 'else', 'is', 'as');

type
  { One source file as a single string, with the offset of each line start. }
  TSrcText = class
  private
    FText  : string;
    FStarts: TArray<Integer>;
  public
    property Text: string read FText;
    property Starts: TArray<Integer> read FStarts;
    constructor Create(const ALines: TArray<string>);
    /// <summary>1-based offset of (ALine, ACol), or 0 when out of range.</summary>
    function OffsetOf(ALine, ACol: Integer): Integer;
  end;

  TWriteVerdict = (wvRead, wvWrite);

  TCollector = class
  private
    FStore, FLib : ISymbolStore;
    FTexts       : TObjectDictionary<Int64, TSrcText>;
    FCalleeModes : TDictionary<string, TArray<Boolean>>;  { CalleeKey -> union of var/out per index }
    FCalleeKnown : TDictionary<string, Integer>;          { CalleeKey -> 0 unknown, 1 routine, 2 non-routine }
    FIntrinsics  : TDictionary<string, Boolean>;          { 'name:index' }
    FNotCallees  : TDictionary<string, Boolean>;
    FBoundCalls  : TObjectDictionary<Int64, TDictionary<Integer, Int64>>;  { file -> callee-name offset -> bound symbol id }
    FBoundModes  : TDictionary<Int64, TArray<Boolean>>;   { bound routine id -> var/out per index of its overload set }
    FBoundIsCall : TDictionary<Int64, Boolean>;           { bound symbol id -> is a routine }
    function TextOf(AFileId: Int64): TSrcText;
    function ArgIsVar(AFileId: Int64; const ACallee: string; AIndex: Integer): Boolean;
    procedure LearnCallee(AFileId: Int64; const ACallee, AKey: string);
    function BoundCallee(AFileId: Int64; ASrc: TSrcText; AOffset: Integer; out AModes: TArray<Boolean>): Boolean;
    function ArgVerdict(AFileId: Int64; ASrc: TSrcText; B: Integer): TWriteVerdict;
    function RecordOf(const ATypeText: string; AFileId: Int64; out ARec: TSymbol; out AIn: ISymbolStore): Boolean;
    function HandsOverCharArray(const ARef: TReference; const ASym: TSymbol): Boolean;
    function ReadsOverlay(const ARef: TReference; const ASym: TSymbol): Boolean;
    function OpensWith(const ARef: TReference; const ASym: TSymbol): Boolean;
    function TakesText(AFileId: Int64; const ACallee: string; AIndex: Integer): Boolean;
    function IsMade(const AClass: TSymbol): Boolean;
    function IsDeclared(const AName: string): Boolean;
    function IsTypeName(AFileId: Int64; const AName: string): Boolean;
    function IsRecordByName(const ATypeText: string): Boolean;
    function ConvertsByVar(const ARec: TSymbol; const AIn: ISymbolStore): Boolean;
    function ReadsByMethod(const ARec: TSymbol; const AName: string): Boolean;
    function RunsRecordCode(const ARef: TReference; const ASym: TSymbol): Boolean;
  public
    /// <summary>The field a container registration names: InjectField('FName').</summary>
    /// <param name="ARef">A ref of the name InjectField.</param>
    /// <returns>The name in lower case; '' when no text stands there.</returns>
    function InjectedName(const ARef: TReference): string;
    /// <summary>True for a global of a procedural type in the interface section: a hook other programs set.</summary>
    function IsPublicHook(const ASym: TSymbol): Boolean;
    constructor Create(const AStore, ALibStore: ISymbolStore);
    destructor Destroy; override;
    /// <summary>Whether the ref at its source position writes (or may write) the
    /// name it spells. An unreadable or drifted file answers wvWrite.</summary>
    function Classify(const ARef: TReference): TWriteVerdict;
    /// <summary>Whether the ref calls a method on the record ASym holds, which may change it (`FLock.BeginRead`).</summary>
    /// <param name="ARef">A read ref of ASym's name, in this collector's index.</param>
    /// <param name="ASym">The field or global; its Signature is its type.</param>
    /// <returns>False for a class, pointer or unresolved type, a class method, a property or a field read.</returns>
    function CallsRecordMethod(const ARef: TReference; const ASym: TSymbol): Boolean;
    /// <summary>The declaration text after the symbol's name up to its ';'
    /// (at most DECL_LOOKAHEAD lines), lower-cased; '' when unreadable.</summary>
    function DeclTail(const ASym: TSymbol): string;
    /// <summary>Whether ARef may fill ASym although it neither assigns it nor passes it by reference.</summary>
    /// <param name="ARef">A read of the symbol.</param>
    /// <param name="ASym">The field or global variable.</param>
    /// <returns>True for a record method call, an array of Char handed to a PChar parameter (the address of the array,
    /// 2.8 PREC28-B) and a field of a class that only describes the memory of another one (`TOverlay(X).FName`).</returns>
    function MayFill(const ARef: TReference; const ASym: TSymbol): Boolean;    /// <summary>Whether the declaration has an attribute of a framework: `[Inject] FStore: IStore;`, `[Default('z')]`.</summary>
    /// <param name="ASym">The field; its position is that of the first attribute.</param>
    /// <returns>True for an attribute the compiler itself does not know ([Weak], [Unsafe], [Volatile], [Ref], [Align]): the
    /// code that reads it at run time sets the field, and no source line shows that.</returns>
    function IsFilledByAttribute(const ASym: TSymbol): Boolean;
    /// <summary>The symbol's whole declaration line, lower-cased; '' when unreadable.</summary>
    function DeclLine(const ASym: TSymbol): string;
    /// <summary>The lower-cased `write` accessor a property declaration names, or ''.</summary>
    function WriteAccessor(const AProp: TSymbol): string;
  end;

{ ---- TSrcText ----------------------------------------------------------- }

constructor TSrcText.Create(const ALines: TArray<string>);
var
  SB: TStringBuilder;
  I : Integer;
begin
  inherited Create;
  SetLength(FStarts, Length(ALines));
  SB:= TStringBuilder.Create;
  try
    for I:= 0 to High(ALines) do
    begin
      FStarts[I]:= SB.Length + 1;
      SB.Append(ALines[I]).Append(#10);
    end;
    FText:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function TSrcText.OffsetOf(ALine, ACol: Integer): Integer;
begin
  Result:= 0;
  if (ALine < 1) or (ALine > Length(Starts)) or (ACol < 1) then Exit;
  Result:= Starts[ALine - 1] + ACol - 1;
  if Result > Length(Text) then Result:= 0;
end;

{ ---- scanning helpers --------------------------------------------------- }

function SkipWsFwd(const S: string; P: Integer): Integer;
begin
  Result:= P;
  while (Result <= Length(S)) and CharInSet(S[Result], WS) do Inc(Result);
end;

function SkipWsBack(const S: string; P: Integer): Integer;
begin
  Result:= P;
  while (Result >= 1) and CharInSet(S[Result], WS) do Dec(Result);
end;

{ Position just past the bracket that closes the one opening at P ('[' or '('). }
function SkipBalancedFwd(const S: string; P: Integer): Integer;
var
  Depth: Integer;
begin
  Depth:= 0;
  Result:= P;
  while Result <= Length(S) do
  begin
    case S[Result] of
      '[', '(': Inc(Depth);
      ']', ')':
        begin
          Dec(Depth);
          if Depth = 0 then Exit(Result + 1);
        end;
      '''':
        begin
          Inc(Result);
          while (Result <= Length(S)) and (S[Result] <> '''') do Inc(Result);
        end;
    end;
    Inc(Result);
  end;
end;

{ Position of the bracket that opens the one closing at P (']' or ')'), or 0. }
function SkipBalancedBack(const S: string; P: Integer): Integer;
var
  Depth: Integer;
begin
  Depth:= 0;
  Result:= P;
  while Result >= 1 do
  begin
    case S[Result] of
      ']', ')': Inc(Depth);
      '[', '(':
        begin
          Dec(Depth);
          if Depth = 0 then Exit;
        end;
      '''':
        begin
          Dec(Result);
          while (Result >= 1) and (S[Result] <> '''') do Dec(Result);
        end;
    end;
    Dec(Result);
  end;
end;

function SkipIdentBack(const S: string; P: Integer): Integer;
begin
  Result:= P;
  while (Result >= 1) and IsNameChar(S[Result]) do Dec(Result);
end;

{ GetCharWidth(DC, First, Last, Widths), `const Widths` without a type: Windows gets the address and writes there. }
function FillsUntyped(const ARoutine: string): Boolean;
begin
  Result:= StartsText('Get', ARoutine);
end;

{ The per-index var/out flags of a routine signature `(var A, B: T; const C: U)`. AUntyped: a const without a type counts too. }
function ParamModes(const ASig: string; AUntyped: Boolean = False): TArray<Boolean>;
var
  S, Grp, Head: string;
  Open, Close, I, Depth, GStart: Integer;
  Groups: TList<string>;
begin
  Result:= nil;
  S:= TrimLeft(ASig);
  if (S = '') or (S[1] <> '(') then Exit;
  Open:= 1;
  Close:= SkipBalancedFwd(S, Open) - 1;
  if Close <= Open then Exit;
  Groups:= TList<string>.Create;
  try
    Depth:= 0;
    GStart:= Open + 1;
    for I:= Open + 1 to Close - 1 do
      case S[I] of
        '(', '[': Inc(Depth);
        ')', ']': Dec(Depth);
        ';':
          if Depth = 0 then
          begin
            Groups.Add(Copy(S, GStart, I - GStart));
            GStart:= I + 1;
          end;
      end;
    Groups.Add(Copy(S, GStart, Close - GStart));
    for Grp in Groups do
    begin
      Head:= Trim(Grp);
      if Head = '' then Continue;
      { attributes in front: [ref], [Weak] }
      while (Head <> '') and (Head[1] = '[') do Head:= Trim(Copy(Head, SkipBalancedFwd(Head, 1), MaxInt));
      var Colon: Integer:= Pos(':', Head);
      var IsVar: Boolean:= StartsText('var ', Head) or StartsText('out ', Head) or (AUntyped and (Colon = 0) and StartsText('const ', Head));
      var Names: string:= if Colon > 0 then Copy(Head, 1, Colon - 1) else Head;
      var Count: Integer:= 1;
      for var C in Names do
        if C = ',' then Inc(Count);
      for I:= 1 to Count do Result:= Result + [IsVar];
    end;
  finally
    Groups.Free;
  end;
end;

function IsRoutineKind(AKind: TSymbolKind): Boolean;
begin
  Result:= AKind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor];
end;

{ 152b DC: True when AKind is a value holder (field, variable, parameter) that
  can be CALLED when its type is procedural. A type symbol is deliberately not
  one: `TFolderLoader(X)` is a cast, never a call. }
function IsCallableHolderKind(AKind: TSymbolKind): Boolean;
begin
  Result:= AKind in [skField, skVarDecl, skLocalVar, skParam];
end;

{ 152b DC: the parameter list of a procedural type text, starting at its '(',
  or '' when ASig is not a procedural type (`reference to function(..)`,
  `procedure(..) of object`, `function(..): T`). A parameterless one answers
  '()' so the caller still knows it is a routine. }
function ProcTypeParams(const ASig: string): string;
var
  S: string;

  { Consumes the keyword AWord (a whole word) from the front of S. }
  function TakeWord(const AWord: string): Boolean;
  begin
    Result:= StartsText(AWord, S)
      and ((Length(S) = Length(AWord)) or not IsNameChar(S[Length(AWord) + 1]));
    if Result then S:= TrimLeft(Copy(S, Length(AWord) + 1, MaxInt));
  end;

begin
  Result:= '';
  S:= Trim(ASig);
  if TakeWord('reference') and not TakeWord('to') then Exit;
  if not (TakeWord('procedure') or TakeWord('function')) then Exit;
  Result:= if (S <> '') and (S[1] = '(') then S else '()';
end;

{ ---- TCollector ---------------------------------------------------------- }

constructor TCollector.Create(const AStore, ALibStore: ISymbolStore);
begin
  inherited Create;
  FStore:= AStore;
  FLib  := ALibStore;
  FTexts      := TObjectDictionary<Int64, TSrcText>.Create([doOwnsValues]);
  FCalleeModes:= TDictionary<string, TArray<Boolean>>.Create;
  FCalleeKnown:= TDictionary<string, Integer>.Create;
  FIntrinsics := TDictionary<string, Boolean>.Create;
  FNotCallees := TDictionary<string, Boolean>.Create;
  FBoundCalls := TObjectDictionary<Int64, TDictionary<Integer, Int64>>.Create([doOwnsValues]);
  FBoundModes := TDictionary<Int64, TArray<Boolean>>.Create;
  FBoundIsCall:= TDictionary<Int64, Boolean>.Create;
  for var N in VAR_INTRINSICS do FIntrinsics.AddOrSetValue(N, True);
  for var N in NOT_CALLEES do FNotCallees.AddOrSetValue(N, True);
end;

destructor TCollector.Destroy;
begin
  FBoundIsCall.Free;
  FBoundModes.Free;
  FBoundCalls.Free;
  FNotCallees.Free;
  FIntrinsics.Free;
  FCalleeKnown.Free;
  FCalleeModes.Free;
  FTexts.Free;
  inherited Destroy;
end;

function TCollector.TextOf(AFileId: Int64): TSrcText;
begin
  if FTexts.TryGetValue(AFileId, Result) then Exit;
  Result:= nil;
  var Path: string:= FStore.GetFilePath(AFileId);
  if (Path <> '') and TFile.Exists(Path) then
    try
      Result:= TSrcText.Create(TSourceFile.ReadAllLines(Path));
    except
      on E: EInOutError do Result:= nil; { includes EFileNotFoundException }
      on E: EEncodingError do Result:= nil;
    end;
  FTexts.Add(AFileId, Result);
end;

{ A callee is remembered per file: 2.9, a routine of the project that the file cannot see says nothing about the call. }
function CalleeKey(AFileId: Int64; const ACallee: string): string;
begin
  Result:= AFileId.ToString + '|' + LowerCase(ACallee);
end;

procedure TCollector.LearnCallee(AFileId: Int64; const ACallee, AKey: string);
var
  Modes: TArray<Boolean>;
  Known: Integer;

  procedure Merge(const AParams: string);
  begin
    Known:= CALLEE_ROUTINE;
    var M: TArray<Boolean>:= ParamModes(AParams, FillsUntyped(ACallee));
    if Length(M) > Length(Modes) then SetLength(Modes, Length(M));
    for var I:= 0 to High(M) do
      if M[I] then Modes[I]:= True;
  end;

  { 152b DC: the parameter list of a holder's procedural type -- inline in its
    signature, or of the named type it spells (project, then library). }
  function HolderParams(const ASig: string; AHolderFile: Int64): string;
  begin
    Result:= ProcTypeParams(ASig);
    if Result <> '' then Exit;
    var TypeName: string:= Trim(ASig);
    var Dot: Integer:= LastDelimiter('.', TypeName);
    if Dot > 0 then TypeName:= Copy(TypeName, Dot + 1, MaxInt);
    if (TypeName = '') or not IsNameStart(TypeName[1]) then Exit;
    for var T in NamedInReach(FStore, AHolderFile, TypeName) do
      if not (IsRoutineKind(T.Kind) or IsCallableHolderKind(T.Kind)) then
      begin
        Result:= ProcTypeParams(T.Signature);
        if Result <> '' then Exit;
      end;
    if FLib <> nil then
      for var T in FLib.FindSymbolsByExactName(TypeName) do
        if not (IsRoutineKind(T.Kind) or IsCallableHolderKind(T.Kind)) then
        begin
          Result:= ProcTypeParams(T.Signature);
          if Result <> '' then Exit;
        end;
  end;

  procedure Take(const ASyms: TArray<TSymbol>; AOwn: Boolean);
  begin
    for var Sy in ASyms do
      if IsRoutineKind(Sy.Kind) then
        Merge(Sy.Signature)
      else
      begin
        { 152b DC: a field / variable / parameter of a procedural type is a
          callee too -- `ALoadFolders(S.Folders, S.FolderRows, Err)` with
          ALoadFolders: reference to function(out ..; out ..; out ..).
          (docs\INBOX-default-encoding-io-name-match-and-out-arg-writes.md #2.) }
        var Params: string:= if IsCallableHolderKind(Sy.Kind) then HolderParams(Sy.Signature, if AOwn then Sy.FileId else 0) else '';
        if Params <> '' then Merge(Params)
        else if Known = CALLEE_UNKNOWN then Known:= CALLEE_OTHER;
      end;
  end;

begin
  Modes:= nil;
  Known:= CALLEE_UNKNOWN;
  Take(NamedInReach(FStore, AFileId, ACallee), {AOwn=}True);
  if FLib <> nil then Take(FLib.FindSymbolsByExactName(ACallee), {AOwn=}False);
  FCalleeModes.AddOrSetValue(AKey, Modes);
  FCalleeKnown.AddOrSetValue(AKey, Known);
end;

function TCollector.ArgIsVar(AFileId: Int64; const ACallee: string; AIndex: Integer): Boolean;
var
  Lc   : string;
  Key  : string;
  Modes: TArray<Boolean>;
begin
  Lc:= LowerCase(ACallee);
  if FIntrinsics.ContainsKey(Lc + ':' + IntToStr(AIndex)) or FIntrinsics.ContainsKey(Lc + ':' + IntToStr(ANY_ARG)) then
    Exit(True);
  Key:= CalleeKey(AFileId, ACallee);
  if not FCalleeKnown.ContainsKey(Key) then LearnCallee(AFileId, ACallee, Key);
  var Known: Integer:= FCalleeKnown[Key];
  if Known = CALLEE_UNKNOWN then Exit(True);   { nothing declares it: may take it by var }
  if Known = CALLEE_OTHER then Exit(False);
  Modes:= FCalleeModes[Key];
  Result:= (AIndex < Length(Modes)) and Modes[AIndex];
end;

{ Position just past the lvalue chain that starts with the name at P:
  Name[..], Name^, Name.Member, in any order. }
function LvalueEnd(const S: string; P, ALen: Integer): Integer;
var
  Q: Integer;
begin
  Result:= P + ALen;
  while True do
  begin
    Q:= SkipWsFwd(S, Result);
    if Q > Length(S) then Exit;
    if S[Q] = '[' then Result:= SkipBalancedFwd(S, Q)
    else if S[Q] = '^' then Result:= Q + 1
    else if (S[Q] = '.') and (SkipWsFwd(S, Q + 1) <= Length(S)) and IsNameStart(S[SkipWsFwd(S, Q + 1)]) then
    begin
      Result:= SkipWsFwd(S, Q + 1);
      while (Result <= Length(S)) and IsNameChar(S[Result]) do Inc(Result);
    end
    else Exit;
  end;
end;

{ The last non-blank position before the receiver chain of the name at P
  (Recv. / Cast(X). / A[I]. / P^.); 0 at the start of the text, NO_POS when the
  brackets do not balance. }
function BeforeReceiver(const S: string; P: Integer): Integer;
begin
  Result:= SkipWsBack(S, P - 1);
  while (Result >= 1) and (S[Result] = '.') do
  begin
    Result:= SkipWsBack(S, Result - 1);
    while Result >= 1 do
      if CharInSet(S[Result], [')', ']']) then
      begin
        Result:= SkipBalancedBack(S, Result);
        if Result = 0 then Exit(NO_POS);
        Result:= SkipIdentBack(S, SkipWsBack(S, Result - 1));
        Break;
      end
      else if S[Result] = '^' then Dec(Result)
      else
      begin
        Result:= SkipIdentBack(S, Result);
        Break;
      end;
    Result:= SkipWsBack(S, Result);
  end;
end;

{ The place of the '<' when type arguments end with the '>' at K: Callback<IView, IArgs>.Create(. Else K. }
function TypeArgsStart(const S: string; K: Integer): Integer;
begin
  Result:= K;
  if (K = Length(S)) or not CharInSet(S[K + 1], ['.', '(']) then Exit;
  var Depth: Integer:= 0;
  for var I: Integer:= K downto 1 do
    case S[I] of
      '>': Inc(Depth);
      '<':
        begin
          Dec(Depth);
          if Depth = 0 then Exit(I);
        end;
    else
      if not IsNameChar(S[I]) and not CharInSet(S[I], ['.', ',', ' ', #9, #10, #13]) then Exit;
    end;
end;

{ The unmatched open bracket an argument whose preceding delimiter sits at B
  belongs to, and the argument's 0-based index; 0 when a ';' ends the search. }
function EnclosingOpen(const S: string; B: Integer; out AIndex: Integer): Integer;
var
  K, Depth: Integer;
begin
  AIndex:= 0;
  if S[B] = '(' then Exit(B);
  Result:= 0;
  AIndex:= 1;
  K:= B - 1;
  Depth:= 0;
  while K >= 1 do
  begin
    case S[K] of
      ')', ']': Inc(Depth);
      '(', '[':
        begin
          if Depth = 0 then Exit(K);
          Dec(Depth);
        end;
      '>': if Depth = 0 then K:= TypeArgsStart(S, K);
      ',': if Depth = 0 then Inc(AIndex);
      ';': if Depth = 0 then Exit;
      '''':
        begin
          Dec(K);
          while (K >= 1) and (S[K] <> '''') do Dec(K);
        end;
    end;
    Dec(K);
  end;
end;

{ The callee name in front of the open parenthesis at AOpen ('' for a grouping),
  and the offset where that name starts. }
function CalleeBefore(const S: string; AOpen: Integer; out AStart: Integer): string;
var
  NEnd: Integer;
begin
  NEnd:= SkipWsBack(S, AOpen - 1);
  if (NEnd >= 1) and (S[NEnd] = '>') then                { a generic call Foo<T>(X) }
  begin
    while (NEnd >= 1) and (S[NEnd] <> '<') do Dec(NEnd);
    NEnd:= SkipWsBack(S, NEnd - 1);
  end;
  AStart:= SkipIdentBack(S, NEnd) + 1;
  Result:= if AStart > NEnd then '' else Copy(S, AStart, NEnd - AStart + 1);
end;

{ RNA-BARENAME (owner ruling D6, narrow): the routine the resolver bound the
  call at AOffset (the callee name's start) to. True with AModes = the var/out
  flags of THAT routine's overload set only (same name, same parent -- the
  resolver may have picked the wrong overload, so the set errs to silence);
  False when the call is unbound or bound to a non-routine (a cast), and the
  caller falls back to the bare-name merge across project + library. }
function TCollector.BoundCallee(AFileId: Int64; ASrc: TSrcText; AOffset: Integer; out AModes: TArray<Boolean>): Boolean;
var
  Map  : TDictionary<Integer, Int64>;
  SymId: Int64;
  IsRtn: Boolean;
begin
  AModes:= nil;
  if not FBoundCalls.TryGetValue(AFileId, Map) then
  begin
    Map:= TDictionary<Integer, Int64>.Create;
    FBoundCalls.Add(AFileId, Map);
    for var R in FStore.GetReferencesFromFile(AFileId) do
      if (R.SymbolId > 0) and SameText(R.Kind, REF_CALL) then
      begin
        var Off: Integer:= ASrc.OffsetOf(R.StartLine, R.StartCol);
        if Off > 0 then Map.AddOrSetValue(Off, R.SymbolId);
      end;
  end;
  if not Map.TryGetValue(AOffset, SymId) then Exit(False);
  if not FBoundIsCall.TryGetValue(SymId, IsRtn) then
  begin
    var Sym: TSymbol:= FStore.GetSymbolById(SymId);
    IsRtn:= (Sym.Id = SymId) and IsRoutineKind(Sym.Kind);
    if IsRtn then
    begin
      var Modes: TArray<Boolean>:= nil;
      for var Ov in FStore.FindSymbolsByExactName(Sym.Name) do
        if (Ov.Id = Sym.Id) or (IsRoutineKind(Ov.Kind) and (Ov.ParentId = Sym.ParentId)) then
        begin
          var M: TArray<Boolean>:= ParamModes(Ov.Signature, FillsUntyped(Sym.Name));
          if Length(M) > Length(Modes) then SetLength(Modes, Length(M));
          for var I:= 0 to High(M) do
            if M[I] then Modes[I]:= True;
        end;
      FBoundModes.AddOrSetValue(SymId, Modes);
    end;
    FBoundIsCall.AddOrSetValue(SymId, IsRtn);
  end;
  if not IsRtn then Exit(False);
  AModes:= FBoundModes[SymId];
  Result:= True;
end;

function TCollector.ArgVerdict(AFileId: Int64; ASrc: TSrcText; B: Integer): TWriteVerdict;
var
  Index, NStart: Integer;
  Modes: TArray<Boolean>;
begin
  var S: string:= ASrc.Text;
  var Open: Integer:= EnclosingOpen(S, B, Index);
  if (Open = 0) or (S[Open] = '[') then Exit(wvRead);   { an index or an open-array constructor }
  { 2.12: `Pointer(FParent) := AParent` -- a cast is a target, and what it casts is written }
  var Target: Integer:= SkipWsFwd(S, SkipBalancedFwd(S, Open));
  if Copy(S, Target, Length(':=')) = ':=' then Exit(wvWrite);
  var Callee: string:= CalleeBefore(S, Open, NStart);
  if (Callee = '') or FNotCallees.ContainsKey(LowerCase(Callee)) then Exit(wvRead);
  if BoundCallee(AFileId, ASrc, NStart, Modes) then
    Exit(if (Index < Length(Modes)) and Modes[Index] then wvWrite else wvRead);
  if ArgIsVar(AFileId, Callee, Index) then Exit(wvWrite);
  Result:= wvRead;
  { 2.8 PREC28-B: `SetDriver(IDriver(FReader), IDriver(AValue))` -- a hard cast to a type hands the variable on, so the
    argument of the outer call decides }
  if (Index <> 0) or (FCalleeKnown[CalleeKey(AFileId, Callee)] <> CALLEE_OTHER) then Exit;
  var After: Integer:= SkipWsFwd(S, SkipBalancedFwd(S, Open));
  if (After > Length(S)) or not CharInSet(S[After], [',', ')']) then Exit;
  var Outer: Integer:= SkipWsBack(S, NStart - 1);
  if (Outer >= 1) and CharInSet(S[Outer], ['(', ',']) then Result:= ArgVerdict(AFileId, ASrc, Outer);
end;

function TCollector.Classify(const ARef: TReference): TWriteVerdict;  // dl:ok too-many-exit-points@732a -- REVIEWED 2026-11-01 one guard clause per write shape; each Exit is a verdict
var
  Src : TSrcText;
  S   : string;
  P, Q: Integer;
begin
  Result:= wvWrite;
  Src:= TextOf(ARef.FileId);
  if Src = nil then Exit;
  S:= Src.Text;
  P:= Src.OffsetOf(ARef.StartLine, ARef.StartCol);
  if (P = 0) or not SameText(Copy(S, P, Length(ARef.NameText)), ARef.NameText) then Exit;
  Q:= SkipWsFwd(S, LvalueEnd(S, P, Length(ARef.NameText)));
  if (Q < Length(S)) and (S[Q] = ':') and (S[Q + 1] = '=') then Exit(wvWrite);
  var ArgEnd: Boolean:= (Q <= Length(S)) and CharInSet(S[Q], [',', ')']);
  var B: Integer:= BeforeReceiver(S, P);
  if B = NO_POS then Exit(wvWrite);
  if B < 1 then Exit(wvRead);
  if S[B] = '@' then Exit(wvWrite);                       { address taken }
  if not (ArgEnd and CharInSet(S[B], ['(', ','])) then Exit(wvRead);
  Result:= ArgVerdict(ARef.FileId, Src, B);
end;

{ The record a type text of the file AFileId names, through aliases, with the index that declares it (the project first). False for
  every other type: `^TRec`, an array and a class answer no record. }
function TCollector.RecordOf(const ATypeText: string; AFileId: Int64; out ARec: TSymbol; out AIn: ISymbolStore): Boolean;
begin
  Result:= False;
  ARec  := Default(TSymbol);
  AIn   := nil;
  var Name: string:= Trim(ATypeText);
  var From: Int64:= AFileId; { the file that writes Name }
  for var Hop: Integer:= 0 to MAX_ALIAS_HOPS do
  begin
    if StartsText('type ', Name) then Name:= Trim(Copy(Name, Length('type ') + 1, MaxInt));
    var Alias: string:= '';
    var Leaf : string:= if Name = '' then '' else Name.Split(['<'])[0];  { '' splits into no part at all }
    Leaf:= Trim(Copy(Leaf, LastDelimiter('.', Leaf) + 1, MaxInt));
    if Leaf = '' then Exit;
    for var S: ISymbolStore in [FStore, FLib] do
    begin
      if (S = nil) or (Alias <> '') then Continue;
      var Named: TArray<TSymbol>:= S.FindSymbolsByNameAnyCase(Leaf);
      if S = FStore then Named:= InReach(S, From, Named);
      for var T: TSymbol in Named do
        if T.Kind = skRecord then
        begin
          ARec:= T;
          AIn := S;
          Exit(True);
        end
        else if T.Kind in [skClass, skInterface, skEnum] then Exit
        else if T.Kind = skTypeAlias then
        begin
          Alias:= Trim(T.Signature);
          if S = FStore then From:= T.FileId;
        end;
    end;
    if Alias = '' then Exit;
    Name:= Alias;
  end;
end;

{ The element type of a STATIC array's type text (`array [0 .. 1] of T` -> T), '' for every other type: only a static
  array holds its elements in place. }
function StaticElementType(const ATypeText: string): string;
begin
  Result:= '';
  var Open: Integer:= Pos('[', ATypeText);
  if (Open = 0) or not SameText(Trim(Copy(ATypeText, 1, Open - 1)), 'array') then Exit;
  var Rest: string:= Trim(Copy(ATypeText, SkipBalancedFwd(ATypeText, Open), MaxInt));
  if StartsText('of ', Rest) then Result:= Trim(Copy(Rest, Length('of ') + 1, MaxInt));
end;

function TCollector.CallsRecordMethod(const ARef: TReference; const ASym: TSymbol): Boolean;
var
  Src: TSrcText;
  Rec: TSymbol;
  Hit: ISymbolStore;
begin
  Result:= False;
  Src:= TextOf(ARef.FileId);
  if Src = nil then Exit;
  var S: string:= Src.Text;
  var P: Integer:= Src.OffsetOf(ARef.StartLine, ARef.StartCol);
  var TypeText: string:= if P > 0 then Trim(ASym.Signature) else '';
  var From: Int64:= ASym.FileId; { the file that writes TypeText }
  P:= SkipWsFwd(S, P + Length(ARef.NameText));
  while P < Length(S) do
  begin
    if S[P] = '[' then
    begin
      TypeText:= StaticElementType(TypeText);  { '' names no record: the next step ends the walk }
      P:= SkipWsFwd(S, SkipBalancedFwd(S, P));
      Continue;
    end;
    if (S[P] <> '.') or not RecordOf(TypeText, From, Rec, Hit) then Exit;
    var First: Integer:= SkipWsFwd(S, P + 1);
    P:= First;
    while (P <= Length(S)) and IsNameChar(S[P]) do Inc(P);
    var M: TSymbol:= Hit.FindChildSymbolByName(Rec.Id, Copy(S, First, P - First));
    if (M.Id <= 0) or (M.Kind <> skField) then Exit((M.Id > 0) and IsRoutineKind(M.Kind) and not M.IsClassMethod);
    TypeText:= Trim(M.Signature);  { a record inside the record: go on }
    if Hit = FStore then From:= M.FileId;
    P:= SkipWsFwd(S, P);
  end;
end;

function TCollector.IsDeclared(const AName: string): Boolean;
begin
  Result:= (FStore.FindSymbolsByNameAnyCase(AName) <> nil) or ((FLib <> nil) and (FLib.FindSymbolsByNameAnyCase(AName) <> nil));
end;

function TCollector.IsTypeName(AFileId: Int64; const AName: string): Boolean;
begin
  var Key: string:= CalleeKey(AFileId, AName);
  if not FCalleeKnown.ContainsKey(Key) then LearnCallee(AFileId, AName, Key);
  Result:= FCalleeKnown[Key] = CALLEE_OTHER;
end;

{ A generic type that no index declares and that is not called T.. or I..: Event<T> of Spring4D, a record by convention. }
function TCollector.IsRecordByName(const ATypeText: string): Boolean;
begin
  var Leaf: string:= if ATypeText.Contains('<') then Trim(ATypeText.Split(['<'])[0]) else '';
  Leaf:= Copy(Leaf, LastDelimiter('.', Leaf) + 1, MaxInt);
  Result:= (Leaf <> '') and not TRegEx.IsMatch(Leaf, '^[TI][A-Z]') and not IsDeclared(Leaf);
end;

{ `class operator Implicit(var A: TRec): IFoo`: the conversion may fill the record it reads. }
function TCollector.ConvertsByVar(const ARec: TSymbol; const AIn: ISymbolStore): Boolean;
begin
  Result:= False;
  for var Member: TSymbol in AIn.FindAllChildSymbols(ARec.Id) do
    if MatchText(Member.Name, ['Implicit', 'Explicit']) then
    begin
      var Modes: TArray<Boolean>:= ParamModes(Member.Signature);
      if (Modes <> nil) and Modes[0] then Exit(True);
    end;
end;

{ AName is a property of the project's record ARec and its getter is a method. }
function TCollector.ReadsByMethod(const ARec: TSymbol; const AName: string): Boolean;
begin
  var Prop: TSymbol:= FStore.FindChildSymbolByName(ARec.Id, AName);
  if (Prop.Id <= 0) or (Prop.Kind <> skProperty) then Exit(False);
  var Getter: TMatch:= TRegEx.Match(DeclTail(Prop), '\sread\s+(\w+)');
  if not Getter.Success then Exit(False);
  var Reader: TSymbol:= FStore.FindChildSymbolByName(ARec.Id, Getter.Groups[1].Value);
  Result:= (Reader.Id > 0) and IsRoutineKind(Reader.Kind);
end;

{ 2.20: code of the record ASym holds runs on it without a method call in the source: a property read through a method (F.Invoke),
  a conversion (`Result := F`), or a method on a member of a record without a name. }
function TCollector.RunsRecordCode(const ARef: TReference; const ASym: TSymbol): Boolean;
const
  NAMELESS = '^(packed\s+)?record\b';
begin
  var Src: TSrcText:= TextOf(ARef.FileId);
  var P: Integer:= if Src = nil then 0 else Src.OffsetOf(ARef.StartLine, ARef.StartCol);
  if P = 0 then Exit(False);
  { what stands behind the name: .Member, .Member.Member, or something else }
  var Chain: TMatch:= TRegEx.Match(Copy(Src.Text, P + Length(ARef.NameText), MAX_CHAIN), '^\s*\.\s*(\w+)(\s*\.\s*\w+)?');
  var TypeText: string:= Trim(ASym.Signature);
  if TRegEx.IsMatch(TypeText, NAMELESS, [roIgnoreCase]) then Exit(Chain.Success and (Chain.Groups.Count > 2));
  if IsRecordByName(TypeText) then Exit(True);
  var Rec: TSymbol;
  var Holder: ISymbolStore;
  if not RecordOf(TypeText, ASym.FileId, Rec, Holder) then Exit(False);
  Result:= if Chain.Success then (Holder = FStore) and ReadsByMethod(Rec, Chain.Groups[1].Value) else ConvertsByVar(Rec, Holder);
end;

function TCollector.InjectedName(const ARef: TReference): string;
begin
  Result:= '';
  var Src: TSrcText:= TextOf(ARef.FileId);
  if Src = nil then Exit;
  var P: Integer:= Src.OffsetOf(ARef.StartLine, ARef.StartCol);
  if P = 0 then Exit;
  var Named: TMatch:= TRegEx.Match(Copy(Src.Text, P, MAX_CHAIN), '^\w+\s*\(\s*''(\w+)''');
  if Named.Success then Result:= LowerCase(Named.Groups[1].Value);
end;

{ 2.9 GUARDS28: every routine ACallee can mean takes argument AIndex as a string: the compiler makes a text of the array, the
  callee never sees its address. False when no index declares the name. }
function TCollector.TakesText(AFileId: Int64; const ACallee: string; AIndex: Integer): Boolean;
begin
  Result:= MatchText(ACallee, ['Write', 'WriteLn']);
  if Result then Exit;
  var Meant: TArray<TSymbol>:= NamedInReach(FStore, AFileId, ACallee);
  if FLib <> nil then Meant:= Meant + FLib.FindSymbolsByExactName(ACallee);
  for var Sym: TSymbol in Meant do
  begin
    if not IsRoutineKind(Sym.Kind) then Exit(False);
    var Params: TArray<TParamPart>:= ParseSignatureParams(Sym.Signature);
    if AIndex > High(Params) then Continue; { an overload with fewer parameters }
    if MatchText(Params[AIndex].Modifier, ['var', 'out']) or not EndsText('string', Params[AIndex].TypeText) then Exit(False);
    Result:= True;
  end;
end;

{ 2.8 PREC28-B: `GetComputerNameEx(Kind, FBuffer, Size)` with FBuffer: array [0 .. N] of Char hands over the address of
  the first element (PChar), so the callee may fill it although no parameter is var. }
function TCollector.HandsOverCharArray(const ARef: TReference; const ASym: TSymbol): Boolean;  // dl:ok too-many-exit-points@c99b -- REVIEWED 2026-12-25 INT28: guards of a tree walk: each Exit answers one case
begin
  Result:= False;
  if not MatchText(StaticElementType(Trim(ASym.Signature)), ['Char', 'WideChar', 'AnsiChar']) then Exit;
  var Src: TSrcText:= TextOf(ARef.FileId);
  if Src = nil then Exit;
  var S: string:= Src.Text;
  var P: Integer:= Src.OffsetOf(ARef.StartLine, ARef.StartCol);
  if P = 0 then Exit;
  var Q: Integer:= SkipWsFwd(S, P + Length(ARef.NameText));
  if (Q > Length(S)) or not CharInSet(S[Q], [',', ')']) then Exit;
  var B: Integer:= BeforeReceiver(S, P);
  if (B < 1) or not CharInSet(S[B], ['(', ',']) then Exit;
  var Index, NStart: Integer;
  var Open: Integer:= EnclosingOpen(S, B, Index);
  if (Open = 0) or (S[Open] <> '(') then Exit;
  var Callee: string:= CalleeBefore(S, Open, NStart);
  Result:= (Callee <> '') and not FNotCallees.ContainsKey(LowerCase(Callee))
    and not MatchText(Callee, ['Length', 'SizeOf', 'High', 'Low', 'string', 'StrLen', 'StrPas'])
    and not TakesText(ARef.FileId, Callee, Index);
end;

{ 2.9 GUARDS28: the project makes objects of this class: TData.Create. }
function TCollector.IsMade(const AClass: TSymbol): Boolean;
begin
  Result:= False;
  for var Ref: TReference in FStore.FindReferencesTo(AClass.Id) do
  begin
    var Src: TSrcText:= TextOf(Ref.FileId);
    if Src = nil then Continue;
    var P: Integer:= Src.OffsetOf(Ref.StartLine, Ref.StartCol);
    if P = 0 then Continue;
    P:= SkipWsFwd(Src.Text, P + Length(AClass.Name));
    if SameText(Copy(Src.Text, P, Length('.Create')), '.Create') then Exit(True);
  end;
end;

{ 2.8 PREC28-B: `TLayout(Obj).FValues` where TLayout has fields but no routine: the class only gives names to the
  private memory of the class Obj really is, and that class fills it. 2.9 GUARDS28: a class the project makes objects of
  (IsMade) is a plain data class, and the cast only gives back the type of its own object. }
function TCollector.ReadsOverlay(const ARef: TReference; const ASym: TSymbol): Boolean;  // dl:ok too-many-exit-points@5c14 -- REVIEWED 2026-12-25 INT28: guards of a tree walk: each Exit answers one case
begin
  Result:= False;
  if ASym.Kind <> skField then Exit;
  var Src: TSrcText:= TextOf(ARef.FileId);
  if Src = nil then Exit;
  var S: string:= Src.Text;
  var P: Integer:= SkipWsBack(S, Src.OffsetOf(ARef.StartLine, ARef.StartCol) - 1);
  if (P < 1) or (S[P] <> '.') then Exit;
  P:= SkipWsBack(S, P - 1);
  if (P < 1) or (S[P] <> ')') then Exit;
  P:= SkipBalancedBack(S, P);
  if P < 1 then Exit;
  var NStart: Integer;
  var Cast: string:= CalleeBefore(S, P, NStart);
  var Owner: TSymbol:= FStore.GetSymbolById(ASym.ParentId);
  if (Owner.Id <> ASym.ParentId) or not SameText(Cast, Owner.Name) then Exit;
  for var Ch: TSymbol in FStore.FindAllChildSymbols(Owner.Id) do
    if IsRoutineKind(Ch.Kind) then Exit;
  Result:= not IsMade(Owner);
end;

{ 2.9 GUARDS28: ABody, what stands behind `with X do`, may write a member of the record ARec: it assigns one, takes its
  address, hands one to a call or runs a method of the record. A body that names no member of ARec tells that the variable has
  another record of that name (TScrollInfo of Windows and of FMX), so nothing is known. }
function BodyFills(const ABody: string; const ARec: TSymbol; const AIn: ISymbolStore): Boolean;
begin
  Result:= True;
  for var Word: TMatch in TRegEx.Matches(ABody, '(?<![.\w])[A-Za-z_]\w*') do
  begin
    var Member: TSymbol:= AIn.FindChildSymbolByName(ARec.Id, Word.Value);
    if Member.Id <= 0 then Continue;
    Result:= False;
    if IsRoutineKind(Member.Kind) then Exit(True);
    var Before: Integer:= SkipWsBack(ABody, Word.Index - 1);
    var After: Integer:= SkipWsFwd(ABody, LvalueEnd(ABody, Word.Index, Word.Length));
    if Copy(ABody, After, Length(':=')) = ':=' then Exit(True);
    if (Before < 1) or (After > Length(ABody)) then Continue;
    if ABody[Before] = '@' then Exit(True);
    if CharInSet(ABody[Before], ['(', ',']) and CharInSet(ABody[After], [',', ')']) then
    begin
      var Index, Start: Integer;
      var Open: Integer:= EnclosingOpen(ABody, Before, Index);
      if (Open > 0) and not MatchText(CalleeBefore(ABody, Open, Start), ['Write', 'WriteLn', '']) then Exit(True);
    end;
  end;
end;

{ The text of the statement that starts behind P: up to the end of its begin..end, else up to its semicolon. }
function StatementText(const S: string; P: Integer): string;
begin
  var Depth: Integer:= 0;
  for var Word: TMatch in TRegEx.Create('\b(begin|case|try|asm|end)\b|;', [roIgnoreCase]).Matches(S, P) do
  begin
    if SameText(Word.Value, 'end') then Dec(Depth)
    else if Word.Value <> ';' then Inc(Depth);
    if Depth <= 0 then Exit(Copy(S, P, Word.Index - P + 1));
  end;
  Result:= Copy(S, P, MaxInt);
end;

{ 2.8 PREC28-B: `with FInfo[Id] do Calls := 0` writes a member of the record without naming the variable again. With
  an object the member belongs to the object, the variable itself stays unset. 2.9 GUARDS28: only a body that may write one
  (BodyFills); a record no index knows and a record inside the variable, with FInfo.Header do, are taken to be written. }
function TCollector.OpensWith(const ARef: TReference; const ASym: TSymbol): Boolean;
begin
  Result:= False;
  var Src: TSrcText:= TextOf(ARef.FileId);
  if Src = nil then Exit;
  var S: string:= Src.Text;
  var P: Integer:= Src.OffsetOf(ARef.StartLine, ARef.StartCol);
  if P = 0 then Exit;
  var B: Integer:= BeforeReceiver(S, P);
  { 2.20: with TSafeRect(FRect) do Top := 0 -- the cast of a record is the record itself }
  var NStart: Integer;
  var Cast: string:= if (B > 0) and (S[B] = '(') then CalleeBefore(S, B, NStart) else '';
  if (Cast <> '') and IsTypeName(ARef.FileId, Cast) then B:= SkipWsBack(S, NStart - 1);
  if (B < Length('with')) or not SameText(Copy(S, B - Length('with') + 1, Length('with')), 'with') then Exit;
  if CategoryInReach(FStore, Trim(ASym.Signature), ASym.FileId) in [tcClass, tcInterface] then Exit;
  var TypeText: string:= StaticElementType(Trim(ASym.Signature));
  if TypeText = '' then TypeText:= Trim(ASym.Signature);
  var Rec: TSymbol;
  var Holder: ISymbolStore;
  if not RecordOf(TypeText, ASym.FileId, Rec, Holder) then Exit(True);
  var Opened: TMatch:= TRegEx.Create('\bdo\b', [roIgnoreCase]).Match(S, P);
  if not Opened.Success or Copy(S, P, Opened.Index - P).Contains('.') then Exit(True);
  Result:= BodyFills(StatementText(S, Opened.Index + Opened.Length), Rec, Holder);
end;

{ 2.8 PREC28-B: `var OnSaveProc: procedure(..) = nil;` in the interface section is there for the program that uses the
  unit; code that calls it asks Assigned first. }
function TCollector.IsPublicHook(const ASym: TSymbol): Boolean;
begin
  Result:= False;
  if not StartsText('procedure', Trim(ASym.Signature)) and not StartsText('function', Trim(ASym.Signature))
    and not StartsText('reference to', Trim(ASym.Signature)) then Exit;
  var Src: TSrcText:= TextOf(ASym.FileId);
  if Src = nil then Exit;
  var Impl: Integer:= Pos(#10'implementation', LowerCase(Src.Text));
  Result:= (Impl = 0) or (Src.OffsetOf(ASym.StartLine, ASym.StartCol) < Impl);
end;

function TCollector.MayFill(const ARef: TReference; const ASym: TSymbol): Boolean;
begin
  Result:= CallsRecordMethod(ARef, ASym) or RunsRecordCode(ARef, ASym) or HandsOverCharArray(ARef, ASym) or ReadsOverlay(ARef, ASym) or OpensWith(ARef, ASym);
end;

function TCollector.DeclTail(const ASym: TSymbol): string;
var
  Src: TSrcText;
  P, Q: Integer;
begin
  Result:= '';
  Src:= TextOf(ASym.FileId);
  if Src = nil then Exit;
  P:= Src.OffsetOf(ASym.StartLine, ASym.StartCol);
  if P = 0 then Exit;
  P:= P + Length(ASym.Name);
  Q:= P;
  var Limit: Integer:= Src.OffsetOf(Min(ASym.StartLine + DECL_LOOKAHEAD, Length(Src.Starts)), 1);
  if Limit = 0 then Limit:= Length(Src.Text);
  while (Q <= Limit) and (Src.Text[Q] <> ';') do Inc(Q);
  Result:= LowerCase(Copy(Src.Text, P, Q - P));
end;

function TCollector.IsFilledByAttribute(const ASym: TSymbol): Boolean;
const
  OF_THE_COMPILER: array [0..4] of string = ('weak', 'unsafe', 'volatile', 'ref', 'align');
begin
  Result:= False;
  var Src: TSrcText:= TextOf(ASym.FileId);
  if Src = nil then Exit;
  var P: Integer:= Src.OffsetOf(ASym.StartLine, ASym.StartCol);
  while (P > 0) and (P <= Length(Src.Text)) and (Src.Text[P] = '[') do
  begin
    { [Inject], [Inject, Default(1)], [Spring.Inject('x')]: the names outside the brackets of the arguments }
    var Past: Integer:= SkipBalancedFwd(Src.Text, P);
    var Q: Integer:= P + 1;
    while Q < Past - 1 do
    begin
      var Start: Integer:= SkipWsFwd(Src.Text, Q);
      Q:= Start;
      while (Q < Past) and (IsNameChar(Src.Text[Q]) or (Src.Text[Q] = '.')) do Inc(Q);
      var Name: string:= Copy(Src.Text, Start, Q - Start);
      if (Name <> '') and not MatchText(Name.Substring(Name.LastIndexOf('.') + 1), OF_THE_COMPILER) then Exit(True);
      Q:= SkipWsFwd(Src.Text, Q);
      if (Q < Past) and (Src.Text[Q] = '(') then Q:= SkipBalancedFwd(Src.Text, Q);
      while (Q < Past - 1) and (Src.Text[Q] <> ',') do Inc(Q);
      Inc(Q);
    end;
    P:= SkipWsFwd(Src.Text, Max(Past, P + 1));
  end;
end;

function TCollector.DeclLine(const ASym: TSymbol): string;
var
  Src: TSrcText;
begin
  Result:= '';
  Src:= TextOf(ASym.FileId);
  if (Src = nil) or (ASym.StartLine < 1) or (ASym.StartLine > Length(Src.Starts)) then Exit;
  var P: Integer:= Src.Starts[ASym.StartLine - 1];
  var Q: Integer:= P;
  while (Q <= Length(Src.Text)) and (Src.Text[Q] <> #10) do Inc(Q);
  Result:= LowerCase(Copy(Src.Text, P, Q - P));
end;

function TCollector.WriteAccessor(const AProp: TSymbol): string;
var
  T: string;
  I: Integer;
begin
  Result:= '';
  T:= ' ' + DeclTail(AProp).Replace(#10, ' ').Replace(#9, ' ') + ' ';
  I:= Pos(' write ', T);
  if I = 0 then Exit;
  I:= SkipWsFwd(T, I + Length(' write '));
  var J: Integer:= I;
  while (J <= Length(T)) and IsNameChar(T[J]) do Inc(J);
  Result:= Copy(T, I, J - I);
end;

{ ---- the rule ----------------------------------------------------------- }

function HasWord(const AText, AWord: string): Boolean;
var
  I: Integer;
begin
  I:= Pos(AWord, AText);
  while I > 0 do
  begin
    var Before: Boolean:= (I = 1) or not IsNameChar(AText[I - 1]);
    var After: Boolean:= (I + Length(AWord) > Length(AText)) or not IsNameChar(AText[I + Length(AWord)]);
    if Before and After then Exit(True);
    I:= PosEx(AWord, AText, I + 1);
  end;
  Result:= False;
end;

{ The prepared receiver-type query over ref_receivers + ref_types, or nil when the store is not
  SQLite or the index predates either table (the rule then keeps its name-only evidence). }
function OpenReceiverQuery(const AStore: ISymbolStore): TFDQuery;
begin
  Result:= nil;
  if AStore is not TSQLiteSymbolStore then Exit;
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= (AStore as TSQLiteSymbolStore).GetConnection;
    Q.SQL.Text  := 'SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name IN (''ref_receivers'', ''ref_types'')';
    Q.Open;
    var Both: Boolean:= Q.Fields[0].AsInteger = 2;
    Q.Close;
    if Both then
    begin
      Q.SQL.Text:= 'SELECT t.type_qname FROM ref_receivers rr JOIN ref_types t ON t.ref_id = rr.receiver_ref_id ' +
                   'WHERE rr.ref_id = :id LIMIT 1';
      Result:= Q;
      Q:= nil;
    end;
  finally
    Q.Free;
  end;
end;

{ 1.69 EXT-FP: whether ref R of sibling S names ASym and writes it by a shape pass 2 accepts in the own project (a
  var / out argument, @X, SetLength ..). Unlike an assignment this is judged per SYMBOL: a ref bound to another
  declaration (a local of the same name handed to a var parameter) is no evidence; an unbound one is. AColls keeps one classifier per sibling. }
function SiblingRefWrites(const AColls: TObjectDictionary<Pointer, TCollector>; const S, ALibStore: ISymbolStore; const R: TReference;
  const ASym: TSymbol; const AUnitPath: string): Boolean;
var
  C: TCollector;
begin
  if not SameText(R.NameText, ASym.Name) then Exit(False);  { a row found by its receiver }
  if R.SymbolId > 0 then
  begin
    var Bound: TSymbol:= S.GetSymbolById(R.SymbolId);
    if not SameText(Bound.QualifiedName, ASym.QualifiedName) or not SameText(S.GetFilePath(Bound.FileId), AUnitPath) then Exit(False);
  end;
  if not AColls.TryGetValue(Pointer(S), C) then
  begin
    C:= TCollector.Create(S, ALibStore);
    AColls.Add(Pointer(S), C);
  end;
  Result:= (C.Classify(R) = wvWrite) or C.MayFill(R, ASym);
end;

function CollectReadNeverAssigned(const AStore, ALibStore: ISymbolStore; const AShared: TSharedScope): TArray<TLintFinding>;
var
  Cand       : TDictionary<Int64, TSymbol>;
  CandNames  : TDictionary<string, Boolean>;
  VarsByName : TObjectDictionary<string, TList<TSymbol>>;
  Written    : TDictionary<Int64, Boolean>;
  ReadSeen   : TDictionary<Int64, Boolean>;
  NameWritten: TDictionary<string, Boolean>;
  Pending    : TObjectDictionary<Int64, TList<TReference>>;
  Parents    : TDictionary<Int64, TSymbol>;
  Coll       : TCollector;
  Findings   : TList<TLintFinding>;
  Injected   : TDictionary<string, Boolean>;              { fields named by InjectField, lower case }
  Namesakes  : TDictionary<string, Boolean>;              { NamesakeKey of the written fields }
  LeftOut    : TDictionary<Int64, TArray<THiddenName>>;   { file id -> the names of its left-out branches, read on demand }
  TypedWrites: TObjectDictionary<string, TList<string>>;  { name -> receiver type leaves of the unbound writes }
  RcvQuery   : TFDQuery;                                  { nil: no ref_receivers / ref_types facts }
  SibRefs    : TSiblingRefsByName;                        { 1.68 LINTPERF2: sibling refs of every suspect name, one pass per sibling }
  SibColls   : TObjectDictionary<Pointer, TCollector>;    { 1.69 EXT-FP: one write classifier per sibling store }

  function ParentOf(const ASym: TSymbol; out AParent: TSymbol): Boolean; forward;

  { The static type leaf of the receiver of ref AId (F1 + ref_receivers), '' when unknown. }
  function ReceiverLeaf(AId: Int64): string;
  begin
    Result:= '';
    if RcvQuery = nil then Exit;
    RcvQuery.ParamByName('id').AsLargeInt:= AId;
    RcvQuery.Open;
    try
      if not RcvQuery.Eof then Result:= RcvQuery.Fields[0].AsString;
    finally
      RcvQuery.Close;
    end;
    var Dot: Integer:= LastDelimiter('.', Result);
    if Dot > 0 then Result:= Copy(Result, Dot + 1, MaxInt);
  end;

  { An unbound write of a candidate's name: a known receiver type is kept apart, anything else is
    the project-wide name evidence of old. }
  procedure NoteUnboundWrite(const ARef: TReference);
  begin
    var Lc: string:= LowerCase(ARef.NameText);
    if NameWritten.ContainsKey(Lc) then Exit;
    var Leaf: string:= ReceiverLeaf(ARef.Id);
    if Leaf = '' then
    begin
      NameWritten.AddOrSetValue(Lc, True);
      Exit;
    end;
    var L: TList<string>;
    if not TypedWrites.TryGetValue(Lc, L) then
    begin
      L:= TList<string>.Create;
      TypedWrites.Add(Lc, L);
    end;
    L.Add(Leaf);
  end;

  { Whether the unbound writes of the symbol's name may reach it: a global, a name written through an
    unknown receiver, or a receiver type that is the field's class, a relative of it, or undecidable. }
  function WriteMayReach(const ASym: TSymbol): Boolean;
  var
    L    : TList<string>;
    Owner: TSymbol;
  begin
    Result:= True;
    if NameWritten.ContainsKey(LowerCase(ASym.Name)) then Exit;
    if not TypedWrites.TryGetValue(LowerCase(ASym.Name), L) then Exit(False);
    if (ASym.Kind <> skField) or not ParentOf(ASym, Owner) then Exit;
    for var Leaf in L do
      if (TypeDescendsFrom(AStore, ALibStore, Leaf, Owner.Name) <> tdNo)
        or (TypeDescendsFrom(AStore, ALibStore, Owner.Name, Leaf) <> tdNo) then Exit;
    Result:= False;
  end;

  function ParentOf(const ASym: TSymbol; out AParent: TSymbol): Boolean;
  begin
    Result:= Parents.TryGetValue(ASym.ParentId, AParent);
    if Result or (ASym.ParentId <= 0) then Exit;
    AParent:= AStore.GetSymbolById(ASym.ParentId);
    Result:= AParent.Id = ASym.ParentId;
    if Result then Parents.Add(ASym.ParentId, AParent);
  end;

  { The same for TInner and TInner<T> of one file. }
  function NamesakeKey(const ASym: TSymbol): string;
  begin
    var Owner: TSymbol;
    Result:= if (ASym.Kind = skField) and ParentOf(ASym, Owner) then LowerCase(Format('%d|%s|%s', [ASym.FileId, Owner.Name, ASym.Name])) else '';
  end;

  procedure AddCandidate(const ASym: TSymbol);
  begin
    Cand.AddOrSetValue(ASym.Id, ASym);
    CandNames.AddOrSetValue(LowerCase(ASym.Name), True);
  end;

  procedure Queue(const ARef: TReference);
  var
    L: TList<TReference>;
  begin
    if not Pending.TryGetValue(ARef.FileId, L) then
    begin
      L:= TList<TReference>.Create;
      Pending.Add(ARef.FileId, L);
    end;
    L.Add(ARef);
  end;

  { Pass 1 for one ref: a bound write decides at once; a read is queued for the text check. }
  procedure Take(const R: TReference);
  var
    S: TSymbol;
  begin
    var IsRw: Boolean:= SameText(R.Kind, REF_READ) or SameText(R.Kind, REF_MEMBER_ACCESS);
    if SameText(R.NameText, 'InjectField') then Injected.AddOrSetValue(Coll.InjectedName(R), True);
    if (R.SymbolId > 0) and Cand.TryGetValue(R.SymbolId, S) then
    begin
      if (R.FileId = S.FileId) and (R.StartLine = S.StartLine) and (R.StartCol = S.StartCol) then Exit;
      if SameText(R.Kind, REF_WRITE) then Written.AddOrSetValue(R.SymbolId, True)
      else if IsRw then
      begin
        ReadSeen.AddOrSetValue(R.SymbolId, True);
        Queue(R);
      end;
    end
    else if (R.SymbolId <= 0) and CandNames.ContainsKey(LowerCase(R.NameText)) then
      if SameText(R.Kind, REF_WRITE) then NoteUnboundWrite(R)
      else if IsRw then Queue(R);
  end;
  function Undecided(AId: Int64): Boolean;
  begin
    Result:= ReadSeen.ContainsKey(AId) and not Written.ContainsKey(AId);
  end;

  { An initialised, absolute or absolute-aliased global; also one whose declaration
    cannot be read. Since extractor 1.33 (146 b1) the name after `absolute` is a READ
    ref, no longer a second var on the alias's line, so the alias's target is found by
    reading the other globals' declarations for `absolute <Name>`. }
  function NamesAsAbsoluteTarget(const ADecl, AName: string): Boolean;
  var
    P: Integer;
    W: string;
  begin
    P:= Pos('absolute', LowerCase(ADecl));
    if P = 0 then Exit(False);
    W:= Trim(Copy(ADecl, P + Length('absolute'), MaxInt));
    P:= 1;
    while (P <= Length(W)) and (IsNameChar(W[P]) or (W[P] = '.')) do Inc(P);
    W:= Copy(W, 1, P - 1);
    if W.Contains('.') then W:= Copy(W, W.LastIndexOf('.') + 2, MaxInt);
    Result:= SameText(W, AName);
  end;

  function GlobalExempt(const ASym: TSymbol): Boolean;
  var
    L: TList<TSymbol>;
  begin
    Result:= False;
    if not VarsByName.TryGetValue(LowerCase(ASym.Name), L) then Exit;
    if Coll.IsPublicHook(ASym) then Exit(True);
    for var V in L do
    begin
      var Tail: string:= Coll.DeclTail(V);
      if (V.Id = ASym.Id) and ((Tail = '') or Tail.Contains('=')) then Exit(True);
      if HasWord(Coll.DeclLine(V), 'absolute') then Exit(True);
    end;
    for var Others in VarsByName.Values do
      for var V in Others do
        if (V.Id <> ASym.Id) and NamesAsAbsoluteTarget(Coll.DeclLine(V), ASym.Name) then Exit(True);
  end;
  { v154 FPBATCH2 class 3: True when the finding must be withheld because a SIBLING project that lists
    the symbol's unit may write it: a bound 'write' ref of the name, or a member-access / read ref whose
    source text is followed by := (O.X := v, the same shape pass 2 reads in the own project) or writes by
    another shape of it (SiblingRefWrites), in any listing index. Also True, noted as undecided, when no verdict can be reached because a listing index
    is missing or stale. An assignment is name-based on purpose:
    a same-named one in the sibling silences. }
  function SiblingMayWrite(const ASym: TSymbol): Boolean;
  begin
    Result:= False;
    if AShared = nil then Exit;
    var UPath: string:= AStore.GetFilePath(ASym.FileId);
    var Low  : string:= LowerCase(ASym.Name);
    var Projs: string;
    case AShared.Judge(UPath,
           function(const S: ISymbolStore): Boolean
           begin
             Result:= False;
             { 1.68 LINTPERF2: the rows a one-name FindRefsNamingInFiles returned, from one pass per sibling }
             for var R in SibRefs.RefsNaming(S, Low) do
             begin
               if SameText(R.Kind, REF_WRITE) then Exit(True);
               if not (SameText(R.Kind, REF_READ) or SameText(R.Kind, REF_MEMBER_ACCESS)) or (R.StartLine < 1) then Continue;
               if SiblingRefWrites(SibColls, S, ALibStore, R, ASym, UPath) then Exit(True);
               var Src: TArray<string>:= SibRefs.LinesOf(S, R.FileId);  { nil when unreadable: no write evidence }
               if R.StartLine > Length(Src) then Continue;
               var At: Integer:= Src[R.StartLine - 1].ToLower.IndexOf(Low, Max(0, R.StartCol - 2));
               if At < 0 then Continue;
               if TRegEx.IsMatch(Copy(Src[R.StartLine - 1], At + Length(Low) + 1, MaxInt), '^(\s*(\[[^\]]*\]|\.\w+|\^))*\s*:=') then Exit(True);
             end;
           end, Projs) of
      svUsedElsewhere: Result:= True;
      svUndecided:
        begin
          NoteUndecidedSite(UPath, ASym.StartLine, READ_NEVER_ASSIGNED_RULE, AShared.Blocker);
          Result:= True;
        end;
    end;
  end;

  { 2.12: named in a conditional branch of its own file that this build leaves out }
  function NamedInLeftOut(const ASym: TSymbol): Boolean;
  var
    Names: TArray<THiddenName>;
  begin
    if not LeftOut.TryGetValue(ASym.FileId, Names) then
    begin
      Names:= THiddenNames.OfIndexed(AStore, ASym.FileId).LeftOut;
      LeftOut.Add(ASym.FileId, Names);
    end;
    Result:= False;
    for var Hidden: THiddenName in Names do
      if SameText(Hidden.Name, ASym.Name) then Exit(True);
  end;

  procedure Report(const ASym: TSymbol; AIsField: Boolean);
  var
    Owner: TSymbol;
  begin
    { 2.8 PREC28-B: dxNullPointF, ZeroRect: a variable used as the constant "all zero", never assigned on purpose. 2.9 GUARDS28:
      a number or a Boolean needs no such constant (ZeroOffset, EmptyCount) }
    if not AIsField and (CategoryInReach(AStore, Trim(ASym.Signature), ASym.FileId) not in [tcOrdinal, tcFloat, tcBoolean, tcEnum, tcChar]) and TRegEx.IsMatch(ASym.Name, '^(\w*[a-z])?(Null|Zero|Empty)([A-Z]\w*)?$') then Exit;
    var Fd: TLintFinding:= Default(TLintFinding);
    Fd.RuleId    := READ_NEVER_ASSIGNED_RULE;
    Fd.FileId    := ASym.FileId;
    Fd.FilePath  := AStore.GetFilePath(ASym.FileId);
    Fd.StartLine := ASym.StartLine;
    Fd.EndLine   := ASym.StartLine;
    Fd.StartCol  := if ASym.StartCol > 0 then ASym.StartCol else 1;
    Fd.EndCol    := Fd.StartCol + Length(ASym.Name);
    Fd.Severity  := 'warning';
    Fd.SymbolName:= ASym.Name;
    var What: string:= ASym.Name;
    if AIsField and ParentOf(ASym, Owner) then What:= Owner.Name + '.' + ASym.Name;
    Fd.Message   := Format(
      '%s %s is read but nothing in the project assigns or creates it -- every read sees its default ' +
      '(0 / nil / empty); assign it where it is meant, or remove it.',
      [if AIsField then 'Field' else 'Global variable', What]);
    Findings.Add(Fd);
  end;

begin
  Result:= nil;
  if AStore = nil then Exit;
  Cand       := TDictionary<Int64, TSymbol>.Create;
  CandNames  := TDictionary<string, Boolean>.Create;
  VarsByName := TObjectDictionary<string, TList<TSymbol>>.Create([doOwnsValues]);
  Written    := TDictionary<Int64, Boolean>.Create;
  ReadSeen   := TDictionary<Int64, Boolean>.Create;
  NameWritten:= TDictionary<string, Boolean>.Create;
  TypedWrites:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  Injected   := TDictionary<string, Boolean>.Create;
  Namesakes  := TDictionary<string, Boolean>.Create;
  LeftOut    := TDictionary<Int64, TArray<THiddenName>>.Create;
  RcvQuery   := nil;
  SibRefs    := nil;
  SibColls   := TObjectDictionary<Pointer, TCollector>.Create([doOwnsValues]);
  Pending    := TObjectDictionary<Int64, TList<TReference>>.Create([doOwnsValues]);
  Parents    := TDictionary<Int64, TSymbol>.Create;
  Coll       := TCollector.Create(AStore, ALibStore);
  Findings   := TList<TLintFinding>.Create;
  try
    { candidates: class / object fields outside the streamed sections, and globals }
    for var F in AStore.FindSymbolsByKind(KIND_FIELD, False, MaxInt) do
    begin
      var Owner: TSymbol;
      if not ParentOf(F, Owner) or (Owner.Kind <> skClass) then Continue;   { record fields: filled whole }
      if not F.VisExplicit or ContainsText(F.Modifiers, VIS_PUBLISHED) then Continue;  { DFM-streamed }
      AddCandidate(F);
    end;
    for var V in AStore.FindSymbolsByKind(KIND_VAR, False, MaxInt) do
    begin
      var Owner: TSymbol;
      if not ParentOf(V, Owner) or (Owner.Kind not in [skUnit, skProgram, skPackage]) then Continue;
      AddCandidate(V);
      var L: TList<TSymbol>;
      if not VarsByName.TryGetValue(LowerCase(V.Name), L) then
      begin
        L:= TList<TSymbol>.Create;
        VarsByName.Add(LowerCase(V.Name), L);
      end;
      L.Add(V);
    end;
    if Cand.Count = 0 then Exit;
    RcvQuery:= OpenReceiverQuery(AStore);

    { pass 1: bound writes decide at once; reads are queued for the text check }
    for var Fi in AStore.GetAllFileIds do
      for var R in AStore.GetReferencesFromFile(Fi) do Take(R);

    { the names still undecided -- only their unbound refs need the text check }
    var OpenNames: TDictionary<string, TArray<TSymbol>>:= TDictionary<string, TArray<TSymbol>>.Create;
    try
      for var Pair in Cand do
        if Undecided(Pair.Key) then
        begin
          var Same: TArray<TSymbol>;
          if not OpenNames.TryGetValue(LowerCase(Pair.Value.Name), Same) then Same:= nil;
          OpenNames.AddOrSetValue(LowerCase(Pair.Value.Name), Same + [Pair.Value]);
        end;
      { pass 2: classify the queued refs by their source text }
      for var PF in Pending do
        for var R in PF.Value do
        begin
          var Lc  : string:= LowerCase(R.NameText);
          var Same: TArray<TSymbol>;
          if R.SymbolId > 0 then
          begin
            if not Undecided(R.SymbolId) then Continue;
            if (Coll.Classify(R) = wvWrite) or Coll.MayFill(R, Cand[R.SymbolId]) then Written.AddOrSetValue(R.SymbolId, True);
          end
          else if OpenNames.TryGetValue(Lc, Same) and not NameWritten.ContainsKey(Lc) then
            if Coll.Classify(R) = wvWrite then NoteUnboundWrite(R)
            else  { an unbound receiver: only the candidates whose own type has the method }
              for var C: TSymbol in Same do
                if Coll.MayFill(R, C) then Written.AddOrSetValue(C.Id, True);
        end;
    finally
      OpenNames.Free;
    end;

    for var Id: Int64 in Written.Keys do Namesakes.AddOrSetValue(NamesakeKey(Cand[Id]), True);

    { the would-be findings, then the declaration-text exemptions }
    var Open: TList<TSymbol>:= TList<TSymbol>.Create;
    try
      for var Pair in Cand do
        if Undecided(Pair.Key) and not WriteMayReach(Pair.Value) then Open.Add(Pair.Value);
      if Open.Count > 0 then
      begin
        var PropWrites: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
        try
          for var Pr in AStore.FindSymbolsByKind(KIND_PROPERTY, False, MaxInt) do
          begin
            var W: string:= Coll.WriteAccessor(Pr);
            if W <> '' then PropWrites.AddOrSetValue(W, True);
          end;
          if AShared <> nil then
          begin
            var OpenLow: TArray<string>;  { TSiblingRefsByName drops repeated names }
            for var S in Open do OpenLow:= OpenLow + [LowerCase(S.Name)];
            SibRefs:= TSiblingRefsByName.Create(OpenLow);
          end;
          for var S in Open do
          begin
            var Lc: string:= LowerCase(S.Name);
            if PropWrites.ContainsKey(Lc) then Continue;
            { 2.7 LOCK27: the declaration text decides the exemptions; without it there is no finding }
            if TSourceFile.WasUnreadable(AStore.GetFilePath(S.FileId)) then Continue;
            var IsField: Boolean:= S.Kind = skField;
            if not IsField and GlobalExempt(S) then Continue;
            if IsField and (Coll.IsFilledByAttribute(S) or Injected.ContainsKey(Lc) or Namesakes.ContainsKey(NamesakeKey(S))) then Continue;

            if SiblingMayWrite(S) or NamedInLeftOut(S) then Continue;
            Report(S, IsField);
          end;
        finally
          PropWrites.Free;
        end;
      end;
    finally
      Open.Free;
    end;

    Findings.Sort(TComparer<TLintFinding>.Construct(
      function(const A, B: TLintFinding): Integer
      begin
        Result:= CompareText(A.FilePath, B.FilePath);
        if Result = 0 then Result:= A.StartLine - B.StartLine;
        if Result = 0 then Result:= A.StartCol - B.StartCol;
      end));
    Result:= Findings.ToArray;
  finally
    Findings.Free;
    SibColls.Free;
    SibRefs.Free;
    Coll.Free;
    Parents.Free;
    Pending.Free;
    RcvQuery.Free;
    TypedWrites.Free;
    LeftOut.Free;
    Namesakes.Free;
    Injected.Free;
    NameWritten.Free;
    ReadSeen.Free;
    Written.Free;
    VarsByName.Free;
    CandNames.Free;
    Cand.Free;
  end;
end;

end.
