unit DLT.T4fs12.ProptreeCacheEquivalence;

/// <summary>Twin of run_proptree_cache_equivalence.ps1 (DTEST4F slice 12, 1.68/1.69, under the parity gate): proptree and convert-scaffold expand a property tree through the per-class member cache; private and strict private members are pruned, ruling R11 (a private redeclaration shadows the ancestor's published property), and the node set is otherwise the old walk's, in the old order, with every key identical. Arm a is the self-contained fixture CacheFix (golden of the 14396852 engine, the five variants, the fixture's own shape a5..a12); the real arms b..e read the platform library.</summary>
/// <remarks>Twin of run_proptree_cache_equivalence.ps1, check for check (a0, a1 x5, a2 x2, a5..a12 always = 17 labels; a3 / a4 per variant only with an old engine, b / c / d / e only with a library). The runner's switches are environment variables here: DLT_PT_OLDEXE (-OldExe), DLT_PT_OLDDUMP (-OldDumpDir); -LibDb is the one scratch copy of the platform library per process (TT3s5bLib.Path, never the real DB), the arms SKIP when it is absent. Without an old engine / dump the old-vs-new arms do not run, exactly as in the runner. Every engine call is a spawned process on a scratch DB. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_proptree_cache_equivalence.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12ProptreeCacheEquivalenceTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CacheEqCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s5b.Common,
  DLT.T4f.Common,
  DLT.T4fs12.ProptreeCommon;

type
  /// <summary>One proptree run: exit code, stdout and CPU seconds of the child. CPU, not wall clock: the budgets of arms b and c guard the cost of the walk, and a busy machine made the wall clock read 26 s for a 20 s budget (1.69 roll 8).</summary>
  TPtRun = record
    Code: Integer;
    Out: string;
    Sec: Double;
  end;

