unit DLT.T3s7.DocP3PreserveTags;

/// <summary>Twin of run_doc_p3_preserve_tags.ps1 (Auto-Document phase 3, task 3b and its review rounds): hand-written tags (exception, example, since, deprecated, seealso, and the inline see) survive `document --qname ... --apply` through MergeComment's repair path, are a fixed point from cycle 2 on, and `document --strip --apply` restores the pristine bytes. PART 1 --qname applies, idempotency and the strip round trip; PART 2 hand-written vs git-derived `--seealso --since` must not conflate or grow; PART 3 nesting in summary / deprecated / exception / example, the gapped deprecated message, the bare see, prose that mentions tags, the empty example slot; PART 4 a malformed-but-tag-shaped comment is never deleted across three cycles; PART 5 nested since / summary / param / returns / remarks (register N2, fixed by T3h) with the strip round trip.</summary>
/// <remarks>228 runner checks -> 228 tests, 1:1 (ids = the runner's Check names; the runner's two helpers Test-ThreeCycleNesting (5 checks per call, 10 calls) and Test-NeverDeletedAcrossCycles (8 per call, 7 calls) build their ids from the case label, and so does the twin: the same id functions feed the checks and the registry). Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go; stdout only where the runner discarded stderr): the checks depend on a fresh process per index / document run. PART 2 makes a git repository in its scratch folder (TTwinKit.Tool; the read-only object files are unlocked before the folder is dropped). The fixture tests\autodoc\fixtures\docp3\preserve_tags.pas is copied into scratch folders under the run root (the runner used C:\TEMP). The state flows through the parts exactly as in the runner (PART 3-5 continue on PART 1's scratch file after its strip round trip). Category t3s7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_doc_p3_preserve_tags.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s7')]
  TDLT3s7DocP3PreserveTagsTest = class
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
    procedure T1PreserveTagsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common;

type
  /// <summary>One row of the runner's Test-ThreeCycleNesting calls.</summary>
  TNestCase = record
    Name: string;
    Decl: string;
    Expected: string;
    Caption: string;
  end;

  /// <summary>One row of the runner's Test-NeverDeletedAcrossCycles calls.</summary>
  TNeverCase = record
    Name: string;
    Decl: string;
    Survives1: string;
    Canon: string;
    Caption: string;
  end;

const
  /// <summary>Largest 7-bit ASCII code.</summary>
  MAX_ASCII = 127;
  NEST_PART3: array[0..2] of TNestCase = (
    (Name: 'NestedInDeprecated'; Decl: '^procedure NestedInDeprecated;'; Expected: '<deprecated>Use <see cref="Other.RelatedThing"/> instead of this old thing.</deprecated>';
      Caption: 'CRITICAL 1 (round 2): <see> nested inside <deprecated>'),
    (Name: 'NestedSinceInException'; Decl: '^procedure NestedSinceInException;'; Expected: '<exception cref="EOuter">Added in <since>2.0</since> and still raised today.</exception>';
      Caption: 'CRITICAL 1 (round 2): <since> nested inside <exception>'),
    (Name: 'NestedExceptionInExample'; Decl: '^procedure NestedExceptionInExample;'; Expected: '<example>Sample usage. <exception cref="EInExample">boom</exception> can happen.</example>';
      Caption: 'CRITICAL 1 (round 2): <exception> nested inside <example>'));
  NEST_PART5A: array[0..2] of TNestCase = (
    (Name: 'SinceWithNestedException'; Decl: '^procedure SinceWithNestedException;'; Expected: '<since>1.0 <exception cref="EInSince">x</exception></since>';
      Caption: 'NEW IMPORTANT (round 3): <exception> nested inside <since>'),
    (Name: 'SinceWithNestedExample'; Decl: '^procedure SinceWithNestedExample;'; Expected: '<since>2.0 <example>see the sample below</example> onwards</since>';
      Caption: 'NEW IMPORTANT (round 3): <example> nested inside <since>'),
    (Name: 'SinceWithNestedDeprecated'; Decl: '^procedure SinceWithNestedDeprecated;'; Expected: '<since><deprecated>2.0-beta</deprecated></since>';
      Caption: 'NEW IMPORTANT (round 3): <deprecated> nested inside <since> (previously deleted the WHOLE comment)'));
  NEST_EXC_SUMMARY: TNestCase = (Name: 'ExceptionWithNestedSummary'; Decl: '^procedure ExceptionWithNestedSummary;';
    Expected: '<exception cref="E1">exc text <summary>nested summary</summary> tail</exception>'; Caption: 'STRUCTURAL 1 (round 3): <summary> nested inside <exception>');
  NEST_EX_PARAM: TNestCase = (Name: 'ExampleWithNestedParam'; Decl: '^procedure ExampleWithNestedParam\(AV: Integer\);';
    Expected: '<example>Ex <param name="AV">nested param desc</param> body.</example>'; Caption: 'STRUCTURAL 1 (round 3): <param> nested inside <example>');
  NEST_DEP_RET: TNestCase = (Name: 'DeprecatedWithNestedReturns'; Decl: '^function DeprecatedWithNestedReturns: Integer;';
    Expected: '<deprecated>dep <returns>nested returns text</returns> tail</deprecated>'; Caption: 'STRUCTURAL 1 (round 3) / N2 (T3h): <returns> nested inside <deprecated>');
  NEST_EX_REM: TNestCase = (Name: 'ExampleWithNestedRemarks'; Decl: '^procedure ExampleWithNestedRemarks;';
    Expected: '<example>ex <remarks>nested remarks</remarks> tail</example>'; Caption: 'STRUCTURAL 1 (round 3) / N2 (T3h): <remarks> nested inside <example>');
  NEVER_CASES: array[0..6] of TNeverCase = (
    (Name: 'SpaceBeforeCloseDeprecated'; Decl: '^procedure SpaceBeforeCloseDeprecated;'; Survives1: '<summary><deprecated >Space before the closing angle bracket.</deprecated></summary>';
      Canon: '<summary><deprecated >Space before the closing angle bracket.</deprecated></summary>'; Caption: 'NEW IMPORTANT: space before deprecated''s closing >'),
    (Name: 'UnclosedDeprecated'; Decl: '^procedure UnclosedDeprecated;'; Survives1: '<summary><deprecated>No closing tag at all, just trailing words</summary>';
      Canon: '<summary><deprecated>No closing tag at all, just trailing words</summary>'; Caption: 'NEW IMPORTANT: unclosed <deprecated>'),
    (Name: 'AllCapsDeprecatedTag'; Decl: '^procedure AllCapsDeprecatedTag;'; Survives1: '<deprecated>Recognized case-insensitively.</deprecated>';
      Canon: '<deprecated>Recognized case-insensitively.</deprecated>'; Caption: 'NEW IMPORTANT: <DEPRECATED> all-caps (case-insensitive sniff)'),
    (Name: 'ExceptionNoCrefAttr'; Decl: '^procedure ExceptionNoCrefAttr;'; Survives1: '<summary><exception>Missing the required cref attribute.</exception></summary>';
      Canon: '<summary><exception>Missing the required cref attribute.</exception></summary>'; Caption: 'NEW IMPORTANT: <exception> with no cref attribute'),
    (Name: 'SeeAlsoNoCrefWithSummary'; Decl: '^procedure SeeAlsoNoCrefWithSummary;'; Survives1: '<summary>Has a real, well-formed summary.</summary>';
      Canon: '<summary>Has a real, well-formed summary.</summary>'; Caption: 'NEW IMPORTANT: <seealso> with no cref, alongside a real <summary>'),
    (Name: 'UnclosedExampleTag'; Decl: '^procedure UnclosedExampleTag;'; Survives1: '<summary><example>Unclosed example body, no closing tag</summary>';
      Canon: '<summary><example>Unclosed example body, no closing tag</summary>'; Caption: 'NEW IMPORTANT: unclosed <example>'),
    (Name: 'TabSeparatedSeeAlso'; Decl: '^procedure TabSeparatedSeeAlso;'; Survives1: 'cref="Other.RelatedThing"'; Canon: '<seealso cref="Other.RelatedThing"/>';
      Caption: 'NEW IMPORTANT: TAB before <seealso>''s cref (case-insensitive/whitespace-tolerant sniff)'));

