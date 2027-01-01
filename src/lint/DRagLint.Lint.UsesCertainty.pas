unit DRagLint.Lint.UsesCertainty;

/// <summary>2.4 UNUSEDUNIT24 (owner ruling O-FP4): the certain / possible category of an unused-unit-in-uses or
/// uses-movable-to-implementation finding. certain = the fixer may act; possible = a warning (unused) or hint
/// (movable) that names its reason codes, never auto-fixed.</summary>
/// <remarks>Spec docs\superpowers\specs\2026-12-22-unusedunit24-certain-possible-design.md. Reason codes (stable
/// text, tests match them): init-effect, registration, dfm-streamed, resource, inactive-branch, include-not-found,
/// init-order, shared-unit, inline-operator (unused); interposer, shadowing, inactive-branch, include-not-found, dfm-streamed (movable). shadowing is about names a unit gives: a
/// name bound to a member of a type counts only when the moved unit has a helper with that member. An unused import whose unit stays linked
/// through another uses edge ("anchored") loses no side effect when the entry goes, so the effect checks apply only to
/// a unit that is not anchored. The anchor is judged in THIS project only, so a host outside every project folder of
/// the index (a shared root, 2.4 UNUSEDSHARED24) makes the row possible (shared-unit) whenever the removed unit has an
/// initialization / finalization / class constructor or that is unknown; a unit with none of them stays certain.
/// 2.5 UNUSEDXPROJ25: such a row stays certain when this project and every other manifest project that compiles the
/// host (TSharedScope listing set, all fresh, at least one) keep the unit linked through another unit.
/// Every doubt is possible, never certain. Index reads plus the host / used unit source text;
/// no extraction change. Not thread-safe: one instance per lint run.</remarks>

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Lint.DirectiveNames,
  DRagLint.Lint.SharedScope;

const
  /// <summary>TLintFinding.Certainty of a finding its fixer may apply.</summary>
  CERTAINTY_CERTAIN  = 'certain';
  /// <summary>TLintFinding.Certainty of a finding that names a reason and is never auto-fixed.</summary>
  CERTAINTY_POSSIBLE = 'possible';

