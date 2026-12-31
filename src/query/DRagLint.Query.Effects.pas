unit DRagLint.Query.Effects;

/// <summary>2.14 EFFECTS314: what a routine, or a piece of source text, really changes, as three answers: no, yes, not known.
/// The one place rules, repairs and refactorings ask, instead of a guess of their own.</summary>
/// <remarks>Reads rows the index already has: the stored effect facts of each routine, its call edges, the dispatch edges of
/// virtual and interface methods, and the library index. It adds nothing to an index. What it adds to the stored fact of ONE
/// body: the change made through an object the routine holds, the join over all known implementations of a virtual or interface
/// method, and the mark "only a value it fills in on first use". Not seen: class operators of records, and a routine behind a
/// variable of a procedural type (answered "not known" where its declaration shows it).</remarks>

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Query.Effects.Maker
  ;

type
  /// <summary>The answer to "does it change something?".</summary>
  TEffectAnswer = (eaNo, eaYes, eaNotKnown);

  /// <summary>Where a change is seen from outside of the routine.</summary>
  TEffectPlace = (epOwnObject, epParameter, epElsewhere, epOuterLocal);
  /// <summary>Some of the places.</summary>
  TEffectPlaces = set of TEffectPlace;

  /// <summary>What a routine or a piece of text changes.</summary>
  TRoutineEffect = record
    /// <summary>eaYes: a change is seen. eaNo: proved that there is none. eaNotKnown: neither.</summary>
    Changes: TEffectAnswer;
    /// <summary>Where the change of an eaYes answer lands.</summary>
    Places: TEffectPlaces;
    /// <summary>The 0-based parameters written through, when epParameter is in Places.</summary>
    Params: TArray<Integer>;
    /// <summary>True when each change that was seen only fills in a value the routine keeps for the next call.</summary>
    OnlyCache: Boolean;
    /// <summary>What is changed; '' without a change.</summary>
    Witness: string;
    /// <summary>What is not known; may stand beside a change.</summary>
    Gap: string;
    /// <summary>The name in the text the answer comes from, with its 1-based place; OfRange only.</summary>
    Name: string;
    /// <summary>1-based line of Name.</summary>
    Line: Integer;
    /// <summary>1-based byte column of Name.</summary>
    Col: Integer;
    /// <summary>Can the second evaluation in a row give another answer than the first, as far as changes of its own go?</summary>
    /// <returns>eaNo also for a routine that only fills in a value on first use.</returns>
    /// <remarks>For rules. A repair asks Changes: a filled-in value is a change to it.</remarks>
    function MayDiffer: TEffectAnswer;
  end;

  /// <summary>Is each change ARoutine makes only a value it keeps for the next call?</summary>
  TCacheTest = reference to function(const ARoutine: TSymbol): Boolean;

  /// <summary>One parameter of a stored signature.</summary>
  TSignatureParam = record
    /// <summary>var, out, const, or '' for a parameter by value.</summary>
    Mode    : string;
    /// <summary>Its name.</summary>
    Name    : string;
    /// <summary>Its type; '' for an untyped parameter.</summary>
    TypeName: string;
  end;

  /// <summary>Answers effect questions for one open index.</summary>
  /// <remarks>Each routine is worked out once and kept: use one instance for a whole run, only while the index is not written.
  /// Not thread-safe. The stores belong to the caller.</remarks>
  TEffects = class  // dl:ok high-response@1ecd -- REVIEWED 2026-12-30 EFFECTS314: the one place that asks index, library and source for an effect; its many callees are store reads
  strict private type
    TCall = record
      TargetId: Int64;
      Name, Receiver: string;
    end;
    TPlaceRow = record
      Kind, Name, Receiver, Target, TargetKind: string;
      Line, Col: Integer;
      FileId, SymbolId, EdgeTo: Int64;
      IsCertain, IsAddress: Boolean;
    end;
  strict private
    FStore  : ISymbolStore;
    FLibrary: ISymbolStore;
    FCache  : TCacheTest;
    FKnown  : TDictionary<Int64, TRoutineEffect>;
    FBodies : TDictionary<Int64, TRoutineEffect>;
    FSources: TDictionary<string, TArray<string>>;
    FMaker  : TMakerCheck;
    function LinesOf(const AStore: ISymbolStore; AFileId: Int64): TArray<string>;
    function CallsOf(AId: Int64): TArray<TCall>;
    function RowsIn(AFileId: Int64; ALine, ACol, AEndLine, AEndCol: Integer): TArray<TPlaceRow>;
    function FindName(const ARoutine: TSymbol; const AName: string; out AKind: TSymbolKind; out AOrdinal: Integer): Boolean;
    function PlacesAtCaller(const ARoutine: TSymbol; const AEffect: TRoutineEffect; const AReceiver: string;
      out AOrdinal: Integer): TEffectPlaces;
    class function IsPairedLock(const ACall: TCall; const ACalls: TArray<TCall>): Boolean; static;
    function ThroughCalls(const ARoutine: TSymbol; const AStoredGap: string; AStoredPlaces: TEffectPlaces): TRoutineEffect;
    function IsExcusedByIndex(const ACall: TCall; const ACallee: TSymbol): Boolean;
    function JudgeBody(const ARoutine: TSymbol): TRoutineEffect;
    function OfBody(const ARoutine: TSymbol): TRoutineEffect;
    procedure CollectBodies(const ARoutine: TSymbol; AOut: TList<Int64>; var AOpen: Boolean);
    function OfAllBodies(const ARoutine: TSymbol): TRoutineEffect;
    function OfProperty(const AStore: ISymbolStore; const AProperty: TSymbol): TRoutineEffect;
    function OfLibrarySymbol(const ASymbol: TSymbol): TRoutineEffect;
    function OfLibraryName(const AName: string): TRoutineEffect;
    function OfUnbound(const ARow: TPlaceRow; const ARows: TArray<TPlaceRow>): TRoutineEffect;
    function OfRow(const ARow: TPlaceRow; const ARows: TArray<TPlaceRow>): TRoutineEffect;
    function BehindName(const ARow: TPlaceRow): string;
    function MakersOf(const ARow: TPlaceRow; out AStore: ISymbolStore): TArray<TSymbol>;
    function MadeClass(const ARow: TPlaceRow; const ARows: TArray<TPlaceRow>; const AMakerStore: ISymbolStore; const AMakers: TArray<TSymbol>;
      out AStore: ISymbolStore): TSymbol;
    function OfLibraryMaker(const AMaker: TSymbol): TRoutineEffect;
    function OfMaker(const ARow: TPlaceRow; const AMade: TSymbol; const AMadeStore, AMakerStore: ISymbolStore;
      const AMakers: TArray<TSymbol>; const AOwn: TArray<string>): TRoutineEffect;
    function WritesForeign(const ARow: TPlaceRow; const ARows: TArray<TPlaceRow>; const ARoot: string): string;
    function OutsideOfWrite(const ARow: TPlaceRow; const AOwn: TArray<string>): TRoutineEffect;
    function OutsideOfRow(const ARow: TPlaceRow; const ARows: TArray<TPlaceRow>; const AOwn: TArray<string>): TRoutineEffect;
  public
    /// <summary>Opens the answers over an index.</summary>
    /// <param name="AStore">The project index.</param>
    /// <param name="ALibrary">The library index of the run, or nil: nothing is known of a library routine then.</param>
    /// <param name="ACache">Tells a value kept for the next call from a real change; nil: every change counts as one.</param>
    constructor Create(const AStore, ALibrary: ISymbolStore; const ACache: TCacheTest);
    /// <summary>Frees what was worked out; the stores stay open.</summary>
    destructor Destroy; override;
    /// <summary>Can a call of the routine reach another body than its own: a virtual method or a method of an interface?</summary>
    /// <param name="ARoutine">A routine of the project index.</param>
    /// <returns>True for a virtual, dynamic or overriding method and for an interface method.</returns>
    function IsDispatched(const ARoutine: TSymbol): Boolean;
    /// <summary>What a call of the routine changes.</summary>
    /// <param name="AId">Symbol id in the project index.</param>
    /// <returns>For a virtual or interface method: eaYes only when each known implementation changes something, else eaNotKnown;
    /// never eaNo, because another program may add an implementation.</returns>
    function OfRoutine(AId: Int64): TRoutineEffect;
    /// <summary>What evaluating a piece of source text changes: every call, property and name in it.</summary>
    /// <param name="AFileId">The file in the project index.</param>
    /// <param name="ALine">1-based first line.</param>
    /// <param name="ACol">1-based byte column of the first character.</param>
    /// <param name="AEndLine">1-based last line.</param>
    /// <param name="AEndCol">1-based byte column behind the last character.</param>
    /// <returns>eaYes with the first name that changes something; one that is no mere cache goes first. eaNo only when each name is
    /// proved. The caller makes sure that the index still matches the file (see Name, Line, Col).</returns>
    function OfRange(AFileId: Int64; ALine, ACol, AEndLine, AEndCol: Integer): TRoutineEffect;
    /// <summary>The called routines without a body: abstract methods and methods of an interface.</summary>
    /// <returns>Those with a certain call; empty for a store that is no index file.</returns>
    /// <remarks>ISymbolStore.FindSymbolsWithFacts leaves them out: they have no facts of their own.</remarks>
    function CalledWithoutBody: TArray<TSymbol>;
    /// <summary>Does the text read nothing but constants and types?</summary>
    /// <param name="AFileId">The file in the project index.</param>
    /// <param name="ALine">1-based first line.</param>
    /// <param name="ACol">1-based column of the first character.</param>
    /// <param name="AEndLine">1-based last line.</param>
    /// <param name="AEndCol">1-based column behind the last character.</param>
    /// <returns>True when no other code can change the value. A local variable counts as something other code can change:
    /// a nested routine or a pointer to it may write it.</returns>
    function ReadsOnlyFixed(AFileId: Int64; ALine, ACol, AEndLine, AEndCol: Integer): Boolean;
    /// <summary>What a piece of code does apart from work on its own variables and the objects in them.</summary>
    /// <param name="AFileId">The file in the project index.</param>
    /// <param name="ALine">1-based first line.</param>
    /// <param name="AEndLine">1-based last line.</param>
    /// <param name="AOwn">The variables that belong to the code.</param>
    /// <returns>One entry for each name in source order: eaYes for a change of something else, eaNotKnown for a call that may be
    /// one. Name, Line and Col are set. A value only filled in on first use is left out.</returns>
    /// <remarks>A method that only changes the object of an own variable, and a constructor that only fills its object, are left out.
    /// A constructor of the library counts like one of the project. One that writes a global or class variable, changes an object the
    /// new one does not hold, or gives Self to other code is eaYes (see TMakerCheck).
    /// So is a virtual method called on a variable of somebody else, when the one of its declared class writes a field.</remarks>
    function OutsideOf(AFileId: Int64; ALine, AEndLine: Integer; const AOwn: TArray<string>): TArray<TRoutineEffect>;
    /// <summary>The facts a rule about a CALL of the routine has to judge by.</summary>
    /// <param name="ARoutine">The called routine as the index binds it.</param>
    /// <param name="AStored">Its stored facts; Default when it has none.</param>
    /// <param name="AFacts">Out: AStored, or facts in the same form that name the change found through an object it holds or in
    /// each known implementation.</param>
    /// <returns>False when no change is known, or when it is only a value kept for the next call.</returns>
    function FactsForCall(const ARoutine: TSymbol; const AStored: TSymbolFacts; out AFacts: TSymbolFacts): Boolean;
    /// <summary>As FactsForCall for the body of the routine alone: no other implementation is asked.</summary>
    /// <param name="ARoutine">A routine with a body.</param>
    /// <param name="AStored">Its stored facts.</param>
    /// <param name="AFacts">Out: AStored, or facts in the same form that name the change found through an object it holds.</param>
    /// <returns>False when no change is known, or when the change found is only a value kept for the next call.</returns>
    function FactsForBody(const ARoutine: TSymbol; const AStored: TSymbolFacts; out AFacts: TSymbolFacts): Boolean;
  end;

