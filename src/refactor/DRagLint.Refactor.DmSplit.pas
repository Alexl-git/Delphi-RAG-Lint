unit DRagLint.Refactor.DmSplit;  // dl:ok unit-used-by-no-unit@3855 -- REVIEWED 2026-12-21 D04: the split plan engine; the D05 verb (DRagLint.CLI.DataModule) and the D08 apply engine are its users, in later lanes

{ drag-lint 2.2 -- lane D04 (data modules track B): the PLAN engine of `datamodule split`. Never writes.

  Input: one data module as the DATAMOD-2 model reads it (DRagLint.Charts.DataModule.TDataModuleReport), turned into
  a plain record (TDmSplitInput) by DmSplitInputOf; the partition itself (DmSplitPlan) is pure: record in, plan out,
  no index, no file, no clock -- the same input gives the same plan, byte for byte.

  Partition (PLAN-220-DATAMODULES section 2):
    core        connections, transactions, update objects that two or more atoms name (or none), and every atom no
                other unit or .dfm uses: they stay in the original module; moved datasets point at <Orig>.<conn>.
    atoms       connected components of the module's internal links (a property of one component naming another
                bare: DataSource.DataSet, MasterSource, LookupDataSet, UpdateObject ...); a persistent field counts
                as its dataset; a link to a core component joins nothing. An atom never splits (master / detail,
                lookups, a data source and its dataset).
    signature   per atom, the consumers of its members: other units whose code names a member through the module
                (dmMain.qryCust) and other .dfm files that bind one (DataSet = dmMain.qryCust), by upper file stem
                (FrmA.pas and FrmA.dfm are one consumer); and the units that call a routine of the module through it
                (dmMain.FindCustomer) count as consumers of every component that routine names -- a module whose
                datasets are reached only through its methods still has signatures.
    clustering  agglomerative: while two clusters have Jaccard(signature A, signature B) >= threshold, merge the
                most similar pair (signatures united); ties go to the pair whose smaller-named atoms come first
                (atom key = its smallest component name, case-insensitive). Threshold 0 merges everything (one
                part); a threshold above 1 merges nothing.
    parts       the clusters, numbered by key; each part is a proposed new module <Module>Part<N>.
    code        an event handler goes with the component it serves; a routine of the module's unit goes with the
                one part whose components it names (none: core). Core components may be named from anywhere.

  Refusals (code, subject): not-a-datamodule (module), inherited-module (module), has-descendants (module: another class descends from the module's class), single-part (module: fewer than
  two parts), shared-handler (handler serving components of two parts, core included), cross-part-code (routine
  naming a component of a part that is not its own home). A plan with a refusal still lists its parts, so the
  reader sees why; Ok is False.

  Slice 1 limits, re-checked by the apply engine (D08): calls between routines of two parts, with-statements and
  FindComponent strings are not seen here. }

interface

uses
  DRagLint.Charts.Index, DRagLint.Charts.DataModule;

const
  /// <summary>Default Jaccard threshold of the clustering.</summary>
  DMSPLIT_DEFAULT_THRESHOLD = 0.5;  // dl:ok unused-global@7baf -- REVIEWED 2026-12-21 D04: the default the D05 verb passes for --threshold; part of the split contract
  /// <summary>Refusal: the target is a form, a frame or a code holder, not a data module.</summary>
  DMSPLIT_REFUSE_NOT_DATAMODULE = 'not-a-datamodule';
  /// <summary>Refusal: the module's .dfm root is an inherited (or inline) object -- slice 1 splits base modules only.</summary>
  DMSPLIT_REFUSE_INHERITED = 'inherited-module';
  /// <summary>Refusal: another class in the index descends from the module's class -- a consumer of a descendant instance (DmSub.qryB) is invisible to the module's consumer signature, so moving a component out of the base would break it. The subject is the module; the message lists the descendant classes.</summary>
  DMSPLIT_REFUSE_DESCENDANTS = 'has-descendants';
  /// <summary>Refusal: the clustering gives fewer than two parts -- nothing to split.</summary>
  DMSPLIT_REFUSE_SINGLE_PART = 'single-part';
  /// <summary>Refusal: one event handler serves components of two parts (the core counts as a part).</summary>
  DMSPLIT_REFUSE_SHARED_HANDLER = 'shared-handler';
  /// <summary>Refusal: a routine of the module's unit names a component of a part that is not its home.</summary>
  DMSPLIT_REFUSE_CROSS_PART_CODE = 'cross-part-code';

