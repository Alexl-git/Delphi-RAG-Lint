unit DRagLint.Doc.SharedWiring;

{ The `Registered as:` fact of a unit several projects compile (Q21, 1.54.1).

  THE PROBLEM. The fact is a join over THIS project's di_bindings. ORM3 SERVER
  registers every COMMON business object, CLIENT registers four of them, each
  has its own index, and each `document` run replaced the other's line.

  THE RULE is the one the inbound facts have (DRagLint.Doc.SharedFacts): the
  line is the union over the projects, each entry tagged with the projects that
  render it -- `[SrvApp]IFoo (transient)` -- and a run adds and removes only its
  own tag.

  WHY NOT AN INBOUND LABEL. The inbound rules judge an entry by the unit it
  names. A registration names an interface, which both projects hold, so the
  registering unit cannot be read off the entry. Evidence that another project
  documents the unit is therefore taken from the whole FILE, not from the
  block: the registrar of the other project names the class (`Used by:` /
  `Used in units:` of the class block), while the method blocks that repeat the
  line often hold no inbound fact at all.

  ONLY ON EVIDENCE. Without it -- no `dl:shared` marker, no tag, no unit this
  index does not hold anywhere in the file -- the fact is exactly what the index
  renders, untagged, as before -- except an entry whose own unit list
  (`IFoo (transient) in uA, uB`) names only units this index does not hold: that
  list was written from another project's index and is kept (FPFIX26-5).

  RUN BEFORE THE RENDER. The writer and the checker both replace Facts.Wiring by
  the reconciled entries, so the two cannot disagree and the byte compare of the
  rest of the block is untouched. }

interface

uses
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Doc.Facts;

/// <summary>The wiring fact this project writes for a symbol, the parts other
/// projects contributed to the stored block put back.</summary>
/// <param name="AWiring">TDocFacts.Wiring as this index renders it: `di:` and
/// `ds:` entries joined by `; `, unescaped.</param>
/// <param name="AStoredBody">The stored managed block's body
/// (TSharedFacts.StoredBlockBody); empty when the symbol has none.</param>
/// <param name="AStore">The index the facts come from.</param>
/// <param name="AUnitPath">The declaring file; read for the `dl:shared` marker
/// and for evidence in its other blocks.</param>
/// <returns>When nothing shows that another project documents the unit: AWiring, with
/// the stored entries whose unit list names only units this index does not hold put back,
/// in the stored order when the entries are the same. Else the same string with the `di:`
/// entries reconciled.</returns>
/// <remarks>
/// Per entry: rendered here -- kept, TSharedFacts.ProjectTag added;
/// stored only and tagged -- own tag removed, dropped when no tag is left;
/// stored only and untagged -- kept (its project cannot be told), unless this
/// project registers the same interface itself, which supersedes it. An entry of
/// a project that is gone stays until `doc-forget` reaps its tag. Without a
/// project tag (several `--db`) no tag is added or removed. Not thread-safe: one
/// file's evidence is cached. A project tag on ANY entry of a stored line is
/// evidence, also when an untagged entry sorts first (1.54.1 review R1).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas), DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas)</para>
/// <para>Calls: Copy, DRagLint.Doc.ProjectTags.AnyTagged, DRagLint.Doc.ProjectTags.SplitWiringEntries, DRagLint.Doc.SharedWiring.AddEntries, DRagLint.Doc.SharedWiring.MergedEntries, DRagLint.Doc.SharedWiring.SeenElsewhere, DRagLint.Doc.SharedWiring.StoredWiring, System.Generics.Collections.TList.Create/0, System.StrUtils.StartsStr, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.Split/1</para>
/// <para>Returns: AWiring; string.Join(WIRING_SEP, Parts + Others)</para>
/// <seealso cref="DRagLint.Doc.ProjectTags.AnyTagged"/>
/// <seealso cref="DRagLint.Doc.ProjectTags.SplitWiringEntries"/>
/// <seealso cref="DRagLint.Doc.SharedWiring.AddEntries"/>
/// <seealso cref="DRagLint.Doc.SharedWiring.MergedEntries"/>
/// <seealso cref="DRagLint.Doc.SharedWiring.SeenElsewhere"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReconcileWiring(const AWiring, AStoredBody: string; const AStore: ISymbolStore;
  const AUnitPath: string): string;