const
  IdA0 = 'a0 the fixture index was built';
  IdA5 = 'a5 TShared expands on all three public paths (A.Hue, Mirror.Hue, B.Shared.Hue)';
  IdA6 = 'a6 the private property Hidden and its whole public subtree are gone';
  IdA7 = 'a7 private and strict private fields are gone; protected and public fields stay';
  IdA8 = 'a8 the self-reference stops at the cycle guard (C.Next is a leaf, no C.Next.*)';
  IdA9 = 'a9 R11: the private redeclaration of Color shadows the ancestor published Color (no Color node; Size kept)';
  IdA10 = 'a10 --refs-as-leaves: Ref is a reference leaf (kind=class, is_class_typed=false, no Ref.*)';
  IdA11 = 'a11 R11: ResolvePath on the shadowed Color is UNREACHABLE, naming TRoot''s private Color (warning, exit 0)';
  IdA12 = 'a12 R11 positive control: on TBase (no redeclaration) Color resolves';
  IdBt3 = 'b depth 3 runs in < 20 s';
  IdBset = 'b node set equals the old depth-4 dump cut to depth 3, minus private';
  IdBord = 'b node ORDER equals the old walk''s (DFS emission from the cache)';
  IdCt4 = 'c depth 4 runs in < 40 s';
  IdCset = 'c node set equals the old depth-4 dump cut to depth 4, minus private';
  IdCord = 'c node ORDER equals the old walk''s (DFS emission from the cache)';
  IdCtrunc = 'c truncated equals the old depth-4 dump';
  IdDpub = 'd --min-visibility public (depth 2) equals the old engine''s, minus private';
  IdDpubd = 'd --min-visibility published (depth 2) equals the old engine''s, minus private';
  IdE = 'e convert-scaffold text equals the old engine''s minus lines naming a private member';

  Variants: array[0..4] of string = ('default', 'refs', 'depth1', 'depth2r', 'self');

  CacheFix = '''
    unit CacheFix;

    interface

    uses
      Classes;

    type
      // Recurs on three public paths: A, Mirror and B.Shared (and on the pruned Hidden.Shared).
      TShared = class(TPersistent)
      private
        FHue: Integer;
      published
        property Hue: Integer read FHue write FHue default 7;
      end;

      // Self-referencing: Next stops at the per-path cycle guard.
      TSelfRef = class(TPersistent)
      private
        FNext: TSelfRef;
        FVal: Integer;
      published
        property Next: TSelfRef read FNext write FNext;
        property Val: Integer read FVal write FVal;
      end;

      // Reached ONLY through a private property: its public subtree must vanish.
      TSecret = class(TPersistent)
      private
        FShared: TShared;
        FDeep: Integer;
      public
        property Shared: TShared read FShared write FShared;
      published
        property Deep: Integer read FDeep write FDeep;
      end;

      TMid = class(TPersistent)
      private
        FShared: TShared;
        FLoop: TSelfRef;
      published
        property Shared: TShared read FShared write FShared;
        property Loop: TSelfRef read FLoop write FLoop;
      end;

      // A referenced component: a leaf under --refs-as-leaves, expanded otherwise.
      TRef = class(TComponent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

      TBase = class(TComponent)
      private
        FColor: Integer;
        FSize: Integer;
      published
        property Color: Integer read FColor write FColor;
        property Size: Integer read FSize write FSize;
      end;

      TRoot = class(TBase)
      private
        FA: TShared;
        FB: TMid;
        FC: TSelfRef;
        FSecret: TSecret;
        FRef: TRef;
        FMirror: TShared;
        // A private class-typed property with a public subtree.
        property Hidden: TSecret read FSecret write FSecret;
        // Ruling R11: a PRIVATE redeclaration of the ancestor's published Color SHADOWS it -- neither appears.
        property Color;
      strict private
        FStrict: Integer;
      protected
        FProt: Integer;
      public
        PubField: Integer;
      published
        property A: TShared read FA write FA;
        property B: TMid read FB write FB;
        property C: TSelfRef read FC write FC;
        property Ref: TRef read FRef write FRef;
        property Mirror: TShared read FMirror write FMirror;
      end;

      TDst = class(TPersistent)
      private
        FTitle: Integer;
      published
        property Title: Integer read FTitle write FTitle;
      end;

    implementation

    end.
    ''';

  // The 14396852 engine's proptree --json on CacheFix.TRoot, minus private (captured 2026-09-30; NodeLine format).
  GoldenDefault = '''
    A|TShared|CacheFix.TRoot|class|True|published|True|property|False|
    A.Hue|Integer|CacheFix.TShared|scalar|False|published|True|property|True|7
    B|TMid|CacheFix.TRoot|class|True|published|True|property|False|
    B.Shared|TShared|CacheFix.TMid|class|True|published|True|property|False|
    B.Shared.Hue|Integer|CacheFix.TShared|scalar|False|published|True|property|True|7
    B.Loop|TSelfRef|CacheFix.TMid|class|True|published|True|property|False|
    B.Loop.Next|TSelfRef|CacheFix.TSelfRef|class|True|published|True|property|False|
    B.Loop.Val|Integer|CacheFix.TSelfRef|scalar|False|published|True|property|False|
    C|TSelfRef|CacheFix.TRoot|class|True|published|True|property|False|
    C.Next|TSelfRef|CacheFix.TSelfRef|class|True|published|True|property|False|
    C.Val|Integer|CacheFix.TSelfRef|scalar|False|published|True|property|False|
    Ref|TRef|CacheFix.TRoot|class|True|published|True|property|False|
    Ref.Caption|string|CacheFix.TRef|scalar|False|published|True|property|False|
    Mirror|TShared|CacheFix.TRoot|class|True|published|True|property|False|
    Mirror.Hue|Integer|CacheFix.TShared|scalar|False|published|True|property|True|7
    Size|Integer|CacheFix.TBase|scalar|False|published|True|property|False|
    FProt|Integer|CacheFix.TRoot|scalar|False|protected|True|field|False|
    PubField|Integer|CacheFix.TRoot|scalar|False|public|True|field|False|
    ''';

  GoldenRefs = '''
    A|TShared|CacheFix.TRoot|class|True|published|True|property|False|
    A.Hue|Integer|CacheFix.TShared|scalar|False|published|True|property|True|7
    B|TMid|CacheFix.TRoot|class|True|published|True|property|False|
    B.Shared|TShared|CacheFix.TMid|class|True|published|True|property|False|
    B.Shared.Hue|Integer|CacheFix.TShared|scalar|False|published|True|property|True|7
    B.Loop|TSelfRef|CacheFix.TMid|class|True|published|True|property|False|
    B.Loop.Next|TSelfRef|CacheFix.TSelfRef|class|True|published|True|property|False|
    B.Loop.Val|Integer|CacheFix.TSelfRef|scalar|False|published|True|property|False|
    C|TSelfRef|CacheFix.TRoot|class|True|published|True|property|False|
    C.Next|TSelfRef|CacheFix.TSelfRef|class|True|published|True|property|False|
    C.Val|Integer|CacheFix.TSelfRef|scalar|False|published|True|property|False|
    Ref|TRef|CacheFix.TRoot|class|False|published|True|property|False|
    Mirror|TShared|CacheFix.TRoot|class|True|published|True|property|False|
    Mirror.Hue|Integer|CacheFix.TShared|scalar|False|published|True|property|True|7
    Size|Integer|CacheFix.TBase|scalar|False|published|True|property|False|
    FProt|Integer|CacheFix.TRoot|scalar|False|protected|True|field|False|
    PubField|Integer|CacheFix.TRoot|scalar|False|public|True|field|False|
    ''';

  QTQuery = 'Bde.DBTables.TQuery';
  QTfdQuery = 'FireDAC.Comp.Client.TFDQuery';