/// <summary>A parameter of a stored signature.</summary>
/// <param name="ASignature">Signature text as the index stores it.</param>
/// <param name="AOrdinal">0-based position.</param>
/// <param name="AParam">Out: the parameter.</param>
/// <returns>False when the signature has no such parameter.</returns>
function SignatureParam(const ASignature: string; AOrdinal: Integer; out AParam: TSignatureParam): Boolean;

/// <summary>Is a parameter declared BY VALUE with a scalar or string type? Writing it (Inc(AIdx)) changes a local copy the
/// caller never sees, so it is no effect.</summary>
/// <param name="ASignature">Signature text as the index stores it.</param>
/// <param name="AOrdinal">0-based position.</param>
/// <returns>False for var, out and const, and for an array, class, pointer or untyped parameter.</returns>
function IsByValueScalarParam(const ASignature: string; AOrdinal: Integer): Boolean;

/// <summary>True when an effect witness names a GAP in the proof, not an effect: an unbound callee, a callee with no
/// facts (a C import), or an unbound member.</summary>
/// <param name="AWitness">The stored effect_witness text of a routine.</param>
/// <returns>True for a gap witness. False for a proven effect (a field / global / parameter write, file system,
/// SQL) and for an empty witness.</returns>
/// <remarks>2.3 FPFIX23B: the summary keeps ONE witness. When it is a gap, a `g` / `s` flag beside the `?` has no
/// shown evidence, and the finding would read `has an effect (calls LowerCase (unbound))` -- pure RTL names such
/// as LowerCase, SameText, MatchStr and the ts_node_* getters were 1,153 of 2,028 findings on the 2.2 self-run.
/// A finding must show a proven effect (the REVFIX-162A S6 principle: a summary with `?` proves nothing). 2.3
/// PURITYWIT23: the purity stage now replaces a gap witness by the first global / own-field / parameter witness, so
/// on a fresh index a gap witness means no such write exists; an index whose purity rows predate that change can
/// still hide a real global write here until its routines are re-scanned.</remarks>
function IsGapWitness(const AWitness: string): Boolean;

implementation

uses
  System.Classes
  , System.StrUtils
  , System.RegularExpressions
  , FireDAC.Stan.Param // dl:unit FireDAC.Stan.Param accepted -- TFDParam.AsLargeInt is inline: dcc expands it only with the declaring unit in uses (H2443)
  , FireDAC.Comp.Client
  , DRagLint.Core.Encoding
  , DRagLint.Core.NameRegEx
  , DRagLint.Core.DelphiName
  , DRagLint.Sql.WideBind
  , DRagLint.Analysis.Purity
  , DRagLint.Storage.SQLite
  ;