/// <summary>The five check ids of one Test-ThreeCycleNesting call.</summary>
function NestIds(const pLabel: string): TArray<string>;
begin
  Result:= [pLabel + ' apply #1 exits 0', pLabel + ': full nested content survives verbatim, unmangled (cycle 1)', pLabel + ': byte-identical after a 2nd apply cycle',
    pLabel + ': byte-identical after a 3rd apply cycle (unbounded growth needed 3+ cycles to surface for some nesting shapes)',
    pLabel + ': full nested content STILL survives verbatim, unmangled, after 3 cycles'];
end;

/// <summary>The eight check ids of one Test-NeverDeletedAcrossCycles call.</summary>
function NeverIds(const pLabel: string): TArray<string>;
begin
  Result:= [pLabel + ' apply #1 exits 0', pLabel + ': decl + doc-comment found (cycle 1, not fully deleted)', pLabel + ': expected content survives (cycle 1)',
    pLabel + ' apply #2 exits 0', pLabel + ': decl + doc-comment found (cycle 2 -- the additive-then-merge mechanism the defect itself relied on)',
    pLabel + ': final/canonical content present (cycle 2)', pLabel + ': byte-identical after a 3rd apply cycle (stable fixed point)',
    pLabel + ': final/canonical content STILL present after 3 cycles'];
end;

type
  /// <summary>The state of one run: recorder, scratch files and the engine calls of the runner's Apply-One / Get-DocBlockAbove.</summary>
  TPt = record
    Rec: TC4Rec;
    Fx: TC4Fx;
    Scratch: string;
    Scratch2: string;
    Target: string;
    Db: string;
    LastExit: Integer;
    /// <summary>`index` of the scratch folder; sets LastExit.</summary>
    procedure Reindex(const pDir, pDb: string);
    /// <summary>The runner's Apply-One: reindex, then `document --qname ... --apply --json`; the stdout lines joined with LF; sets LastExit to the document exit.</summary>
    function ApplyOne(const pQName: string): string;
    /// <summary>The runner's Get-DocBlockAbove over a file: the /// run above the first line matching the pattern (one blank line tolerated), para tags removed; empty when the declaration is absent.</summary>
    function BlockIn(const pPath, pDeclPattern: string): string;
    /// <summary>BlockIn over the PART 1 target.</summary>
    function Block(const pDeclPattern: string): string;
    /// <summary>The runner's Test-ThreeCycleNesting.</summary>
    procedure ThreeCycle(const pCase: TNestCase);
    /// <summary>The runner's Test-NeverDeletedAcrossCycles.</summary>
    procedure NeverDeleted(const pCase: TNeverCase);
    /// <summary>True when the file has no /// line with a character above 127.</summary>
    function DocLinesAscii(const pPath: string): Boolean;
  end;

/// <summary>PowerShell -match with an escaped literal (case-insensitive).</summary>
function Has(const pText, pLiteral: string): Boolean;
begin
  Result:= C4Rx(pText, TRegEx.Escape(pLiteral));
end;

/// <summary>Case-sensitive count of a literal.</summary>
function CountLit(const pText, pLiteral: string): Integer;
begin
  Result:= C4Occ(pText, pLiteral);
end;

/// <summary>Reads a file as bytes.</summary>
function Bytes(const pPath: string): TBytes;
begin
  Result:= TFile.ReadAllBytes(pPath);
end;

procedure TPt.Reindex(const pDir, pDb: string);
begin
  LastExit:= TT3.Go(Fx, ['index', pDir, '--db', pDb]).ExitCode;
end;