/// <summary>The old-engine switch (-OldExe): the file named by DLT_PT_OLDEXE, or '' when unset or missing.</summary>
function OldExe: string;
begin
  Result:= GetEnvironmentVariable('DLT_PT_OLDEXE');
  if (Result <> '') and not TFile.Exists(Result) then
    Result:= '';
end;

/// <summary>The old-dump switch (-OldDumpDir): the folder named by DLT_PT_OLDDUMP, or '' when unset or missing.</summary>
function OldDump: string;
begin
  Result:= GetEnvironmentVariable('DLT_PT_OLDDUMP');
  if (Result <> '') and not TDirectory.Exists(Result) then
    Result:= '';
end;

/// <summary>The arguments of a variant (the runners' $variants table), after the verb.</summary>
function VariantArgs(const pName: string): TArray<string>;
begin
  if pName = 'default' then  // dl:ok string-if-chain@7363 -- REVIEWED 2026-12-09 DTEST4F: five fixed variant names of the runner table, one branch each; a lookup structure would hide the 1:1 mapping
    Result:= ['--qname', 'CacheFix.TRoot', '--json']
  else if pName = 'refs' then
    Result:= ['--qname', 'CacheFix.TRoot', '--refs-as-leaves', '--json']
  else if pName = 'depth1' then
    Result:= ['--qname', 'CacheFix.TRoot', '--depth', '1', '--json']
  else if pName = 'depth2r' then
    Result:= ['--qname', 'CacheFix.TRoot', '--depth', '2', '--refs-as-leaves', '--json']
  else
    Result:= ['--qname', 'CacheFix.TSelfRef', '--json'];
end;

/// <summary>The runners' RunPt: proptree with --no-write-back --db appended, stdout only, CPU-timed.</summary>
function RunPt(const pExe, pDb: string; const pArgs: TArray<string>): TPtRun;
begin
  var Args: TArray<string>:= ['proptree'];
  Args:= Args + pArgs + ['--no-write-back', '--db', TT4fDb.Guard(pDb)];
  var R: TDLProcResult:= TDLProcess.Run(pExe, Args, '');
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Sec:= R.CpuMs / 1000;  // dl:ok magic-literal@2246 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
end;

/// <summary>The runners' NodeLine: one node as a line carrying every key.</summary>
function NodeLine(pNode: TJSONObject): string;
begin
  Result:= string.Join('|', [PtVal(pNode, 'path'), PtVal(pNode, 'type'), PtVal(pNode, 'declared_in'), PtVal(pNode, 'kind'), PtVal(pNode, 'is_class_typed'),
    PtVal(pNode, 'visibility'), PtVal(pNode, 'is_writable'), PtVal(pNode, 'member_kind'), PtVal(pNode, 'has_default'), PtVal(pNode, 'default_value')]);