/// <summary>A stored managed block in which the `Registered as:` line is spelled the way the engine
/// spells it now, when it states the same registrations.</summary>
/// <param name="AStoredBody">The stored managed block's body.</param>
/// <param name="AFreshBody">The body this index renders for the same symbol.</param>
/// <returns>AStoredBody with that one line taken from AFreshBody, or AStoredBody unchanged when either has
/// no such line or the registrations differ.</returns>
/// <remarks>For the drift checker only. Same registrations = the same set of entries, where a repeated stored
/// entry counts once (engines before 1.54 wrote one per registration) and a stored entry without a unit list
/// equals the fresh entry that has one (the list came with 2.1). A stored unit list the fresh render does not
/// confirm is a difference, and so is another interface or lifetime. The writer does not ask: the next
/// `document` run writes the present spelling, once.</remarks>
function WithPresentWiringSpelling(const AStoredBody, AFreshBody: string): string;

/// <summary>Puts back the facts of a stored block that this index can neither render nor refute: the DI
/// registrations (ReconcileWiring) and what the routine overrides or implements.</summary>
/// <param name="AFacts">The facts as this index has them; Wiring, Overrides and Implements may change.</param>
/// <param name="ASym">The documented symbol.</param>
/// <param name="AStoredBody">The stored managed block's body; empty when the symbol has none.</param>
/// <param name="AStore">The index the facts come from.</param>
/// <remarks>A test project that does not compile the unit of the base class finds no overridden
/// method, called the line another project wrote stale, and `document` deleted it. A stored `Overrides:` /
/// `Implements:` line is kept when this index renders none, does not hold the unit the line names, and the line
/// still fits the declaration: the same routine name, and for `Overrides:` the `override` directive. The writer
/// and the checker both call this before the render, so they cannot disagree.</remarks>
procedure ReconcileStoredFacts(var AFacts: TDocFacts; const ASym: TSymbol; const AStoredBody: string;
  const AStore: ISymbolStore);

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , System.Generics.Defaults
  , DRagLint.Core.Encoding    { ReadSourceFileText }
  , DRagLint.Doc.Regions      // dl:unit DRagLint.Doc.Regions accepted -- AUTO_BEGIN/AUTO_END are the managed-block fence TDocRegions writes; every reader of a block must share them (B-33 item 1)
  , DRagLint.Doc.ProjectTags  // dl:unit DRagLint.Doc.ProjectTags accepted -- WIRING_LABEL and the tag routines (SplitTagged, FormatTagged, AnyTagged, SplitWiringEntries) are one spelling of the tagged line; writer and reader must share it
  , DRagLint.Doc.SharedFacts
  , DRagLint.Lint.SharedUnit
  ;

const
  DI_PREFIX     = 'di:';
  WIRING_SEP    = '; ';
  PARA_OPEN     = '<para>';
  DOC_SLASHES   = '///';
  LIFETIME_OPEN = ' (';

type
  { One entry of the line: what it says and which projects said it. }
  TWiringEntry = record
    Bare: string;
    Tags: TArray<string>;
  end;

var
  { The last file asked about. Analyze and the writer walk a unit declaration by
    declaration, so one file is enough; the stamp drops it when the file changes. }
  FEvidenceKey: string  = '';
  FEvidence   : Boolean = False;