const
  PROVEN_FREE = 1;
  NOT_COMPUTED = -1;
  CERTAIN = 'certain';
  WORD_SELF = 'self';
  KIND_CALL = 'call';
  KIND_INDEX = 'index-access';
  KIND_WRITE = 'write';
  KIND_TYPE = 'type_use';
  TOUCHES = 'touches ';
  EDGE_ADDRESS = 'address';
  SQL_READ = 'reads SQL ';
  { more implementations than this are not joined: the answer is "not known" }
  MAX_BODIES = 400;
  VARIABLES = [skLocalVar, skParam, skField, skVarDecl];
  ROUTINES = [skFunction, skProcedure, skMethod, skConstructor, skDestructor];
  { a name of these kinds is only read }
  PLAIN_NAMES = [skLocalVar, skParam, skField, skVarDecl, skConstDecl, skEnumValue, skEnum, skClass, skRecord, skInterface, skTypeAlias, skClassRef,
    skUnit, skForm];
  { a name that needs no declaration }
  PLAIN_WORDS: array[0..4] of string = ('result', WORD_SELF, 'nil', 'true', 'false');
  SQL_CALLS = 'SELECT e.target_symbol_id, COALESCE(r.receiver_text, ''''), r.name_text FROM refs r JOIN call_edges e ON e.ref_id = r.id ' +
    'WHERE r.enclosing_symbol_id = :id AND e.confidence = ''certain'' AND ';
  SQL_CALLS_ORDER = ' ORDER BY r.start_line, r.start_col, r.id';
  SQL_NAME = 'SELECT r.symbol_id FROM refs r WHERE r.enclosing_symbol_id = :id AND r.name_text = :name COLLATE NOCASE ' +
    'AND r.symbol_id IS NOT NULL AND COALESCE(r.receiver_text, '''') = '''' ORDER BY r.id LIMIT 1';
  SQL_NO_BODY = 'SELECT s.id FROM symbols s LEFT JOIN symbol_facts f ON f.symbol_id = s.id WHERE f.body_loc IS NULL ' +
    'AND s.kind IN (''method'', ''function'', ''procedure'') AND s.id IN (SELECT target_symbol_id FROM call_edges WHERE confidence = ''certain'') ORDER BY s.id';
  SQL_ROWS = 'SELECT r.kind, r.name_text, COALESCE(r.receiver_text, ''''), COALESCE(r.external_target, ''''), COALESCE(r.external_kind, ''''), ' +
    'r.start_line, r.start_col, COALESCE(r.symbol_id, 0), COALESCE(e.target_symbol_id, 0), COALESCE(e.confidence, ''''), %s ' +
    'FROM refs r LEFT JOIN call_edges e ON e.ref_id = r.id WHERE r.file_id = :file AND r.start_line BETWEEN :a AND :b ' +
    'ORDER BY r.start_line, r.start_col, CASE WHEN e.ref_id IS NULL THEN 1 ELSE 0 END, CASE WHEN r.symbol_id IS NULL THEN 1 ELSE 0 END, r.id';

function NotKnown(const AGap: string): TRoutineEffect;
begin
  Result:= Default(TRoutineEffect);
  Result.Changes:= eaNotKnown;
  Result.Gap:= AGap;
end;

function NoChange: TRoutineEffect;
begin
  Result:= Default(TRoutineEffect);
end;

{ The name a receiver starts with, lower case: `FList` of `Self.FList.Items[3]`; '' for the object itself. AOk is False when it
  starts with a cast or a call. }
function RootOf(const AReceiver: string; out AOk: Boolean): string;
begin
  var LText: string:= LowerCase(Trim(AReceiver));
  if StartsStr(WORD_SELF + '.', LText) then LText:= Copy(LText, Length(WORD_SELF) + 2, MaxInt);
  if LText = WORD_SELF then LText:= '';
  var LMatch: TMatch:= TRegEx.Match(LText, '^[a-z_]\w*');
  Result:= LMatch.Value;
  AOk:= (LText = '') or (LMatch.Success and not StartsStr('(', TrimLeft(Copy(LText, LMatch.Length + 1, MaxInt))));
end;

{ ---- TRoutineEffect ---- }

function TRoutineEffect.MayDiffer: TEffectAnswer;
begin
  Result:= if (Changes = eaYes) and OnlyCache then eaNo else Changes;
end;

{ ---- TEffects ---- }

constructor TEffects.Create(const AStore, ALibrary: ISymbolStore; const ACache: TCacheTest);
begin
  inherited Create;
  FStore  := AStore;
  FLibrary:= ALibrary;
  FCache  := ACache;
  FKnown  := TDictionary<Int64, TRoutineEffect>.Create;
  FBodies := TDictionary<Int64, TRoutineEffect>.Create;
  FSources:= TDictionary<string, TArray<string>>.Create;
  FMaker  := TMakerCheck.Create(AStore, ALibrary);
end;

destructor TEffects.Destroy;
begin
  FMaker.Free;
  FSources.Free;
  FBodies.Free;
  FKnown.Free;
  inherited Destroy;
end;

function TEffects.LinesOf(const AStore: ISymbolStore; AFileId: Int64): TArray<string>;
begin
  var LPath: string:= AStore.GetFilePath(AFileId);
  if FSources.TryGetValue(LPath, Result) then Exit;
  Result:= nil;
  try
    if (LPath <> '') and FileExists(LPath) then Result:= ReadSourceFileLines(LPath);
  except
    on EStreamError do Result:= nil; { a locked file: what it declares is not known }
  end;
  FSources.Add(LPath, Result);
end;

{ The certain calls in the body of a routine, a property that calls its accessor among them, in source order. }
function TEffects.CallsOf(AId: Int64): TArray<TCall>;
begin
  Result:= nil;
  if FStore is not TSQLiteSymbolStore then Exit;
  var LStore: TSQLiteSymbolStore:= TSQLiteSymbolStore(FStore);
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= LStore.GetConnection;
    LQuery.SQL.Text:= SQL_CALLS + CallsOnlyEdgeSql('e', LStore.HasCallEdgeKind) + SQL_CALLS_ORDER;
    LQuery.ParamByName('id').AsLargeInt:= AId;
    LQuery.Open;
    while not LQuery.Eof do
    begin
      var LCall: TCall;
      LCall.TargetId:= LQuery.Fields[0].AsLargeInt;
      LCall.Receiver:= LQuery.Fields[1].AsString;
      LCall.Name:= LQuery.Fields[2].AsString;
      Result:= Result + [LCall];
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
end;

{ What a bare name in the body of a routine is; for one of its own parameters AOrdinal is the position. False: not in the index. }
function TEffects.FindName(const ARoutine: TSymbol; const AName: string; out AKind: TSymbolKind; out AOrdinal: Integer): Boolean;
begin
  AKind:= Default(TSymbolKind);
  AOrdinal:= -1;
  var LCount: Integer:= 0;
  for var LChild: TSymbol in FStore.FindAllChildSymbols(ARoutine.Id) do
  begin
    if SameText(LChild.Name, AName) then
    begin
      if LChild.Kind = skParam then AOrdinal:= LCount;
      AKind:= LChild.Kind;
      Exit(True);
    end;
    if LChild.Kind = skParam then Inc(LCount);
  end;
  Result:= False;
  if FStore is not TSQLiteSymbolStore then Exit;
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= TSQLiteSymbolStore(FStore).GetConnection;
    LQuery.SQL.Text:= SQL_NAME;
    LQuery.ParamByName('id').AsLargeInt:= ARoutine.Id;
    BindText(LQuery.ParamByName('name'), AName);
    LQuery.Open;
    Result:= not LQuery.Eof;
    if Result then AKind:= FStore.GetSymbolById(LQuery.Fields[0].AsLargeInt).Kind;
  finally
    LQuery.Free;
  end;
end;

{ Where the change AEffect of a called routine lands for the caller ARoutine; [] when it stays inside or is not known. }
function TEffects.PlacesAtCaller(const ARoutine: TSymbol; const AEffect: TRoutineEffect; const AReceiver: string;
  out AOrdinal: Integer): TEffectPlaces;
begin
  AOrdinal:= -1;
  Result:= AEffect.Places * [epElsewhere, epOuterLocal];
  if epOwnObject not in AEffect.Places then Exit;
  var LIsPlain: Boolean;
  var LRoot: string:= RootOf(AReceiver, LIsPlain);
  if not LIsPlain then Exit;
  if LRoot = '' then Exit(Result + [epOwnObject]);
  var LKind: TSymbolKind;
  if not FindName(ARoutine, LRoot, LKind, AOrdinal) then Exit;
  case LKind of
    skField, skProperty: Include(Result, epOwnObject);
    skVarDecl: Include(Result, epElsewhere);
    skParam: if AOrdinal >= 0 then Include(Result, epParameter);
  end;
end;

{ Takes or gives back a lock whose other half the same routine calls on the same object: nothing of it is left afterwards. }
class function TEffects.IsPairedLock(const ACall: TCall; const ACalls: TArray<TCall>): Boolean;
begin
  Result:= False;
  var LOther: string:= LockPartner(ACall.Name);
  if LOther <> '' then
    for var LCall: TCall in ACalls do
      if SameText(LCall.Name, LOther) and SameText(LCall.Receiver, ACall.Receiver) then Exit(True);
end;

{ Did the index stage see this call and leave it out of the stored fact of a routine without a proven effect? For a callee
  with a proven effect it writes `calls Add (writes its own fields; receiver FList)`, on a plain receiver or none, except
  where the call fills a cache, fills an object made on first use or stands in a raise. Its word stands: the lines around
  the call are not read again here. }
function TEffects.IsExcusedByIndex(const ACall: TCall; const ACallee: TSymbol): Boolean;
const
  SELF_DOT = 'Self.';
begin
  var LRoot: string:= if StartsText(SELF_DOT, ACall.Receiver) then Copy(ACall.Receiver, Length(SELF_DOT) + 1, MaxInt) else ACall.Receiver;
  Result:= ((LRoot = '') or IsValidIdent(LRoot)) and not IsDispatched(ACallee) and
    (TEffectSummary.Decode(FStore.GetSymbolFacts(ACallee.Id).EffectSummary).Flags * [efSelfFields, efGlobal] <> []);
end;

{ The stored fact shows no change, only a gap: is there one in what the routine calls? }
function TEffects.ThroughCalls(const ARoutine: TSymbol; const AStoredGap: string; AStoredPlaces: TEffectPlaces): TRoutineEffect;
begin
  Result:= NotKnown(AStoredGap);
  var LCalls: TArray<TCall>:= CallsOf(ARoutine.Id);
  for var LCall: TCall in LCalls do
  begin
    if (LCall.TargetId = ARoutine.Id) or IsPairedLock(LCall, LCalls) then Continue;
    var LCallee: TSymbol:= FStore.GetSymbolById(LCall.TargetId);
    { an object is often made on first use only: what its constructor changes proves nothing about this routine }
    if LCallee.Kind not in ROUTINES - [skConstructor] then Continue;
    if (AStoredPlaces = []) and IsExcusedByIndex(LCall, LCallee) then Continue;
    { `inherited Load` runs that one body }
    var LIsInherited: Boolean:= SameText(LCallee.Name, ARoutine.Name) and (LCall.Receiver = '') and (LCallee.ParentId <> ARoutine.ParentId);
    var LEffect: TRoutineEffect:= if LIsInherited then OfBody(LCallee) else OfRoutine(LCallee.Id);
    if LEffect.Changes <> eaYes then Continue;
    { does this routine as a whole only fill its cache? The test sees no body behind a virtual or interface method }
    if not LEffect.OnlyCache and not IsDispatched(LCallee) then LEffect.OnlyCache:= Assigned(FCache) and FCache(ARoutine);
    var LOrdinal: Integer;
    var LPlaces: TEffectPlaces:= PlacesAtCaller(ARoutine, LEffect, LCall.Receiver, LOrdinal);
    if LPlaces = [] then Continue;
    if (Result.Changes = eaYes) and LEffect.OnlyCache then Continue;
    Result.Changes:= eaYes;
    Result.Places:= LPlaces;
    Result.Params:= if LOrdinal >= 0 then [LOrdinal] else nil;
    Result.OnlyCache:= LEffect.OnlyCache;
    Result.Witness:= Format('calls %s%s: %s', [if LCall.Receiver = '' then '' else LCall.Receiver + '.', LCallee.Name, LEffect.Witness]);
    if not Result.OnlyCache then Exit;
  end;
end;

function TEffects.JudgeBody(const ARoutine: TSymbol): TRoutineEffect;
begin
  var LFacts: TSymbolFacts:= FStore.GetSymbolFacts(ARoutine.Id);
  if not LFacts.Present or (LFacts.EffectFree = NOT_COMPUTED) then Exit(NotKnown(ARoutine.Name + ' has no body in the index'));
  if LFacts.EffectFree = PROVEN_FREE then Exit(NoChange);
  var LSum: TEffectSummary:= TEffectSummary.Decode(LFacts.EffectSummary);
  Result:= NotKnown(LFacts.EffectWitness);
  for var LParam: Integer in LSum.Params do
    if not IsByValueScalarParam(ARoutine.Signature, LParam) then Result.Params:= Result.Params + [LParam];
  if Result.Params <> nil then Include(Result.Places, epParameter);
  if efSelfFields in LSum.Flags then Include(Result.Places, epOwnObject);
  if efGlobal in LSum.Flags then Include(Result.Places, epElsewhere);
  if efOuterFrame in LSum.Flags then Include(Result.Places, epOuterLocal);
  if (efHeap in LSum.Flags) and (efUnknown not in LSum.Flags) then Include(Result.Places, epElsewhere);
  if (Result.Places = []) and (efUnknown not in LSum.Flags) then Exit(NoChange);
  { a query of the database changes nothing, but nobody knows what the next one answers }
  if StartsStr(SQL_READ, LFacts.EffectWitness) and (Result.Places = [epElsewhere]) then Exit(NotKnown(LFacts.EffectWitness));
  if (Result.Places = []) or IsGapWitness(LFacts.EffectWitness) then Exit(ThroughCalls(ARoutine, LFacts.EffectWitness, Result.Places));
  Result.Changes:= eaYes;
  Result.Witness:= LFacts.EffectWitness;
  Result.Gap:= if efUnknown in LSum.Flags then 'a part of it is not known' else '';
  Result.OnlyCache:= Assigned(FCache) and FCache(ARoutine);
end;

{ JudgeBody, once for each routine. A routine met again while it is judged is not known: that ends a circle of calls. }
function TEffects.OfBody(const ARoutine: TSymbol): TRoutineEffect;
begin
  if FBodies.TryGetValue(ARoutine.Id, Result) then Exit;
  FBodies.Add(ARoutine.Id, NotKnown(ARoutine.Name + ' calls itself'));
  Result:= JudgeBody(ARoutine);
  FBodies[ARoutine.Id]:= Result;
end;

function TEffects.IsDispatched(const ARoutine: TSymbol): Boolean;
begin
  Result:= ARoutine.IsVirtual or ((ARoutine.ParentId > 0) and (FStore.GetSymbolById(ARoutine.ParentId).Kind = skInterface));
end;

{ The routines with a body a call of ARoutine can reach. AOpen: one of the links is a guess. }
procedure TEffects.CollectBodies(const ARoutine: TSymbol; AOut: TList<Int64>; var AOpen: Boolean);
var
  LSeen: TDictionary<Int64, Boolean>;
  LNext: TQueue<Int64>;
begin
  LSeen:= TDictionary<Int64, Boolean>.Create;
  LNext:= TQueue<Int64>.Create;
  try
    LNext.Enqueue(ARoutine.Id);
    while (LNext.Count > 0) and (AOut.Count <= MAX_BODIES) do
    begin
      var LId: Int64:= LNext.Dequeue;
      if not LSeen.TryAdd(LId, True) then Continue;
      if FStore.GetSymbolById(LId).ImplStartLine > 0 then AOut.Add(LId);
      for var LLink: TDispatchLink in FStore.FindDispatchLinks(LId, {AToBases=}False) do
        if LLink.Confidence = CERTAIN then LNext.Enqueue(LLink.OtherId) else AOpen:= True;
    end;
  finally
    LNext.Free;
    LSeen.Free;
  end;
end;

{ A virtual or interface method: the answer of all known implementations together. }
function TEffects.OfAllBodies(const ARoutine: TSymbol): TRoutineEffect;
var
  LBodies: TList<Int64>;
begin
  var LOpen: Boolean:= False;
  LBodies:= TList<Int64>.Create;
  try
    CollectBodies(ARoutine, LBodies, LOpen);
    if LBodies.Count = 0 then Exit(NotKnown('no implementation of ' + ARoutine.Name + ' is in the index'));
    if LBodies.Count > MAX_BODIES then Exit(NotKnown(ARoutine.Name + ' has too many implementations'));
    var LFirst: string:= '';
    var LChanging: Integer:= 0;
    var LFree: Integer:= 0;
    var LJoined: TRoutineEffect:= NoChange;
    LJoined.OnlyCache:= True;
    for var LId: Int64 in LBodies do
    begin
      var LBody: TSymbol:= FStore.GetSymbolById(LId);
      var LEffect: TRoutineEffect:= OfBody(LBody);
      if LEffect.Changes = eaNo then Inc(LFree);
      if LEffect.Changes <> eaYes then Continue;
      Inc(LChanging);
      LJoined.Places:= LJoined.Places + LEffect.Places;
      LJoined.OnlyCache:= LJoined.OnlyCache and LEffect.OnlyCache;
      for var LParam: Integer in LEffect.Params do
        if not TArray.Contains<Integer>(LJoined.Params, LParam) then LJoined.Params:= LJoined.Params + [LParam];
      if (LFirst = '') or (LJoined.OnlyCache <> LEffect.OnlyCache) then
        LFirst:= LBody.QualifiedName + ': ' + LEffect.Witness;
    end;
    if (LChanging = LBodies.Count) and not LOpen then
    begin
      Result:= LJoined;
      Result.Changes:= eaYes;
      Result.Gap:= 'an implementation outside of this index';
      Result.Witness:= if LChanging = 1 then 'the one known implementation ' + LFirst
        else Format('each of its %d known implementations, first %s', [LChanging, LFirst]);
      Exit;
    end;
    if LChanging > 0 then Exit(NotKnown(Format('%d of %d known implementations of %s change something, first %s', [LChanging, LBodies.Count, ARoutine.Name, LFirst])));
    Result:= NotKnown(if LFree = LBodies.Count then Format('no known implementation of %s changes something, another may', [ARoutine.Name])
      else ARoutine.Name + ' is called through a virtual or interface method');
  finally
    LBodies.Free;
  end;
end;

function TEffects.OfRoutine(AId: Int64): TRoutineEffect;
begin
  if FKnown.TryGetValue(AId, Result) then Exit;
  var LRoutine: TSymbol:= FStore.GetSymbolById(AId);
  if LRoutine.Id <> AId then Exit(NotKnown('the routine is not in the index'));
  FKnown.Add(AId, NotKnown(LRoutine.Name + ' calls itself')); { in progress }
  Result:= if IsDispatched(LRoutine) then OfAllBodies(LRoutine) else OfBody(LRoutine);
  FKnown[AId]:= Result;
end;

{ Reading a property: its field, or its getter. }
function TEffects.OfProperty(const AStore: ISymbolStore; const AProperty: TSymbol): TRoutineEffect;
begin
  Result:= NotKnown('what reads the property ' + AProperty.Name + ' is not known');
  var LLines: TArray<string>:= LinesOf(AStore, AProperty.FileId);
  if (AProperty.StartLine < 1) or (AProperty.EndLine > Length(LLines)) then Exit;
  var LText: string:= string.Join(' ', Copy(LLines, AProperty.StartLine - 1, AProperty.EndLine - AProperty.StartLine + 1));
  var LRead: TMatch:= TNameRegEx.Match(LText, '\bproperty\s+' + AProperty.Name + '\b[^;]*?\bread\s+(\w+)', [roIgnoreCase]);
  if not LRead.Success then Exit;
  for var LMember: TSymbol in AStore.FindAllChildSymbols(AProperty.ParentId) do
    if SameText(LMember.Name, LRead.Groups[1].Value) then
    begin
      if LMember.Kind = skField then Exit(NoChange);
      if LMember.Kind in ROUTINES then Exit(if AStore = FStore then OfRoutine(LMember.Id) else OfLibrarySymbol(LMember));
    end;
end;

function TEffects.OfLibrarySymbol(const ASymbol: TSymbol): TRoutineEffect;  // dl:ok too-many-exit-points@a2e1 -- REVIEWED 2026-12-30 EFFECTS314: one Exit per kind of name in the order they are tried; joined into one expression the order is lost
begin
  if ASymbol.Kind in PLAIN_NAMES then Exit(NoChange);
  if ASymbol.Kind = skProperty then Exit(OfProperty(FLibrary, ASymbol));
  Result:= NotKnown('what ' + ASymbol.QualifiedName + ' of the library changes is not known');
  if (ASymbol.Kind not in ROUTINES) or ASymbol.IsVirtual or (FLibrary.GetSymbolById(ASymbol.ParentId).Kind = skInterface) then Exit;
  var LFacts: TSymbolFacts:= FLibrary.GetSymbolFacts(ASymbol.Id);
  if not LFacts.Present then Exit;
  if LFacts.EffectFree = PROVEN_FREE then Exit(NoChange);
  var LFlags: TEffectFlags:= TEffectSummary.Decode(LFacts.EffectSummary).Flags;
  if (LFlags * [efGlobal, efSelfFields] = []) or IsGapWitness(LFacts.EffectWitness) or StartsStr(SQL_READ, LFacts.EffectWitness) then Exit;
  Result.Changes:= eaYes;
  Result.Places:= if efGlobal in LFlags then [epElsewhere] else [epOwnObject];
  Result.Witness:= LFacts.EffectWitness;
end;

{ All declarations of a library name have to agree. }
function TEffects.OfLibraryName(const AName: string): TRoutineEffect;
begin
  Result:= NotKnown(AName + ' is in no index of this run');
  if not Assigned(FLibrary) then Exit;
  var LIsFirst: Boolean:= True;
  for var LSymbol: TSymbol in FLibrary.FindSymbolsByQualifiedName(AName) do
  begin
    var LEffect: TRoutineEffect:= OfLibrarySymbol(LSymbol);
    if LIsFirst then Result:= LEffect
    else if LEffect.Changes <> Result.Changes then Exit(NotKnown('the overloads of ' + AName + ' differ'));
    LIsFirst:= False;
  end;
end;

{ A name without a declaration in the project. }
function TEffects.OfUnbound(const ARow: TPlaceRow; const ARows: TArray<TPlaceRow>): TRoutineEffect;  // dl:ok too-many-exit-points@916a -- REVIEWED 2026-12-30 EFFECTS314: one Exit per kind of name in the order they are tried; joined into one expression the order is lost
var
  LBuiltin: TEffectSummary;
begin
  if ARow.Kind = KIND_INDEX then
  begin
    { an array or a string, or the default property of an object? }
    var LLeaf: string:= Copy(ARow.Receiver, LastDelimiter('.', ARow.Receiver) + 1, MaxInt);
    for var LOther: TPlaceRow in ARows do
      if (LOther.SymbolId > 0) and SameText(LOther.Name, LLeaf) and SameText(LOther.Receiver, Copy(ARow.Receiver, 1, Length(ARow.Receiver) - Length(LLeaf) - 1)) and
        TNameRegEx.IsMatch(FStore.GetSymbolById(LOther.SymbolId).Signature, '^\s*(array\b|packed\s+array\b|TArray\s*<|string\b|AnsiString\b|TBytes\b)', [roIgnoreCase]) then Exit(NoChange);
    Exit(NotKnown('what ' + ARow.Receiver + '[..] runs is not known'));
  end;
  if (ARow.Receiver = '') and MatchText(ARow.Name, PLAIN_WORDS) then Exit(NoChange);
  if ARow.Kind = KIND_CALL then
  begin
    if IsReadOnlyFactCall(ARow.Name, ARow.Receiver) then Exit(NoChange);
    if IsIntrinsicReceiver(ARow.Receiver) then
    begin
      if IsPurityAxiom(ARow.Name) then Exit(NoChange);
      if BuiltinSummary(ARow.Name, LBuiltin) and LBuiltin.IsEffectFree then Exit(NoChange);
    end;
  end;
  if ARow.Target <> '' then Exit(OfLibraryName(ARow.Target));
  Result:= NotKnown((if ARow.Receiver = '' then '' else ARow.Receiver + '.') + ARow.Name + ' is in no index of this run');
end;

function TEffects.OfRow(const ARow: TPlaceRow; const ARows: TArray<TPlaceRow>): TRoutineEffect;  // dl:ok too-many-exit-points@3cb8 -- REVIEWED 2026-12-30 EFFECTS314: one Exit per kind of name in the order they are tried; joined into one expression the order is lost
begin
  if ARow.IsAddress then Exit(NoChange);
  if ARow.EdgeTo > 0 then
  begin
    if not ARow.IsCertain then Exit(NotKnown('which ' + ARow.Name + ' is called is not certain'));
    var LCallee: TSymbol:= FStore.GetSymbolById(ARow.EdgeTo);
    if LCallee.Kind = skConstructor then Exit(NotKnown(ARow.Name + ' makes an object'));
    if LCallee.Kind in ROUTINES then Exit(OfRoutine(LCallee.Id));
  end;
  if ARow.SymbolId <= 0 then Exit(OfUnbound(ARow, ARows));
  var LSymbol: TSymbol:= FStore.GetSymbolById(ARow.SymbolId);
  if LSymbol.Kind = skProperty then Exit(OfProperty(FStore, LSymbol));
  Result:= NotKnown('what ' + ARow.Name + ' runs is not known');
  if LSymbol.Kind not in PLAIN_NAMES then Exit;
  { `if Next = 1` with a variable of a routine type calls the routine behind it, and so does `Next(1)` }
  if (LSymbol.Kind in VARIABLES) and (ARow.Kind = KIND_CALL) then Exit;
  if (LSymbol.Kind in VARIABLES) and TNameRegEx.IsMatch(LSymbol.Signature, '^\s*(reference\s+to\s+)?(function\b|TFunc\s*<|TPredicate\s*<)', [roIgnoreCase]) then Exit;
  Result:= NoChange;
end;

function TEffects.RowsIn(AFileId: Int64; ALine, ACol, AEndLine, AEndCol: Integer): TArray<TPlaceRow>;
begin
  Result:= nil;
  if FStore is not TSQLiteSymbolStore then Exit;
  var LStore: TSQLiteSymbolStore:= TSQLiteSymbolStore(FStore);
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= LStore.GetConnection;
    LQuery.SQL.Text:= Format(SQL_ROWS, [if LStore.HasCallEdgeKind then 'COALESCE(e.edge_kind, '''')' else '''''']);
    LQuery.ParamByName('file').AsLargeInt:= AFileId;
    LQuery.ParamByName('a').AsInteger:= ALine;
    LQuery.ParamByName('b').AsInteger:= AEndLine;
    LQuery.Open;
    while not LQuery.Eof do
    begin
      var LRow: TPlaceRow:= Default(TPlaceRow);
      LRow.Kind      := LQuery.Fields[0].AsString;
      LRow.Name      := LQuery.Fields[1].AsString;
      LRow.Receiver  := LQuery.Fields[2].AsString;
      LRow.Target    := LQuery.Fields[3].AsString;
      LRow.TargetKind:= LQuery.Fields[4].AsString;
      LRow.FileId    := AFileId;
      LRow.Line      := LQuery.Fields[5].AsInteger;
      LRow.Col       := LQuery.Fields[6].AsInteger;
      LRow.SymbolId  := LQuery.Fields[7].AsLargeInt;
      LRow.EdgeTo    := LQuery.Fields[8].AsLargeInt;
      LRow.IsCertain := LQuery.Fields[9].AsString = CERTAIN;
      LRow.IsAddress := LQuery.Fields[10].AsString = EDGE_ADDRESS;
      LQuery.Next;
      if ((LRow.Line = ALine) and (LRow.Col < ACol)) or ((LRow.Line = AEndLine) and (LRow.Col >= AEndCol)) then Continue;
      { one name, two rows (`A.F(1)`: a call and a member access): the one that is bound comes first }
      var LLast: Integer:= High(Result);
      if (LLast >= 0) and (Result[LLast].Line = LRow.Line) and (Result[LLast].Col = LRow.Col) and SameText(Result[LLast].Name, LRow.Name) then
      begin
        if Result[LLast].Target = '' then Result[LLast].Target:= LRow.Target;
        if LRow.Kind = KIND_CALL then Result[LLast].Kind:= KIND_CALL;
        Continue;
      end;
      Result:= Result + [LRow];
    end;
  finally
    LQuery.Free;
  end;
