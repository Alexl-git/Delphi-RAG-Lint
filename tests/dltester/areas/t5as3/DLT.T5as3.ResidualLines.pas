unit DLT.T5as3.ResidualLines;

/// <summary>Residual-line carry-through of document --apply: unmodeled tags survive the repair path, regenerated spans are never retracted, strip round-trips (run_doc_p3_residual_lines.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_residual_lines.ps1: one test per runner Check (ids built from the shape name by the same functions the checks use). Every engine call is in-process, one at a time. Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>Eleven shapes of residual_lines.pas swept for three apply cycles, then stripped (run_doc_p3_residual_lines.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3ResidualLinesTest = class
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
    procedure ResidualCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util,
  DLT.T5as3.Common;

const
  SHAPES: array[0..10] of string = ('ValueBesideSummary', 'ParaWithInlineSee', 'MultiLineExample', 'TrailingProseBesideSince',
    'FullyModeledControl', 'ExceptionNoCrefBesideSummary', 'ParamNoNameBesideSummary', 'AttributedRemarks', 'AttributedExample',
    'FencedRemarksTailValue', 'MarkedReturnsTail');
  MASK_SHAPES: array[0..3] of string = ('AttributedExample', 'AttributedRemarks', 'ExceptionNoCrefBesideSummary', 'ParamNoNameBesideSummary');
  Want: array[0..3] of string = ('/// <example>', '///   Foo := TBar.Create;', '///     Foo.Run;', '/// </example>');
  MaskLine: array[0..3] of string = (
    '/// <example lang="pascal">Attributed example body must survive.</example>',
    '/// <remarks xml:lang="en">Attributed remarks prose must survive.</remarks>',
    '/// <exception>Missing the required cref attribute.</exception>',
    '/// <param>Missing the required name attribute.</param>');
  FX = 'tests\autodoc\fixtures\docp3\residual_lines.pas';
  CYCLES = 3;
  HASH_PREFIX_LEN = 8;
  MAX_ASCII = 126;

type
  /// <summary>Result of one shape's three-cycle sweep.</summary>
  TShape = record
    Name: string;
    Src: string;
    Target: string;
    Db: string;
    Work: string;
    Md5s: TArray<string>;
    Actions: TArray<string>;
    Block: TArray<string>;
  end;

/// <summary>The declaration pattern of a shape.</summary>
function DeclOf(const pShape: string): string;
begin
  if pShape = 'FullyModeledControl' then Exit('^function FullyModeledControl\(AValue: Integer\): Integer;');
  if pShape = 'ParamNoNameBesideSummary' then Exit('^procedure ParamNoNameBesideSummary\(AValue: Integer\);');
  if pShape = 'MarkedReturnsTail' then Exit('^function MarkedReturnsTail: Integer;');
  Result:= '^procedure ' + pShape + ';';
end;

/// <summary>The contiguous /// lines directly above the first line matching a pattern (untrimmed); empty when the declaration is absent.</summary>
function BlockLines(const pLines: TArray<string>; const pDecl: string): TArray<string>;
begin
  Result:= nil;
  var Idx: Integer:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TD1.M(pLines[I], pDecl) then
    begin
      Idx:= I;
      Break;
    end;
  if Idx < 0 then Exit;
  var J: Integer:= Idx - 1;
  while (J >= 0) and TRegEx.IsMatch(pLines[J], '^\s*///') do
  begin
    Result:= [pLines[J]] + Result;
    Dec(J);
  end;
end;

/// <summary>Joins lines with the given separator.</summary>
function JoinL(const pLines: TArray<string>; const pSep: string): string;
begin
  Result:= string.Join(pSep, pLines);
end;

/// <summary>PowerShell -ccontains: an exact, case-sensitive element match.</summary>
function Has(const pLines: TArray<string>; const pLine: string): Boolean;
begin
  Result:= False;
  for var L: string in pLines do
    if L = pLine then Exit(True);
end;