type
  /// <summary>What a component is to the partition.</summary>
  TDmSplitKind = (dskData, dskField, dskConnection, dskTransaction, dskUpdate);

  /// <summary>One component of the module, as the partition needs it.</summary>
  TDmSplitComponent = record
    /// <summary>Component name as written in the .dfm.</summary>
    Name: string;
    /// <summary>Its class.</summary>
    ClsName: string;
    /// <summary>Its kind (a dataset, data source or other component is dskData).</summary>
    Kind: TDmSplitKind;
    /// <summary>For a persistent field: its dataset; '' otherwise.</summary>
    Parent: string;
    /// <summary>Components of the same module its own properties name bare (DataSet = qryCust), each once.</summary>
    Links: TArray<string>;
    /// <summary>Upper file stems of the other units and .dfm files that use it through the module, each once.</summary>
    Consumers: TArray<string>;
    /// <summary>Event handlers its .dfm events (and, for a dataset, its fields' events) name, each once.</summary>
    Handlers: TArray<string>;
  end;

  /// <summary>One routine of the module's unit and the components its body names.</summary>
  TDmSplitRoutine = record
    /// <summary>Routine name (symbols.name: qryCustBeforePost, RefreshBoth).</summary>
    Name: string;
    /// <summary>1-based line of the routine in the unit.</summary>
    Line: Integer;
    /// <summary>Component names its body references, each once.</summary>
    Touches: TArray<string>;
    /// <summary>Upper file stems of the other units that call it through the module (dmMain.FindCustomer), each once.</summary>
    Callers: TArray<string>;
  end;

  /// <summary>Everything DmSplitPlan reads: one module, independent of the index.</summary>
  TDmSplitInput = record
    /// <summary>The module's root name (dmMain).</summary>
    Module: string;
    /// <summary>Its class (TdmMain).</summary>
    ModuleClass: string;
    /// <summary>The module's unit (.pas path).</summary>
    UnitPath: string;
    /// <summary>True when the .dfm root descends from TDataModule.</summary>
    IsDataModule: Boolean;
    /// <summary>True when the .dfm root is written `inherited` or `inline`.</summary>
    IsInherited: Boolean;
    /// <summary>Classes in the index whose ancestor is the module's class (TDmSub), sorted; empty when none.</summary>
    Descendants: TArray<string>;
    /// <summary>Every component below the root.</summary>
    Components: TArray<TDmSplitComponent>;
    /// <summary>Routines of the unit that name at least one component.</summary>
    Routines: TArray<TDmSplitRoutine>;
  end;

  /// <summary>One proposed new module.</summary>
  TDmSplitPart = record
    /// <summary>1-based part number (order of the part's smallest component name).</summary>
    Index: Integer;
    /// <summary>Proposed module name: &lt;Module&gt;Part&lt;Index&gt;.</summary>
    Name: string;
    /// <summary>Its components, fields included, sorted case-insensitively.</summary>
    Components: TArray<string>;
    /// <summary>Its consumer signature (upper file stems, sorted).</summary>
    Consumers: TArray<string>;
    /// <summary>Event handlers that move with it, sorted.</summary>
    Handlers: TArray<string>;
    /// <summary>Other routines that move with it (they name only its components and the core), sorted.</summary>
    Routines: TArray<string>;
  end;

  /// <summary>Why the module cannot be split as planned.</summary>
  TDmSplitRefusal = record
    /// <summary>One of the DMSPLIT_REFUSE_* codes.</summary>
    Code: string;
    /// <summary>What it is about: the module, the handler or the routine.</summary>
    Subject: string;
    /// <summary>1-based line in the unit (a routine); 0 when none.</summary>
    Line: Integer;
    /// <summary>One line naming the parts and components involved.</summary>
    Detail: string;
  end;

  /// <summary>The plan of one split: core, parts, refusals.</summary>
  /// <remarks>A value record; DmSplitPlan fills it, nothing else changes it. Ok is the only test of success.</remarks>
  TDmSplitPlan = record
    /// <summary>Module root name.</summary>
    Module: string;
    /// <summary>Module class.</summary>
    ModuleClass: string;
    /// <summary>Module unit path.</summary>
    UnitPath: string;
    /// <summary>The threshold the plan was made with.</summary>
    Threshold: Double;
    /// <summary>Components that stay in the original module, sorted case-insensitively.</summary>
    Core: TArray<string>;
    /// <summary>Handlers and routines that stay in the original module, sorted.</summary>
    CoreCode: TArray<string>;
    /// <summary>The proposed new modules.</summary>
    Parts: TArray<TDmSplitPart>;
    /// <summary>Refusals, sorted by code, then subject.</summary>
    Refusals: TArray<TDmSplitRefusal>;
    /// <summary>True when the plan has at least two parts and no refusal.</summary>
    /// <returns>False when Refusals is not empty.</returns>
    function Ok: Boolean;
    /// <summary>The part a component goes to.</summary>
    /// <param name="pComponent">Component name; case-insensitive.</param>
    /// <returns>The part's Index; 0 for the core; -1 when the plan does not know the name.</returns>
    function PartOf(const pComponent: string): Integer;
    /// <summary>The plan as text, one fact per line, LF line ends; the same plan gives the same bytes.</summary>
    /// <returns>Header, core, one block per part, one line per refusal.</returns>
    function ToText: string;
  end;

/// <summary>Partitions one data module (pure: no index, no file).</summary>
/// <param name="pInput">The module; see TDmSplitInput.</param>
/// <param name="pThreshold">Jaccard threshold, 0..1 (DMSPLIT_DEFAULT_THRESHOLD); above 1 merges nothing.</param>
/// <returns>The plan; Ok is False when a refusal applies (see the unit header).</returns>
/// <remarks>Deterministic: the order of pInput.Components and pInput.Routines does not change the result.</remarks>
function DmSplitPlan(const pInput: TDmSplitInput; pThreshold: Double): TDmSplitPlan;  // dl:ok unused-public-symbol@8702 -- REVIEWED 2026-12-21 D04: the 2.2 split contract; callers are the D05 verb and the D08 apply engine (later lanes) and DLTester area v220d04

/// <summary>Jaccard similarity of two sets of strings (case-insensitive).</summary>
/// <param name="pA">First set; duplicates are ignored.</param>
/// <param name="pB">Second set.</param>
/// <returns>|A and B| / |A or B|; 0 when both are empty.</returns>
function DmSplitJaccard(const pA, pB: TArray<string>): Double;  // dl:ok unused-public-symbol@f5ff -- REVIEWED 2026-12-21 D04: public so the v220d04 area checks the similarity measure directly