end;

function TEffects.OfRange(AFileId: Int64; ALine, ACol, AEndLine, AEndCol: Integer): TRoutineEffect;
begin
  Result:= NoChange;
  if FStore is not TSQLiteSymbolStore then Exit(NotKnown('there is no index'));
  var LRows: TArray<TPlaceRow>:= RowsIn(AFileId, ALine, ACol, AEndLine, AEndCol);
  for var LRow: TPlaceRow in LRows do
  begin
    var LEffect: TRoutineEffect:= OfRow(LRow, LRows);
    if LEffect.Changes = eaNo then Continue;
    var LIsStronger: Boolean:= (Result.Changes = eaNo) or
      ((LEffect.Changes = eaYes) and ((Result.Changes = eaNotKnown) or (Result.OnlyCache and not LEffect.OnlyCache)));
    if not LIsStronger then
    begin
      if (Result.Gap = '') and (LEffect.Changes = eaNotKnown) then Result.Gap:= LEffect.Gap;
      Continue;
    end;
    { a name that is not known stays named beside a change that is }
    if (Result.Changes = eaNotKnown) and (LEffect.Gap = '') then LEffect.Gap:= Result.Gap;
    Result:= LEffect;
    Result.Name:= (if LRow.Receiver = '' then '' else LRow.Receiver + '.') + LRow.Name;
    Result.Line:= LRow.Line;
    Result.Col:= LRow.Col;
  end;