type
  /// <summary>Classifies the findings of unused-unit-in-uses and uses-movable-to-implementation as certain or
  /// possible.</summary>
  /// <remarks>Owns its caches; the stores are borrowed and must outlive the instance. unused-unit-in-uses is
  /// two-pass: AddUnused for every candidate while the rule runs, then ClassifyUnused once, because the anchor gate
  /// must see every candidate edge (the fixer removes all certain entries in one run).</remarks>
  TUsesCertainty = class
  strict private
    type
      TCand = record
        UnitName     : string;
        UnitCanon    : string;
        IncludeSuffix: string;
        Inactive     : string;   { inactive-branch evidence ('' = none) }
        Dfm          : string;   { dfm-streamed classes ('' = none) }
        Unread       : string;   { an include file of the host that was not found ('' = none) }
    InlineUse    : string;   { a member the host names that has the type of an inline operator ('' = none) }
        HostHasInit  : Boolean;
        DeadByFacts  : Boolean;
        SharedHost   : Boolean;  { the host lies outside every project folder of the index (a shared root) }
      end;
      TEffect = record
        HasSections: Boolean;    { initialization / finalization / class constructor or destructor }
        Reg        : string;     { registration calls }
        Other      : string;     { other names reaching another unit }
        Doubt      : string;     { why the facts cannot be read ('' = readable) }
      end;
      TUnitAt = record
        Found: Boolean;
        Store: ISymbolStore;
        Sym  : TSymbol;
      end;
      /// <summary>The uses graph of ONE project index (own or sibling): unit lookup, roots and the anchor walk.</summary>
      /// <remarks>The excluded edges are the run's candidate edges, borrowed from the owner; the stores are borrowed
      /// too. Caches per instance; not thread-safe.</remarks>
      TLinkGraph = class
      strict private
        FStore   : ISymbolStore;
        FLibrary : ISymbolStore;
        FExcluded: TDictionary<string, Boolean>;
        FUnitAt  : TDictionary<string, TUnitAt>;
        FUsesOf  : TDictionary<string, TArray<string>>;
        FRoots   : TList<string>;
        FAnchored: TDictionary<string, Boolean>;
        function UsesOf(const ACanon: string): TArray<string>;
        procedure EnsureRoots;
      public
        /// <summary>Binds the graph to one project index.</summary>
        /// <param name="AStore">The project index; must not be nil.</param>
        /// <param name="ALibrary">The platform library index, or nil.</param>
        /// <param name="AExcluded">'host>unit' candidate edges the walk must not use; borrowed.</param>
        constructor Create(const AStore, ALibrary: ISymbolStore; AExcluded: TDictionary<string, Boolean>);
        /// <summary>Frees the caches; nothing borrowed is freed.</summary>
        destructor Destroy; override;
        /// <summary>The unit symbol named AName in the project or library index (scope prefixes tried for a bare
        /// name); Found False when neither has it. Memoised.</summary>
        /// <param name="AName">Unit name as written.</param>
        /// <returns>Where the unit is declared.</returns>
        function FindUnit(const AName: string): TUnitAt;
        /// <summary>The lowercase declared name of unit AName (AName lowercased when unknown).</summary>
        /// <param name="AName">Unit name as written.</param>
        /// <returns>The canonical key of the unit.</returns>
        function Canon(const AName: string): string;
        /// <summary>True when unit ACanon is reachable from a root of this index other than itself, over uses edges
        /// that are not excluded. Memoised.</summary>
        /// <param name="ACanon">Canonical unit key (see Canon).</param>
        /// <returns>True when the unit stays linked without the excluded edges.</returns>
        function Anchored(const ACanon: string): Boolean;
      end;
    var
      FStore      : ISymbolStore;
      FLibrary    : ISymbolStore;
      FCands      : TDictionary<string, TCand>;
      FExcluded   : TDictionary<string, Boolean>;
      FOwn        : TLinkGraph;
      FSiblings   : TObjectDictionary<Pointer, TLinkGraph>;
      FShared     : TSharedScope;   { borrowed; nil = no sibling judgement }
      FEffects    : TDictionary<string, TEffect>;
      FResources  : TDictionary<string, string>;
      FDfmClasses : TDictionary<string, string>;
      FHostLines  : TObjectDictionary<Int64, TList<string>>;
      FHostInit   : TDictionary<Int64, Boolean>;
      FProjDirs   : TList<string>;
      FHidden     : THiddenNames;    { of the host asked last: findings come host by host }
      FHiddenOf   : Int64;
    function IsOutsideProject(const APath: string): Boolean;
    function FindUnit(const AName: string): TUnitAt;
    function Canon(const AName: string): string;
    function Anchored(const ACanon: string): Boolean;
    function SiblingsKeep(const AHostPath, AUnitName: string; out AWho: string): Boolean;
    function SharedReason(const ACand: TCand; const AHostPath: string; out AKeptBy: string): string;
    function EffectOf(const AUnitName: string): TEffect;
    function ResourceOf(const AUnitName: string): string;
    /// <summary>The first member the host names whose signature holds a record of the unit with an inline class operator.</summary>
    /// <remarks>The compiler calls such an operator without a word in the source (TVal:= 5), so the index has no reference to the unit.
    /// Without the unit in the uses clause the call is not expanded: hint H2443.</remarks>
    function InlineOperatorUse(AHostFid: Int64; const AUnitName: string): string;
    function DfmClassesOf(const AExports: TDictionary<string, Boolean>): string;
    function HostLines(AHostFid: Int64): TList<string>;
    function ImplementationLine(AHostFid: Int64): Integer;
    function InactiveEvidence(AHostFid: Int64; AMaxLine: Integer; const AUnitName: string;
      const AExports: TDictionary<string, Boolean>): string;
    function HostHasInit(AHostFid: Int64): Boolean;
    function UnreadInclude(AHostFid: Int64; AMaxLine: Integer): string;
    function BoundToMember(const ARef: TReference): Boolean;
    class function KeyOf(const AFinding: TLintFinding): string; static;
  public
    /// <summary>Borrows the project store, the library store (may be nil) and the run's shared-unit scope.</summary>
    /// <param name="AStore">Project index; must not be nil.</param>
    /// <param name="ALibraryStore">Platform library index, or nil.</param>
    /// <param name="AShared">The run's shared-unit scope (the manifest projects that compile a unit), or nil: then
    /// no shared host is judged against other projects (2.5 UNUSEDXPROJ25). Must outlive the instance.</param>
    constructor Create(const AStore, ALibraryStore: ISymbolStore; AShared: TSharedScope);
    /// <summary>Frees the caches; the stores are not owned.</summary>
    destructor Destroy; override;
    /// <summary>Records one unused-unit-in-uses candidate before it is added to the finding list.</summary>
    /// <param name="AFinding">The finding as the rule built it (file, line, column identify it).</param>
    /// <param name="AHostFid">files.id of the host unit.</param>
    /// <param name="AUnitName">The unit as written in the uses clause.</param>
    /// <param name="AIncludeSuffix">The include suffix the message must keep ('' for none).</param>
    /// <param name="AExports">Lowercase export names of the used unit (borrowed, read here only).</param>
    /// <param name="ADeadByFacts">True when the init-dependency facts prove the registration lands nowhere live.</param>
    procedure AddUnused(const AFinding: TLintFinding; AHostFid: Int64; const AUnitName, AIncludeSuffix: string;
      const AExports: TDictionary<string, Boolean>; ADeadByFacts: Boolean);
    /// <summary>Sets Certainty, Severity ('warning') and Message on every unused-unit-in-uses finding recorded by
    /// AddUnused.</summary>
    /// <param name="AFindings">The rule run's finding list; findings of other rules are left alone.</param>
    /// <remarks>certain when no reason applies; a host outside every .dpr / .dpk folder of the index adds shared-unit
    /// when the removed unit has an initialization / finalization / class constructor (or that is unknown), unless the
    /// unit stays linked in this project AND the shared scope finds at least one other manifest project that compiles the host
    /// and every such project, checked fresh, keeps the unit linked through another unit (2.5 UNUSEDXPROJ25; the
    /// certain message then names those projects). A project that would drop the unit is named in the shared-unit
    /// evidence. possible names its reason codes in the message:
    /// '... POSSIBLE dead import (code: evidence; code: evidence). Not auto-fixed: ...'.</remarks>
    procedure ClassifyUnused(AFindings: TList<TLintFinding>);
    /// <summary>Sets Certainty and, for possible, the message of one uses-movable-to-implementation finding.</summary>
    /// <param name="AFinding">The finding; its message starts with the unit name.</param>
    /// <param name="AExports">Lowercase export names of the unit (borrowed).</param>
    /// <returns>The finding with Certainty set; severity stays 'hint' (owner ruling Q1).</returns>
    function ClassifyMovable(const AFinding: TLintFinding; const AExports: TDictionary<string, Boolean>): TLintFinding;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.Math,
  System.IOUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.Core.Versions,
  DRagLint.Refactor.TextEdit;