{ Where the content of a body's `Registered as:` line starts and ends (AEnd = the '<' after it). }
function FindWiring(const ABody: string; out AStart, AEnd: Integer): Boolean;
begin
  AEnd  := 0;
  AStart:= Pos(PARA_OPEN + WIRING_LABEL, ABody);
  if AStart = 0 then Exit(False);
  Inc(AStart, Length(PARA_OPEN + WIRING_LABEL));
  AEnd:= PosEx('<', ABody, AStart);
  Result:= AEnd > 0;
end;

{ AEntry without its unit list; AUnits = the list, nil when it has none. }
function WithoutUnits(const AEntry: string; out AUnits: TArray<string>): string;
begin
  AUnits:= nil;
  var P: Integer:= AEntry.IndexOf(WIRING_UNITS_MARK);
  if P < 0 then Exit(AEntry);
  Result:= AEntry.Substring(0, P);
  for var U: string in AEntry.Substring(P + Length(WIRING_UNITS_MARK)).Split([',']) do
    AUnits:= AUnits + [Trim(U)];
end;

{ AEntries, a repeat dropped, order kept. }
function DistinctEntries(const AEntries: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var E: string in AEntries do
    if not MatchText(E, Result) then Result:= Result + [E];
end;

{ The content of the stored line, unescaped, or ''. The renderer wraps every fact
  in its own para; an unwrapped (pre-2026-08-24) line has no reliable end and is
  left to the fresh render. }
function StoredWiring(const AStoredBody: string): string;
var
  P, E: Integer;
begin
  Result:= '';
  if not FindWiring(AStoredBody, P, E) then Exit;
  Result:= Copy(AStoredBody, P, E - P).Replace('&lt;', '<').Replace('&gt;', '>').Replace('&amp;', '&');
end;

{ Does any managed block of AUnitPath show another project, or carry a tag on its
  own `Registered as:` line? }
function FileNamesOtherProject(const AStore: ISymbolStore; const AUnitPath: string): Boolean;
var
  Text, Body: string;
  B, E      : Integer;
begin
  Result:= False;
  Text:= ReadSourceFileText(AUnitPath);
  B:= Pos(AUTO_BEGIN, Text);
  while (B > 0) and not Result do
  begin
    Inc(B, Length(AUTO_BEGIN));
    E:= PosEx(AUTO_END, Text, B);
    if E = 0 then Exit;
    Body  := Copy(Text, B, E - B).Replace(DOC_SLASHES, '');
    { 1.54.1 review R1: a tag anywhere on the line counts -- entries sort by their bare
      text, so an untagged leftover can come first and hide the tags after it }
    Result:= AnyTagged(SplitWiringEntries(StoredWiring(Body))) or TSharedFacts.BlockNamesOtherProject(Body, AStore);
    B:= PosEx(AUTO_BEGIN, Text, E);
  end;
end;

{ Is the unit documented by another project, as far as this index can tell? }
function SeenElsewhere(const AStore: ISymbolStore; const AUnitPath: string): Boolean;
var
  Stamp: TDateTime;
  Key  : string;
begin
  if not FileAge(AUnitPath, Stamp) then Exit(False);
  Key:= Format('%p|%s|%x', [Pointer(AStore), AUnitPath, PInt64(@Stamp)^]);
  if Key <> FEvidenceKey then
  begin
    FEvidence   := TSharedUnit.IsShared(AUnitPath) or FileNamesOtherProject(AStore, AUnitPath);
    FEvidenceKey:= Key;
  end;
  Result:= FEvidence;
end;

{ The interface an entry registers: the entry without its ` (lifetime)`. }
function InterfaceOf(const ABare: string): string;
var
  P: Integer;
begin
  P:= ABare.LastIndexOf(LIFETIME_OPEN);
  Result:= if P > 0 then Copy(ABare, 1, P) else ABare;
end;

function IndexOfBare(const AList: TList<TWiringEntry>; const ABare: string): Integer;
begin
  for Result:= 0 to AList.Count - 1 do
    if SameText(AList[Result].Bare, ABare) then Exit;
  Result:= -1;
end;

function RegistersInterface(const AList: TList<TWiringEntry>; const ABare: string): Boolean;
var
  W: TWiringEntry;
begin
  Result:= False;
  for W in AList do
    if SameText(InterfaceOf(W.Bare), InterfaceOf(ABare)) then Exit(True);
end;

{ AEntries (spelled `[A,B]bare`) added to AList, a repeat merging its tags. }
procedure AddEntries(const AList: TList<TWiringEntry>; const AEntries: TArray<string>);
var
  E   : string;
  W   : TWiringEntry;
  Tags: TArray<string>;
  Bare: string;
  At  : Integer;
begin
  for E in AEntries do
  begin
    SplitTagged(E, Tags, Bare);
    At    := IndexOfBare(AList, Bare);
    W.Bare:= Bare;
    W.Tags:= if At >= 0 then AList[At].Tags + Tags else Tags;
    if At >= 0 then AList[At]:= W else AList.Add(W);
  end;
end;

{ The entries to write, sorted by name: AFresh under this project's tag, then what
  of AStored belongs to others. See ReconcileWiring's remarks for the rules. }
function MergedEntries(const AStored, AFresh: TList<TWiringEntry>; const AOwn: string): TArray<string>;
var
  W   : TWiringEntry;
  At  : Integer;
  Tags: TArray<string>;
begin
  Result:= nil;
  for W in AFresh do
  begin
    At  := IndexOfBare(AStored, W.Bare);
    Tags:= if At >= 0 then AStored[At].Tags else nil;
    if AOwn <> '' then Tags:= Tags + [AOwn];
    Result:= Result + [FormatTagged(Tags, W.Bare)];
  end;
  for W in AStored do
  begin
    if IndexOfBare(AFresh, W.Bare) >= 0 then Continue;
    if Length(W.Tags) = 0 then
    begin
      if (AOwn = '') or not RegistersInterface(AFresh, W.Bare) then Result:= Result + [W.Bare];
      Continue;
    end;
    Tags:= if AOwn = '' then W.Tags else WithoutTag(W.Tags, AOwn);
    if Length(Tags) > 0 then Result:= Result + [FormatTagged(Tags, W.Bare)];
  end;
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const X, Y: string): Integer
    begin
      Result:= TSharedFacts.CompareInboundEntries(X, Y);
    end));