end;

/// <summary>The runners' SetLine: the node-set key of the real arms.</summary>
function SetLine(pNode: TJSONObject): string;
begin
  Result:= string.Join('|', [PtVal(pNode, 'path'), PtVal(pNode, 'type'), PtVal(pNode, 'kind'), PtVal(pNode, 'visibility'), PtVal(pNode, 'member_kind'),
    PtVal(pNode, 'has_default'), PtVal(pNode, 'default_value')]);
end;

/// <summary>The runners' Segs: the number of dotted segments of a path.</summary>
function Segs(const pPath: string): Integer;
begin
  Result:= Length(pPath.Split(['.']));
end;

/// <summary>The runners' PrunePrivate: a private node, and every node under a private node, goes.</summary>
function PrunePrivate(const pNodes: TArray<TJSONObject>): TArray<TJSONObject>;
begin
  Result:= nil;
  var Gone: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  try
    for var N: TJSONObject in pNodes do
    begin
      var P: string:= PtVal(N, 'path');
      var Under: Boolean:= False;
      var K: Integer:= P.IndexOf('.');
      while K >= 0 do
      begin
        if Gone.ContainsKey(P.Substring(0, K)) then
        begin
          Under:= True;
          Break;
        end;
        K:= P.IndexOf('.', K + 1);
      end;
      if Under or SameText(PtVal(N, 'visibility'), 'private') then
        Gone.AddOrSetValue(P, True)
      else
        Result:= Result + [N];
    end;
  finally
    Gone.Free;
  end;
end;

/// <summary>The runners' TextOf: the CLI's own proptree text rendered from a node list.</summary>
function TextOf(const pRoot: string; const pNodes: TArray<TJSONObject>; pTrunc: Boolean): TArray<string>;
begin
  Result:= [Format('%s  (%d properties%s)', [pRoot, Length(pNodes), IfThen(pTrunc, ', truncated', '')])];
  for var N: TJSONObject in pNodes do
  begin
    var P: string:= PtVal(N, 'path');
    var D: Integer:= Segs(P) - 1;
    Result:= Result + [StringOfChar(' ', D * 2) + P.Substring(P.LastIndexOf('.') + 1) + ': ' + PtVal(N, 'type') + ' [' + PtVal(N, 'kind') + ']'];
  end;
end;

/// <summary>The runners' FirstDiff: '' when equal (case-sensitive), else the first differing index with both lines.</summary>
function FirstDiff(const pA, pB: TArray<string>): string;
begin
  Result:= '';
  for var K: Integer:= 0 to Max(Length(pA), Length(pB)) - 1 do
  begin
    var VA: string:= (if K < Length(pA) then pA[K] else '<null>');
    var VB: string:= (if K < Length(pB) then pB[K] else '<null>');
    if (K >= Length(pA)) or (K >= Length(pB)) or (VA <> VB) then
      Exit('at #' + IntToStr(K) + #10'        want: ' + VA + #10'        got : ' + VB);
  end;
end;

/// <summary>Maps the nodes of a list through NodeLine.</summary>
function NodeLines(const pNodes: TArray<TJSONObject>): TArray<string>;
begin
  Result:= nil;
  for var N: TJSONObject in pNodes do
    Result:= Result + [NodeLine(N)];
end;

/// <summary>Maps the nodes of a list through SetLine.</summary>
function SetLines(const pNodes: TArray<TJSONObject>): TArray<string>;
begin
  Result:= nil;
  for var N: TJSONObject in pNodes do
    Result:= Result + [SetLine(N)];
end;

/// <summary>The lines of a text, split on CR?LF; empty lines dropped when pDrop.</summary>
function LinesOfText(const pText: string; pDrop: Boolean): TArray<string>;  // dl:ok boolean-flag-parameter@6971 -- REVIEWED 2026-12-09 DTEST4F: a two-way switch of one private helper transcribed from the runner (rules copy / drop of the runner); two routines would duplicate the copy
begin
  Result:= nil;
  for var L: string in TRegEx.Split(pText, '\r?\n') do
    if not (pDrop and (L = '')) then
      Result:= Result + [L];
end;

/// <summary>The elements of pA that are not in pB, distinct (Linq Except).</summary>
function ExceptOf(const pA, pB: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var InB: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var S: string in pB do
      InB.AddOrSetValue(S, True);
    for var S: string in pA do
      if not InB.ContainsKey(S) and not Seen.ContainsKey(S) then
      begin
        Seen.Add(S, True);
        Result:= Result + [S];
      end;
  finally
    Seen.Free;
    InB.Free;
  end;
end;

/// <summary>The runners' Json: slice and parse; owned by pKeep.</summary>
function JsonOf(const pText: string; pKeep: TObjectList<TJSONValue>): TJSONObject;
begin
  Result:= PtSlice(pText);
  if Result <> nil then
    pKeep.Add(Result);
end;

/// <summary>Reads a kept old dump file; nil when absent. Owned by pKeep.</summary>
function ReadDump(const pPath: string; pKeep: TObjectList<TJSONValue>): TJSONObject;
begin
  Result:= nil;
  if TFile.Exists(pPath) then
  begin
    var V: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pPath));
    if V is TJSONObject then
    begin
      pKeep.Add(V);
      Exit(TJSONObject(V));
    end;
    V.Free;
  end;