end;

function TEffects.CalledWithoutBody: TArray<TSymbol>;
begin
  Result:= nil;
  if FStore is not TSQLiteSymbolStore then Exit;
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= TSQLiteSymbolStore(FStore).GetConnection;
    LQuery.Open(SQL_NO_BODY);
    while not LQuery.Eof do
    begin
      Result:= Result + [FStore.GetSymbolById(LQuery.Fields[0].AsLargeInt)];
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
end;

function TEffects.ReadsOnlyFixed(AFileId: Int64; ALine, ACol, AEndLine, AEndCol: Integer): Boolean;
const
  FIXED = [skConstDecl, skEnumValue, skEnum, skClass, skRecord, skInterface, skTypeAlias, skClassRef, skUnit];
begin
  Result:= False;
  if FStore is not TSQLiteSymbolStore then Exit;
  for var LRow: TPlaceRow in RowsIn(AFileId, ALine, ACol, AEndLine, AEndCol) do
  begin
    if (LRow.SymbolId <= 0) and (LRow.Receiver = '') and MatchText(LRow.Name, ['nil', 'true', 'false']) then Continue;
    if (LRow.SymbolId <= 0) or (LRow.EdgeTo > 0) then Exit;
    if FStore.GetSymbolById(LRow.SymbolId).Kind not in FIXED then Exit;
  end;
  Result:= True;