end;

{ The entries of AStored whose unit list names only units AStore does not hold: written from another
  project's index. A list holding one unit of this index is this project's own, and its render decides. }
function EntriesOfOtherIndex(const AStored: TArray<string>; const AStore: ISymbolStore): TArray<string>;
var
  Units: TArray<string>;
begin
  Result:= nil;
  for var E: string in AStored do
  begin
    WithoutUnits(E, Units);
    var Held: Boolean:= Length(Units) = 0;
    for var U: string in Units do Held:= Held or IndexHoldsUnit(AStore, U);
    if not Held then Result:= Result + [E];
  end;
end;

{ AFresh plus what AStored holds from another index. The two projects would otherwise undo each other's
  line on every run: one names its two registrar units, the other knows neither. A fresh entry for the same
  registration gives way only when it names no unit itself. The stored order wins when the entries are the
  same, so the result does not depend on which project ran last. }
function WithEntriesOfOtherIndex(const AFresh, AStored: TArray<string>; const AStore: ISymbolStore): TArray<string>;
var
  Units: TArray<string>;
begin
  Result:= AFresh;
  for var Kept: string in EntriesOfOtherIndex(AStored, AStore) do
  begin
    var Bare: string:= WithoutUnits(Kept, Units);
    var Known: Boolean:= False;
    for var I: Integer:= 0 to High(Result) do
      if SameText(WithoutUnits(Result[I], Units), Bare) then
      begin
        Known:= True;
        if Length(Units) = 0 then Result[I]:= Kept;
      end;
    if not Known then Result:= Result + [Kept];
  end;
  if Length(Result) <> Length(AStored) then Exit;
  for var E: string in AStored do
    if not MatchText(E, Result) then Exit;
  Result:= AStored;
end;

function WithPresentWiringSpelling(const AStoredBody, AFreshBody: string): string;
var
  P, E         : Integer;
  NewP, NewE   : Integer;
  Stored, Fresh: TArray<string>;
  Units        : TArray<string>;