end;

/// <summary>Arm a: the fixture arms a0..a12.</summary>
procedure ArmFixture(pRec: TC4Rec; pFx: TC4Fx; pKeep: TObjectList<TJSONValue>; out pDb: string);  // dl:ok cyclomatic-complexity@d8ba -- REVIEWED 2026-12-09 DTEST4F: one script transcribed check for check from the runner; the checks share the scratch state
begin
  pFx.Put('fx\CacheFix.pas', CacheFix);
  pDb:= TT4fDb.Guard(pFx.P('fx.sqlite'));
  var Idx: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', pFx.P('fx'), '--db', pDb], '');
  pRec.Add(IdA0, (Idx.ExitCode = 0) and TFile.Exists(pDb), 'exit=' + IntToStr(Idx.ExitCode) + '; ' + Idx.Both);
  var OldDb: string:= '';
  var Old: string:= OldExe;
  if Old <> '' then
  begin
    OldDb:= TT4fDb.Guard(pFx.P('fx-old.sqlite'));
    TDLProcess.Run(Old, ['index', pFx.P('fx'), '--db', OldDb], '');
  end;
  for var V: string in Variants do
  begin
    var N: TPtRun:= RunPt(TDLPaths.EngineExe, pDb, VariantArgs(V));
    var NJ: TJSONObject:= JsonOf(N.Out, pKeep);
    var NewLines: TArray<string>:= NodeLines(PtNodes(NJ));
    var HasPrivate: Boolean:= False;
    for var Node: TJSONObject in PtNodes(NJ) do
      if SameText(PtVal(Node, 'visibility'), 'private') then
        HasPrivate:= True;
    pRec.Add('a1[' + V + '] new proptree exits 0 and has no private node', (N.Code = 0) and (NJ <> nil) and not HasPrivate, N.Out);
    if (V = 'default') or (V = 'refs') then
    begin
      var Golden: TArray<string>:= LinesOfText(IfThen(V = 'default', GoldenDefault, GoldenRefs), True);
      var D: string:= FirstDiff(Golden, NewLines);
      pRec.Add('a2[' + V + '] equals the golden (old engine minus private)', (D = '') and PtBoolIs(NJ, 'truncated', False), D + ' truncated=' + PtVal(NJ, 'truncated'));
    end;
    if Old <> '' then
    begin
      var O: TPtRun:= RunPt(Old, OldDb, VariantArgs(V));
      var OJ: TJSONObject:= JsonOf(O.Out, pKeep);
      var Want: TArray<string>:= NodeLines(PrunePrivate(PtNodes(OJ)));
      var D: string:= FirstDiff(Want, NewLines);
      pRec.Add('a3[' + V + '] equals the LIVE old engine minus private', (OJ <> nil) and (D = '') and (PtVal(NJ, 'truncated') = PtVal(OJ, 'truncated')),
        D + ' new.truncated=' + PtVal(NJ, 'truncated') + ' old.truncated=' + PtVal(OJ, 'truncated'));
      var TextArgs: TArray<string>:= nil;
      for var A: string in VariantArgs(V) do
        if A <> '--json' then
          TextArgs:= TextArgs + [A];
      var NT: TArray<string>:= LinesOfText(RunPt(TDLPaths.EngineExe, pDb, TextArgs).Out, True);
      var WT: TArray<string>:= TextOf(PtVal(OJ, 'root_type'), PrunePrivate(PtNodes(OJ)), PtVal(OJ, 'truncated') = 'True');
      D:= FirstDiff(WT, NT);
      pRec.Add('a4[' + V + '] text mode equals the old engine''s minus private, line for line', D = '', D);
    end;
  end;
  // The fixture's own shape, spelled out (independent of any golden).
  var R: TPtRun:= RunPt(TDLPaths.EngineExe, pDb, ['--qname', 'CacheFix.TRoot', '--json']);
  var PJ: TJSONObject:= JsonOf(R.Out, pKeep);
  var Paths: TArray<string>:= PtPaths(PJ);
  pRec.Add(IdA5, PtHas(Paths, 'A.Hue') and PtHas(Paths, 'Mirror.Hue') and PtHas(Paths, 'B.Shared.Hue'), string.Join(',', Paths));
  var HiddenGone: Boolean:= True;
  for var P: string in Paths do
    if SameText(P, 'Hidden') or P.StartsWith('Hidden.', True) then
      HiddenGone:= False;
  pRec.Add(IdA6, HiddenGone, string.Join(',', Paths));
  pRec.Add(IdA7, not PtHas(Paths, 'FA') and not PtHas(Paths, 'FStrict') and PtHas(Paths, 'FProt') and PtHas(Paths, 'PubField'), string.Join(',', Paths));
  var NextKids: Boolean:= False;
  for var P: string in Paths do
    if P.StartsWith('C.Next.', True) then
      NextKids:= True;
  pRec.Add(IdA8, PtHas(Paths, 'C.Next') and PtHas(Paths, 'C.Val') and not NextKids, string.Join(',', Paths));
  pRec.Add(IdA9, not PtHas(Paths, 'Color') and PtHas(Paths, 'Size'), string.Join(',', Paths));
  R:= RunPt(TDLPaths.EngineExe, pDb, ['--qname', 'CacheFix.TRoot', '--refs-as-leaves', '--json']);
  PJ:= JsonOf(R.Out, pKeep);
  var RefCount: Integer:= 0;
  var RefNode: TJSONObject:= nil;
  var RefKids: Integer:= 0;
  for var Node: TJSONObject in PtNodes(PJ) do
  begin
    if SameText(PtVal(Node, 'path'), 'Ref') then
    begin
      Inc(RefCount);
      if RefNode = nil then
        RefNode:= Node;
    end;
    if PtVal(Node, 'path').StartsWith('Ref.', True) then
      Inc(RefKids);
  end;
  pRec.Add(IdA10, (RefCount = 1) and (PtVal(RefNode, 'kind') = 'class') and PtBoolIs(RefNode, 'is_class_typed', False) and (RefKids = 0), R.Out);
  pFx.Put('r11.rules', '#link Title <- Color'#10);
  var V1: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['convert-validate', '--rules', pFx.P('r11.rules'), '--from', 'CacheFix.TRoot', '--to', 'CacheFix.TDst', '--db', pDb], '');
  // T2h (owner ruling 2026-09-30, R12): the path EXISTS but is private -- an unreachable WARNING naming the descendant's private redeclaration, exit 0.
  pRec.Add(IdA11, (V1.ExitCode = 0) and C4Rx(V1.Both, '(?m)^line 1: warning: Color: Color is private in CacheFix\.TRoot; never applied unless a descendant class changes its visibility\r?$') and not C4Rx(V1.Both, 'not found'), V1.Both);
  var V2: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['convert-validate', '--rules', pFx.P('r11.rules'), '--from', 'CacheFix.TBase', '--to', 'CacheFix.TDst', '--db', pDb], '');
  pRec.Add(IdA12, (V2.ExitCode = 0) and C4Rx(V2.Both, '(?m)^OK'), V2.Both);