const
  RULE_UNUSED   = 'unused-unit-in-uses';
  UNREAD_CODE   = 'include-not-found';
  UNREAD_TEXT   = ' was not found, and it can name something of the unit';
  MIN_RESOLVER  = '1.20.0-alpha';   { section refs carry enclosing_symbol_id from this resolver on }
  RESOLVER_KEY  = 'resolver_fingerprint';
  RESOLVER_LIMB = 'r=';
  MAX_EVIDENCE  = 3;
  SCOPE_PREFIXES: array[0..7] of string = ('System.', 'Winapi.', 'Vcl.', 'Data.', 'Xml.', 'Soap.', 'Web.', 'FireDAC.');
  ROUTINE_KINDS = [skProcedure, skFunction, skMethod, skConstructor, skDestructor];
  MOVE_TAIL     = '(drag-lint uses-fix verifies the move by compiling)';   { end of the movable rule's message }

/// <summary>Appends AName to the comma list AList unless it is there (case-insensitive) or the list is full.</summary>
procedure AddName(var AList: string; const AName: string);
begin
  if (AName = '') or (',' + LowerCase(AList) + ',').Contains(',' + LowerCase(AName) + ',') then Exit;
  if (AList <> '') and (Length(AList.Split([','])) >= MAX_EVIDENCE) then Exit;
  AList:= if AList = '' then AName else AList + ',' + AName;
end;

/// <summary>Appends "code: detail" to the reason list AList ('; ' separated).</summary>
procedure AddReason(var AList: string; const ACode, ADetail: string);
begin
  AList:= (if AList = '' then '' else AList + '; ') + ACode + ': ' + ADetail;
end;

/// <summary>True when a section reference names a registration call (catalogue: Register*, kbmMWRegister*,
/// TStyleManager.*).</summary>
function IsRegistrationRef(const ARef: TReference): Boolean;
begin
  Result:= StartsText('Register', ARef.NameText) or StartsText('kbmMWRegister', ARef.NameText) or
    SameText(ARef.ReceiverText, 'TStyleManager');
end;

constructor TUsesCertainty.Create(const AStore, ALibraryStore: ISymbolStore; AShared: TSharedScope);
begin
  inherited Create;
  FStore     := AStore;
  FLibrary   := ALibraryStore;
  FShared    := AShared;
  FCands     := TDictionary<string, TCand>.Create;
  FExcluded  := TDictionary<string, Boolean>.Create;
  FOwn       := TLinkGraph.Create(AStore, ALibraryStore, FExcluded);
  FSiblings  := TObjectDictionary<Pointer, TLinkGraph>.Create([doOwnsValues]);
  FEffects   := TDictionary<string, TEffect>.Create;
  FResources := TDictionary<string, string>.Create;
  FHostLines := TObjectDictionary<Int64, TList<string>>.Create([doOwnsValues]);
  FHostInit  := TDictionary<Int64, Boolean>.Create;
  FProjDirs  := TList<string>.Create;   { 2.4 UNUSEDSHARED24: the folders of the index's .dpr / .dpk files }
  for var Fid: Int64 in FStore.GetAllFileIds do
  begin
    var P: string:= FStore.GetFilePath(Fid);
    if MatchText(ExtractFileExt(P), ['.dpr', '.dpk']) then
      FProjDirs.Add(LowerCase(IncludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(P)))));
  end;
end;

destructor TUsesCertainty.Destroy;
begin
  FProjDirs.Free;
  FHostInit.Free;
  FHostLines.Free;
  FDfmClasses.Free;
  FResources.Free;
  FEffects.Free;
  FSiblings.Free;
  FOwn.Free;
  FExcluded.Free;
  FCands.Free;
  inherited;
end;

class function TUsesCertainty.KeyOf(const AFinding: TLintFinding): string;
begin
  Result:= LowerCase(AFinding.FilePath) + '|' + IntToStr(AFinding.StartLine) + '|' + IntToStr(AFinding.StartCol);
end;

constructor TUsesCertainty.TLinkGraph.Create(const AStore, ALibrary: ISymbolStore; AExcluded: TDictionary<string, Boolean>);
begin
  inherited Create;
  FStore   := AStore;
  FLibrary := ALibrary;
  FExcluded:= AExcluded;
  FUnitAt  := TDictionary<string, TUnitAt>.Create;
  FUsesOf  := TDictionary<string, TArray<string>>.Create;
  FAnchored:= TDictionary<string, Boolean>.Create;
end;

destructor TUsesCertainty.TLinkGraph.Destroy;
begin
  FAnchored.Free;
  FRoots.Free;
  FUsesOf.Free;
  FUnitAt.Free;
  inherited Destroy;
end;

function TUsesCertainty.TLinkGraph.FindUnit(const AName: string): TUnitAt;
  function LookUp(const AN: string; out AAt: TUnitAt): Boolean;
  begin
    Result:= False;
    AAt:= Default(TUnitAt);
    for var St: ISymbolStore in TArray<ISymbolStore>.Create(FStore, FLibrary) do
      if St <> nil then
        for var S: TSymbol in St.FindSymbolsByExactName(AN) do
          if S.Kind = skUnit then
          begin
            AAt.Found:= True;
            AAt.Store:= St;
            AAt.Sym  := S;
            Exit(True);
          end;
  end;
var
  Key: string;
begin
  Key:= LowerCase(AName);
  if FUnitAt.TryGetValue(Key, Result) then Exit;
  Result:= Default(TUnitAt);
  if not LookUp(AName, Result) and not AName.Contains('.') then
    for var Pfx: string in SCOPE_PREFIXES do
      if LookUp(Pfx + AName, Result) then Break;
  FUnitAt.Add(Key, Result);
end;

function TUsesCertainty.TLinkGraph.Canon(const AName: string): string;
begin
  var At: TUnitAt:= FindUnit(AName);
  Result:= if At.Found then LowerCase(At.Sym.Name) else LowerCase(AName);
end;

function TUsesCertainty.TLinkGraph.UsesOf(const ACanon: string): TArray<string>;
begin
  if FUsesOf.TryGetValue(ACanon, Result) then Exit;
  Result:= nil;
  var At: TUnitAt:= FindUnit(ACanon);
  if At.Found then
    for var UU: TUnitUse in At.Store.GetUnitUsesForFile(At.Sym.FileId) do Result:= Result + [Canon(UU.UnitName)];
  FUsesOf.Add(ACanon, Result);
