unit DLT.T5as3.StripWrongsymbol;

/// <summary>document --qname --strip removes only the doc block that belongs to the named symbol: window shapes (adjacent declaration, one blank, two blanks, ordinary comment) and apply/strip agreement (run_doc_p3_strip_wrongsymbol.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_strip_wrongsymbol.ps1: one test per runner Check (ids built from the symbol name by the same functions the checks use; the six scratch case folders are named a..f instead of by process id). Every engine call is in-process. Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>Six scenarios on strip_wrongsymbol.pas (run_doc_p3_strip_wrongsymbol.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3StripWrongsymbolTest = class
  strict private
    FRec: TC4Rec;
    FWorks: TArray<string>;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure WrongSymbolCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util,
  DLT.T5as3.Common;

const
  FX_PATH = 'tests\autodoc\fixtures\docp3\strip_wrongsymbol.pas';
  CASE_IDS = 'abcdef';
  MAX_ASCII = 126;
  BOM_LEN = 3;
  DECL_ALPHA = '^function Alpha\(AValue: Integer\): Integer;';
  DECL_BETA = '^function Beta\(AValue: Integer\): Integer;';
  DECL_GAMMA = '^function Gamma\(AValue: Integer\): Integer;';
  DECL_EPS = '^function Epsilon\(AValue: Integer\): Integer;';
  DECL_ZETA = '^function Zeta\(AValue: Integer\): Integer;';
  SYMS: array[0..4] of string = ('Alpha', 'Beta', 'Gamma', 'Epsilon', 'Zeta');
  GAPS: array[0..4] of string = ('no gap (block ends directly above the decl)', 'another DECLARATION in the gap',
    'ONE BLANK line in the gap', 'TWO blank lines (outside the window)', 'an ordinary // COMMENT in the gap');
  CLAIMED: array[0..4] of Boolean = (True, False, True, False, True);

type
  /// <summary>One scratch case: folder, target file, database.</summary>
  TCase = record
    Dir: string;
    Src: string;
    Target: string;
    Db: string;
  end;