/// <summary>The partition input of one report of the DATAMOD-2 model, plus facts the report does not carry: the .dfm
/// root's object kind, the routines of the unit that name its components, and the units that call them.</summary>
/// <param name="pIndex">The index the report was built from; open, read-only, not owned.</param>
/// <param name="pReport">A report of TDataModuleModel; not owned, must not be nil.</param>
/// <returns>The input record (Components in .dfm order, Routines by line).</returns>
/// <remarks>Runs three queries on pIndex; a failing query raises what TChartsIndex.Query raises.</remarks>
function DmSplitInputOf(pIndex: TChartsIndex; pReport: TDataModuleReport): TDmSplitInput;  // dl:ok unused-public-symbol@f9a3 -- REVIEWED 2026-12-21 D04: the 2.2 split contract; callers are the D05 verb and the D08 apply engine (later lanes) and DLTester area v220d04

implementation

uses
  System.SysUtils, System.Math, System.IOUtils, System.Generics.Collections, System.Generics.Defaults,
  DRagLint.Query.DfmRefs;

const
  PART_SUFFIX = 'Part';
  NONE_TEXT = '-';
  LIST_SEP = ', ';
  JACCARD_EPSILON = 1E-9;
  CORE_PART = 0;
  NO_HOME = -1;
  ROOT_INHERITED = 'inherited';
  ROOT_INLINE = 'inline';

{ ---- small helpers ---- }

function CiComparer: IComparer<string>;
begin
  Result:= TComparer<string>.Construct(
    function(const pLeft, pRight: string): Integer
    begin
      Result:= CompareText(pLeft, pRight);
    end);
end;

{ pList sorted case-insensitively, each name once (the first spelling kept). }
function SortedUnique(const pList: TArray<string>): TArray<string>;
begin
  var Copied: TArray<string>:= Copy(pList);
  TArray.Sort<string>(Copied, CiComparer);
  Result:= nil;
  for var S: string in Copied do
    if (Length(Result) = 0) or not SameText(Result[High(Result)], S) then Result:= Result + [S];
end;