end;

/// <summary>Arms b..e: the real arms on the scratch library copy.</summary>
procedure ArmReal(pRec: TC4Rec; pKeep: TObjectList<TJSONValue>; const pLib: string);
begin
  var Old4: TJSONObject:= nil;
  var Dump: string:= OldDump;
  if Dump <> '' then
    Old4:= ReadDump(TPath.Combine(Dump, QTfdQuery + '.d4.json'), pKeep);
  for var Depth: Integer:= 3 to 4 do  // dl:ok magic-literal@deb3 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
  begin
    var R: TPtRun:= RunPt(TDLPaths.EngineExe, pLib, ['--qname', QTfdQuery, '--depth', IntToStr(Depth), '--refs-as-leaves', '--json']);
    var NJ: TJSONObject:= JsonOf(R.Out, pKeep);
    var NewSet: TArray<string>:= SetLines(PtNodes(NJ));
    var Limit: Integer:= (if Depth = 3 then 20 else 40);  // dl:ok large-magic-number@20b9, magic-literal@20b9 -- REVIEWED 2026-12-09 DTEST4F: the runner own line number of its check, transcribed 1:1 for parity; REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    var Arm: string:= (if Depth = 3 then 'b' else 'c');  // dl:ok magic-literal@5f09 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    pRec.Add(Arm + ' depth ' + IntToStr(Depth) + ' runs in < ' + IntToStr(Limit) + ' s', (R.Code = 0) and (R.Sec < Limit), 'exit=' + IntToStr(R.Code) + ' ms=' + IntToStr(Round(R.Sec * 1000)));  // dl:ok magic-literal@cc31 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    if Old4 <> nil then
    begin
      var Src: TArray<TJSONObject>:= nil;
      for var N: TJSONObject in PtNodes(Old4) do
        if Segs(PtVal(N, 'path')) <= Depth + 1 then
          Src:= Src + [N];
      var Want: TArray<string>:= SetLines(PrunePrivate(Src));
      var Missing: TArray<string>:= ExceptOf(Want, NewSet);
      var Extra: TArray<string>:= ExceptOf(NewSet, Want);
      pRec.Add(Arm + ' node set equals the old depth-4 dump cut to depth ' + IntToStr(Depth) + ', minus private', (Length(Missing) = 0) and (Length(Extra) = 0) and (Length(Want) = Length(NewSet)),
        Format('missing=%d extra=%d', [Length(Missing), Length(Extra)]));
      var D: string:= FirstDiff(Want, NewSet);
      pRec.Add(Arm + ' node ORDER equals the old walk''s (DFS emission from the cache)', D = '', D);
      if Depth = 4 then  // dl:ok magic-literal@653d -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
        pRec.Add(IdCtrunc, PtVal(NJ, 'truncated') = PtVal(Old4, 'truncated'), 'new=' + PtVal(NJ, 'truncated') + ' old=' + PtVal(Old4, 'truncated'));
    end;
  end;
  var Old2: TJSONObject:= nil;
  if Dump <> '' then
    Old2:= ReadDump(TPath.Combine(Dump, QTfdQuery + '.d2.json'), pKeep);
  if Old2 <> nil then
    for var Mv: string in ['public', 'published'] do
    begin
      var R: TPtRun:= RunPt(TDLPaths.EngineExe, pLib, ['--qname', QTfdQuery, '--depth', '2', '--refs-as-leaves', '--min-visibility', Mv, '--json']);
      var NewL: TArray<string>:= NodeLines(PtNodes(JsonOf(R.Out, pKeep)));
      var Want: TArray<string>:= nil;
      for var N: TJSONObject in PrunePrivate(PtNodes(Old2)) do
      begin
        var Vis: string:= PtVal(N, 'visibility');
        if SameText(Vis, 'published') or ((Mv = 'public') and SameText(Vis, 'public')) then
          Want:= Want + [NodeLine(N)];
      end;
      var D: string:= FirstDiff(Want, NewL);
      pRec.Add(IfThen(Mv = 'public', IdDpub, IdDpubd), (R.Code = 0) and (D = ''), D);
    end;
  var Old: string:= OldExe;
  if Old <> '' then
  begin
    var Sa: TArray<string>:= ['convert-scaffold', '--from', QTQuery, '--to', QTfdQuery, '--depth', '2', '--db', TT4fDb.Guard(pLib)];
    var OldT: TArray<string>:= LinesOfText(TDLProcess.Run(Old, Sa, '').StdOut, False);
    var NewT: TArray<string>:= LinesOfText(TDLProcess.Run(TDLPaths.EngineExe, Sa, '').StdOut, False);
    // The private members of either side, by leaf path, from the old engine's own trees.
    var Priv: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var Q: string in [QTQuery, QTfdQuery] do
      begin
        var PJ: TJSONObject:= JsonOf(TDLProcess.Run(Old, ['proptree', '--qname', Q, '--depth', '2', '--no-write-back', '--json', '--db', TT4fDb.Guard(pLib)], '').StdOut, pKeep);
        var Gone: TArray<string>:= PtPaths(PJ);
        var Kept: TArray<string>:= nil;
        for var N: TJSONObject in PrunePrivate(PtNodes(PJ)) do
          Kept:= Kept + [PtVal(N, 'path')];
        for var P: string in ExceptOf(Gone, Kept) do
          Priv.AddOrSetValue(P, True);
      end;
      var NamesPrivate: TFunc<string, Boolean>:=
        function(pLine: string): Boolean
        begin
          Result:= False;
          for var M: TMatch in TRegEx.Matches(pLine, '[A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)*') do
            if Priv.ContainsKey(M.Value) then
              Exit(True);
        end;
      var WantT: TArray<string>:= nil;
      var NewT2: TArray<string>:= nil;
      for var L: string in OldT do
        if not NamesPrivate(L) then
          WantT:= WantT + [L];
      for var L: string in NewT do
        if not NamesPrivate(L) then
          NewT2:= NewT2 + [L];
      var D: string:= FirstDiff(WantT, NewT2);
      pRec.Add(IdE, (D = '') and (Length(NewT) = Length(NewT2)), D);
    finally
      Priv.Free;
    end;
  end;