function IdIndex(const pN: string): string; begin Result:= pN + ': index exits 0'; end;
function IdF(const pSym, pWhat: string): string; begin Result:= 'F: ' + pSym + ' -- ' + pWhat; end;
function IdFAgree(const pSym, pGap: string): string; begin Result:= 'F AGREEMENT [' + pSym + ', ' + pGap + ']: apply and strip reach the SAME verdict'; end;
function IdFDir(const pSym, pGap: string; pClaimed: Boolean): string;
begin
  Result:= 'F DIRECTION [' + pSym + ', ' + pGap + ']: that shared verdict is ''' + (if pClaimed then 'attributed' else 'NOT attributed') + '''';
end;
function IdEnc(const pN: string): string; begin Result:= 'ENCODING: case ' + pN + ' stays 7-bit ASCII, CRLF, no BOM'; end;

/// <summary>Every check id.</summary>
function AllIds: TArray<string>;
begin
  Result:= [
    'PREMISE: all five interface declarations are found',
    'PREMISE SHAPE 1: Beta is declared on the line DIRECTLY after Alpha',
    'PREMISE SHAPE 1: Alpha carries a /// block; Beta carries NONE',
    'PREMISE SHAPE 1: Alpha block ENDS on line BetaLine-2, i.e. inside Beta tolerated window',
    'PREMISE SHAPE 1: the intervening line (BetaLine-1) is NOT blank -- it is Alpha declaration',
    'PREMISE SHAPE 2: exactly ONE blank line sits between Gamma /// block and its declaration',
    'PREMISE SHAPE 3: TWO blank lines sit between Epsilon /// block and its declaration',
    'PREMISE SHAPE 4: exactly ONE intervening line sits between Zeta /// block and its declaration',
    'PREMISE SHAPE 4: that intervening line is NOT blank',
    'PREMISE SHAPE 4: that intervening line is NOT a declaration -- it is an ordinary // comment',
    IdIndex('a'),
    'A: query --name Beta exits 0',
    'A PREMISE: strip_wrongsymbol.Beta resolves to exactly ONE row',
    'A: document --qname Beta --strip --apply exits 0',
    'A CRITICAL: --qname Beta --strip reports ZERO removals (Beta has no doc block of its own)',
    'A CRITICAL: --qname Beta --strip reports applied:false (nothing was written)',
    'A CRITICAL: the file is BYTE-IDENTICAL to the pristine fixture -- Alpha block was NOT deleted',
    'A CRITICAL: Alpha marked <summary> survives',
    'A CRITICAL: Alpha AUTO_BEGIN..AUTO_END facts fence survives',
    'A CRITICAL: both declarations survive intact',
    'A CONTROL: document --qname Alpha --strip --apply exits 0',
    'A CONTROL: --qname Alpha --strip reports 1 tag, 1 block, 1 edit',
    'A CONTROL: --qname Alpha --strip reports applied:true',
    'A CONTROL: Alpha block is now GONE',
    'A CONTROL: both declarations still survive after the real strip',
    'A CONTROL: rule 5 leaves no stray blank -- exactly one blank line between interface and Alpha declaration',
    IdIndex('b'),
    'B: document --qname Gamma --strip --apply exits 0',
    'B CRITICAL: the one-blank-line gap is STILL stripped (1 tag, 0 blocks, 1 edit)',
    'B CRITICAL: applied:true -- the gapped block was actually written away',
    'B CRITICAL: Gamma marked <summary> is GONE',
    'B: Gamma declaration survives',
    'B: the blank line that formed the gap still sits directly above Gamma declaration',
    'B (pinned, pre-existing): a gapped block between two blanks leaves the two blanks adjacent',
    'B: Alpha block is UNTOUCHED (scoped strip does not leak backwards)',
    'B: Epsilon block is UNTOUCHED (scoped strip does not leak forwards)',
    'B IDEMPOTENT: re-index before the second strip exits 0',
    'B IDEMPOTENT: the second strip --apply itself exits 0',
    'B IDEMPOTENT: a second --qname Gamma --strip --apply is byte-identical',
    IdIndex('c'),
    'C: document --qname Epsilon --strip --apply exits 0',
    'C: a TWO-blank-line gap is rejected -- zero removals',
    'C: the file is BYTE-IDENTICAL to pristine',
    'C: Epsilon block is still present',
    IdIndex('d'),
    'D: document --unit --strip --apply exits 0',
    'D PREMISE: all four blocks ARE engine-owned -- the windowless path removes 4 tags and 1 block',
    'D PREMISE: no drag-lint:auto marker survives anywhere in the file',
    'D PREMISE: all five declarations survive the whole-file strip',
    IdIndex('e'),
    'E: document --qname Zeta --strip --apply exits 0',
    'E CRITICAL: an ordinary-comment gap IS stripped (1 tag, 0 blocks, 1 edit)',
    'E CRITICAL: applied:true',
    'E CRITICAL: Zeta marked <summary> is GONE',
    'E: Zeta declaration survives',
    'E CRITICAL: the ordinary // comment in the gap SURVIVES untouched',
    'E: Alpha block is UNTOUCHED',
    'E: Gamma and Epsilon blocks are UNTOUCHED',
    IdIndex('f')];
  for var I: Integer:= 0 to High(SYMS) do
    Result:= Result + [IdF(SYMS[I], 'both dry runs exit 0'), IdF(SYMS[I], 'apply reports either extended or created (not a third state)'),
      IdF(SYMS[I], 'strip output actually CARRIES a tagsRemoved field'), IdFAgree(SYMS[I], GAPS[I]), IdFDir(SYMS[I], GAPS[I], CLAIMED[I])];
  Result:= Result + ['F: all ten probes were dry runs -- the fixture copy is byte-identical to the original'];
  for var C: Char in CASE_IDS do
    Result:= Result + [IdEnc(C)];
end;

/// <summary>The /// block above the first line matching a declaration pattern, para tags removed; pFound is False when the declaration is absent.</summary>
function BlockOf(const pLines: TArray<string>; const pDecl: string; out pFound: Boolean): string;
begin
  Result:= '';
  pFound:= False;
  var Idx: Integer:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TD1.M(pLines[I], pDecl) then
    begin
      Idx:= I;
      Break;
    end;
  if Idx < 0 then Exit;
  pFound:= True;
  var J: Integer:= Idx - 1;
  while (J >= 0) and pLines[J].TrimLeft.StartsWith('///') do
  begin
    Result:= pLines[J] + (if Result = '' then '' else #10 + Result);
    Dec(J);
  end;
  Result:= TRegEx.Replace(Result, '</?para>', '');
end;

/// <summary>1-based number of the first line matching a pattern, 0 when none.</summary>
function LineNo(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if TD1.M(pLines[I], pPattern) then Exit(I + 1);
end;

/// <summary>Whether an array holds a line exactly (PowerShell -contains is case-insensitive; the declarations are case-exact anyway).</summary>
function HasLine(const pLines: TArray<string>; const pLine: string): Boolean;
begin
  Result:= False;
  for var L: string in pLines do
    if SameText(L, pLine) then Exit(True);
end;

/// <summary>Line at a 0-based index or '' when outside.</summary>
function At(const pLines: TArray<string>; pIdx: Integer): string;
begin
  Result:= if (pIdx >= 0) and (pIdx <= High(pLines)) then pLines[pIdx] else '';  // dl:ok manual-inrange@865e -- REVIEWED 2026-12-07 DTEST5A: bounds check mirrored from the runner helper
end;

/// <summary>The three removal counters of a strip --json line are exactly (tags, blocks, edits).</summary>
function Counts(const pJson: string; pTags, pBlocks, pEdits: Integer): Boolean;
begin
  Result:= TD1.M(pJson, '"tagsRemoved":' + pTags.ToString + '[,}]') and TD1.M(pJson, '"blocksRemoved":' + pBlocks.ToString + '[,}]') and
    TD1.M(pJson, '"edits":' + pEdits.ToString + '[,}]');
end;

procedure TDLT5as3StripWrongsymbolTest.SetupFixture;  // dl:ok cyclomatic-complexity@64ee -- REVIEWED 2026-12-07 DTEST5A: one linear fixture setup mirroring the runner checks 1:1
begin
  FRec:= TC4Rec.Create;
  var Fixture: string:= TFX.Fixture(FX_PATH);
  var Fx: TArray<string>:= TD1.Lines(TD1.Get(Fixture));
  var Cases: TArray<TCase>:= nil;
  var NewCase: TFunc<string, TCase>:=
    function(pName: string): TCase
    begin
      var W: string:= TFX.Stage('t5wrong' + pName, [FX_PATH], Result.Src);
      FWorks:= FWorks + [W];
      Result.Dir:= W;
      Result.Target:= Result.Src + '\strip_wrongsymbol.pas';
      Result.Db:= W + '\' + pName + '.sqlite';
      FRec.Add(IdIndex(pName), TD1.Idx(Result.Src, Result.Db, W) = 0);
    end;
  var AlphaLine: Integer:= LineNo(Fx, DECL_ALPHA);
  var BetaLine: Integer:= LineNo(Fx, DECL_BETA);
  var GammaLine: Integer:= LineNo(Fx, DECL_GAMMA);
  var EpsLine: Integer:= LineNo(Fx, DECL_EPS);
  var ZetaLine: Integer:= LineNo(Fx, DECL_ZETA);
  FRec.Add('PREMISE: all five interface declarations are found', (AlphaLine > 0) and (BetaLine > 0) and (GammaLine > 0) and (EpsLine > 0) and (ZetaLine > 0));
  FRec.Add('PREMISE SHAPE 1: Beta is declared on the line DIRECTLY after Alpha', BetaLine = AlphaLine + 1);
  FRec.Add('PREMISE SHAPE 1: Alpha carries a /// block; Beta carries NONE', At(Fx, AlphaLine - 2).TrimLeft.StartsWith('///') and not At(Fx, BetaLine - 2).TrimLeft.StartsWith('///'));
  FRec.Add('PREMISE SHAPE 1: Alpha block ENDS on line BetaLine-2, i.e. inside Beta tolerated window', At(Fx, BetaLine - 3).TrimLeft.StartsWith('///'));  // dl:ok magic-literal@8ab9 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  FRec.Add('PREMISE SHAPE 1: the intervening line (BetaLine-1) is NOT blank -- it is Alpha declaration', At(Fx, BetaLine - 2).Trim <> '');
  FRec.Add('PREMISE SHAPE 2: exactly ONE blank line sits between Gamma /// block and its declaration', (At(Fx, GammaLine - 2).Trim = '') and At(Fx, GammaLine - 3).TrimLeft.StartsWith('///'));  // dl:ok magic-literal@5261 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  FRec.Add('PREMISE SHAPE 3: TWO blank lines sit between Epsilon /// block and its declaration', (At(Fx, EpsLine - 2).Trim = '') and (At(Fx, EpsLine - 3).Trim = '') and At(Fx, EpsLine - 4).TrimLeft.StartsWith('///'));  // dl:ok magic-literal@5d6e -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  FRec.Add('PREMISE SHAPE 4: exactly ONE intervening line sits between Zeta /// block and its declaration', (ZetaLine >= 3) and At(Fx, ZetaLine - 3).TrimLeft.StartsWith('///'));  // dl:ok magic-literal@2af6 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  FRec.Add('PREMISE SHAPE 4: that intervening line is NOT blank', At(Fx, ZetaLine - 2).Trim <> '');
  FRec.Add('PREMISE SHAPE 4: that intervening line is NOT a declaration -- it is an ordinary // comment', At(Fx, ZetaLine - 2).TrimLeft.StartsWith('//') and not At(Fx, ZetaLine - 2).TrimLeft.StartsWith('///'));
  { SCENARIO A }
  var A: TCase:= NewCase('a');
  Cases:= Cases + [A];
  var Pristine: TBytes:= TFile.ReadAllBytes(A.Target);
  var BetaRows: TDLProcResult:= TD1.Spawn(['query', '--name', 'Beta', '--db', A.Db, '--json'], A.Dir);
  FRec.Add('A: query --name Beta exits 0', BetaRows.ExitCode = 0);
  FRec.Add('A PREMISE: strip_wrongsymbol.Beta resolves to exactly ONE row', TT53.Count(BetaRows.StdOut, '"qualified_name"\s*:\s*"strip_wrongsymbol\.Beta"') = 1, BetaRows.StdOut);
  var OutBeta: TDLProcResult:= TD1.Spawn(['document', '--qname', 'strip_wrongsymbol.Beta', '--db', A.Db, '--strip', '--apply', '--json'], A.Dir);
  var JBeta: string:= OutBeta.StdOut.Replace(#10, ' ');
  FRec.Add('A: document --qname Beta --strip --apply exits 0', OutBeta.ExitCode = 0);
  FRec.Add('A CRITICAL: --qname Beta --strip reports ZERO removals (Beta has no doc block of its own)', Counts(JBeta, 0, 0, 0), JBeta);
  FRec.Add('A CRITICAL: --qname Beta --strip reports applied:false (nothing was written)', TD1.M(JBeta, '"applied":false[,}]'), JBeta);
  FRec.Add('A CRITICAL: the file is BYTE-IDENTICAL to the pristine fixture -- Alpha block was NOT deleted', TT53.BytesEqual(Pristine, A.Target));
  var AfterBeta: TArray<string>:= TD1.Lines(TD1.Get(A.Target));
  var Found: Boolean;
  var AlphaBlk: string:= BlockOf(AfterBeta, DECL_ALPHA, Found);
  FRec.Add('A CRITICAL: Alpha marked <summary> survives', Found and TD1.M(AlphaBlk, TRegEx.Escape('<summary><!-- drag-lint:auto sum -->Engine summary for Alpha.</summary>')), AlphaBlk);
  FRec.Add('A CRITICAL: Alpha AUTO_BEGIN..AUTO_END facts fence survives', Found and TD1.M(AlphaBlk, 'drag-lint:auto BEGIN') and TD1.M(AlphaBlk, 'drag-lint:auto END'), AlphaBlk);
  FRec.Add('A CRITICAL: both declarations survive intact', HasLine(AfterBeta, 'function Alpha(AValue: Integer): Integer;') and HasLine(AfterBeta, 'function Beta(AValue: Integer): Integer;'));  // dl:ok duplicate-code@40b0 -- REVIEWED 2026-12-07 DTEST5A: twin check block mirrors the runner assertion shape
  var OutAlpha: TDLProcResult:= TD1.Spawn(['document', '--qname', 'strip_wrongsymbol.Alpha', '--db', A.Db, '--strip', '--apply', '--json'], A.Dir);
  var JAlpha: string:= OutAlpha.StdOut.Replace(#10, ' ');
  FRec.Add('A CONTROL: document --qname Alpha --strip --apply exits 0', OutAlpha.ExitCode = 0);
  FRec.Add('A CONTROL: --qname Alpha --strip reports 1 tag, 1 block, 1 edit', Counts(JAlpha, 1, 1, 1), JAlpha);
  FRec.Add('A CONTROL: --qname Alpha --strip reports applied:true', TD1.M(JAlpha, '"applied":true[,}]'), JAlpha);
  var AfterAlpha: TArray<string>:= TD1.Lines(TD1.Get(A.Target));
  var Gone: string:= BlockOf(AfterAlpha, DECL_ALPHA, Found);
  FRec.Add('A CONTROL: Alpha block is now GONE', Found and (Gone = ''));
  FRec.Add('A CONTROL: both declarations still survive after the real strip', HasLine(AfterAlpha, 'function Alpha(AValue: Integer): Integer;') and HasLine(AfterAlpha, 'function Beta(AValue: Integer): Integer;'));
  var IfaceNo: Integer:= LineNo(AfterAlpha, '^interface$');
  FRec.Add('A CONTROL: rule 5 leaves no stray blank -- exactly one blank line between interface and Alpha declaration',
    (IfaceNo > 0) and (At(AfterAlpha, IfaceNo).Trim = '') and (At(AfterAlpha, IfaceNo + 1) = 'function Alpha(AValue: Integer): Integer;'));
  { SCENARIO B }
  var B: TCase:= NewCase('b');
  Cases:= Cases + [B];
  var OutGamma: TDLProcResult:= TD1.Spawn(['document', '--qname', 'strip_wrongsymbol.Gamma', '--db', B.Db, '--strip', '--apply', '--json'], B.Dir);  // dl:ok duplicate-code@f8c1 -- REVIEWED 2026-12-07 DTEST5A: twin check block mirrors the runner assertion shape
  var JGamma: string:= OutGamma.StdOut.Replace(#10, ' ');
  FRec.Add('B: document --qname Gamma --strip --apply exits 0', OutGamma.ExitCode = 0);
  FRec.Add('B CRITICAL: the one-blank-line gap is STILL stripped (1 tag, 0 blocks, 1 edit)', Counts(JGamma, 1, 0, 1), JGamma);
  FRec.Add('B CRITICAL: applied:true -- the gapped block was actually written away', TD1.M(JGamma, '"applied":true[,}]'), JGamma);
  var AfterB: string:= TD1.Get(B.Target);
  FRec.Add('B CRITICAL: Gamma marked <summary> is GONE', not AfterB.Contains('Engine summary for Gamma.'));
  FRec.Add('B: Gamma declaration survives', AfterB.Contains('function Gamma(AValue: Integer): Integer;'));
  var AfterBLines: TArray<string>:= TD1.Lines(AfterB);
  var GammaAfter: Integer:= LineNo(AfterBLines, DECL_GAMMA);
  FRec.Add('B: the blank line that formed the gap still sits directly above Gamma declaration', (GammaAfter > 1) and (At(AfterBLines, GammaAfter - 2).Trim = ''));
  FRec.Add('B (pinned, pre-existing): a gapped block between two blanks leaves the two blanks adjacent', (GammaAfter > 2) and (At(AfterBLines, GammaAfter - 3).Trim = ''));  // dl:ok magic-literal@a7c6 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  FRec.Add('B: Alpha block is UNTOUCHED (scoped strip does not leak backwards)', AfterB.Contains('Engine summary for Alpha.') and AfterB.Contains('drag-lint:auto BEGIN'));
  FRec.Add('B: Epsilon block is UNTOUCHED (scoped strip does not leak forwards)', AfterB.Contains('Engine summary for Epsilon.'));
  FRec.Add('B IDEMPOTENT: re-index before the second strip exits 0', TD1.Idx(B.Src, B.Db, B.Dir) = 0);
  var AfterB1: TBytes:= TFile.ReadAllBytes(B.Target);
  FRec.Add('B IDEMPOTENT: the second strip --apply itself exits 0', TD1.Spawn(['document', '--qname', 'strip_wrongsymbol.Gamma', '--db', B.Db, '--strip', '--apply', '--json'], B.Dir).ExitCode = 0);
  FRec.Add('B IDEMPOTENT: a second --qname Gamma --strip --apply is byte-identical', TT53.BytesEqual(AfterB1, B.Target));
  { SCENARIO C }
  var C: TCase:= NewCase('c');
  Cases:= Cases + [C];
  var PristineC: TBytes:= TFile.ReadAllBytes(C.Target);  // dl:ok duplicate-code@b12d -- REVIEWED 2026-12-07 DTEST5A: twin check block mirrors the runner assertion shape
  var OutEps: TDLProcResult:= TD1.Spawn(['document', '--qname', 'strip_wrongsymbol.Epsilon', '--db', C.Db, '--strip', '--apply', '--json'], C.Dir);
  var JEps: string:= OutEps.StdOut.Replace(#10, ' ');
  FRec.Add('C: document --qname Epsilon --strip --apply exits 0', OutEps.ExitCode = 0);
  FRec.Add('C: a TWO-blank-line gap is rejected -- zero removals', Counts(JEps, 0, 0, 0), JEps);
  FRec.Add('C: the file is BYTE-IDENTICAL to pristine', TT53.BytesEqual(PristineC, C.Target));
  FRec.Add('C: Epsilon block is still present', TD1.Get(C.Target).Contains('Engine summary for Epsilon.'));
  { SCENARIO D }
  var D: TCase:= NewCase('d');
  Cases:= Cases + [D];
  var OutUnit: TDLProcResult:= TD1.Spawn(['document', '--unit', D.Target, '--db', D.Db, '--strip', '--apply', '--json'], D.Dir);
  var JUnit: string:= OutUnit.StdOut.Replace(#10, ' ');
  FRec.Add('D: document --unit --strip --apply exits 0', OutUnit.ExitCode = 0);
  FRec.Add('D PREMISE: all four blocks ARE engine-owned -- the windowless path removes 4 tags and 1 block', TD1.M(JUnit, '"tagsRemoved":4[,}]') and TD1.M(JUnit, '"blocksRemoved":1[,}]'), JUnit);
  var AfterD: string:= TD1.Get(D.Target);
  FRec.Add('D PREMISE: no drag-lint:auto marker survives anywhere in the file', not TD1.M(AfterD, 'drag-lint:auto'));
  FRec.Add('D PREMISE: all five declarations survive the whole-file strip', AfterD.Contains('function Alpha(AValue: Integer): Integer;') and AfterD.Contains('function Beta(AValue: Integer): Integer;') and
    AfterD.Contains('function Gamma(AValue: Integer): Integer;') and AfterD.Contains('function Epsilon(AValue: Integer): Integer;') and AfterD.Contains('function Zeta(AValue: Integer): Integer;'));
  { SCENARIO E }
  var E: TCase:= NewCase('e');
  Cases:= Cases + [E];
  var OutZeta: TDLProcResult:= TD1.Spawn(['document', '--qname', 'strip_wrongsymbol.Zeta', '--db', E.Db, '--strip', '--apply', '--json'], E.Dir);  // dl:ok duplicate-code@537a -- REVIEWED 2026-12-07 DTEST5A: twin check block mirrors the runner assertion shape
  var JZeta: string:= OutZeta.StdOut.Replace(#10, ' ');
  FRec.Add('E: document --qname Zeta --strip --apply exits 0', OutZeta.ExitCode = 0);
  FRec.Add('E CRITICAL: an ordinary-comment gap IS stripped (1 tag, 0 blocks, 1 edit)', Counts(JZeta, 1, 0, 1), JZeta);
  FRec.Add('E CRITICAL: applied:true', TD1.M(JZeta, '"applied":true[,}]'), JZeta);
  var AfterE: string:= TD1.Get(E.Target);
  FRec.Add('E CRITICAL: Zeta marked <summary> is GONE', not AfterE.Contains('Engine summary for Zeta.'));
  FRec.Add('E: Zeta declaration survives', AfterE.Contains('function Zeta(AValue: Integer): Integer;'));
  FRec.Add('E CRITICAL: the ordinary // comment in the gap SURVIVES untouched', AfterE.Contains('// an ordinary comment line -- not blank, and not a declaration'));
  FRec.Add('E: Alpha block is UNTOUCHED', AfterE.Contains('Engine summary for Alpha.') and AfterE.Contains('drag-lint:auto BEGIN'));
  FRec.Add('E: Gamma and Epsilon blocks are UNTOUCHED', AfterE.Contains('Engine summary for Gamma.') and AfterE.Contains('Engine summary for Epsilon.'));
  { SCENARIO F }
  var F: TCase:= NewCase('f');
  Cases:= Cases + [F];
  for var I: Integer:= 0 to High(SYMS) do
  begin
    var Q: string:= 'strip_wrongsymbol.' + SYMS[I];
    var ApplyR: TDLProcResult:= TD1.Spawn(['document', '--qname', Q, '--db', F.Db, '--json'], F.Dir);
    var StripR: TDLProcResult:= TD1.Spawn(['document', '--qname', Q, '--db', F.Db, '--strip', '--json'], F.Dir);
    var ApplyOut: string:= ApplyR.StdOut.Replace(#10, ' ');
    var StripOut: string:= StripR.StdOut.Replace(#10, ' ');
    FRec.Add(IdF(SYMS[I], 'both dry runs exit 0'), (ApplyR.ExitCode = 0) and (StripR.ExitCode = 0));
    var IsExt: Boolean:= TD1.M(ApplyOut, '"action":"extended"');
    var IsCre: Boolean:= TD1.M(ApplyOut, '"action":"created"');
    FRec.Add(IdF(SYMS[I], 'apply reports either extended or created (not a third state)'), IsExt <> IsCre, ApplyOut);
    var M: TMatch:= TRegEx.Match(StripOut, '"tagsRemoved":(\d+)[,}]');
    var TagsVal: Integer:= if M.Success then StrToInt(M.Groups[1].Value) else -1;
    FRec.Add(IdF(SYMS[I], 'strip output actually CARRIES a tagsRemoved field'), M.Success, StripOut);
    var StripRemoves: Boolean:= M.Success and (TagsVal > 0);
    FRec.Add(IdFAgree(SYMS[I], GAPS[I]), IsExt = StripRemoves, 'applyClaims=' + BoolToStr(IsExt, True) + ' stripRemoves=' + BoolToStr(StripRemoves, True) + ' apply=' + ApplyOut + ' strip=' + StripOut);
    FRec.Add(IdFDir(SYMS[I], GAPS[I], CLAIMED[I]), IsExt = CLAIMED[I], 'applyClaims=' + BoolToStr(IsExt, True) + ' apply=' + ApplyOut);
  end;
  FRec.Add('F: all ten probes were dry runs -- the fixture copy is byte-identical to the original', TT53.BytesEqual(TFile.ReadAllBytes(Fixture), F.Target));
  for var K: Integer:= 0 to High(Cases) do
  begin
    var Bytes: TBytes:= TFile.ReadAllBytes(Cases[K].Target);
    var NonAsc, LoneLf: Integer;
    NonAsc:= 0;
    LoneLf:= 0;
    for var J: Integer:= 0 to High(Bytes) do
    begin
      if Bytes[J] > MAX_ASCII then Inc(NonAsc);
      if (Bytes[J] = 10) and ((J = 0) or (Bytes[J - 1] <> 13)) then Inc(LoneLf);  // dl:ok magic-literal@39bc -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
    end;
    var HasBom: Boolean:= (Length(Bytes) >= BOM_LEN) and (Bytes[0] = $EF) and (Bytes[1] = $BB) and (Bytes[2] = $BF);  // dl:ok magic-literal@323d -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
    FRec.Add(IdEnc(CASE_IDS[K + 1]), (NonAsc = 0) and (LoneLf = 0) and not HasBom, 'nonAscii=' + NonAsc.ToString + ' loneLF=' + LoneLf.ToString);
  end;
end;

procedure TDLT5as3StripWrongsymbolTest.TearDownFixture;
begin
  for var W: string in FWorks do
    TDLWorkDir.Drop(W);
  FRec.Free;
end;

procedure TDLT5as3StripWrongsymbolTest.WrongSymbolCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('WrongSymbolCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT5as3StripWrongsymbolTest);

end.