{ pList upper-cased, sorted, each once. }
function UpperSet(const pList: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var S: string in pList do
    Result:= Result + [UpperCase(S)];
  Result:= SortedUnique(Result);
end;

function HasInt(const pList: TArray<Integer>; pValue: Integer): Boolean;
begin
  for var V: Integer in pList do
    if V = pValue then Exit(True);
  Result:= False;
end;

procedure AddUnique(var pList: TArray<string>; const pValue: string);
begin
  for var S: string in pList do
    if SameText(S, pValue) then Exit;
  pList:= pList + [pValue];
end;

function ListText(const pList: TArray<string>): string;
begin
  Result:= if Length(pList) = 0 then NONE_TEXT else string.Join(LIST_SEP, pList);
end;

function PartText(pPart: Integer): string;
begin
  Result:= if pPart = CORE_PART then 'core' else 'part ' + IntToStr(pPart);
end;

function ThresholdText(pThreshold: Double): string;
begin
  Result:= FormatFloat('0.00', pThreshold, TFormatSettings.Invariant);
end;

{ ---- TDmSplitPlan ---- }

function TDmSplitPlan.Ok: Boolean;
begin
  Result:= (Length(Refusals) = 0) and (Length(Parts) >= 2);
end;

function TDmSplitPlan.PartOf(const pComponent: string): Integer;
begin
  for var S: string in Core do
    if SameText(S, pComponent) then Exit(CORE_PART);
  for var P: TDmSplitPart in Parts do
    for var S: string in P.Components do
      if SameText(S, pComponent) then Exit(P.Index);
  Result:= NO_HOME;
end;

function TDmSplitPlan.ToText: string;
begin
  Result:= 'datamodule split plan: ' + Module + ' (' + ModuleClass + ') threshold ' + ThresholdText(Threshold) + #10 +
    'unit: ' + ExtractFileName(UnitPath) + #10 +
    'core: ' + ListText(Core) + #10 +
    'core code: ' + ListText(CoreCode) + #10;
  for var P: TDmSplitPart in Parts do
    Result:= Result + 'part ' + IntToStr(P.Index) + ' ' + P.Name + ': ' + ListText(P.Components) + #10 +
      '  consumers: ' + ListText(P.Consumers) + #10 +
      '  handlers: ' + ListText(P.Handlers) + #10 +
      '  routines: ' + ListText(P.Routines) + #10;
  for var R: TDmSplitRefusal in Refusals do
    Result:= Result + 'refusal ' + R.Code + ': ' + R.Subject + (if R.Line > 0 then ' (line ' + IntToStr(R.Line) + ')' else '') +
      ' -- ' + R.Detail + #10;
  Result:= Result + 'result: ' + (if Ok then 'ok' else 'refused (' + IntToStr(Length(Refusals)) + ')') + #10;
end;

{ ---- the partition ---- }

function DmSplitJaccard(const pA, pB: TArray<string>): Double;
begin
  var A: TArray<string>:= UpperSet(pA);
  var B: TArray<string>:= UpperSet(pB);
  if (Length(A) = 0) and (Length(B) = 0) then Exit(0);
  var I: Integer:= 0;
  var J: Integer:= 0;
  var Both: Integer:= 0;
  while (I < Length(A)) and (J < Length(B)) do
  begin
    var C: Integer:= CompareStr(A[I], B[J]);
    if C = 0 then
    begin
      Inc(Both);
      Inc(I);
      Inc(J);
    end
    else if C < 0 then Inc(I)
    else Inc(J);
  end;
  Result:= Both / (Length(A) + Length(B) - Both);
end;

type
  { The working state of one DmSplitPlan call. }
  TDmSplitter = class  // dl:ok high-response@53fa -- REVIEWED 2026-12-21 D04: one working object per DmSplitPlan call; its steps (core, atoms, clustering, code placement) share the sorted component state
  strict private
    FIn: TDmSplitInput;
    FThreshold: Double;
    FComps: TArray<TDmSplitComponent>;   { sorted by name: the order of the input never matters }
    FPos: TDictionary<string, Integer>;  { upper name -> index in FComps }
    FAnchor: TArray<Integer>;            { a field -> its dataset; anything else -> itself }
    FCore: TArray<Boolean>;              { by anchor }
    FUnion: TArray<Integer>;
    FPartOf: TArray<Integer>;            { by component: CORE_PART or a part index }
    FPlan: TDmSplitPlan;
    function IndexOf(const pName: string): Integer;
    function Find(pI: Integer): Integer;
    procedure Refuse(const pCode, pSubject: string; pLine: Integer; const pDetail: string);
    procedure MarkCore;
    function CallersOf(pI: Integer): TArray<string>;
    procedure BuildAtoms(out pAtoms: TArray<TArray<Integer>>; out pSigs: TArray<TArray<string>>);
    procedure Cluster(const pAtoms: TArray<TArray<Integer>>; const pSigs: TArray<TArray<string>>);
    function Placed(const pNames: TArray<string>): string;
    procedure PlaceCode;
  public
    constructor Create(const pInput: TDmSplitInput; pThreshold: Double);
    destructor Destroy; override;
    function Run: TDmSplitPlan;
  end;

constructor TDmSplitter.Create(const pInput: TDmSplitInput; pThreshold: Double);
begin
  inherited Create;
  FIn:= pInput;
  FThreshold:= pThreshold;
  FPos:= TDictionary<string, Integer>.Create;
  FPlan:= Default(TDmSplitPlan);
  FPlan.Module:= pInput.Module;
  FPlan.ModuleClass:= pInput.ModuleClass;
  FPlan.UnitPath:= pInput.UnitPath;
  FPlan.Threshold:= pThreshold;
end;

destructor TDmSplitter.Destroy;
begin
  FPos.Free;
  inherited;
end;

function TDmSplitter.IndexOf(const pName: string): Integer;
begin
  if not FPos.TryGetValue(UpperCase(pName), Result) then Result:= -1;
end;

function TDmSplitter.Find(pI: Integer): Integer;
begin
  Result:= pI;
  while FUnion[Result] <> Result do
    Result:= FUnion[Result];
end;

procedure TDmSplitter.Refuse(const pCode, pSubject: string; pLine: Integer; const pDetail: string);
begin
  var R: TDmSplitRefusal;
  R.Code:= pCode;
  R.Subject:= pSubject;
  R.Line:= pLine;
  R.Detail:= pDetail;
  FPlan.Refusals:= FPlan.Refusals + [R];
end;

{ Anchors, then the core: connections and transactions, update objects not named by exactly one atom. }
procedure TDmSplitter.MarkCore;
begin
  var N: Integer:= Length(FComps);
  SetLength(FAnchor, N);
  SetLength(FCore, N);
  for var I: Integer:= 0 to N - 1 do
  begin
    var A: Integer:= I;  // dl:ok index-possibly-out-of-range@1b23 -- REVIEWED 2026-12-21 D04: A comes from IndexOf (FPos holds only indexes of FComps) and is tested >= 0 in the loop condition
    var Steps: Integer:= 0;
    while (FComps[A].Kind = dskField) and (IndexOf(FComps[A].Parent) >= 0) and (Steps < N) do
    begin
      A:= IndexOf(FComps[A].Parent);
      Inc(Steps);
    end;
    FAnchor[I]:= A;
    FCore[I]:= FComps[I].Kind in [dskConnection, dskTransaction];
  end;
  for var U: Integer:= 0 to N - 1 do
  begin
    if FComps[U].Kind <> dskUpdate then Continue;
    var Users: TArray<Integer>:= nil;
    for var J: Integer:= 0 to N - 1 do
      for var L: string in FComps[J].Links do
        if (IndexOf(L) = U) and (FAnchor[J] <> U) and not FCore[FAnchor[J]] and not HasInt(Users, FAnchor[J]) then
          Users:= Users + [FAnchor[J]];
    FCore[U]:= Length(Users) <> 1;
  end;
end;

{ The callers of every routine that names component pI. }
function TDmSplitter.CallersOf(pI: Integer): TArray<string>;
begin
  Result:= nil;
  for var R: TDmSplitRoutine in FIn.Routines do
    for var T: string in R.Touches do
      if IndexOf(T) = pI then Result:= Result + R.Callers;
end;

{ Union of the internal links between non-core anchors; atoms in key order (FComps is sorted, so an atom's first
  member is its smallest name); an atom no other unit uses joins the core. }
procedure TDmSplitter.BuildAtoms(out pAtoms: TArray<TArray<Integer>>; out pSigs: TArray<TArray<string>>);
begin
  var N: Integer:= Length(FComps);
  SetLength(FUnion, N);
  for var I: Integer:= 0 to N - 1 do
    FUnion[I]:= I;
  for var J: Integer:= 0 to High(FAnchor) do  // dl:ok index-possibly-out-of-range@d2fa -- REVIEWED 2026-12-21 D04: parallel arrays sized Length(FComps) by SetLength in the same routine (FAnchor, FCore, FUnion, FPartOf); every index comes from FPos or a loop over one of them
  begin
    if FCore[FAnchor[J]] then Continue;
    for var L: string in FComps[J].Links do
    begin
      var K: Integer:= IndexOf(L);
      if (K < 0) or FCore[FAnchor[K]] then Continue;
      var RootA: Integer:= Find(FAnchor[J]);
      var RootB: Integer:= Find(FAnchor[K]);
      if RootA <> RootB then FUnion[Max(RootA, RootB)]:= Min(RootA, RootB);
    end;
  end;
  SetLength(FPartOf, N);
  var Slot: TDictionary<Integer, Integer>:= TDictionary<Integer, Integer>.Create;
  try
    pAtoms:= nil;
    pSigs:= nil;
    for var I: Integer:= 0 to High(FAnchor) do  // dl:ok index-possibly-out-of-range@c61b -- REVIEWED 2026-12-21 D04: parallel arrays sized Length(FComps) by SetLength in the same routine (FAnchor, FCore, FUnion, FPartOf); every index comes from FPos or a loop over one of them
    begin
      FPartOf[I]:= CORE_PART;
      if FCore[FAnchor[I]] then Continue;
      var Root: Integer:= Find(FAnchor[I]);
      var S: Integer;
      if not Slot.TryGetValue(Root, S) then
      begin
        S:= Length(pAtoms);  // dl:ok index-possibly-out-of-range@1bdf -- REVIEWED 2026-12-21 D04: S is a slot index handed out as Length(pAtoms) just before pAtoms and pSigs grow by one
        Slot.Add(Root, S);
        pAtoms:= pAtoms + [nil];
        pSigs:= pSigs + [nil];
      end;
      pAtoms[S]:= pAtoms[S] + [I];
      pSigs[S]:= pSigs[S] + FComps[I].Consumers + CallersOf(I);
    end;
  finally
    Slot.Free;
  end;
  var KeptAtoms: TArray<TArray<Integer>>:= nil;
  var KeptSigs: TArray<TArray<string>>:= nil;
  for var S: Integer:= 0 to High(pSigs) do  // dl:ok index-possibly-out-of-range@ae70 -- REVIEWED 2026-12-21 D04: pAtoms and pSigs grow together (one element each per slot)
  begin
    var Sig: TArray<string>:= UpperSet(pSigs[S]);
    if Length(Sig) = 0 then Continue; { nobody outside the module uses it: core }
    KeptAtoms:= KeptAtoms + [pAtoms[S]];
    KeptSigs:= KeptSigs + [Sig];
  end;
  pAtoms:= KeptAtoms;
  pSigs:= KeptSigs;
end;

{ Agglomerative clustering on Jaccard of the united signatures; the merged cluster keeps the smaller index (= the
  smaller key), so the cluster order stays the key order. }
procedure TDmSplitter.Cluster(const pAtoms: TArray<TArray<Integer>>; const pSigs: TArray<TArray<string>>);
begin
  var K: Integer:= Length(pAtoms);
  var Members: TArray<TArray<Integer>>:= Copy(pAtoms);
  var Sigs: TArray<TArray<string>>:= Copy(pSigs);
  var Alive: TArray<Boolean>;
  SetLength(Alive, K);
  var Sim: TArray<TArray<Double>>;
  SetLength(Sim, K, K);
  for var I: Integer:= 0 to K - 1 do
  begin
    Alive[I]:= True;
    for var J: Integer:= I + 1 to K - 1 do
      Sim[I][J]:= DmSplitJaccard(Sigs[I], Sigs[J]);
  end;
  while True do
  begin
    var Best: Double:= -1;
    var BI: Integer:= -1;
    var BJ: Integer:= -1;
    for var I: Integer:= 0 to K - 1 do
      if Alive[I] then
        for var J: Integer:= I + 1 to K - 1 do
          if Alive[J] and (Sim[I][J] >= FThreshold - JACCARD_EPSILON) and (Sim[I][J] > Best + JACCARD_EPSILON) then
          begin
            Best:= Sim[I][J];
            BI:= I;
            BJ:= J;
          end;
    if BI < 0 then Break;
    Members[BI]:= Members[BI] + Members[BJ];
    Sigs[BI]:= UpperSet(Sigs[BI] + Sigs[BJ]);
    Alive[BJ]:= False;
    for var X: Integer:= 0 to K - 1 do
      if Alive[X] and (X <> BI) then
        if X < BI then Sim[X][BI]:= DmSplitJaccard(Sigs[X], Sigs[BI])
        else Sim[BI][X]:= DmSplitJaccard(Sigs[BI], Sigs[X]);
  end;
  for var I: Integer:= 0 to K - 1 do
  begin
    if not Alive[I] then Continue;
    var P: TDmSplitPart:= Default(TDmSplitPart);
    P.Index:= Length(FPlan.Parts) + 1;
    P.Name:= FIn.Module + PART_SUFFIX + IntToStr(P.Index);
    for var M: Integer in Members[I] do
    begin
      P.Components:= P.Components + [FComps[M].Name];
      FPartOf[M]:= P.Index;
    end;
    P.Components:= SortedUnique(P.Components);
    P.Consumers:= Sigs[I];
    FPlan.Parts:= FPlan.Parts + [P];
  end;
  for var I: Integer:= 0 to High(FPartOf) do  // dl:ok index-possibly-out-of-range@5c75 -- REVIEWED 2026-12-21 D04: parallel arrays sized Length(FComps) by SetLength in the same routine (FAnchor, FCore, FUnion, FPartOf); every index comes from FPos or a loop over one of them
    if FPartOf[I] = CORE_PART then FPlan.Core:= FPlan.Core + [FComps[I].Name];
  FPlan.Core:= SortedUnique(FPlan.Core);
end;

{ "qryA (part 1), qryB (core)" for the known names, sorted. }
function TDmSplitter.Placed(const pNames: TArray<string>): string;
begin
  var Items: TArray<string>:= nil;
  for var Name: string in SortedUnique(pNames) do
  begin
    var I: Integer:= IndexOf(Name);
    if I >= 0 then Items:= Items + [FComps[I].Name + ' (' + PartText(FPartOf[I]) + ')'];
  end;
  Result:= string.Join(LIST_SEP, Items);
end;

{ Handlers go with the component they serve; routines with the one part they name; both may name the core. }
procedure TDmSplitter.PlaceCode;
begin
  var Served: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create; { upper handler -> components }
  var Spelling: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var Home: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var C: TDmSplitComponent in FComps do
      for var H: string in C.Handlers do
      begin
        var Key: string:= UpperCase(H);
        var List: TArray<string>;
        if not Served.TryGetValue(Key, List) then
        begin
          List:= nil;
          Spelling.Add(Key, H);
        end;
        Served.AddOrSetValue(Key, List + [C.Name]);
      end;
    var Keys: TArray<string>:= SortedUnique(Served.Keys.ToArray);
    for var Key: string in Keys do
    begin
      var Parts: TArray<Integer>:= nil;
      for var Name: string in Served[Key] do
      begin
        var At: Integer:= IndexOf(Name);
        if (At >= 0) and (At < Length(FPartOf)) and not HasInt(Parts, FPartOf[At]) then Parts:= Parts + [FPartOf[At]];
      end;
      if Length(Parts) > 1 then
      begin
        Home.Add(Key, NO_HOME);
        Refuse(DMSPLIT_REFUSE_SHARED_HANDLER, Spelling[Key], 0, 'serves ' + Placed(Served[Key]));
        Continue;
      end;
      Home.Add(Key, Parts[0]);
      if Parts[0] = CORE_PART then FPlan.CoreCode:= FPlan.CoreCode + [Spelling[Key]]
      else FPlan.Parts[Parts[0] - 1].Handlers:= FPlan.Parts[Parts[0] - 1].Handlers + [Spelling[Key]];
    end;
    var Routines: TArray<TDmSplitRoutine>:= Copy(FIn.Routines);
    TArray.Sort<TDmSplitRoutine>(Routines, TComparer<TDmSplitRoutine>.Construct(
      function(const pLeft, pRight: TDmSplitRoutine): Integer
      begin
        Result:= CompareText(pLeft.Name, pRight.Name);
        if Result = 0 then Result:= pLeft.Line - pRight.Line;
      end));
    for var R: TDmSplitRoutine in Routines do
    begin
      var Touched: TArray<Integer>:= nil;
      var Names: TArray<string>:= nil;
      for var T: string in R.Touches do
      begin
        var I: Integer:= IndexOf(T);
        if (I < 0) or (FPartOf[I] = CORE_PART) then Continue;
        Names:= Names + [T];
        if not HasInt(Touched, FPartOf[I]) then Touched:= Touched + [FPartOf[I]];
      end;
      var IsHandler: Boolean:= Home.ContainsKey(UpperCase(R.Name));
      var Own: Integer;
      if IsHandler then Own:= Home[UpperCase(R.Name)]
      else if Length(Touched) = 0 then Own:= CORE_PART
      else Own:= Touched[0];
      if Own = NO_HOME then Continue; { refused as shared-handler already }
      var Foreign: Boolean:= False;
      for var P: Integer in Touched do
        if P <> Own then Foreign:= True;
      if Foreign then
      begin
        Refuse(DMSPLIT_REFUSE_CROSS_PART_CODE, R.Name, R.Line, (if IsHandler then 'handler of ' + PartText(Own) +
          ' names ' else 'names ') + Placed(Names));
        Continue;
      end;
      if IsHandler then Continue; { placed with its component above }
      if Own = CORE_PART then FPlan.CoreCode:= FPlan.CoreCode + [R.Name]
      else FPlan.Parts[Own - 1].Routines:= FPlan.Parts[Own - 1].Routines + [R.Name];
    end;
    FPlan.CoreCode:= SortedUnique(FPlan.CoreCode);
    for var I: Integer:= 0 to High(FPlan.Parts) do
    begin
      FPlan.Parts[I].Handlers:= SortedUnique(FPlan.Parts[I].Handlers);
      FPlan.Parts[I].Routines:= SortedUnique(FPlan.Parts[I].Routines);
    end;
  finally
    Home.Free;
    Spelling.Free;
    Served.Free;
  end;
end;

function TDmSplitter.Run: TDmSplitPlan;
begin
  if not FIn.IsDataModule then
  begin
    Refuse(DMSPLIT_REFUSE_NOT_DATAMODULE, FIn.Module, 0, 'the .dfm root class ' + FIn.ModuleClass +
      ' does not descend from TDataModule');
    Exit(FPlan);
  end;
  if FIn.IsInherited then
  begin
    Refuse(DMSPLIT_REFUSE_INHERITED, FIn.Module, 0, 'the .dfm root is inherited from another form; slice 1 splits base ' +
      'modules only');
    Exit(FPlan);
  end;
  if Length(FIn.Descendants) > 0 then
  begin
    Refuse(DMSPLIT_REFUSE_DESCENDANTS, FIn.Module, 0, FIn.ModuleClass + ' has descendant class(es) ' +
      string.Join(', ', FIn.Descendants) + '; their consumers are not seen by the plan, so a split could break them');
    Exit(FPlan);
  end;
  FComps:= Copy(FIn.Components);
  TArray.Sort<TDmSplitComponent>(FComps, TComparer<TDmSplitComponent>.Construct(
    function(const pLeft, pRight: TDmSplitComponent): Integer
    begin
      Result:= CompareText(pLeft.Name, pRight.Name);
    end));
  for var I: Integer:= 0 to High(FComps) do
    FPos.AddOrSetValue(UpperCase(FComps[I].Name), I);
  MarkCore;
  var Atoms: TArray<TArray<Integer>>;
  var Sigs: TArray<TArray<string>>;
  BuildAtoms(Atoms, Sigs);
  Cluster(Atoms, Sigs);
  if Length(FPlan.Parts) < 2 then
  begin
    Refuse(DMSPLIT_REFUSE_SINGLE_PART, FIn.Module, 0, Format('%d atom(s) used outside the module form %d part(s) at ' +
      'threshold %s', [Length(Atoms), Length(FPlan.Parts), ThresholdText(FThreshold)]));
    Exit(FPlan);
  end;
  PlaceCode;
  TArray.Sort<TDmSplitRefusal>(FPlan.Refusals, TComparer<TDmSplitRefusal>.Construct(
    function(const pLeft, pRight: TDmSplitRefusal): Integer
    begin
      Result:= CompareText(pLeft.Code, pRight.Code);
      if Result = 0 then Result:= CompareText(pLeft.Subject, pRight.Subject);
      if Result = 0 then Result:= pLeft.Line - pRight.Line;
    end));
  Result:= FPlan;
end;

function DmSplitPlan(const pInput: TDmSplitInput; pThreshold: Double): TDmSplitPlan;
begin
  var Splitter: TDmSplitter:= TDmSplitter.Create(pInput, pThreshold);
  try
    Result:= Splitter.Run;
  finally
    Splitter.Free;
  end;
end;

{ ---- the adapter ---- }

function KindOf(pRole: TDmRole): TDmSplitKind;
begin
  case pRole of
    dmrField: Result:= dskField;
    dmrConnection: Result:= dskConnection;
    dmrTransaction: Result:= dskTransaction;
    dmrUpdate: Result:= dskUpdate;
  else
    Result:= dskData;
  end;
end;

function StemOf(const pPath: string): string;
begin
  Result:= UpperCase(TPath.GetFileNameWithoutExtension(pPath));
end;

{ True when the .dfm root is written `inherited` or `inline` (dfm_objects.obj_kind of depth 0). }
function RootIsInherited(pIndex: TChartsIndex; pFileId: Integer): Boolean;
begin
  Result:= False;
  var Rows: TObjectList<TIndexRow>:= pIndex.Query('SELECT obj_kind AS k FROM dfm_objects WHERE file_id = ' +
    IntToStr(pFileId) + ' AND depth = 0');
  try
    for var R: TIndexRow in Rows do
      if SameText(R.S('k'), ROOT_INHERITED) or SameText(R.S('k'), ROOT_INLINE) then Result:= True;
  finally
    Rows.Free;
  end;
end;

{ The classes whose type_ancestors row names the module's class (bare or unit-qualified), sorted, each once. }
function DescendantsOf(pIndex: TChartsIndex; const pClass: string): TArray<string>;
begin
  Result:= nil;
  var Rows: TObjectList<TIndexRow>:= pIndex.Query('SELECT DISTINCT s.name AS n FROM type_ancestors ta JOIN symbols s ON s.id = ta.symbol_id ' +
    'WHERE ta.ancestor_name = ' + QuotedStr(pClass) + ' COLLATE NOCASE OR ta.ancestor_name LIKE ' + QuotedStr('%.' + pClass) +
    ' ORDER BY s.name');
  try
    for var R: TIndexRow in Rows do AddUnique(Result, R.S('n'));
  finally
    Rows.Free;
  end;
end;

{ The routines of the module's unit whose body references a component: refs grouped by enclosing routine; the line is
  the implementation's (the declaration's for a routine with no separate body). A ref that resolves to a field of
  another class (FrmOther.qryB beside the module's own qryB) is not a reference to the component. }
function RoutinesOf(pIndex: TChartsIndex; pUnitFileId: Integer; const pModuleClass: string;
  const pComps: TArray<TDmSplitComponent>): TArray<TDmSplitRoutine>;
begin
  Result:= nil;
  if (pUnitFileId <= 0) or (Length(pComps) = 0) then Exit;
  var Names: TArray<string>:= nil;
  var Spelled: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    for var C: TDmSplitComponent in pComps do
    begin
      Names:= Names + [UpperCase(C.Name)];
      Spelled.AddOrSetValue(UpperCase(C.Name), C.Name);
    end;
    var Rows: TObjectList<TIndexRow>:= pIndex.Query('SELECT s.id AS id, s.name AS n, ' +
      'COALESCE(NULLIF(s.impl_start_line, 0), s.start_line) AS ln, ' +
      'UPPER(r.name_text) AS t FROM refs r JOIN symbols s ON s.id = r.enclosing_symbol_id WHERE r.file_id = ' +
      IntToStr(pUnitFileId) + ' AND UPPER(r.name_text) IN (' + TChartsIndex.SqlInList(Names) + ') ' +
      'AND NOT EXISTS (SELECT 1 FROM symbols t JOIN symbols c ON c.id = t.parent_id WHERE t.id = r.symbol_id AND ' +
      't.kind = ''field'' AND UPPER(c.name) <> ''' + TChartsIndex.SqlText(UpperCase(pModuleClass)) + ''') ' +
      'GROUP BY s.id, UPPER(r.name_text) ORDER BY ln, s.id, UPPER(r.name_text)');
    try
      var LastId: Integer:= -1;
      for var R: TIndexRow in Rows do
      begin
        if R.I('id') <> LastId then
        begin
          var Routine: TDmSplitRoutine:= Default(TDmSplitRoutine);
          Routine.Name:= R.S('n');
          Routine.Line:= R.I('ln');
          Result:= Result + [Routine];
          LastId:= R.I('id');
        end;
        AddUnique(Result[High(Result)].Touches, Spelled[R.S('t')]);
      end;
    finally
      Rows.Free;
    end;
  finally
    Spelled.Free;
  end;
end;

{ The other units that call each routine through the module: refs of the routine's name whose receiver is the root
  name (dmMain.Find, or Unit.dmMain.Find), the module's own unit left out. }
procedure LoadCallers(pIndex: TChartsIndex; const pRoot, pOwnStem: string; var pRoutines: TArray<TDmSplitRoutine>);
begin
  if Length(pRoutines) = 0 then Exit;
  var Names: TArray<string>:= nil;
  for var R: TDmSplitRoutine in pRoutines do
    Names:= Names + [UpperCase(R.Name)];
  var Root: string:= UpperCase(pRoot);
  var Rows: TObjectList<TIndexRow>:= pIndex.Query('SELECT DISTINCT UPPER(r.name_text) AS n, f.path AS p FROM refs r ' +
    'JOIN files f ON f.id = r.file_id WHERE UPPER(r.name_text) IN (' + TChartsIndex.SqlInList(Names) + ') AND ' +
    '(UPPER(r.receiver_text) = ''' + TChartsIndex.SqlText(Root) + ''' OR UPPER(r.receiver_text) LIKE ''%.' +
    TChartsIndex.SqlText(Root) + ''') ORDER BY f.path');
  try
    for var Row: TIndexRow in Rows do
    begin
      var Stem: string:= StemOf(Row.S('p'));
      if Stem = pOwnStem then Continue;
      for var I: Integer:= 0 to High(pRoutines) do
        if SameText(pRoutines[I].Name, Row.S('n')) then AddUnique(pRoutines[I].Callers, Stem);
    end;
  finally
    Rows.Free;
  end;
end;

function DmSplitInputOf(pIndex: TChartsIndex; pReport: TDataModuleReport): TDmSplitInput;
begin
  Result:= Default(TDmSplitInput);
  Result.Module:= pReport.Dfm.RootName;
  Result.ModuleClass:= pReport.Dfm.RootClass;
  Result.UnitPath:= pReport.UnitPath;
  Result.IsDataModule:= pReport.Kind = dmkDataModule;
  if pReport.Kind = dmkCode then Exit;
  Result.IsInherited:= RootIsInherited(pIndex, pReport.Dfm.FileId);
  Result.Descendants:= DescendantsOf(pIndex, pReport.Dfm.RootClass);
  var Own: string:= StemOf(pReport.Dfm.Path);
  var Source: TArray<TDmComponent>:= pReport.Components;
  SetLength(Result.Components, Length(Source));
  for var I: Integer:= 0 to High(Source) do
  begin
    var C: TDmSplitComponent:= Default(TDmSplitComponent);
    C.Name:= Source[I].Obj.Name;
    C.ClsName:= Source[I].Obj.ClsName;
    C.Kind:= KindOf(Source[I].Role);
    if C.Kind = dskField then C.Parent:= Source[I].Obj.ParentName;
    for var Path: string in Source[I].CodeFiles do
      if StemOf(Path) <> Own then AddUnique(C.Consumers, StemOf(Path));
    for var B: TDfmBinding in Source[I].InboundBindings do
      if StemOf(B.FilePath) <> Own then AddUnique(C.Consumers, StemOf(B.FilePath));
    for var E: TDmEvent in Source[I].Events do
      AddUnique(C.Handlers, E.Handler);
    Result.Components[I]:= C;
  end;
  { a local binding of component T owned by component O: O names T (DataSet = qryCust) }
  for var T: Integer:= 0 to High(Source) do
    for var B: TDfmBinding in Source[T].LocalBindings do
      for var O: Integer:= 0 to High(Result.Components) do
        if (O <> T) and SameText(Result.Components[O].Name, B.ObjectName) then
          AddUnique(Result.Components[O].Links, Source[T].Obj.Name);
  Result.Routines:= RoutinesOf(pIndex, pReport.UnitFileId, pReport.Dfm.RootClass, Result.Components);
  LoadCallers(pIndex, pReport.Dfm.RootName, Own, Result.Routines);
end;

end.