end;

{ The roots are every project file (.dpr included), keyed by file stem, with the uses of that file. }
procedure TUsesCertainty.TLinkGraph.EnsureRoots;
begin
  if FRoots <> nil then Exit;
  FRoots:= TList<string>.Create;
  for var Fid: Int64 in FStore.GetUnitFileIds do
  begin
    var Path: string:= FStore.GetFilePath(Fid);
    var Ext: string:= LowerCase(ExtractFileExt(Path));
    if (Ext <> '.pas') and (Ext <> '.dpr') and (Ext <> '.dpk') then Continue;
    var Key: string:= LowerCase(ChangeFileExt(ExtractFileName(Path), ''));
    var Uses_: TArray<string>:= nil;
    for var UU: TUnitUse in FStore.GetUnitUsesForFile(Fid) do Uses_:= Uses_ + [Canon(UU.UnitName)];
    FUsesOf.AddOrSetValue(Key, Uses_);
    FRoots.Add(Key);
  end;
end;

{ Anchored = reachable from a project root other than the unit itself, over uses edges that are not candidate
  edges, without passing through the unit. The direct-importer test settles most units without a walk. }
function TUsesCertainty.TLinkGraph.Anchored(const ACanon: string): Boolean;
var
  Seen : TDictionary<string, Boolean>;
  Queue: TQueue<string>;
begin
  if FAnchored.TryGetValue(ACanon, Result) then Exit;
  EnsureRoots;
  Result:= False;
  for var Root: string in FRoots do
    if (Root <> ACanon) and not FExcluded.ContainsKey(Root + '>' + ACanon) then
      for var N: string in FUsesOf[Root] do
        if N = ACanon then
        begin
          FAnchored.Add(ACanon, True);
          Exit(True);
        end;
  Seen := TDictionary<string, Boolean>.Create;
  Queue:= TQueue<string>.Create;
  try
    Seen.Add(ACanon, True);
    for var Root: string in FRoots do
      if not Seen.ContainsKey(Root) then
      begin
        Seen.Add(Root, True);
        Queue.Enqueue(Root);
      end;
    while (Queue.Count > 0) and not Result do
    begin
      var From: string:= Queue.Dequeue;
      for var N: string in UsesOf(From) do
      begin
        if FExcluded.ContainsKey(From + '>' + N) then Continue;
        if N = ACanon then
        begin
          Result:= True;
          Break;
        end;
        if not Seen.ContainsKey(N) then
        begin
          Seen.Add(N, True);
          Queue.Enqueue(N);
        end;
      end;
    end;
  finally
    Queue.Free;
    Seen.Free;
  end;
  FAnchored.Add(ACanon, Result);
end;

function TUsesCertainty.FindUnit(const AName: string): TUnitAt;
begin
  Result:= FOwn.FindUnit(AName);
end;

function TUsesCertainty.Canon(const AName: string): string;
begin
  Result:= FOwn.Canon(AName);
end;

function TUsesCertainty.Anchored(const ACanon: string): Boolean;
begin
  Result:= FOwn.Anchored(ACanon);
end;

{ 2.5 UNUSEDXPROJ25: True when at least one OTHER manifest project compiles the shared host and every one of them,
  checked fresh, keeps AUnitName linked through another unit after this run's candidate edges go. AWho: the projects
  (True), the project that would drop the unit, or why no verdict was reached (False). }
function TUsesCertainty.SiblingsKeep(const AHostPath, AUnitName: string; out AWho: string): Boolean;
begin
  AWho:= '';
  if not Assigned(FShared) then Exit(False);
  var Asked: Integer:= 0;
  var Verdict: TSharedVerdict:= FShared.Judge(AHostPath,
    function(const ASibling: ISymbolStore): Boolean
    begin
      Inc(Asked);
      var G: TLinkGraph;
      if not FSiblings.TryGetValue(Pointer(ASibling), G) then
      begin
        G:= TLinkGraph.Create(ASibling, FLibrary, FExcluded);
        FSiblings.Add(Pointer(ASibling), G);
      end;
      Result:= not G.Anchored(G.Canon(AUnitName));   { "used" = this sibling would drop the unit }
    end, AWho);
  Result:= Verdict = svUnusedEverywhere;
  { Judge asks the listing projects in AWho's order and stops at the first that drops the unit. }
  var Names: TArray<string>:= AWho.Split([', ']);
  if (Verdict = svUsedElsewhere) and InRange(Asked, 1, Length(Names)) then
    AWho:= Names[Asked - 1] + ' links it only through this unit';
end;

{ 2.4 UNUSEDSHARED24: the anchor gate and the init-dependency facts see THIS project only; another project that
  compiles the shared host can lose the unit from its link, and with it the unit's sections. 2.5 UNUSEDXPROJ25: not
  when this project and every other manifest project that compiles the host keep the unit linked through another
  unit (AKeptBy then names those projects). Returns the shared-unit evidence, '' for none. }
function TUsesCertainty.SharedReason(const ACand: TCand; const AHostPath: string; out AKeptBy: string): string;
begin
  Result:= '';
  AKeptBy:= '';
  var SE: TEffect:= EffectOf(ACand.UnitName);
  if not SE.HasSections and (SE.Doubt = '') then Exit;
  var Who: string:= '';
  if Anchored(ACand.UnitCanon) then
  begin
    if SiblingsKeep(AHostPath, ACand.UnitName, Who) then
    begin
      AKeptBy:= Who;
      Exit;
    end;
    if Who <> '' then Who:= ' (' + Who + ')';
  end;
  Result:= 'this unit lies outside the project folder (a shared root other projects compile) and ' +
    (if SE.HasSections then ACand.UnitName + ' has an initialization / finalization / class constructor another ' +
      'project''s link can lose' else 'whether ' + ACand.UnitName + ' has an initialization is unknown: ' + SE.Doubt) +
    Who;
end;

{ Check 1 + 2: what the unit's initialization / finalization sections and class constructors / destructors reach.
  Own-unit data is harmless; an own routine, another unit's symbol or an unbound name (other than True / False /
  nil) is an effect. }