/// <summary>Counts the elements equal (case-sensitive) to a line.</summary>
function CountEq(const pLines: TArray<string>; const pLine: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if L = pLine then Inc(Result);
end;

/// <summary>First characters of a file's MD5.</summary>
function Md5Of(const pPath: string): string;
begin
  Result:= TD1.Md5(pPath).Substring(0, HASH_PREFIX_LEN);
end;

/// <summary>Case-sensitive occurrence count of a literal.</summary>
function Occ(const pText, pLiteral: string): Integer;
begin
  Result:= TT53.Count(pText, TRegEx.Escape(pLiteral));
end;

function IdCycle1(const pNm: string): string; begin Result:= pNm + ' cycle-1 action is pinned (extended)'; end;
function IdFixed(const pNm: string): string; begin Result:= pNm + ' reaches a FIXED POINT from cycle 1 (c1 == c2 == c3)'; end;
function IdNoEdit2(const pNm: string): string; begin Result:= pNm + ' cycle-2 apply makes NO edit'; end;
function IdNoEdit3(const pNm: string): string; begin Result:= pNm + ' cycle-3 apply makes NO edit'; end;
function IdFacts(const pNm: string): string; begin Result:= pNm + ' a real facts block with Called from: was written'; end;
function IdMask(const pNm, pWhat: string): string; begin Result:= 'MASK ' + pNm + ' : ' + pWhat; end;
function IdStrip(const pNm, pWhat: string): string; begin Result:= 'STRIP ' + pNm + ' : ' + pWhat; end;
function IdAscii(const pNm: string): string; begin Result:= 'ASCII ' + pNm + ' : every emitted /// line is 7-bit ASCII'; end;

const
  MASK_ONE = 'the unrepresentable-by-the-parser tag survives VERBATIM';
  MASK_TWICE = '...and EXACTLY once';
  MASK_SUMMARY = 'the real <summary> beside it survives too';
  STRIP_BACK = 'every pristine /// line is back, verbatim';
  STRIP_RESIDUE = 'no engine residue survives the strip';
  STRIP_WRAPPER = 'no leftover empty <remarks> wrapper';
  STRIP_BYTES = 'the stripped block is BYTE-IDENTICAL to pristine';

/// <summary>Whether a shape is stripped back (all but the two fallback shapes).</summary>
function Stripped(const pNm: string): Boolean;
begin
  Result:= (pNm <> 'FencedRemarksTailValue') and (pNm <> 'MarkedReturnsTail');
end;

/// <summary>Whether a shape's stripped block is pinned byte-identical.</summary>
function ByteShape(const pNm: string): Boolean;
begin
  Result:= (pNm = 'MultiLineExample') or (pNm = 'TrailingProseBesideSince') or (pNm = 'FullyModeledControl');
end;

/// <summary>Every check id in runner order.</summary>
function AllIds: TArray<string>;
begin
  Result:= nil;
  for var Nm: string in SHAPES do
    Result:= Result + [IdCycle1(Nm), IdFixed(Nm), IdNoEdit2(Nm), IdNoEdit3(Nm), IdFacts(Nm)];
  Result:= Result + [
    'L1a ValueBesideSummary: the unmodeled <value> line survives VERBATIM',
    'L1a ValueBesideSummary: it appears EXACTLY once (preserved, not duplicated)',
    'L1a ValueBesideSummary: the real <summary> is still there too',
    'L1b ParaWithInlineSee: the whole <para> line survives VERBATIM, inline <see cref> included',
    'L1b ParaWithInlineSee: the author prose around the inline tag is NOT mangled',
    'L1b ParaWithInlineSee: the inline <see cref> is NOT hoisted into a fabricated standalone entry',
    'L1b ParaWithInlineSee: the real <summary> is still there too',
    'L2 MultiLineExample: the four example lines survive as a contiguous run with EXACT indentation',
    'L2 MultiLineExample: the open tag is NOT folded onto the first content line',
    'L3 TrailingProseBesideSince: the whole line survives VERBATIM, trailing prose included',
    'L3 TrailingProseBesideSince: no FABRICATED empty <summary></summary> appears',
    'L3 TrailingProseBesideSince: the <since> is not ALSO re-emitted as a separate tag',
    'CONTROL FullyModeledControl: <summary> preserved verbatim',
    'CONTROL FullyModeledControl: <param> preserved verbatim',
    'CONTROL FullyModeledControl: <returns> preserved verbatim',
    'CONTROL FullyModeledControl: each modeled tag appears EXACTLY once (nothing carried through twice)',
    'CONTROL FullyModeledControl: exactly the pristine tag lines plus ONE facts <remarks> block'];
  for var Nm: string in MASK_SHAPES do
    Result:= Result + [IdMask(Nm, MASK_ONE), IdMask(Nm, MASK_TWICE), IdMask(Nm, MASK_SUMMARY)];
  Result:= Result + [
    'MASK AttributedRemarks: the engine still writes its OWN facts <remarks> beside the attributed one (pinned consequence)',
    'FENCE FencedRemarksTailValue: EXACTLY ONE <remarks> element (no duplicate beside a frozen copy)',
    'FENCE FencedRemarksTailValue: the stale ghost fact is GONE (facts are still maintained, not frozen)',
    'FENCE FencedRemarksTailValue: the regenerated fence names the REAL caller',
    'FENCE FencedRemarksTailValue: exactly ONE facts fence',
    'FENCE FencedRemarksTailValue: the hand-written <summary> is untouched',
    'FENCE FencedRemarksTailValue: PINNED FALLBACK -- the unmodeled tail is NOT preserved (pre-T3f behaviour; see the task report)',
    'MARKED MarkedReturnsTail: EXACTLY ONE <returns> element (no duplicate beside a frozen copy)',
    'MARKED MarkedReturnsTail: the stale marked text is GONE (the engine still regenerates it)',
    'MARKED MarkedReturnsTail: the regenerated <returns> carries the freshly mined case',
    'MARKED MarkedReturnsTail: PINNED FALLBACK -- the hand tail is NOT preserved (pre-T3f behaviour; see the task report)',
    'MARKED MarkedReturnsTail: the hand-written <summary> is untouched'];
  for var Nm: string in SHAPES do
    if Stripped(Nm) then
      Result:= Result + [IdStrip(Nm, STRIP_BACK), IdStrip(Nm, STRIP_RESIDUE), IdStrip(Nm, STRIP_WRAPPER)];
  for var Nm: string in SHAPES do
    if ByteShape(Nm) then Result:= Result + [IdStrip(Nm, STRIP_BYTES)];
  for var Nm: string in SHAPES do
    Result:= Result + [IdAscii(Nm)];
end;

/// <summary>Runs the three apply cycles of one shape (reindex, apply, hash each time).</summary>
function Sweep(const pNm: string; var pWorks: TArray<string>): TShape;
begin
  Result:= Default(TShape);
  Result.Name:= pNm;
  Result.Work:= TFX.Stage('t5resid' + pNm.Substring(0, 6), [FX], Result.Src);  // dl:ok magic-literal@d818 -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
  pWorks:= pWorks + [Result.Work];
  Result.Target:= Result.Src + '\residual_lines.pas';
  Result.Db:= Result.Work + '\q.sqlite';
  Result.Md5s:= [Md5Of(Result.Target)];
  for var Cycle: Integer:= 1 to CYCLES do
  begin
    TD1.Idx(Result.Src, Result.Db, Result.Work);
    var J: string:= TD1.Spawn(['document', '--qname', 'residual_lines.' + pNm, '--db', Result.Db, '--apply', '--json'], Result.Work).StdOut.Replace(#10, ' ');
    var A: string:= '?';
    var M: TMatch:= TRegEx.Match(J, '"action":"(\w+)"');
    if M.Success then A:= M.Groups[1].Value;
    M:= TRegEx.Match(J, '"edits":(\d+)');
    if M.Success then A:= A + '/' + M.Groups[1].Value;
    Result.Actions:= Result.Actions + [A];
    Result.Md5s:= Result.Md5s + [Md5Of(Result.Target)];
  end;
  Result.Block:= BlockLines(TD1.Lines(TD1.Get(Result.Target)), DeclOf(pNm));
end;

procedure TDLT5as3ResidualLinesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Pristine: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
  var Res: TDictionary<string, TShape>:= TDictionary<string, TShape>.Create;
  try
    var PrisLines: TArray<string>:= TD1.Lines(TD1.Get(TFX.Fixture(FX)));
    for var Nm: string in SHAPES do
      Pristine.Add(Nm, BlockLines(PrisLines, DeclOf(Nm)));
    for var Nm: string in SHAPES do
    begin
      var R: TShape:= Sweep(Nm, FWorks);
      Res.Add(Nm, R);
      FRec.Add(IdCycle1(Nm), TRegEx.IsMatch(R.Actions[0], '^extended/', [roIgnoreCase]), 'actual=' + R.Actions[0]);
      FRec.Add(IdFixed(Nm), (R.Md5s[1] = R.Md5s[2]) and (R.Md5s[2] = R.Md5s[3]), 'md5=' + JoinL(R.Md5s, ' '));
      FRec.Add(IdNoEdit2(Nm), TRegEx.IsMatch(R.Actions[1], '/0$'), JoinL(R.Actions, ' '));
      FRec.Add(IdNoEdit3(Nm), TRegEx.IsMatch(R.Actions[2], '/0$'), JoinL(R.Actions, ' '));
      FRec.Add(IdFacts(Nm), TRegEx.IsMatch(JoinL(R.Block, #10), '(?s)<!-- drag-lint:auto BEGIN -->.*Called from:.*residual_lines\.Calls', [roIgnoreCase]), JoinL(R.Block, ' | '));
    end;
    var B: TArray<string>:= Res['ValueBesideSummary'].Block;
    var D: string:= JoinL(B, ' | ');
    FRec.Add('L1a ValueBesideSummary: the unmodeled <value> line survives VERBATIM', Has(B, '/// <value>Hand-written value tag; unmodeled, must survive verbatim.</value>'), D);
    var ValueLines: Integer:= 0;
    for var L: string in B do
      if TD1.M(L, TRegEx.Escape('<value>Hand-written value tag')) then Inc(ValueLines);
    FRec.Add('L1a ValueBesideSummary: it appears EXACTLY once (preserved, not duplicated)', ValueLines = 1, D);
    FRec.Add('L1a ValueBesideSummary: the real <summary> is still there too', Has(B, '/// <summary>Has a real summary alongside an unmodeled tag.</summary>'), D);
    B:= Res['ParaWithInlineSee'].Block;
    D:= JoinL(B, ' | ');
    FRec.Add('L1b ParaWithInlineSee: the whole <para> line survives VERBATIM, inline <see cref> included', Has(B, '/// <para>Body with an inline <see cref="residual_lines.CallsParaWithInlineSee"/> reference.</para>'), D);
    FRec.Add('L1b ParaWithInlineSee: the author prose around the inline tag is NOT mangled', not TD1.M(JoinL(B, #10), 'Body with an inline\s+reference'), D);
    FRec.Add('L1b ParaWithInlineSee: the inline <see cref> is NOT hoisted into a fabricated standalone entry', Occ(JoinL(B, #10), '<see cref="residual_lines.CallsParaWithInlineSee"/>') = 1, D);
    FRec.Add('L1b ParaWithInlineSee: the real <summary> is still there too', Has(B, '/// <summary>Real summary, so the region reaches the repair path.</summary>'), D);
    B:= Res['MultiLineExample'].Block;
    D:= JoinL(B, ' | ');
    var Hit: Integer:= -1;
    for var I: Integer:= 0 to Length(B) - Length(Want) do
    begin
      var Ok: Boolean:= True;
      for var K: Integer:= 0 to High(Want) do
        if B[I + K] <> Want[K] then
        begin
          Ok:= False;
          Break;
        end;
      if Ok then
      begin
        Hit:= I;
        Break;
      end;
    end;
    FRec.Add('L2 MultiLineExample: the four example lines survive as a contiguous run with EXACT indentation', Hit >= 0, D);
    FRec.Add('L2 MultiLineExample: the open tag is NOT folded onto the first content line', not TD1.M(JoinL(B, #10), TRegEx.Escape('<example>Foo')), D);
    B:= Res['TrailingProseBesideSince'].Block;
    D:= JoinL(B, ' | ');
    FRec.Add('L3 TrailingProseBesideSince: the whole line survives VERBATIM, trailing prose included', Has(B, '/// <since>1.0</since> Trailing prose the author wrote.'), D);
    FRec.Add('L3 TrailingProseBesideSince: no FABRICATED empty <summary></summary> appears', not TD1.M(JoinL(B, #10), TRegEx.Escape('<summary></summary>')), D);
    FRec.Add('L3 TrailingProseBesideSince: the <since> is not ALSO re-emitted as a separate tag', Occ(JoinL(B, #10), '<since>1.0</since>') = 1, D);
    B:= Res['FullyModeledControl'].Block;
    D:= JoinL(B, ' | ');
    var BT: string:= JoinL(B, #10);
    FRec.Add('CONTROL FullyModeledControl: <summary> preserved verbatim', Has(B, '/// <summary>Plain, fully modeled comment; nothing here is residual.</summary>'), D);
    FRec.Add('CONTROL FullyModeledControl: <param> preserved verbatim', Has(B, '/// <param name="AValue">The input value.</param>'), D);
    FRec.Add('CONTROL FullyModeledControl: <returns> preserved verbatim', Has(B, '/// <returns>The doubled value.</returns>'), D);
    FRec.Add('CONTROL FullyModeledControl: each modeled tag appears EXACTLY once (nothing carried through twice)',
      (TT53.Count(BT, '<summary>') = 1) and (TT53.Count(BT, '<param ') = 1) and (TT53.Count(BT, '<returns>') = 1), D);
    var Kept: Integer:= 0;
    for var L: string in B do
      if not TD1.M(L, '<remarks>|</remarks>|drag-lint:auto|Called from:|Returns:|Used in units:|Calls:|^\s*///\s*(<para>)?(Pure|Effect-free \(proven\))(</para>)?\s*$') then Inc(Kept);
    FRec.Add('CONTROL FullyModeledControl: exactly the pristine tag lines plus ONE facts <remarks> block', Kept = Length(Pristine['FullyModeledControl']), D);
    for var Mi: Integer:= 0 to High(MASK_SHAPES) do
    begin
      var Nm: string:= MASK_SHAPES[Mi];
      B:= Res[Nm].Block;
      D:= JoinL(B, ' | ');
      FRec.Add(IdMask(Nm, MASK_ONE), Has(B, MaskLine[Mi]), D);
      FRec.Add(IdMask(Nm, MASK_TWICE), CountEq(B, MaskLine[Mi]) = 1, D);
      FRec.Add(IdMask(Nm, MASK_SUMMARY), TD1.M(JoinL(B, #10), '<summary>Real summary'), D);
    end;
    B:= Res['AttributedRemarks'].Block;
    FRec.Add('MASK AttributedRemarks: the engine still writes its OWN facts <remarks> beside the attributed one (pinned consequence)', TT53.Count(JoinL(B, #10), '<remarks') = 2, JoinL(B, ' | '));
    B:= Res['FencedRemarksTailValue'].Block;
    D:= JoinL(B, ' | ');
    BT:= JoinL(B, #10);
    FRec.Add('FENCE FencedRemarksTailValue: EXACTLY ONE <remarks> element (no duplicate beside a frozen copy)', TT53.Count(BT, '<remarks>') = 1, D);
    FRec.Add('FENCE FencedRemarksTailValue: the stale ghost fact is GONE (facts are still maintained, not frozen)', not TD1.M(BT, 'STALE_GHOST'), D);
    FRec.Add('FENCE FencedRemarksTailValue: the regenerated fence names the REAL caller', TD1.M(BT, 'Called from:.*residual_lines\.CallsFencedRemarksTailValue'), D);
    FRec.Add('FENCE FencedRemarksTailValue: exactly ONE facts fence', Occ(BT, '<!-- drag-lint:auto BEGIN -->') = 1, D);
    FRec.Add('FENCE FencedRemarksTailValue: the hand-written <summary> is untouched', Has(B, '/// <summary>Has a LIVE facts fence with an unmodeled tail on its close line.</summary>'), D);
    FRec.Add('FENCE FencedRemarksTailValue: PINNED FALLBACK -- the unmodeled tail is NOT preserved (pre-T3f behaviour; see the task report)', not TD1.M(BT, 'tail value'), D);
    B:= Res['MarkedReturnsTail'].Block;
    D:= JoinL(B, ' | ');
    BT:= JoinL(B, #10);
    FRec.Add('MARKED MarkedReturnsTail: EXACTLY ONE <returns> element (no duplicate beside a frozen copy)', TT53.Count(BT, '<returns>') = 1, D);
    FRec.Add('MARKED MarkedReturnsTail: the stale marked text is GONE (the engine still regenerates it)', not TD1.M(BT, 'STALE cases'), D);
    FRec.Add('MARKED MarkedReturnsTail: the regenerated <returns> carries the freshly mined case', TD1.M(BT, TRegEx.Escape('<returns><!-- drag-lint:auto -->Integer -- Observed: 42.</returns>')), D);
    FRec.Add('MARKED MarkedReturnsTail: PINNED FALLBACK -- the hand tail is NOT preserved (pre-T3f behaviour; see the task report)', not TD1.M(BT, 'hand tail'), D);
    FRec.Add('MARKED MarkedReturnsTail: the hand-written <summary> is untouched', Has(B, '/// <summary>Has an engine-marked returns with a hand-written tail outside it.</summary>'), D);
    for var Nm: string in SHAPES do
    begin
      if not Stripped(Nm) then Continue;
      var R: TShape:= Res[Nm];
      TD1.Idx(R.Src, R.Db, R.Work);
      TD1.Spawn(['document', '--qname', 'residual_lines.' + Nm, '--db', R.Db, '--strip', '--apply'], R.Work);
      var After: TArray<string>:= BlockLines(TD1.Lines(TD1.Get(R.Target)), DeclOf(Nm));
      var Missing: string:= '';
      var MissN: Integer:= 0;
      for var L: string in Pristine[Nm] do
        if not Has(After, L) then
        begin
          Inc(MissN);
          Missing:= Missing + (if Missing = '' then '' else ' | ') + L;
        end;
      FRec.Add(IdStrip(Nm, STRIP_BACK), MissN = 0, 'missing=' + Missing);
      FRec.Add(IdStrip(Nm, STRIP_RESIDUE), not TD1.M(JoinL(After, #10), 'drag-lint:auto'), JoinL(After, ' | '));
      FRec.Add(IdStrip(Nm, STRIP_WRAPPER), not TD1.M(JoinL(After, #10), '<remarks>'), JoinL(After, ' | '));
      if ByteShape(Nm) then
        FRec.Add(IdStrip(Nm, STRIP_BYTES), JoinL(After, #10) = JoinL(Pristine[Nm], #10), 'pristine=[' + JoinL(Pristine[Nm], ' | ') + '] after=[' + JoinL(After, ' | ') + ']');
    end;
    for var Nm: string in SHAPES do
    begin
      var Bad: string:= '';
      for var L: string in TD1.Lines(TD1.Get(Res[Nm].Target)) do
        if TRegEx.IsMatch(L, '^\s*///') then
          for var Ch: Char in L do
            if Ord(Ch) > MAX_ASCII then
            begin
              Bad:= Bad + L + ' | ';
              Break;
            end;
      FRec.Add(IdAscii(Nm), Bad = '', Bad);
    end;
  finally
    Res.Free;
    Pristine.Free;
  end;
end;

procedure TDLT5as3ResidualLinesTest.TearDownFixture;
begin
  for var W: string in FWorks do
    TDLWorkDir.Drop(W);
  FRec.Free;
end;

procedure TDLT5as3ResidualLinesTest.ResidualCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('ResidualCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT5as3ResidualLinesTest);

end.