end;

{ An assignment: to an own variable or into the object in it, or to something else. }
function TEffects.OutsideOfWrite(const ARow: TPlaceRow; const AOwn: TArray<string>): TRoutineEffect;
begin
  Result:= NoChange;
  var LIsPlain: Boolean;
  var LRoot: string:= RootOf(if ARow.Receiver = '' then ARow.Name else ARow.Receiver, LIsPlain);
  if LIsPlain and MatchText(LRoot, AOwn) then Exit;
  if ARow.SymbolId <= 0 then Exit(NotKnown('it is not known what this assigns to'));
  var LKind: TSymbolKind:= FStore.GetSymbolById(ARow.SymbolId).Kind;
  if LKind in [skLocalVar, skParam] then Exit;
  if LKind = skProperty then Exit(NotKnown('it is not known what assigning this property does'));
  Result.Changes:= eaYes;
  Result.Places:= [epElsewhere];
  Result.Witness:= 'it gets a new value here';
end;

{ The rest of the line behind a name, comments and strings blanked. }
function TEffects.BehindName(const ARow: TPlaceRow): string;
begin
  var LLines: TArray<string>:= LinesOf(FStore, ARow.FileId);
  Result:= if (ARow.Line < 1) or (ARow.Line > Length(LLines)) then '('
    else Copy(MaskLinePreservingColumns(LLines[ARow.Line - 1]), ARow.Col + Length(ARow.Name), MaxInt);
end;

{ The constructors a call can run; nil when the name is none. AStore: the index that holds them. }
function TEffects.MakersOf(const ARow: TPlaceRow; out AStore: ISymbolStore): TArray<TSymbol>;
begin
  Result:= nil;
  AStore:= FStore;
  if ARow.IsAddress then Exit;
  if ARow.EdgeTo > 0 then
  begin
    var LCallee: TSymbol:= FStore.GetSymbolById(ARow.EdgeTo);
    if ARow.IsCertain and (LCallee.Kind = skConstructor) then Result:= [LCallee];
    Exit;
  end;
  if (ARow.SymbolId > 0) or (ARow.Target = '') or not Assigned(FLibrary) then Exit;
  AStore:= FLibrary;
  var LArguments: Integer:= TMakerCheck.ArgumentCount(BehindName(ARow));
  var LAll: TArray<TSymbol>:= nil;
  for var LFound: TSymbol in FLibrary.FindSymbolsByQualifiedName(ARow.Target) do
    if LFound.Kind = skConstructor then
    begin
      LAll:= LAll + [LFound];
      if TMakerCheck.TakesArguments(LFound.Signature, LArguments) then Result:= Result + [LFound];
    end;
  if Result = nil then Result:= LAll;
end;

{ The class in front of .Create; Id = 0 when it is not known, or when the name is a variable. A class without a constructor of its
  own is bound to that of an ancestor, but its AfterConstruction runs. }