function TUsesCertainty.EffectOf(const AUnitName: string): TEffect;
begin
  var Key: string:= LowerCase(AUnitName);
  if FEffects.TryGetValue(Key, Result) then Exit;
  Result:= Default(TEffect);
  var At: TUnitAt:= FindUnit(AUnitName);
  if At.Found then
  begin
    var Ids: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
    try
      for var Ch: TSymbol in At.Store.FindAllChildSymbols(At.Sym.Id) do
        if Ch.Kind in [skInitialization, skFinalization] then Ids.AddOrSetValue(Ch.Id, True);
      for var S: TSymbol in At.Store.FindSymbolsByFile(At.Store.GetFilePath(At.Sym.FileId)) do
        if S.IsClassMethod and (S.Kind in [skConstructor, skDestructor]) then Ids.AddOrSetValue(S.Id, True);
      Result.HasSections:= Ids.Count > 0;
      if Result.HasSections then
      begin
        var Fp: string:= At.Store.GetMetaValue(RESOLVER_KEY);
        var Ver: string:= if Fp.StartsWith(RESOLVER_LIMB) then Copy(Fp, Length(RESOLVER_LIMB) + 1, MaxInt) else '';
        if Ver.Contains(';') then Ver:= Copy(Ver, 1, Pos(';', Ver) - 1);
        if (Ver = '') or (CompareDottedVersions(Ver, MIN_RESOLVER) < 0) then
          Result.Doubt:= 'its index predates resolver ' + MIN_RESOLVER + ', so its section references cannot be read'
        else
          for var R: TReference in At.Store.GetReferencesFromFile(At.Sym.FileId) do
          begin
            if not Ids.ContainsKey(R.EnclosingSymbolId) then Continue;
            if R.SymbolId > 0 then
            begin
              var Tgt: TSymbol:= At.Store.GetSymbolById(R.SymbolId);
              if (Tgt.FileId = At.Sym.FileId) and (Tgt.Kind not in ROUTINE_KINDS) then Continue;
            end
            else if MatchText(R.NameText, ['True', 'False', 'nil']) then Continue;
            if IsRegistrationRef(R) then AddName(Result.Reg, R.NameText) else AddName(Result.Other, R.NameText);
          end;
      end;
    finally
      Ids.Free;
    end;
  end
  else
    Result.Doubt:= 'the unit is in no index';
  FEffects.Add(Key, Result);
end;