function TPt.ApplyOne(const pQName: string): string;
begin
  Reindex(Scratch, Db);
  var R: TDLProcResult:= TT3.Go(Fx, ['document', '--qname', pQName, '--db', Db, '--apply', '--json']);
  LastExit:= R.ExitCode;
  Result:= string.Join(#10, R.StdOut.Replace(#13#10, #10).TrimRight([#10]).Split([#10]));
end;

function TPt.BlockIn(const pPath, pDeclPattern: string): string;
begin
  Result:= '';
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath);
  var Idx: Integer:= -1;
  for var I: Integer:= 0 to High(Lines) do
    if C4Rx(Lines[I], pDeclPattern) then
    begin
      Idx:= I;
      Break;
    end;
  if Idx < 0 then
    Exit;
  var K: Integer:= Idx - 1;
  if (K >= 0) and (Trim(Lines[K]) = '') then
    Dec(K);
  while (K >= 0) and C4Rx(Lines[K], '^\s*///') do
  begin
    Result:= Lines[K] + (if Result = '' then '' else #10) + Result;
    Dec(K);
  end;
  Result:= TRegEx.Replace(Result, '</?para>', '', [roIgnoreCase]);
end;

function TPt.Block(const pDeclPattern: string): string;
begin
  Result:= BlockIn(Target, pDeclPattern);
end;

function TPt.DocLinesAscii(const pPath: string): Boolean;
begin
  Result:= True;
  for var L: string in TFile.ReadAllLines(pPath) do
    if TrimLeft(L).StartsWith('///') then
      for var Ch: Char in L do
        if Ord(Ch) > MAX_ASCII then
          Exit(False);
end;

procedure TPt.ThreeCycle(const pCase: TNestCase);
begin
  var Ids: TArray<string>:= NestIds(pCase.Caption);
  var Q: string:= 'preserve_tags.' + pCase.Name;
  var J1: string:= ApplyOne(Q);
  Rec.Add(Ids[0], LastExit = 0, J1);
  var B1: string:= Block(pCase.Decl);
  Rec.Add(Ids[1], Has(B1, pCase.Expected), B1);
  var After1: TBytes:= Bytes(Target);
  var J2: string:= ApplyOne(Q);
  var After2: TBytes:= Bytes(Target);
  Rec.Add(Ids[2], C4SameBytes(After1, After2), J2);
  var J3: string:= ApplyOne(Q);
  var After3: TBytes:= Bytes(Target);
  Rec.Add(Ids[3], C4SameBytes(After2, After3), J3);
  var B3: string:= Block(pCase.Decl);
  Rec.Add(Ids[4], Has(B3, pCase.Expected), B3);
end;

procedure TPt.NeverDeleted(const pCase: TNeverCase);
begin
  var Ids: TArray<string>:= NeverIds(pCase.Caption);
  var Q: string:= 'preserve_tags.' + pCase.Name;
  var J1: string:= ApplyOne(Q);
  Rec.Add(Ids[0], LastExit = 0, J1);
  var B1: string:= Block(pCase.Decl);
  Rec.Add(Ids[1], B1 <> '', B1);
  Rec.Add(Ids[2], Has(B1, pCase.Survives1), B1);
  Reindex(Scratch, Db);
  var J2: string:= ApplyOne(Q);
  Rec.Add(Ids[3], LastExit = 0, J2);
  var B2: string:= Block(pCase.Decl);
  Rec.Add(Ids[4], B2 <> '', B2);
  Rec.Add(Ids[5], Has(B2, pCase.Canon), B2);
  var After2: TBytes:= Bytes(Target);
  Reindex(Scratch, Db);
  var J3: string:= ApplyOne(Q);
  var After3: TBytes:= Bytes(Target);
  Rec.Add(Ids[6], C4SameBytes(After2, After3), J3);
  var B3: string:= Block(pCase.Decl);
  Rec.Add(Ids[7], Has(B3, pCase.Canon), B3);
end;

/// <summary>PART 1: --qname-scoped applies, idempotency, strip round-trip.</summary>
procedure RunPart1(var P: TPt; const pFixture: string);
begin
  // ===== PART 1: --qname-scoped applies, idempotency, strip round-trip =====
  P.Scratch:= P.Fx.P('s1');
  TDirectory.CreateDirectory(P.Scratch);
  P.Target:= TPath.Combine(P.Scratch, 'preserve_tags.pas');
  P.Db:= TPath.Combine(P.Scratch, 'preservetags.sqlite');
  TFile.Copy(pFixture, P.Target, True);
  var Before: TBytes:= Bytes(P.Target);
  P.Reindex(P.Scratch, P.Db);
  P.Rec.Add('index exits 0', P.LastExit = 0);
  // cycle 1
  var JAll: string:= P.ApplyOne('preserve_tags.AllTags');
  P.Rec.Add('AllTags apply #1 exits 0', P.LastExit = 0, JAll);
  P.Rec.Add('AllTags apply #1: action=extended (a real facts block was added)', C4Rx(JAll, '"action":"extended"'), JAll);
  var JExc: string:= P.ApplyOne('preserve_tags.ExceptionOnlyHasCaller');
  P.Rec.Add('ExceptionOnlyHasCaller apply #1 exits 0', P.LastExit = 0, JExc);
  P.Rec.Add('ExceptionOnlyHasCaller apply #1: action=extended (the UNGUARDED repair branch ran, not a guard-protected no-op)', C4Rx(JExc, '"action":"extended"'), JExc);
  var JNo: string:= P.ApplyOne('preserve_tags.NoExoticTags');
  P.Rec.Add('NoExoticTags apply #1 exits 0', P.LastExit = 0, JNo);
  P.Rec.Add('NoExoticTags apply #1: action=unchanged (nothing hand-written to change, nothing fabricated)', C4Rx(JNo, '"action":"unchanged"'), JNo);
  var JDep: string:= P.ApplyOne('preserve_tags.BareDeprecatedOnly');
  P.Rec.Add('BareDeprecatedOnly apply #1 exits 0', P.LastExit = 0, JDep);
  P.Rec.Add('BareDeprecatedOnly apply #1: action=extended (dispatch-sniff isolation case, genuinely merged)', C4Rx(JDep, '"action":"extended"'), JDep);
  // AllTags: all five tags + summary/param/returns survive, plus a real facts block
  var AllB: string:= P.Block('^function AllTags\(AValue: Integer\): Integer;');
  P.Rec.Add('AllTags decl + doc-comment found', AllB <> '');
  P.Rec.Add('AllTags: <summary> survives', Has(AllB, '<summary>Doubles AValue; hand-written summary must survive.</summary>'));
  P.Rec.Add('AllTags: <deprecated/> survives', Has(AllB, '<deprecated/>'));
  P.Rec.Add('AllTags: <param> survives', Has(AllB, '<param name="AValue">Hand-written param desc; must survive.</param>'));
  P.Rec.Add('AllTags: <returns> survives', Has(AllB, '<returns>The doubled value.</returns>'));
  P.Rec.Add('AllTags: <exception> survives', Has(AllB, '<exception cref="EFoo">Raised when AValue is negative.</exception>'));
  P.Rec.Add('AllTags: <example> survives', Has(AllB, '<example>AllTags(21) returns 42.</example>'));
  P.Rec.Add('AllTags: <seealso> survives', Has(AllB, '<seealso cref="Other.RelatedThing"/>'));
  P.Rec.Add('AllTags: <since> survives', Has(AllB, '<since>1.2</since>'));
  P.Rec.Add('AllTags: a real facts block was added (Called from: CallsAllTags)', C4Rx(AllB, '<!-- drag-lint:auto BEGIN -->') and C4Rx(AllB, 'Called from:.*CallsAllTags'));
  // ExceptionOnlyHasCaller
  var ExcB: string:= P.Block('^procedure ExceptionOnlyHasCaller;');
  P.Rec.Add('ExceptionOnlyHasCaller decl + doc-comment found', ExcB <> '');
  P.Rec.Add('ExceptionOnlyHasCaller: <exception> survives', Has(ExcB, '<exception cref="EBar">Raised on bad input.</exception>'));
  P.Rec.Add('ExceptionOnlyHasCaller: a real facts block was added (Called from: CallsExceptionOnly)', C4Rx(ExcB, '<!-- drag-lint:auto BEGIN -->') and C4Rx(ExcB, 'Called from:.*CallsExceptionOnly'));
  // NoExoticTags
  var NoB: string:= P.Block('^procedure NoExoticTags;');
  P.Rec.Add('NoExoticTags decl + doc-comment found', NoB <> '');
  P.Rec.Add('NoExoticTags: <summary> survives', Has(NoB, '<summary>Plain summary; no exotic tags here.</summary>'));
  P.Rec.Add('NoExoticTags: no <exception> fabricated', not C4Rx(NoB, '<exception'));
  P.Rec.Add('NoExoticTags: no <example> fabricated', not C4Rx(NoB, '<example>'));
  P.Rec.Add('NoExoticTags: no <since> fabricated', not C4Rx(NoB, '<since>'));
  P.Rec.Add('NoExoticTags: no <deprecated/> fabricated', not C4Rx(NoB, '<deprecated'));
  P.Rec.Add('NoExoticTags: no <seealso> fabricated', not C4Rx(NoB, '<seealso'));
  // BareDeprecatedOnly: dispatch-sniff isolation
  var BareB: string:= P.Block('^procedure BareDeprecatedOnly;');
  P.Rec.Add('BareDeprecatedOnly decl + doc-comment found', BareB <> '');
  P.Rec.Add('BareDeprecatedOnly: clean, standalone <deprecated/> survives', Has(BareB, '/// <deprecated/>'));
  P.Rec.Add('BareDeprecatedOnly: NOT nonsensically wrapped in a fabricated <summary> (dispatch sniff genuinely fixed)', not C4Rx(BareB, '<summary>'));
  P.Rec.Add('BareDeprecatedOnly: a real facts block was added (Called from: CallsBareDeprecatedOnly)', C4Rx(BareB, '<!-- drag-lint:auto BEGIN -->') and C4Rx(BareB, 'Called from:.*CallsBareDeprecatedOnly'));
  P.Rec.Add('every /// line is 7-bit ASCII (cycle 1)', P.DocLinesAscii(P.Target));
  var AfterApply1: TBytes:= Bytes(P.Target);
  // cycle 2: the load-bearing 2-cycle proof
  P.Reindex(P.Scratch, P.Db);
  P.Rec.Add('re-index exits 0', P.LastExit = 0);
  JAll:= P.ApplyOne('preserve_tags.AllTags');
  P.Rec.Add('AllTags apply #2: action=unchanged (stable fixed point)', C4Rx(JAll, '"action":"unchanged"'), JAll);
  JExc:= P.ApplyOne('preserve_tags.ExceptionOnlyHasCaller');
  P.Rec.Add('ExceptionOnlyHasCaller apply #2: action=unchanged (stable fixed point -- tags survive a SECOND cycle, not just the first)', C4Rx(JExc, '"action":"unchanged"'), JExc);
  JNo:= P.ApplyOne('preserve_tags.NoExoticTags');
  P.Rec.Add('NoExoticTags apply #2: action=unchanged', C4Rx(JNo, '"action":"unchanged"'), JNo);
  JDep:= P.ApplyOne('preserve_tags.BareDeprecatedOnly');
  P.Rec.Add('BareDeprecatedOnly apply #2: action=unchanged (stable fixed point)', C4Rx(JDep, '"action":"unchanged"'), JDep);
  P.Rec.Add('idempotent: whole file byte-identical after the 2nd apply cycle', C4SameBytes(AfterApply1, Bytes(P.Target)));
  AllB:= P.Block('^function AllTags\(AValue: Integer\): Integer;');
  P.Rec.Add('AllTags: all five tags still present after a SECOND apply cycle',
    Has(AllB, '<exception cref="EFoo">Raised when AValue is negative.</exception>') and Has(AllB, '<example>AllTags(21) returns 42.</example>') and
    Has(AllB, '<seealso cref="Other.RelatedThing"/>') and Has(AllB, '<since>1.2</since>') and Has(AllB, '<deprecated/>'));
  P.Rec.Add('ExceptionOnlyHasCaller: <exception> still present after a SECOND apply cycle', Has(P.Block('^procedure ExceptionOnlyHasCaller;'), '<exception cref="EBar">Raised on bad input.</exception>'));
  BareB:= P.Block('^procedure BareDeprecatedOnly;');
  P.Rec.Add('BareDeprecatedOnly: clean <deprecated/> still present, still unwrapped, after a SECOND apply cycle', Has(BareB, '/// <deprecated/>') and not C4Rx(BareB, '<summary>'));
  // strip round-trip
  P.Rec.Add('strip --apply exits 0', TT3.Go(P.Fx, ['document', '--unit', P.Target, '--db', P.Db, '--strip', '--apply']).ExitCode = 0);
  var AfterStrip: TBytes:= Bytes(P.Target);
  P.Rec.Add('ROUND-TRIP: whole file byte-identical to the pre-apply fixture', C4SameBytes(Before, AfterStrip));
  var FinalText: string:= TFile.ReadAllText(P.Target);
  var AllKept: Boolean:= True;
  for var Tag: string in ['/// <summary>Doubles AValue; hand-written summary must survive.</summary>', '/// <deprecated/>', '/// <param name="AValue">Hand-written param desc; must survive.</param>',
    '/// <returns>The doubled value.</returns>', '/// <exception cref="EFoo">Raised when AValue is negative.</exception>', '/// <example>AllTags(21) returns 42.</example>',
    '/// <seealso cref="Other.RelatedThing"/>', '/// <since>1.2</since>'] do
    AllKept:= AllKept and FinalText.Contains(Tag);
  P.Rec.Add('post-strip: AllTags'' hand-written tags all survive', AllKept);
  P.Rec.Add('post-strip: ExceptionOnlyHasCaller''s <exception> survives', FinalText.Contains('/// <exception cref="EBar">Raised on bad input.</exception>'));
  P.Rec.Add('post-strip: NoExoticTags'' <summary> survives', FinalText.Contains('/// <summary>Plain summary; no exotic tags here.</summary>'));
  BareB:= P.Block('^procedure BareDeprecatedOnly;');
  P.Rec.Add('post-strip: BareDeprecatedOnly''s clean, standalone <deprecated/> survives', Has(BareB, '/// <deprecated/>') and not C4Rx(BareB, '<summary>'));
  P.Rec.Add('post-strip: no drag-lint:auto marker survives anywhere', not C4Rx(FinalText, 'drag-lint:auto'));
  P.Rec.Add('second strip --apply exits 0', TT3.Go(P.Fx, ['document', '--unit', P.Target, '--db', P.Db, '--strip', '--apply']).ExitCode = 0);
  P.Rec.Add('second strip --apply is a no-op (byte-identical)', C4SameBytes(AfterStrip, Bytes(P.Target)));


end;

/// <summary>PART 2: hand-written vs auto-generated since / seealso (a git scratch folder).</summary>
procedure RunPart2(var P: TPt; const pFixture: string);
begin
  // ===== PART 2: Trap 1 -- hand-written vs auto-generated <since>/<seealso> must not conflate =====
  var Scratch2: string:= P.Fx.P('s2');
  P.Scratch2:= Scratch2;
  TDirectory.CreateDirectory(Scratch2);
  var Target2: string:= TPath.Combine(Scratch2, 'preserve_tags.pas');
  var Db2: string:= TPath.Combine(Scratch2, 'preservetags2.sqlite');
  TFile.Copy(pFixture, Target2, True);
  TTwinKit.Tool(Scratch2, 'git', ['init', '-q']);
  TTwinKit.Tool(Scratch2, 'git', ['add', 'preserve_tags.pas']);
  TTwinKit.Tool(Scratch2, 'git', ['-c', 'user.name=drag-lint test', '-c', 'user.email=test@drag-lint.local', '-c', 'commit.gpgsign=false', 'commit', '-q', '-m', 'fixture', '--date=2021-06-01T09:00:00']);
  P.Reindex(Scratch2, Db2);
  P.Rec.Add('scratch2: index exits 0', P.LastExit = 0);
  var DoAArgs: TArray<string>:= ['document', '--qname', 'preserve_tags.TSeeAlsoHost.DoA', '--db', Db2, '--seealso', '--since', '--base-dir', Scratch2, '--apply', '--json'];
  var R1: TDLProcResult:= TT3.Go(P.Fx, DoAArgs);
  P.Rec.Add('DoA apply #1 (--seealso --since) exits 0', R1.ExitCode = 0, R1.StdOut);
  var DoA1: string:= P.BlockIn(Target2, '^\s*procedure DoA;');
  P.Rec.Add('DoA decl + doc-comment found (cycle 1)', DoA1 <> '');
  P.Rec.Add('DoA: hand-written <since>1.0-hand</since> survives (cycle 1)', Has(DoA1, '<since>1.0-hand</since>'));
  P.Rec.Add('DoA: hand-written <seealso cref="Unrelated.HandWritten"/> survives (cycle 1)', Has(DoA1, '<seealso cref="Unrelated.HandWritten"/>'));
  P.Rec.Add('DoA: auto <since> (git-derived, DIFFERENT from the hand value) present inside the fence (cycle 1)', Has(DoA1, '<since>2021-06-01</since>'));
  P.Rec.Add('DoA: auto <seealso cref=...DoB"/> present inside the fence (cycle 1)', Has(DoA1, '<seealso cref="preserve_tags.TSeeAlsoHost.DoB"/>'));
  P.Rec.Add('DoA: auto <seealso cref=...DoC"/> present inside the fence (cycle 1)', Has(DoA1, '<seealso cref="preserve_tags.TSeeAlsoHost.DoC"/>'));
  P.Rec.Add('DoA: hand-written <since> appears exactly once (cycle 1)', CountLit(DoA1, '<since>1.0-hand</since>') = 1);
  P.Rec.Add('DoA: hand-written <seealso> appears exactly once (cycle 1)', CountLit(DoA1, '<seealso cref="Unrelated.HandWritten"/>') = 1);
  var AfterDoA1: TBytes:= Bytes(Target2);
  P.Reindex(Scratch2, Db2);
  P.Rec.Add('scratch2: re-index exits 0', P.LastExit = 0);
  var R2: TDLProcResult:= TT3.Go(P.Fx, DoAArgs);
  P.Rec.Add('DoA apply #2 (--seealso --since) exits 0', R2.ExitCode = 0, R2.StdOut);
  P.Rec.Add('TRAP 1: whole file byte-identical after a SECOND --seealso --since apply (no growth/duplication)', C4SameBytes(AfterDoA1, Bytes(Target2)));
  var DoA2: string:= P.BlockIn(Target2, '^\s*procedure DoA;');
  P.Rec.Add('TRAP 1: hand-written <since> still appears exactly once (cycle 2, did not double)', CountLit(DoA2, '<since>1.0-hand</since>') = 1);
  P.Rec.Add('TRAP 1: hand-written <seealso> still appears exactly once (cycle 2, did not double)', CountLit(DoA2, '<seealso cref="Unrelated.HandWritten"/>') = 1);
  P.Rec.Add('TRAP 1: auto <since> still appears exactly once (cycle 2, did not double)', CountLit(DoA2, '<since>2021-06-01</since>') = 1);
  P.Rec.Add('TRAP 1: auto <seealso cref=...DoB"/> still appears exactly once (cycle 2, did not double)', CountLit(DoA2, '<seealso cref="preserve_tags.TSeeAlsoHost.DoB"/>') = 1);


end;

/// <summary>PART 3: coordinator review round 1 findings (continues on PART 1's scratch file).</summary>
procedure RunPart3(var P: TPt);
begin
  // ===== PART 3: coordinator review round 1 findings (continues on scratch 1) =====
  P.Reindex(P.Scratch, P.Db);
  P.Rec.Add('PART 3: re-index exits 0', P.LastExit = 0);
  var JNest: string:= P.ApplyOne('preserve_tags.NestedTagsInSummary');
  P.Rec.Add('NestedTagsInSummary apply #1 exits 0', P.LastExit = 0, JNest);
  var NestB1: string:= P.Block('^procedure NestedTagsInSummary;');
  P.Rec.Add('NestedTagsInSummary decl + doc-comment found (cycle 1)', NestB1 <> '');
  P.Rec.Add('NestedTagsInSummary: <summary> line 1 (with its inline <see>) survives verbatim (cycle 1)', Has(NestB1, '<summary>Uses <see cref="Other.RelatedThing"/> for related lookups and'), NestB1);
  P.Rec.Add('NestedTagsInSummary: <summary> line 2 (with its inline <exception>) survives verbatim (cycle 1)', Has(NestB1, 'can raise <exception cref="ENested">a nested, inline description</exception>'), NestB1);
  P.Rec.Add('CRITICAL 1: the inline <see> cref is NOT promoted to a standalone <seealso> (cycle 1)', not C4Rx(NestB1, '<seealso cref="Other\.RelatedThing"'), NestB1);
  P.Rec.Add('CRITICAL 1: <exception cref="ENested"> appears exactly once -- inside the summary only, no standalone duplicate (cycle 1)', CountLit(NestB1, '<exception cref="ENested">') = 1);
  var AfterNest1: TBytes:= Bytes(P.Target);
  P.Reindex(P.Scratch, P.Db);
  JNest:= P.ApplyOne('preserve_tags.NestedTagsInSummary');
  P.Rec.Add('NestedTagsInSummary apply #2 exits 0', P.LastExit = 0, JNest);
  var AfterNest2: TBytes:= Bytes(P.Target);
  P.Rec.Add('CRITICAL 1: NestedTagsInSummary byte-identical after a 2nd apply cycle', C4SameBytes(AfterNest1, AfterNest2));
  P.Reindex(P.Scratch, P.Db);
  JNest:= P.ApplyOne('preserve_tags.NestedTagsInSummary');
  P.Rec.Add('NestedTagsInSummary apply #3 exits 0', P.LastExit = 0, JNest);
  P.Rec.Add('CRITICAL 1: NestedTagsInSummary byte-identical after a 3rd apply cycle (growth -- not disappearance -- was the failure mode here, so idempotency across 3 cycles IS the regression test)',
    C4SameBytes(AfterNest2, Bytes(P.Target)));
  var NestB3: string:= P.Block('^procedure NestedTagsInSummary;');
  P.Rec.Add('CRITICAL 1: <exception cref="ENested"> STILL appears exactly once after 3 cycles (did not grow to 2 or 3)', CountLit(NestB3, '<exception cref="ENested">') = 1);
  P.Rec.Add('CRITICAL 1: the inline <see> cref is STILL not promoted after 3 cycles', not C4Rx(NestB3, '<seealso cref="Other\.RelatedThing"'), NestB3);
  for var NC: TNestCase in NEST_PART3 do
    P.ThreeCycle(NC);
  // GappedDeprecatedMessage: Important 2 (message preserved) + gapped shape
  var JGap: string:= P.ApplyOne('preserve_tags.GappedDeprecatedMessage');
  P.Rec.Add('GappedDeprecatedMessage apply #1 exits 0', P.LastExit = 0, JGap);
  var GapB: string:= P.Block('^procedure GappedDeprecatedMessage;');
  P.Rec.Add('GappedDeprecatedMessage decl + gapped doc-comment found', GapB <> '');
  P.Rec.Add('IMPORTANT 2: <deprecated>message</deprecated> survives with its MESSAGE intact (not collapsed to a bare tag)', Has(GapB, '<deprecated>Use Rev instead; this will be removed in 2.0.</deprecated>'));
  var AfterGap1: TBytes:= Bytes(P.Target);
  P.Reindex(P.Scratch, P.Db);
  JGap:= P.ApplyOne('preserve_tags.GappedDeprecatedMessage');
  P.Rec.Add('GappedDeprecatedMessage apply #2: action=unchanged (stable fixed point)', C4Rx(JGap, '"action":"unchanged"'), JGap);
  P.Rec.Add('GappedDeprecatedMessage byte-identical after a 2nd apply cycle', C4SameBytes(AfterGap1, Bytes(P.Target)));
  // BareSeeOnly: Critical 1, second symptom (<see> must not become <seealso>)
  var JSee: string:= P.ApplyOne('preserve_tags.BareSeeOnly');
  P.Rec.Add('BareSeeOnly apply #1 exits 0', P.LastExit = 0, JSee);
  var AfterSee1: TBytes:= Bytes(P.Target);
  P.Reindex(P.Scratch, P.Db);
  JSee:= P.ApplyOne('preserve_tags.BareSeeOnly');
  P.Rec.Add('BareSeeOnly apply #2: action=unchanged (stable fixed point -- WOULD be "extended" if <see> had been rewritten to <seealso>)', C4Rx(JSee, '"action":"unchanged"'), JSee);
  P.Rec.Add('BareSeeOnly byte-identical after a 2nd apply cycle', C4SameBytes(AfterSee1, Bytes(P.Target)));
  var SeeB: string:= P.Block('^procedure BareSeeOnly;');
  P.Rec.Add('BareSeeOnly decl + doc-comment found (cycle 2, repair path)', SeeB <> '');
  P.Rec.Add('CRITICAL 1 (2nd symptom): bare <see cref> round-trips as <see>, verbatim, once the repair path actually runs (cycle 2)', Has(SeeB, '<see cref="Other.RelatedThing"/>'));
  P.Rec.Add('CRITICAL 1 (2nd symptom): <see> is NOT silently rewritten to <seealso> (cycle 2)', not C4Rx(SeeB, '<seealso'));
  // prose-control cases: Important 3 (the dispatch sniff must not over-match)
  var JProse: string:= P.ApplyOne('preserve_tags.ProseMentionsSeeAlso');
  P.Rec.Add('ProseMentionsSeeAlso apply #1 exits 0', P.LastExit = 0, JProse);
  P.Rec.Add('IMPORTANT 3: "...mentions <seealso> without any cref..." survives UNTRUNCATED', Has(P.Block('^procedure ProseMentionsSeeAlso;'), 'Plain prose that mentions <seealso> without any cref, plus trailing words.'));
  JProse:= P.ApplyOne('preserve_tags.ProseMentionsSeed');
  P.Rec.Add('ProseMentionsSeed apply #1 exits 0', P.LastExit = 0, JProse);
  P.Rec.Add('IMPORTANT 3: "Grows the <seed> lookup table..." survives UNTRUNCATED', Has(P.Block('^procedure ProseMentionsSeed;'), 'Grows the <seed> lookup table by one bucket.'));
  JProse:= P.ApplyOne('preserve_tags.ProseMentionsDeprecatedSoon');
  P.Rec.Add('ProseMentionsDeprecatedSoon apply #1 exits 0', P.LastExit = 0, JProse);
  P.Rec.Add('IMPORTANT 3: "Marks the routine <deprecatedSoon>..." survives UNTRUNCATED', Has(P.Block('^procedure ProseMentionsDeprecatedSoon;'), 'Marks the routine <deprecatedSoon> but not really.'));
  // EmptyExampleSurvives: Minor 1
  var JEmpty: string:= P.ApplyOne('preserve_tags.EmptyExampleSurvives');
  P.Rec.Add('EmptyExampleSurvives apply #1 exits 0', P.LastExit = 0, JEmpty);
  var EmptyB: string:= P.Block('^procedure EmptyExampleSurvives;');
  P.Rec.Add('EmptyExampleSurvives decl + doc-comment found', EmptyB <> '');
  P.Rec.Add('MINOR 1: deliberately empty <example></example> survives (not dropped)', Has(EmptyB, '<example></example>'), EmptyB);
  var AfterEmpty1: TBytes:= Bytes(P.Target);
  P.Reindex(P.Scratch, P.Db);
  JEmpty:= P.ApplyOne('preserve_tags.EmptyExampleSurvives');
  P.Rec.Add('EmptyExampleSurvives apply #2: action=unchanged (stable fixed point)', C4Rx(JEmpty, '"action":"unchanged"'), JEmpty);
  P.Rec.Add('EmptyExampleSurvives byte-identical after a 2nd apply cycle', C4SameBytes(AfterEmpty1, Bytes(P.Target)));
  P.Rec.Add('every /// line is 7-bit ASCII (PART 3)', P.DocLinesAscii(P.Target));


end;

/// <summary>PART 4: a malformed-but-tag-shaped comment is never deleted.</summary>
procedure RunPart4(var P: TPt);
begin
  // ===== PART 4: line deletion on a malformed-but-tag-shaped comment =====
  for var I: Integer:= 0 to 2 do
    P.NeverDeleted(NEVER_CASES[I]);
  var CapsB: string:= P.Block('^procedure AllCapsDeprecatedTag;');
  P.Rec.Add('NEW IMPORTANT: <DEPRECATED> genuinely recognized, NOT wrapped in a fabricated <summary>', not C4Rx(CapsB, '<summary>'), CapsB);
  P.NeverDeleted(NEVER_CASES[3]);
  P.NeverDeleted(NEVER_CASES[4]);
  var SeeNoCref: string:= P.Block('^procedure SeeAlsoNoCrefWithSummary;');
  P.Rec.Add('NEW IMPORTANT: whole comment NOT reduced to just a facts block (the real <summary> is genuinely there)', C4Rx(SeeNoCref, '<!-- drag-lint:auto BEGIN -->') and C4Rx(SeeNoCref, '<summary>'), SeeNoCref);
  P.Rec.Add('v(ADP3 T3f): the malformed seealso fragment now round-trips VERBATIM (was a pinned "unmodeled tag" gap before Task 3f)',
    Has(SeeNoCref, '/// <seealso>Missing the required cref, sitting alongside a real tag.</seealso>'), SeeNoCref);
  P.Rec.Add('v(ADP3 T3f): ...and exactly once (carried through, never duplicated)', CountLit(SeeNoCref, 'Missing the required cref, sitting alongside') = 1, SeeNoCref);
  P.NeverDeleted(NEVER_CASES[5]);
  P.NeverDeleted(NEVER_CASES[6]);
  var TabB: string:= P.Block('^procedure TabSeparatedSeeAlso;');
  P.Rec.Add('NEW IMPORTANT: tab-separated <seealso> genuinely recognized, NOT wrapped in a fabricated <summary>', not C4Rx(TabB, '<summary>'), TabB);
  P.Rec.Add('every /// line is 7-bit ASCII (PART 4)', P.DocLinesAscii(P.Target));


end;

/// <summary>PART 5: coordinator review round 3 (nested since / summary / param / returns / remarks).</summary>
procedure RunPart5(var P: TPt; const pFixture: string);
begin
  // ===== PART 5: coordinator review round 3 =====
  for var NC: TNestCase in NEST_PART5A do
    P.ThreeCycle(NC);
  P.ThreeCycle(NEST_EXC_SUMMARY);
  var ExcNestSum: string:= P.Block('^procedure ExceptionWithNestedSummary;');
  P.Rec.Add('STRUCTURAL 1: no standalone <summary> fabricated from the nested one (exactly one <summary> substring, inside the exception)', C4Occ(ExcNestSum, '<summary>') = 1, ExcNestSum);
  P.ThreeCycle(NEST_EX_PARAM);
  var ExParam: string:= P.Block('^procedure ExampleWithNestedParam\(AV: Integer\);');
  var NestedDesc: Integer:= C4Occ(ExParam, 'nested param desc');
  var Sibling: TMatch:= TRegEx.Match(ExParam, '<param name="AV"><!-- drag-lint:auto(?: type)? -->(?<body>.*?)</param>', [roIgnoreCase]);
  P.Rec.Add('STRUCTURAL 1: the nested <param> description is NOT copied into a standalone sibling',
    (C4Occ(ExParam, '<param name="AV">') = 2) and (NestedDesc = 1) and Sibling.Success and not C4Rx(Sibling.Groups['body'].Value, 'nested param desc'), ExParam);
  P.ThreeCycle(NEST_DEP_RET);
  var DepRet: string:= P.Block('^function DeprecatedWithNestedReturns: Integer;');
  P.Rec.Add('N2 (T3h): "nested returns text" appears exactly ONCE after 3 cycles -- never lifted out as a standalone sibling', CountLit(DepRet, 'nested returns text') = 1, DepRet);
  P.Rec.Add('N2 (T3h): the standalone <returns> is the ENGINE''s, marked and refilled from the mined case', Has(DepRet, '<returns><!-- drag-lint:auto -->Integer -- Observed: 1.</returns>'), DepRet);
  P.ThreeCycle(NEST_EX_REM);
  var ExRem: string:= P.Block('^procedure ExampleWithNestedRemarks;');
  P.Rec.Add('N2 (T3h): "nested remarks" appears exactly ONCE after 3 cycles -- never duplicated into the engine''s own remarks prose', CountLit(ExRem, 'nested remarks') = 1, ExRem);
  P.Rec.Add('N2 (T3h): the engine''s <remarks> opens straight onto the fence (no author prose adopted)', TRegEx.IsMatch(ExRem, '^///\s*<remarks>\r?\n///\s*<!-- drag-lint:auto BEGIN -->', [roMultiLine, roIgnoreCase]), ExRem);
  // N2 (T3h): the round-trip: each block must come back to exactly what the fixture holds
  for var Rt: TNestCase in [NEST_DEP_RET, NEST_EX_REM] do
  begin
    var Q: string:= 'preserve_tags.' + Rt.Name;
    P.Reindex(P.Scratch, P.Db);
    var StripExit: Integer:= TT3.Go(P.Fx, ['document', '--qname', Q, '--db', P.Db, '--strip', '--apply']).ExitCode;
    P.Rec.Add('N2 (T3h) ROUND-TRIP: ' + Q + ' --strip exits 0', StripExit = 0);
    var Now: string:= P.Block(Rt.Decl);
    var Pristine: string:= P.BlockIn(pFixture, Rt.Decl);
    P.Rec.Add('N2 (T3h) ROUND-TRIP: ' + Q + ' returns to EXACTLY the author''s own block', Now = Pristine, 'pristine=[' + Pristine + '] now=[' + Now + ']');
  end;
  P.Rec.Add('every /// line is 7-bit ASCII (PART 5)', P.DocLinesAscii(P.Target));

end;

procedure TDLT3s7DocP3PreserveTagsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var P: TPt;
  P.Rec:= FRec;
  P.Fx:= TC4Fx.Create('t3s7pt');
  try
    var Fixture: string:= TDLPaths.Repo('tests\autodoc\fixtures\docp3\preserve_tags.pas');
    RunPart1(P, Fixture);
    RunPart2(P, Fixture);
    RunPart3(P);
    RunPart4(P);
    RunPart5(P, Fixture);
  finally
    if P.Scratch2 <> '' then
      TTwinKit.Unlock(P.Scratch2);
    P.Fx.Free;
  end;
end;

procedure TDLT3s7DocP3PreserveTagsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s7DocP3PreserveTagsTest.T1PreserveTagsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The 228 check ids in the runner's order (the helper ids come from NestIds / NeverIds, the functions the checks use).</summary>
function AllIds: TArray<string>;
begin
  Result:= ['index exits 0', 'AllTags apply #1 exits 0', 'AllTags apply #1: action=extended (a real facts block was added)', 'ExceptionOnlyHasCaller apply #1 exits 0',
    'ExceptionOnlyHasCaller apply #1: action=extended (the UNGUARDED repair branch ran, not a guard-protected no-op)', 'NoExoticTags apply #1 exits 0',
    'NoExoticTags apply #1: action=unchanged (nothing hand-written to change, nothing fabricated)', 'BareDeprecatedOnly apply #1 exits 0',
    'BareDeprecatedOnly apply #1: action=extended (dispatch-sniff isolation case, genuinely merged)', 'AllTags decl + doc-comment found', 'AllTags: <summary> survives',
    'AllTags: <deprecated/> survives', 'AllTags: <param> survives', 'AllTags: <returns> survives', 'AllTags: <exception> survives', 'AllTags: <example> survives',
    'AllTags: <seealso> survives', 'AllTags: <since> survives', 'AllTags: a real facts block was added (Called from: CallsAllTags)', 'ExceptionOnlyHasCaller decl + doc-comment found',
    'ExceptionOnlyHasCaller: <exception> survives', 'ExceptionOnlyHasCaller: a real facts block was added (Called from: CallsExceptionOnly)', 'NoExoticTags decl + doc-comment found',
    'NoExoticTags: <summary> survives', 'NoExoticTags: no <exception> fabricated', 'NoExoticTags: no <example> fabricated', 'NoExoticTags: no <since> fabricated',
    'NoExoticTags: no <deprecated/> fabricated', 'NoExoticTags: no <seealso> fabricated', 'BareDeprecatedOnly decl + doc-comment found',
    'BareDeprecatedOnly: clean, standalone <deprecated/> survives', 'BareDeprecatedOnly: NOT nonsensically wrapped in a fabricated <summary> (dispatch sniff genuinely fixed)',
    'BareDeprecatedOnly: a real facts block was added (Called from: CallsBareDeprecatedOnly)', 'every /// line is 7-bit ASCII (cycle 1)', 're-index exits 0',
    'AllTags apply #2: action=unchanged (stable fixed point)', 'ExceptionOnlyHasCaller apply #2: action=unchanged (stable fixed point -- tags survive a SECOND cycle, not just the first)',
    'NoExoticTags apply #2: action=unchanged', 'BareDeprecatedOnly apply #2: action=unchanged (stable fixed point)', 'idempotent: whole file byte-identical after the 2nd apply cycle',
    'AllTags: all five tags still present after a SECOND apply cycle', 'ExceptionOnlyHasCaller: <exception> still present after a SECOND apply cycle',
    'BareDeprecatedOnly: clean <deprecated/> still present, still unwrapped, after a SECOND apply cycle', 'strip --apply exits 0', 'ROUND-TRIP: whole file byte-identical to the pre-apply fixture',
    'post-strip: AllTags'' hand-written tags all survive', 'post-strip: ExceptionOnlyHasCaller''s <exception> survives', 'post-strip: NoExoticTags'' <summary> survives',
    'post-strip: BareDeprecatedOnly''s clean, standalone <deprecated/> survives', 'post-strip: no drag-lint:auto marker survives anywhere', 'second strip --apply exits 0',
    'second strip --apply is a no-op (byte-identical)',
    'scratch2: index exits 0', 'DoA apply #1 (--seealso --since) exits 0', 'DoA decl + doc-comment found (cycle 1)', 'DoA: hand-written <since>1.0-hand</since> survives (cycle 1)',
    'DoA: hand-written <seealso cref="Unrelated.HandWritten"/> survives (cycle 1)', 'DoA: auto <since> (git-derived, DIFFERENT from the hand value) present inside the fence (cycle 1)',
    'DoA: auto <seealso cref=...DoB"/> present inside the fence (cycle 1)', 'DoA: auto <seealso cref=...DoC"/> present inside the fence (cycle 1)',
    'DoA: hand-written <since> appears exactly once (cycle 1)', 'DoA: hand-written <seealso> appears exactly once (cycle 1)', 'scratch2: re-index exits 0',
    'DoA apply #2 (--seealso --since) exits 0', 'TRAP 1: whole file byte-identical after a SECOND --seealso --since apply (no growth/duplication)',
    'TRAP 1: hand-written <since> still appears exactly once (cycle 2, did not double)', 'TRAP 1: hand-written <seealso> still appears exactly once (cycle 2, did not double)',
    'TRAP 1: auto <since> still appears exactly once (cycle 2, did not double)', 'TRAP 1: auto <seealso cref=...DoB"/> still appears exactly once (cycle 2, did not double)',
    'PART 3: re-index exits 0', 'NestedTagsInSummary apply #1 exits 0', 'NestedTagsInSummary decl + doc-comment found (cycle 1)',
    'NestedTagsInSummary: <summary> line 1 (with its inline <see>) survives verbatim (cycle 1)', 'NestedTagsInSummary: <summary> line 2 (with its inline <exception>) survives verbatim (cycle 1)',
    'CRITICAL 1: the inline <see> cref is NOT promoted to a standalone <seealso> (cycle 1)',
    'CRITICAL 1: <exception cref="ENested"> appears exactly once -- inside the summary only, no standalone duplicate (cycle 1)', 'NestedTagsInSummary apply #2 exits 0',
    'CRITICAL 1: NestedTagsInSummary byte-identical after a 2nd apply cycle', 'NestedTagsInSummary apply #3 exits 0',
    'CRITICAL 1: NestedTagsInSummary byte-identical after a 3rd apply cycle (growth -- not disappearance -- was the failure mode here, so idempotency across 3 cycles IS the regression test)',
    'CRITICAL 1: <exception cref="ENested"> STILL appears exactly once after 3 cycles (did not grow to 2 or 3)', 'CRITICAL 1: the inline <see> cref is STILL not promoted after 3 cycles'];
  for var NC: TNestCase in NEST_PART3 do
    Result:= Result + NestIds(NC.Caption);
  Result:= Result + ['GappedDeprecatedMessage apply #1 exits 0', 'GappedDeprecatedMessage decl + gapped doc-comment found',
    'IMPORTANT 2: <deprecated>message</deprecated> survives with its MESSAGE intact (not collapsed to a bare tag)', 'GappedDeprecatedMessage apply #2: action=unchanged (stable fixed point)',
    'GappedDeprecatedMessage byte-identical after a 2nd apply cycle', 'BareSeeOnly apply #1 exits 0',
    'BareSeeOnly apply #2: action=unchanged (stable fixed point -- WOULD be "extended" if <see> had been rewritten to <seealso>)', 'BareSeeOnly byte-identical after a 2nd apply cycle',
    'BareSeeOnly decl + doc-comment found (cycle 2, repair path)', 'CRITICAL 1 (2nd symptom): bare <see cref> round-trips as <see>, verbatim, once the repair path actually runs (cycle 2)',
    'CRITICAL 1 (2nd symptom): <see> is NOT silently rewritten to <seealso> (cycle 2)', 'ProseMentionsSeeAlso apply #1 exits 0',
    'IMPORTANT 3: "...mentions <seealso> without any cref..." survives UNTRUNCATED', 'ProseMentionsSeed apply #1 exits 0', 'IMPORTANT 3: "Grows the <seed> lookup table..." survives UNTRUNCATED',
    'ProseMentionsDeprecatedSoon apply #1 exits 0', 'IMPORTANT 3: "Marks the routine <deprecatedSoon>..." survives UNTRUNCATED', 'EmptyExampleSurvives apply #1 exits 0',
    'EmptyExampleSurvives decl + doc-comment found', 'MINOR 1: deliberately empty <example></example> survives (not dropped)', 'EmptyExampleSurvives apply #2: action=unchanged (stable fixed point)',
    'EmptyExampleSurvives byte-identical after a 2nd apply cycle', 'every /// line is 7-bit ASCII (PART 3)'];
  for var I: Integer:= 0 to 2 do
    Result:= Result + NeverIds(NEVER_CASES[I].Caption);
  Result:= Result + ['NEW IMPORTANT: <DEPRECATED> genuinely recognized, NOT wrapped in a fabricated <summary>'];
  Result:= Result + NeverIds(NEVER_CASES[3].Caption) + NeverIds(NEVER_CASES[4].Caption);
  Result:= Result + ['NEW IMPORTANT: whole comment NOT reduced to just a facts block (the real <summary> is genuinely there)',
    'v(ADP3 T3f): the malformed seealso fragment now round-trips VERBATIM (was a pinned "unmodeled tag" gap before Task 3f)', 'v(ADP3 T3f): ...and exactly once (carried through, never duplicated)'];
  Result:= Result + NeverIds(NEVER_CASES[5].Caption) + NeverIds(NEVER_CASES[6].Caption);
  Result:= Result + ['NEW IMPORTANT: tab-separated <seealso> genuinely recognized, NOT wrapped in a fabricated <summary>', 'every /// line is 7-bit ASCII (PART 4)'];
  for var NC: TNestCase in NEST_PART5A do
    Result:= Result + NestIds(NC.Caption);
  Result:= Result + NestIds(NEST_EXC_SUMMARY.Caption) + ['STRUCTURAL 1: no standalone <summary> fabricated from the nested one (exactly one <summary> substring, inside the exception)'] +
    NestIds(NEST_EX_PARAM.Caption) + ['STRUCTURAL 1: the nested <param> description is NOT copied into a standalone sibling'] +
    NestIds(NEST_DEP_RET.Caption) + ['N2 (T3h): "nested returns text" appears exactly ONCE after 3 cycles -- never lifted out as a standalone sibling',
    'N2 (T3h): the standalone <returns> is the ENGINE''s, marked and refilled from the mined case'] +
    NestIds(NEST_EX_REM.Caption) + ['N2 (T3h): "nested remarks" appears exactly ONCE after 3 cycles -- never duplicated into the engine''s own remarks prose',
    'N2 (T3h): the engine''s <remarks> opens straight onto the fence (no author prose adopted)',
    'N2 (T3h) ROUND-TRIP: preserve_tags.DeprecatedWithNestedReturns --strip exits 0', 'N2 (T3h) ROUND-TRIP: preserve_tags.DeprecatedWithNestedReturns returns to EXACTLY the author''s own block',
    'N2 (T3h) ROUND-TRIP: preserve_tags.ExampleWithNestedRemarks --strip exits 0', 'N2 (T3h) ROUND-TRIP: preserve_tags.ExampleWithNestedRemarks returns to EXACTLY the author''s own block',
    'every /// line is 7-bit ASCII (PART 5)'];
end;

initialization
  TC4Registry.Add('T1PreserveTagsCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT3s7DocP3PreserveTagsTest);

end.