begin
  Result:= AStoredBody;
  if not (FindWiring(AStoredBody, P, E) and FindWiring(AFreshBody, NewP, NewE)) then Exit;
  Stored:= DistinctEntries(SplitWiringEntries(StoredWiring(AStoredBody)));
  Fresh := DistinctEntries(SplitWiringEntries(StoredWiring(AFreshBody)));
  if Length(Stored) <> Length(Fresh) then Exit;
  for var F: string in Fresh do
    if not (MatchText(F, Stored) or MatchText(WithoutUnits(F, Units), Stored)) then Exit;
  Result:= Copy(AStoredBody, 1, P - 1) + Copy(AFreshBody, NewP, NewE - NewP) + Copy(AStoredBody, E, MaxInt);
end;

{ The content of the stored fact line ALabel when it names routine AName of a unit AStore does not hold; '' else. }
function ForeignAncestorFact(const AStoredBody, ALabel, AName: string; const AStore: ISymbolStore): string;
begin
  Result:= '';
  var P: Integer:= Pos(PARA_OPEN + ALabel, AStoredBody);
  if P = 0 then Exit;
  Inc(P, Length(PARA_OPEN + ALabel));
  var E: Integer:= PosEx('<', AStoredBody, P);
  if E = 0 then Exit;
  var QName: string:= Trim(Copy(AStoredBody, P, E - P));
  if not EndsText('.' + AName, QName) then Exit;
  for var I: Integer:= 1 to Length(QName) do
    if (QName[I] = '.') and IndexHoldsUnit(AStore, Copy(QName, 1, I - 1)) then Exit;
  Result:= QName;
end;

procedure ReconcileStoredFacts(var AFacts: TDocFacts; const ASym: TSymbol; const AStoredBody: string;
  const AStore: ISymbolStore);
begin
  if AStore = nil then Exit;
  AFacts.Wiring:= ReconcileWiring(AFacts.Wiring, AStoredBody, AStore, AStore.GetFilePath(ASym.FileId));
  if (AFacts.Overrides = '') and ContainsText(ASym.Directives, 'override') then
    AFacts.Overrides:= ForeignAncestorFact(AStoredBody, 'Overrides:', ASym.Name, AStore);
  if AFacts.Implements = '' then
    AFacts.Implements:= ForeignAncestorFact(AStoredBody, 'Implements:', ASym.Name, AStore);
end;

function ReconcileWiring(const AWiring, AStoredBody: string; const AStore: ISymbolStore;
  const AUnitPath: string): string;
var
  Content      : string;
  Part         : string;
  Others, Parts: TArray<string>;
  Stored, Fresh: TList<TWiringEntry>;
begin
  Result := AWiring;
  Content:= StoredWiring(AStoredBody);
  if (AStore = nil) or ((Content = '') and not AWiring.Contains(DI_PREFIX)) then Exit;
  var StoredEntries: TArray<string>:= SplitWiringEntries(Content);
  if not SeenElsewhere(AStore, AUnitPath) and not AnyTagged(StoredEntries) then
  begin
    Others:= nil;
    Parts := nil;
    for Part in AWiring.Split([WIRING_SEP]) do
      if StartsStr(DI_PREFIX, Part) then Parts:= Parts + [Copy(Part, Length(DI_PREFIX) + 1, MaxInt)]
      else if Part <> '' then Others:= Others + [Part];
    Parts:= WithEntriesOfOtherIndex(Parts, StoredEntries, AStore);
    for var I: Integer:= 0 to High(Parts) do Parts[I]:= DI_PREFIX + Parts[I];
    Exit(string.Join(WIRING_SEP, Parts + Others));
  end;

  Others:= nil;
  Stored:= TList<TWiringEntry>.Create;
  Fresh := TList<TWiringEntry>.Create;
  try
    AddEntries(Stored, StoredEntries);
    for Part in AWiring.Split([WIRING_SEP]) do
      if StartsStr(DI_PREFIX, Part) then AddEntries(Fresh, [Copy(Part, Length(DI_PREFIX) + 1, MaxInt)])
      else if Part <> '' then Others:= Others + [Part];
    Parts:= nil;
    for Part in MergedEntries(Stored, Fresh, TSharedFacts.ProjectTag) do Parts:= Parts + [DI_PREFIX + Part];
    Result:= string.Join(WIRING_SEP, Parts + Others);
  finally
    Fresh.Free;
    Stored.Free;
  end;
end;

end.