// Check 7: an R / RESOURCE directive of the used unit other than its own form file (*.dfm / *.fmx).
function TUsesCertainty.ResourceOf(const AUnitName: string): string;
begin
  var Key: string:= LowerCase(AUnitName);
  if FResources.TryGetValue(Key, Result) then Exit;
  Result:= '';
  var At: TUnitAt:= FindUnit(AUnitName);
  var Path: string:= if At.Found then At.Store.GetFilePath(At.Sym.FileId) else '';
  var Text: string:= '';
  try
    if (Path <> '') and TFile.Exists(Path) then TTextFileFormat.ReadFile(Path, Text) else Result:= 'its source cannot be read';
  except
    on E: EInOutError do Result:= 'its source cannot be read';
    on E: EFileStreamError do Result:= 'its source cannot be read';
  end;
  if Result = '' then
    for var M: TMatch in TRegEx.Matches(Text, '\{\$(?:R|RESOURCE)\s+([^}]*)\}', [roIgnoreCase]) do
    begin
      var Arg: string:= Trim(M.Groups[1].Value).DeQuotedString('''');
      if EndsText('.dfm', Arg) or EndsText('.fmx', Arg) or EndsText('.xfm', Arg) then Continue;
      Result:= '{$R ' + Arg + '}';
      Break;
    end;
  FResources.Add(Key, Result);
end;

{ Check 3: the unit's exported classes that a project .dfm streams (component class names). }
function TUsesCertainty.InlineOperatorUse(AHostFid: Int64; const AUnitName: string): string;
begin
  Result:= '';
  var At: TUnitAt:= FindUnit(AUnitName);
  if not At.Found then Exit;
  var Names: string:= '';
  for var S: TSymbol in At.Store.FindSymbolsByFile(At.Store.GetFilePath(At.Sym.FileId)) do
  begin
    if not S.IsClassMethod or (S.Kind <> skMethod) or not ContainsText(S.Directives, 'inline') then Continue;
    var Owner: TSymbol:= At.Store.GetSymbolById(S.ParentId);
    if Owner.Kind = skRecord then Names:= Names + (if Names = '' then '' else '|') + TRegEx.Escape(Owner.Name);
  end;
  if Names = '' then Exit;
  var Re: TRegEx:= TRegEx.Create('\b(' + Names + ')\b', [roIgnoreCase]);
  for var R: TReference in FStore.GetReferencesFromFile(AHostFid) do
  begin
    var Target: TSymbol:= Default(TSymbol);
    if R.SymbolId > 0 then Target:= FStore.GetSymbolById(R.SymbolId)
    else if (FLibrary <> nil) and (R.ExternalTarget <> '') then
      for var Hit: TSymbol in FLibrary.FindSymbolsByQualifiedName(R.ExternalTarget) do
        if Re.IsMatch(Hit.Signature) then Target:= Hit;
    var M: TMatch:= Re.Match(Target.Signature);
    if M.Success then Exit(Format('%s has the type %s with an inline operator', [R.NameText, M.Value]));
  end;
end;

function TUsesCertainty.DfmClassesOf(const AExports: TDictionary<string, Boolean>): string;
begin
  if FDfmClasses = nil then
  begin
    FDfmClasses:= TDictionary<string, string>.Create;
    for var Fid: Int64 in FStore.GetAllFileIds do
    begin
      var Path: string:= FStore.GetFilePath(Fid);
      if not SameText(ExtractFileExt(Path), '.dfm') then Continue;
      for var S: TSymbol in FStore.FindSymbolsByFile(Path) do
        if (S.Kind = skComponent) and (S.Signature <> '') then FDfmClasses.AddOrSetValue(LowerCase(S.Signature), S.Signature);
    end;
  end;
  Result:= '';
  if (AExports = nil) or (FDfmClasses.Count = 0) then Exit;
  for var Pair: TPair<string, string> in FDfmClasses do
    if AExports.ContainsKey(Pair.Key) then AddName(Result, Pair.Value);
end;

function TUsesCertainty.HostLines(AHostFid: Int64): TList<string>;
begin
  if FHostLines.TryGetValue(AHostFid, Result) then Exit;
  Result:= nil;
  var Path: string:= FStore.GetFilePath(AHostFid);
  try
    if TFile.Exists(Path) then
    begin
      var Text: string;
      TTextFileFormat.ReadFile(Path, Text);
      Result:= TList<string>.Create;
      Result.AddRange(Text.Replace(#13#10, #10).Replace(#13, #10).Split([#10]));
    end;
  except
    on E: EInOutError do FreeAndNil(Result);
    on E: EFileStreamError do FreeAndNil(Result);
  end;
  FHostLines.Add(AHostFid, Result);
end;

function TUsesCertainty.ImplementationLine(AHostFid: Int64): Integer;
begin
  Result:= MaxInt;
  var L: TList<string>:= HostLines(AHostFid);
  if L = nil then Exit;
  var Rx: TRegEx:= TRegEx.Create('^\s*implementation\b', [roIgnoreCase]);
  for var I:= 0 to L.Count - 1 do
    if Rx.IsMatch(L[I]) then Exit(I + 1);
end;

{ Check 6: the names an inactive conditional branch of the host (above AMaxLine) shares with the unit -- its own
  name or one of its exports. The inactive text is not parsed, so its identifiers come from the host source. }
function TUsesCertainty.InactiveEvidence(AHostFid: Int64; AMaxLine: Integer; const AUnitName: string;
  const AExports: TDictionary<string, Boolean>): string;
begin
  Result:= '';
  var Regions: TArray<TPpRegionRow>:= FStore.GetPpRegions(AHostFid);
  var AnyInactive: Boolean:= False;
  for var Rg: TPpRegionRow in Regions do AnyInactive:= AnyInactive or (not Rg.Active and (Rg.StartLine < AMaxLine));
  if not AnyInactive then Exit;
  var L: TList<string>:= HostLines(AHostFid);
  if L = nil then Exit('the host source cannot be read');
  var UnitLow: string:= LowerCase(AUnitName);
  var UnitLast: string:= LowerCase(Copy(AUnitName, LastDelimiter('.', AUnitName) + 1, MaxInt));
  var Ident: TRegEx:= TRegEx.Create('[A-Za-z_][\w.]*');
  for var Rg: TPpRegionRow in Regions do
  begin
    if Rg.Active or (Rg.StartLine >= AMaxLine) then Continue;
    for var Ln:= Rg.StartLine + 1 to Min(Rg.EndLine - 1, L.Count) do
      for var M: TMatch in Ident.Matches(L[Ln - 1]) do
      begin
        var Tok: string:= LowerCase(M.Value);
        if (Tok = UnitLow) or (Tok = UnitLast) or Tok.StartsWith(UnitLow + '.') then
          AddName(Result, M.Value)
        else
          for var Part: string in Tok.Split(['.']) do
            if (AExports <> nil) and AExports.ContainsKey(Part) then AddName(Result, Part);
      end;
  end;
  if Result <> '' then Result:= Result + ' named in an inactive conditional branch';
end;

{ 2.4 UNUSEDSHARED24: the project folders are the folders of the index's .dpr / .dpk files. A host under none of them
  sits in a shared root (reached via the search path) that other projects compile too. An index without a project
  file (a folder index) has no project folder, so nothing is outside it. }
function TUsesCertainty.IsOutsideProject(const APath: string): Boolean;
begin
  Result:= FProjDirs.Count > 0;
  var LowPath: string:= LowerCase(ExpandFileName(APath));
  for var D: string in FProjDirs do
    if LowPath.StartsWith(D) then Exit(False);
end;

function TUsesCertainty.HostHasInit(AHostFid: Int64): Boolean;
begin
  if FHostInit.TryGetValue(AHostFid, Result) then Exit;
  Result:= False;
  for var S: TSymbol in FStore.FindSymbolsByFile(FStore.GetFilePath(AHostFid)) do
    if S.Kind in [skInitialization, skFinalization] then Exit(True);
  FHostInit.Add(AHostFid, Result);
end;

{ The include file of the host, above AMaxLine, that was not found; '' = none. }
function TUsesCertainty.UnreadInclude(AHostFid: Int64; AMaxLine: Integer): string;
begin
  if FHiddenOf <> AHostFid then
  begin
    FHiddenOf:= AHostFid;
    FHidden  := THiddenNames.OfIndexed(FStore, AHostFid);
  end;
  Result:= FHidden.UnreadIn(1, AMaxLine);
end;

procedure TUsesCertainty.AddUnused(const AFinding: TLintFinding; AHostFid: Int64; const AUnitName,
  AIncludeSuffix: string; const AExports: TDictionary<string, Boolean>; ADeadByFacts: Boolean);
var
  C: TCand;
begin
  C:= Default(TCand);
  C.UnitName     := AUnitName;
  C.UnitCanon    := Canon(AUnitName);
  C.IncludeSuffix:= AIncludeSuffix;
  C.DeadByFacts  := ADeadByFacts;
  C.HostHasInit  := HostHasInit(AHostFid);
  C.Inactive     := InactiveEvidence(AHostFid, MaxInt, AUnitName, AExports);
  C.Dfm          := DfmClassesOf(AExports);
  C.SharedHost   := IsOutsideProject(AFinding.FilePath);
  C.Unread       := UnreadInclude(AHostFid, MaxInt);
  C.InlineUse    := InlineOperatorUse(AHostFid, AUnitName);
  FCands.AddOrSetValue(KeyOf(AFinding), C);
  var Host: string:= LowerCase(ChangeFileExt(ExtractFileName(AFinding.FilePath), ''));
  FExcluded.AddOrSetValue(Host + '>' + C.UnitCanon, True);
end;

procedure TUsesCertainty.ClassifyUnused(AFindings: TList<TLintFinding>);  // dl:ok cognitive-complexity@d474, cyclomatic-complexity@e4a4 -- INTFP24: UNUSEDUNIT24 certainty table, one branch per evidence kind, pinned by v240unusedunit24 21 checks; split = 2.5 refactor row INTFP24: UNUSEDUNIT24 certainty table, one branch per evidence kind; split = 2.5 refactor row
const
  HEAD = 'Unit ''%s'' is listed in the uses clause but no symbols from it are referenced -- ';
var
  C: TCand;
begin
  for var I:= 0 to AFindings.Count - 1 do
  begin
    var F: TLintFinding:= AFindings[I];
    if not SameText(F.RuleId, RULE_UNUSED) or not FCands.TryGetValue(KeyOf(F), C) then Continue;
    var Reasons: string:= '';
    var Why: string:= '';
    if C.Inactive <> '' then AddReason(Reasons, 'inactive-branch', C.Inactive);
    if C.Unread <> '' then AddReason(Reasons, UNREAD_CODE, C.Unread + UNREAD_TEXT);
    if C.InlineUse <> '' then AddReason(Reasons, 'inline-operator', C.InlineUse);
    var KeptBy: string:= '';
    if C.SharedHost then
    begin
      var Shared: string:= SharedReason(C, F.FilePath, KeptBy);
      if Shared <> '' then AddReason(Reasons, 'shared-unit', Shared);
    end;
    if not C.DeadByFacts then
    begin
      var E: TEffect:= EffectOf(C.UnitName);
      var HasEffect: Boolean:= (E.Reg <> '') or (E.Other <> '') or (E.Doubt <> '');
      var Res: string:= if HasEffect or (C.Dfm <> '') then '' else ResourceOf(C.UnitName);
      if (HasEffect or (C.Dfm <> '') or (Res <> '')) and Anchored(C.UnitCanon) then
      begin
        if HasEffect and C.HostHasInit then
          AddReason(Reasons, 'init-order', 'this unit has its own initialization and the entry fixes the order ' +
            C.UnitName + ' initializes in');
        { 2.4 UNUSEDSHARED24: name only what the unit links (a resource-only unit has no initialization). }
        var Kept: TArray<string>:= nil;
        if HasEffect then
          Kept:= Kept + ['initialization'];
        if E.Reg <> '' then
          Kept:= Kept + ['registrations'];
        if C.Dfm <> '' then
          Kept:= Kept + ['streamed classes'];
        if Res <> '' then
          Kept:= Kept + ['resources'];
        var KeptText: string:= Kept[High(Kept)];
        if Length(Kept) > 1 then
          KeptText:= string.Join(', ', Copy(Kept, 0, High(Kept))) + ' or ' + KeptText;
        Why:= 'It stays linked through another unit of the project, so removing this entry drops none of its ' +
          KeptText + '.';

      end
      else if HasEffect or (C.Dfm <> '') or (Res <> '') then
      begin
        if Res = '' then Res:= ResourceOf(C.UnitName);
        if E.Reg <> '' then AddReason(Reasons, 'registration', E.Reg + ' in its initialization / class constructor');
        if E.Other <> '' then AddReason(Reasons, 'init-effect', E.Other + ' in its initialization / finalization / class constructor');
        if E.Doubt <> '' then AddReason(Reasons, 'init-effect', E.Doubt);
        if C.Dfm <> '' then AddReason(Reasons, 'dfm-streamed', C.Dfm + ' streamed by a project .dfm');
        if Res <> '' then AddReason(Reasons, 'resource', Res);
      end
      else
        Why:= if E.HasSections then 'Its initialization / finalization / class constructor touches only the unit''s ' +
          'own state, so removing it changes nothing.' else 'Type-helper members and classes instantiated by the ' +
          'sibling .dfm ARE counted, and the unit has no initialization, finalization or class constructor.';
    end;
    F.Severity:= 'warning';
    if (Reasons = '') and C.DeadByFacts then
      F.Certainty:= CERTAINTY_CERTAIN   { the rule's own init-dependency message names the targets; keep it }
    else if Reasons = '' then
    begin
      F.Certainty:= CERTAINTY_CERTAIN;
      if KeptBy <> '' then
        Why:= Why + ' Every other project that compiles this shared unit (' + KeptBy + ') keeps ' + C.UnitName +
          ' linked through another unit too.';
      F.Message  := Format(HEAD + 'dead import. %s', [C.UnitName, Why]) + C.IncludeSuffix;
    end
    else
    begin
      F.Certainty:= CERTAINTY_POSSIBLE;
      F.Message  := Format(HEAD + 'POSSIBLE dead import (%s). Not auto-fixed: removing it can build cleanly and ' +
        'change behaviour at run time; check the named evidence first.', [C.UnitName, Reasons]) + C.IncludeSuffix;
    end;
    AFindings[I]:= F;
  end;
end;

{ 2.11: True when the reference is bound to a member of a type (through with, or of the own class and its ancestors). A
  member is found before any unit, so the order of the uses clause never rebinds it. An enum value is no member here:
  its bare name comes from the unit. A library target is stored as text, so its kind is read from the library index. }
function TUsesCertainty.BoundToMember(const ARef: TReference): Boolean;
const
  MEMBER_KINDS = [skMethod, skConstructor, skDestructor, skProperty, skField];
begin
  if ARef.SymbolId > 0 then Exit(FStore.GetSymbolById(ARef.SymbolId).Kind in MEMBER_KINDS);
  if (FLibrary = nil) or (ARef.ExternalTarget = '') then Exit(False);
  var Hits: TArray<TSymbol>:= FLibrary.FindSymbolsByQualifiedName(ARef.ExternalTarget);
  Result:= (Length(Hits) > 0) and (Hits[0].Kind in MEMBER_KINDS);
end;

function TUsesCertainty.ClassifyMovable(const AFinding: TLintFinding;  // dl:ok cyclomatic-complexity@590d -- INTFP24: movable-unit certainty table, one branch per evidence kind; split = 2.5 refactor row
  const AExports: TDictionary<string, Boolean>): TLintFinding;
begin
  Result:= AFinding;
  var UnitName: string:= Copy(AFinding.Message, 1, Pos(' ', AFinding.Message + ' ') - 1);
  var HostFid: Int64:= FStore.FindFileIdByPath(AFinding.FilePath);
  var ImplAt: Integer:= if HostFid > 0 then ImplementationLine(HostFid) else MaxInt;
  var Reasons: string:= '';
  var At: TUnitAt:= FindUnit(UnitName);
  { check 4: an interposer the unit declares (TX = class(Other.TX)) whose name the host's interface references }
  var Interp: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    { a helper of the unit is the one way it can take a member over (check 5) }
    var HelperNames: TArray<string>:= if At.Found then At.Store.FindHelperMemberNamesInUnit(At.Sym.Id) else nil;
    if At.Found then
      for var S: TSymbol in At.Store.FindSymbolsByFile(At.Store.GetFilePath(At.Sym.FileId)) do
      begin
        if (S.Kind <> skClass) or SameText(S.Section, 'implementation') or (S.Heritage = '') then Continue;
        var Anc: string:= Trim(S.Heritage.Split([','])[0]);
        if SameText(Copy(Anc, LastDelimiter('.', Anc) + 1, MaxInt), S.Name) and Anc.Contains('.') then
          Interp.AddOrSetValue(LowerCase(S.Name), S.Name);
      end;
    var IntNames: string:= '';
    var Shadow: string:= '';
    if HostFid > 0 then
      for var R: TReference in FStore.GetReferencesFromFile(HostFid) do
      begin
        var Key: string:= LowerCase(R.NameText);
        var IntName: string;
        if Interp.TryGetValue(Key, IntName) and (R.StartLine < ImplAt) then
        begin
          AddName(IntNames, IntName);
          Continue;
        end;
        { check 5: a name the unit exports, bound to another unit today; moving the unit later in scope order can
          rebind it }
        if (R.ReceiverText <> '') or (AExports = nil) or not AExports.ContainsKey(Key) or Interp.ContainsKey(Key) then
          Continue;
        var Elsewhere: Boolean:= False;
        if R.SymbolId > 0 then
        begin
          var Tgt: TSymbol:= FStore.GetSymbolById(R.SymbolId);
          Elsewhere:= (Tgt.Id > 0) and not ((At.Store = FStore) and (Tgt.FileId = At.Sym.FileId));
        end
        else if R.ExternalTarget <> '' then
          Elsewhere:= not StartsText(UnitName + '.', R.ExternalTarget);
        if Elsewhere and (MatchText(R.NameText, HelperNames) or not BoundToMember(R)) then AddName(Shadow, R.NameText);
      end;
    if IntNames <> '' then AddReason(Reasons, 'interposer', IntNames + ' is an interposer class the interface names');
    if Shadow <> '' then AddReason(Reasons, 'shadowing', Shadow + ' is exported by ' + UnitName +
      ' but bound to another unit today; a later position in scope order can rebind it');
  finally
    Interp.Free;
  end;
  { check 6: an inactive branch of the interface names the unit or one of its exports }
  if HostFid > 0 then
  begin
    var Inactive: string:= InactiveEvidence(HostFid, ImplAt, UnitName, AExports);
    if Inactive <> '' then AddReason(Reasons, 'inactive-branch', Inactive);
    var Unread: string:= UnreadInclude(HostFid, ImplAt);
    if Unread <> '' then AddReason(Reasons, UNREAD_CODE, Unread + UNREAD_TEXT);
  end;
  { check 3: the host's sibling .dfm streams a class of the unit }
  var DfmPath: string:= ChangeFileExt(AFinding.FilePath, '.dfm');
  if (AExports <> nil) and TFile.Exists(DfmPath) then
  begin
    var Dfm: string:= '';
    for var S: TSymbol in FStore.FindSymbolsByFile(DfmPath) do
      if (S.Kind = skComponent) and AExports.ContainsKey(LowerCase(S.Signature)) then AddName(Dfm, S.Signature);
    if Dfm <> '' then AddReason(Reasons, 'dfm-streamed', Dfm + ' streamed by the sibling .dfm');
  end;
  if Reasons = '' then
    Result.Certainty:= CERTAINTY_CERTAIN
  else
  begin
    var At2: Integer:= Pos(MOVE_TAIL, AFinding.Message);
    Result.Certainty:= CERTAINTY_POSSIBLE;
    Result.Message  := Format('%s is in the interface uses but only the implementation section needs it -- POSSIBLE ' +
      'move (%s). Not auto-moved: check the named evidence first (drag-lint uses-fix verifies a move by compiling)',
      [UnitName, Reasons]) + (if At2 > 0 then Copy(AFinding.Message, At2 + Length(MOVE_TAIL), MaxInt) else '');
  end;
end;

end.