function TEffects.MadeClass(const ARow: TPlaceRow; const ARows: TArray<TPlaceRow>; const AMakerStore: ISymbolStore; const AMakers: TArray<TSymbol>;
  out AStore: ISymbolStore): TSymbol;
begin
  Result:= Default(TSymbol);
  AStore:= FStore;
  var LName: string:= WithoutTypeArgs(ARow.Receiver);
  LName:= Trim(Copy(LName, LastDelimiter('.', LName) + 1, MaxInt));
  if LName = '' then Exit;
  for var LOther: TPlaceRow in ARows do
    if SameText(LOther.Name, LName) and (LOther.Line = ARow.Line) and (LOther.SymbolId > 0) and (LOther.Col < ARow.Col) then
    begin
      Result:= FStore.GetSymbolById(LOther.SymbolId);
      if Result.Kind <> skClass then Result:= Default(TSymbol);
      Exit;
    end;
  for var LMaker: TSymbol in AMakers do
  begin
    var LClass: TSymbol:= AMakerStore.GetSymbolById(LMaker.ParentId);
    if (Result.Id = 0) and SameText(LClass.Name, LName) then
    begin
      Result:= LClass;
      AStore:= AMakerStore;
    end;
  end;
  if (Result.Id > 0) or not Assigned(FLibrary) then Exit;
  for var LOther: TPlaceRow in ARows do
    if SameText(LOther.Name, LName) and (LOther.Line = ARow.Line) and (LOther.Target <> '') then
      for var LFound: TSymbol in FLibrary.FindSymbolsByQualifiedName(LOther.Target) do
        if LFound.Kind = skClass then
        begin
          AStore:= FLibrary;
          Exit(LFound);
        end;
end;

{ The stored fact of a constructor of the library, read as JudgeBody reads that of the project. }
function TEffects.OfLibraryMaker(const AMaker: TSymbol): TRoutineEffect;  // dl:ok too-many-exit-points@4864 -- guards of the harmless cases before the refusal
begin
  if SameText(AMaker.QualifiedName, 'System.TObject.Create') then Exit(NoChange); { an empty body }
  var LFacts: TSymbolFacts:= FLibrary.GetSymbolFacts(AMaker.Id);
  if not LFacts.Present or (LFacts.EffectFree = NOT_COMPUTED) then Exit(NotKnown('what ' + AMaker.QualifiedName + ' of the library changes is not known'));
  if LFacts.EffectFree = PROVEN_FREE then Exit(NoChange);
  var LSum: TEffectSummary:= TEffectSummary.Decode(LFacts.EffectSummary);
  if StartsStr(SQL_READ, LFacts.EffectWitness) or IsGapWitness(LFacts.EffectWitness) or (LSum.Flags = [efUnknown]) then Exit(NotKnown(LFacts.EffectWitness));
  if (efGlobal in LSum.Flags) or ((efHeap in LSum.Flags) and (efUnknown not in LSum.Flags)) then
  begin
    Result:= NoChange;
    Result.Changes:= eaYes;
    Result.Places:= [epElsewhere];
    Result.Witness:= LFacts.EffectWitness;
    Exit;
  end;
  if LSum.Params <> nil then Exit(NotKnown('it changes what it is given: ' + LFacts.EffectWitness));
  Result:= if efUnknown in LSum.Flags then NotKnown('a part of ' + AMaker.QualifiedName + ' is not known') else NoChange;
end;