end;

/// <summary>The ids this twin runs, from the same conditions as the run (old engine, old dump, library).</summary>
function AllIds: TArray<string>;
begin
  Result:= [IdA0];
  for var V: string in Variants do
  begin
    Result:= Result + ['a1[' + V + '] new proptree exits 0 and has no private node'];
    if (V = 'default') or (V = 'refs') then
      Result:= Result + ['a2[' + V + '] equals the golden (old engine minus private)'];
    if OldExe <> '' then
      Result:= Result + ['a3[' + V + '] equals the LIVE old engine minus private', 'a4[' + V + '] text mode equals the old engine''s minus private, line for line'];
  end;
  Result:= Result + [IdA5, IdA6, IdA7, IdA8, IdA9, IdA10, IdA11, IdA12];
  if TT3s5bLib.Available then
  begin
    Result:= Result + [IdBt3];
    if OldDump <> '' then
      Result:= Result + [IdBset, IdBord];
    Result:= Result + [IdCt4];
    if OldDump <> '' then
      Result:= Result + [IdCset, IdCord, IdCtrunc, IdDpub, IdDpubd];
    if OldExe <> '' then
      Result:= Result + [IdE];
  end;
end;

procedure TDLT4fs12ProptreeCacheEquivalenceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  var Fx: TC4Fx:= TC4Fx.Create('t4fs12-cacheeq');
  try
    var Db: string;
    ArmFixture(FRec, Fx, Keep, Db);
    if TT3s5bLib.Available then
      ArmReal(FRec, Keep, TT3s5bLib.Path);
  finally
    Fx.Free;
    Keep.Free;
  end;
end;

procedure TDLT4fs12ProptreeCacheEquivalenceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12ProptreeCacheEquivalenceTest.T1CacheEqCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CacheEqCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs12ProptreeCacheEquivalenceTest);

end.