{ TFoo.Create(..): the new object is nobody else's yet, so what is written into it is no change; what it does to others is. }
function TEffects.OfMaker(const ARow: TPlaceRow; const AMade: TSymbol; const AMadeStore, AMakerStore: ISymbolStore;
  const AMakers: TArray<TSymbol>; const AOwn: TArray<string>): TRoutineEffect;
begin
  Result:= if AMakers = nil then NotKnown('which constructor runs is not known') else NoChange;
  for var LMaker: TSymbol in AMakers do
  begin
    var LEffect: TRoutineEffect:= if AMakerStore = FStore then OfBody(LMaker) else OfLibraryMaker(LMaker);
    if LEffect.Changes = eaYes then
    begin
      Exclude(LEffect.Places, epOwnObject);
      if LEffect.Places = [] then LEffect:= if LEffect.Gap = '' then NoChange else NotKnown(LEffect.Gap)
      else if LEffect.Places = [epParameter] then LEffect:= NotKnown('it changes what it is given: ' + LEffect.Witness);
    end;
    if (LEffect.Changes = eaYes) or (Result.Changes = eaNo) then Result:= LEffect;
    if Result.Changes = eaYes then Exit;
  end;
  if AMade.Id = 0 then Exit(if Result.Changes = eaNo then NotKnown('which class is made is not known') else Result);
  var LUnread: string;
  var LOutside: string:= FMaker.Outside(AMadeStore, AMade, AMakerStore, AMakers, TMakerCheck.ArgumentsAreFixed(BehindName(ARow), AOwn), LUnread);
  if LOutside <> '' then
  begin
    Result:= NoChange;
    Result.Changes:= eaYes;
    Result.Places:= [epElsewhere];
    Result.Witness:= LOutside;
  end
  else if LUnread = '' then Exit
  { without the source nothing tells a constructor that puts Self into a list from one that does not }
  else if (AMakerStore = FLibrary) and (OfLibraryName(ARow.Target).Changes = eaYes) then
  begin
    Result:= NoChange;
    Result.Changes:= eaYes;
    Result.Places:= [epElsewhere];
    Result.Witness:= 'nothing shows that it only fills its own fields: ' + LUnread;
  end
  else if Result.Changes = eaNo then Result:= NotKnown('making ' + AMade.Name + ': ' + LUnread);
end;

{ `Names.Add('x')` with a variable of somebody else: what the method writes into that object, '' when nothing is known. }
function TEffects.WritesForeign(const ARow: TPlaceRow; const ARows: TArray<TPlaceRow>; const ARoot: string): string;
begin
  Result:= '';
  var LIsVariable: Boolean:= False;
  for var LOther: TPlaceRow in ARows do
    if (LOther.Line = ARow.Line) and (LOther.SymbolId > 0) and SameText(LOther.Name, ARoot) then
      LIsVariable:= FStore.GetSymbolById(LOther.SymbolId).Kind in [skVarDecl, skField];
  if not LIsVariable then Exit;
  var LMethods: TArray<TSymbol>:= nil;
  var LStore: ISymbolStore:= FStore;
  if ARow.EdgeTo > 0 then LMethods:= [FStore.GetSymbolById(ARow.EdgeTo)]
  else if (ARow.Target <> '') and Assigned(FLibrary) then
  begin
    LStore:= FLibrary;
    for var LFound: TSymbol in FLibrary.FindSymbolsByQualifiedName(ARow.Target) do
      if (LFound.Kind = skMethod) and TMakerCheck.TakesArguments(LFound.Signature, TMakerCheck.ArgumentCount(BehindName(ARow))) then LMethods:= LMethods + [LFound];
  end;
  if (LMethods <> nil) and (LMethods[0].Kind = skMethod) and (LStore.GetSymbolById(LMethods[0].ParentId).Kind = skClass) then
    Result:= FMaker.WritesObject(LStore, LMethods);
end;

function TEffects.OutsideOfRow(const ARow: TPlaceRow; const ARows: TArray<TPlaceRow>; const AOwn: TArray<string>): TRoutineEffect;  // dl:ok too-many-exit-points@5b31 -- REVIEWED 2026-12-30 EFFECTS314: one Exit per kind of name in the order they are tried; joined into one expression the order is lost
begin
  if ARow.Kind = KIND_WRITE then Exit(OutsideOfWrite(ARow, AOwn));
  var LIsPlain: Boolean;
  var LRoot: string:= RootOf(ARow.Receiver, LIsPlain);
  var LIsOwn: Boolean:= LIsPlain and (LRoot <> '') and MatchText(LRoot, AOwn);
  var LMakerStore, LMadeStore: ISymbolStore;
  var LMakers: TArray<TSymbol>:= MakersOf(ARow, LMakerStore);
  var LMade: TSymbol:= if (LMakers <> nil) or SameText(ARow.Name, 'Create') then MadeClass(ARow, ARows, LMakerStore, LMakers, LMadeStore) else Default(TSymbol);
  if (LMakers <> nil) or (LMade.Id > 0) then Result:= OfMaker(ARow, LMade, LMadeStore, LMakerStore, LMakers, AOwn)
  else if (ARow.EdgeTo > 0) and ARow.IsCertain and not ARow.IsAddress then Result:= OfRow(ARow, ARows)
  else
  begin
    { a name in front of a dot is judged with what follows it; a type is no call }
    if ARow.Kind = KIND_TYPE then Exit(NoChange);
    if ARow.SymbolId <= 0 then
      for var LOther: TPlaceRow in ARows do
        if StartsText(ARow.Name + '.', LOther.Receiver + '.') then Exit(NoChange);
    Result:= OfRow(ARow, ARows);
  end;
  if (Result.Changes = eaNotKnown) and LIsPlain and not LIsOwn and (LRoot <> '') then
  begin
    var LWrites: string:= WritesForeign(ARow, ARows, LRoot);
    if LWrites <> '' then
    begin
      Result:= NoChange;
      Result.Changes:= eaYes;
      Result.Places:= [epElsewhere];
      Result.Witness:= LWrites;
    end;
  end;
  if Result.Changes <> eaYes then Exit;
  if Result.OnlyCache then Exit(NoChange);
  { a file or a folder is looked at or written: which one the fact does not say }
  if StartsStr(TOUCHES, Result.Witness) then Exit(NotKnown(Result.Witness));
  if LIsOwn then Exclude(Result.Places, epOwnObject);
  if Result.Places = [] then Exit(if Result.Gap = '' then NoChange else NotKnown(Result.Gap));
  if Result.Places = [epParameter] then Exit(NotKnown('it changes what it is given: ' + Result.Witness));
end;

function TEffects.OutsideOf(AFileId: Int64; ALine, AEndLine: Integer; const AOwn: TArray<string>): TArray<TRoutineEffect>;
begin
  Result:= nil;
  if FStore is not TSQLiteSymbolStore then Exit;
  var LRows: TArray<TPlaceRow>:= RowsIn(AFileId, ALine, 1, AEndLine, MaxInt);
  for var LRow: TPlaceRow in LRows do
  begin
    var LEffect: TRoutineEffect:= OutsideOfRow(LRow, LRows, AOwn);
    if LEffect.Changes = eaNo then Continue;
    LEffect.Name:= (if LRow.Receiver = '' then '' else LRow.Receiver + '.') + LRow.Name;
    LEffect.Line:= LRow.Line;
    LEffect.Col:= LRow.Col;
    Result:= Result + [LEffect];
  end;
end;

{ The answer in the form the purity stage stores. }
function AsStored(const AEffect: TRoutineEffect): TSymbolFacts;
begin
  var LSum: TEffectSummary:= Default(TEffectSummary);
  var LIsNew: Boolean:= False;
  if epElsewhere in AEffect.Places then LSum.AddFlag(efGlobal, AEffect.Witness, LIsNew);
  if epOuterLocal in AEffect.Places then LSum.AddFlag(efOuterFrame, AEffect.Witness, LIsNew);
  if epOwnObject in AEffect.Places then LSum.AddFlag(efSelfFields, AEffect.Witness, LIsNew);
  for var LParam: Integer in AEffect.Params do LSum.AddParam(LParam, AEffect.Witness, LIsNew);
  if AEffect.Gap <> '' then LSum.AddFlag(efUnknown, AEffect.Gap, LIsNew);
  Result:= Default(TSymbolFacts);
  Result.Present:= True;
  Result.EffectFree:= 0;
  Result.EffectSummary:= LSum.Encode;
  Result.EffectWitness:= AEffect.Witness;
end;

{ True when the stored fact of the body says all there is to say; AHasChange: it shows a change. }
function StoredSaysAll(const AStored: TSymbolFacts; out AHasChange: Boolean): Boolean;
begin
  AHasChange:= False;
  if not AStored.Present or (AStored.EffectFree <> 0) then Exit(True);
  var LSum: TEffectSummary:= TEffectSummary.Decode(AStored.EffectSummary);
  AHasChange:= ((LSum.Flags - [efUnknown] <> []) or (LSum.Params <> nil)) and not IsGapWitness(AStored.EffectWitness);
  Result:= AHasChange;
end;

function TEffects.FactsForBody(const ARoutine: TSymbol; const AStored: TSymbolFacts; out AFacts: TSymbolFacts): Boolean;
begin
  AFacts:= AStored;
  if StoredSaysAll(AStored, Result) then Exit;
  var LEffect: TRoutineEffect:= OfBody(ARoutine);
  Result:= (LEffect.Changes = eaYes) and not LEffect.OnlyCache;
  if Result then AFacts:= AsStored(LEffect);
end;

function TEffects.FactsForCall(const ARoutine: TSymbol; const AStored: TSymbolFacts; out AFacts: TSymbolFacts): Boolean;
begin
  if not IsDispatched(ARoutine) then Exit(FactsForBody(ARoutine, AStored, AFacts));
  AFacts:= AStored;
  var LEffect: TRoutineEffect:= OfRoutine(ARoutine.Id);
  Result:= (LEffect.Changes = eaYes) and not LEffect.OnlyCache;
  if Result then AFacts:= AsStored(LEffect);
end;

{ ---- signatures and witnesses ---- }

{ The 0-based parameter AOrdinal of a stored signature; False when the signature has no such parameter. }
function SignatureParam(const ASignature: string; AOrdinal: Integer; out AParam: TSignatureParam): Boolean;
begin
  Result:= False;
  AParam:= Default(TSignatureParam);
  var S: string:= Trim(ASignature);
  var Open: Integer:= Pos('(', S);
  if Open = 0 then Exit;
  var Depth: Integer:= 0;
  var Groups: TArray<string>:= nil;
  var GroupStart: Integer:= Open + 1;
  for var I:= Open + 1 to Length(S) do
  begin
    var C: Char:= S[I];
    if (C = '(') or (C = '<') or (C = '[') then Inc(Depth)
    else if ((C = ')') or (C = '>') or (C = ']')) and (Depth > 0) then Dec(Depth)
    else if (C = ')') or ((C = ';') and (Depth = 0)) then
    begin
      Groups:= Groups + [Copy(S, GroupStart, I - GroupStart)];
      GroupStart:= I + 1;
      if C = ')' then Break;
    end;
  end;
  var Index: Integer:= 0;
  for var G in Groups do
  begin
    var Colon: Integer:= Pos(':', G);
    var Names: TArray<string>:= Trim(if Colon = 0 then G else Copy(G, 1, Colon - 1)).Split([',']);
    if AOrdinal < Index + Length(Names) then
    begin
      var First: string:= Trim(Names[0]);
      for var Mode: string in ['var', 'out', 'const'] do
        if StartsText(Mode + ' ', First) then
        begin
          AParam.Mode:= Mode;
          Names[0]:= Trim(Copy(First, Length(Mode) + 1, MaxInt));
        end;
      AParam.Name:= Trim(Names[AOrdinal - Index]);
      if Colon > 0 then AParam.TypeName:= Trim(Copy(G, Colon + 1, MaxInt));
      Exit(True);
    end;
    Inc(Index, Length(Names));
  end;
end;

{ Is the 0-based parameter AOrdinal of a stored signature declared BY VALUE with a scalar or string type? Writing
  such a parameter (Inc(AIdx)) changes a local copy: the caller never sees it, so it is no effect. var, out and
  const are never by-value here; an array, class, pointer or untyped parameter is not judged (False). }
function IsByValueScalarParam(const ASignature: string; AOrdinal: Integer): Boolean;
const
  CScalarTypes: array[0..21] of string = ('Integer', 'Cardinal', 'Int64', 'UInt64', 'NativeInt', 'NativeUInt',
    'SmallInt', 'ShortInt', 'Byte', 'Word', 'LongInt', 'LongWord', 'Boolean', 'Char', 'string', 'Double',
    'Single', 'Extended', 'Real', 'Currency', 'AnsiChar', 'WideChar');
var
  P: TSignatureParam;
begin
  Result:= SignatureParam(ASignature, AOrdinal, P) and P.Mode.IsEmpty and MatchText(P.TypeName, CScalarTypes);
end;

function IsGapWitness(const AWitness: string): Boolean;
begin
  Result:= ContainsStr(AWitness, '(unbound') or ContainsStr(AWitness, '(no facts for callee)') or
    ContainsStr(AWitness, '(unbound member)');
end;

end.
