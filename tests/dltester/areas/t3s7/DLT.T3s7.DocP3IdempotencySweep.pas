unit DLT.T3s7.DocP3IdempotencySweep;

/// <summary>Twin of run_doc_p3_idempotency_sweep.ps1 (Auto-Document phase 3, task 3b round 4): the binding acceptance criterion for `document --apply` is that a SECOND apply is a zero-byte diff. SWEEP A (preserve_tags.pas) and SWEEP B (idempotency_shapes.pas) apply the whole unit three times with a reindex before each cycle and assert the md5 fixed points (whole file and every symbol's own doc block); SWEEP C applies --qname-scoped to every symbol of idempotency_shapes.pas in its own scratch copy (six named shapes that used to grow without bound, two controls, the non-destructive and not-over-broad guards, the gapped twin); SWEEP D pins the two formerly unstable shapes now fixed by T3h, including the --strip round trip.</summary>
/// <remarks>54 runner checks -> 54 tests, 1:1 (ids = the runner's Check names; the per-shape ids are built from the shape name by the same functions the checks use). Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go): the checks depend on a fresh process per index / document run. The runner's DlSqlite reads of `symbols` become `sql --json` (TT3.Sql); the fixtures tests\autodoc\fixtures\docp3\preserve_tags.pas and idempotency_shapes.pas are copied into scratch folders under the run root (the runner used C:\TEMP). Whole-file md5s use the first 8 hex characters like the runner. Category t3s7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_doc_p3_idempotency_sweep.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s7')]
  TDLT3s7DocP3IdempotencySweepTest = class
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
    procedure T1IdempotencyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  /// <summary>The six shapes the round-4 review measured as growing without bound (their cycle-1 action is pinned to 'extended').</summary>
  CRITICAL_SHAPES: array[0..5] of string = ('EmptyRemarksOnly', 'WhitespaceRemarksOnly', 'TwoLineRemarksOnly', 'SincePlusEmptyRemarks', 'ExamplePlusEmptyRemarks', 'SeeAlsoPlusEmptyRemarks');
  /// <summary>The two convergent controls (already stable before the round-4 guard).</summary>
  CONTROL_SHAPES: array[0..1] of string = ('SummaryPlusEmptyRemarks', 'ExceptionPlusEmptyRemarks');
  /// <summary>The two formerly unstable shapes of SWEEP D (fixed by T3h).</summary>
  KNOWN_SHAPES: array[0..1] of string = ('DeprecatedWithNestedReturns', 'ExampleWithNestedRemarks');
  CYCLES = 3;
  /// <summary>Hex characters of an MD5 the runner compares (8 = 32 bits, enough for hashes checked against each other within one run).</summary>
  HASH_PREFIX_LEN = 8;
  /// <summary>Largest ASCII code the runner accepts in an emitted /// line (a code above 126 is flagged).</summary>
  MAX_ASCII = 126;

type
  /// <summary>Result of a whole-unit sweep (3 apply cycles, a reindex before each).</summary>
  TUnitSweep = record
    Target: string;
    FileMd5: TArray<string>;
    Actions: TArray<string>;
    Blocks: array[0..CYCLES - 1] of TDictionary<string, string>;
    Symbols: TArray<string>;
    /// <summary>Creates the three per-cycle block maps.</summary>
    procedure Init;
    /// <summary>Frees the block maps (safe on a default record).</summary>
    procedure Done;
  end;

  /// <summary>Result of a --qname sweep (3 apply cycles in an isolated scratch copy).</summary>
  TQSweep = record
    Scratch: string;
    Target: string;
    Db: string;
    Sizes: TArray<Int64>;
    Md5s: TArray<string>;
    Actions: TArray<string>;
  end;

procedure TUnitSweep.Init;
begin
  for var I: Integer:= 0 to CYCLES - 1 do
    Blocks[I]:= TDictionary<string, string>.Create;
end;

procedure TUnitSweep.Done;
begin
  for var I: Integer:= 0 to CYCLES - 1 do
    Blocks[I].Free;
end;

/// <summary>First 8 hex characters of the MD5 of a file (the runner's Get-FileMd5).</summary>
function FileMd5(const pPath: string): string;
begin
  Result:= Copy(THashMD5.GetHashStringFromFile(pPath), 1, HASH_PREFIX_LEN);
end;

/// <summary>First 8 hex characters of the MD5 of a string (the runner's Get-StrMd5).</summary>
function StrMd5(const pText: string): string;
begin
  Result:= Copy(THashMD5.GetHashString(pText), 1, HASH_PREFIX_LEN);
end;

/// <summary>Stdout lines joined with one space (the runner's `-join ' '`).</summary>
function JoinOut(const pText: string): string;
begin
  Result:= string.Join(' ', pText.Replace(#13#10, #10).TrimRight([#10]).Split([#10]));
end;

/// <summary>The contiguous run of ///-prefixed lines immediately above a 1-based declaration line, per-line trimmed, joined with LF; tolerates one blank line before the scan.</summary>
function DocBlockAtLine(const pLines: TArray<string>; pDeclLine1: Integer): string;
begin
  Result:= '';
  var I: Integer:= pDeclLine1 - 2;
  if (I < 0) or (I > High(pLines)) then
    Exit;
  if Trim(pLines[I]) = '' then
    Dec(I);
  while (I >= 0) and C4Rx(pLines[I], '^\s*///') do
  begin
    Result:= Trim(pLines[I]) + (if Result = '' then '' else #10) + Result;
    Dec(I);
  end;
end;

/// <summary>The qualified names of every symbol the index holds for the files ending in pSuffix, with start lines, ordered by start line.</summary>
function SymbolsOf(pFx: TC4Fx; const pDb, pSuffix: string; out pLines: TArray<Integer>): TArray<string>;
begin
  Result:= nil;
  pLines:= nil;
  var Q: string:= 'select s.qualified_name, min(s.start_line) as sl from symbols s join files f on f.id = s.file_id where f.path like ''%' + pSuffix.Replace('''', '''''') +
    ''' group by s.qualified_name order by sl';
  var R: TTwinRows:= TT3.Sql(pFx, pDb, Q);
  for var I: Integer:= 0 to R.Count - 1 do
  begin
    var N: string:= R.Cell(I, 'qualified_name');
    Result:= Result + [(if N = '' then 'None' else N)];
    pLines:= pLines + [StrToIntDef(R.Cell(I, 'sl'), 0)];
  end;
end;

/// <summary>Three apply cycles over a whole unit, reindexing before each (the runner's Invoke-UnitSweep).</summary>
function UnitSweep(pFx: TC4Fx; const pFixture, pScratchName, pSuffix: string): TUnitSweep;
begin
  Result:= Default(TUnitSweep);
  Result.Init;
  var Scratch: string:= pFx.P(pScratchName);
  TDirectory.CreateDirectory(Scratch);
  Result.Target:= TPath.Combine(Scratch, TPath.GetFileName(pFixture));
  var Db: string:= TPath.Combine(Scratch, 'sweep.sqlite');
  TFile.Copy(pFixture, Result.Target, True);
  Result.FileMd5:= [FileMd5(Result.Target)];
  for var Cycle: Integer:= 1 to CYCLES do
  begin
    TT3.Go(pFx, ['index', Scratch, '--db', Db]);
    Result.Actions:= Result.Actions + [JoinOut(TT3.Go(pFx, ['document', '--unit', Result.Target, '--db', Db, '--apply', '--json']).StdOut)];
    TT3.Go(pFx, ['index', Scratch, '--db', Db]);
    var Lines: TArray<Integer>;
    var Syms: TArray<string>:= SymbolsOf(pFx, Db, pSuffix, Lines);
    if Cycle = 1 then
      Result.Symbols:= Syms;
    var Text: TArray<string>:= TFile.ReadAllLines(Result.Target);
    for var I: Integer:= 0 to High(Syms) do
      Result.Blocks[Cycle - 1].AddOrSetValue(Syms[I], StrMd5(DocBlockAtLine(Text, Lines[I])));
    Result.FileMd5:= Result.FileMd5 + [FileMd5(Result.Target)];
  end;
end;

/// <summary>The block md5 of a symbol in one cycle; a symbol the cycle did not hold reads as the runner's $null (an unlikely marker text here).</summary>
function BlockOf(const pS: TUnitSweep; pCycle: Integer; const pName: string): string;
begin
  if not pS.Blocks[pCycle].TryGetValue(pName, Result) then
    Result:= '<null>';
end;

/// <summary>Three --qname-scoped apply cycles in an isolated scratch copy (the runner's Invoke-QNameSweep).</summary>
function QNameSweep(pFx: TC4Fx; const pFixture, pScratchRoot, pQName, pSlug: string): TQSweep;
begin
  Result.Scratch:= TPath.Combine(pScratchRoot, pSlug);
  TDirectory.CreateDirectory(Result.Scratch);
  Result.Target:= TPath.Combine(Result.Scratch, TPath.GetFileName(pFixture));
  Result.Db:= TPath.Combine(Result.Scratch, 'q.sqlite');
  TFile.Copy(pFixture, Result.Target, True);
  Result.Sizes:= [TFile.GetSize(Result.Target)];
  Result.Md5s:= [FileMd5(Result.Target)];
  Result.Actions:= nil;
  for var Cycle: Integer:= 1 to CYCLES do
  begin
    TT3.Go(pFx, ['index', Result.Scratch, '--db', Result.Db]);
    var J: string:= JoinOut(TT3.Go(pFx, ['document', '--qname', pQName, '--db', Result.Db, '--apply', '--json']).StdOut);
    var A: string:= '?';
    var M: TMatch:= TRegEx.Match(J, '"action":"(\w+)"');
    if M.Success then
      A:= M.Groups[1].Value;
    M:= TRegEx.Match(J, '"edits":(\d+)');
    if M.Success then
      A:= A + '/' + M.Groups[1].Value;
    Result.Actions:= Result.Actions + [A];
    Result.Sizes:= Result.Sizes + [TFile.GetSize(Result.Target)];
    Result.Md5s:= Result.Md5s + [FileMd5(Result.Target)];
  end;
end;

/// <summary>Whether the file has an emitted /// line with a character above 126.</summary>
function NonAsciiDocLines(const pPath: string): string;
begin
  Result:= '';
  for var L: string in TFile.ReadAllLines(pPath) do
    if C4Rx(L, '^\s*///') then
      for var Ch: Char in L do
        if Ord(Ch) > MAX_ASCII then
        begin
          Result:= Result + (if Result = '' then '' else ' | ') + L;
          Break;
        end;
end;

/// <summary>Comma-joined list.</summary>
function CommaJoin(const pList: TArray<string>): string;
begin
  Result:= string.Join(',', pList);
end;

function IdCritFixed(const pNm: string): string;
begin
  Result:= 'SWEEP C CRITICAL: ' + pNm + ' reaches a fixed point (c2 == c3, no unbounded growth)';
end;

function IdCritNoEdit(const pNm: string): string;
begin
  Result:= 'SWEEP C CRITICAL: ' + pNm + ' cycle-2 apply makes NO edit';
end;

function IdBranch(const pNm, pAction: string): string;
begin
  Result:= 'SWEEP C BRANCH: ' + pNm + ' cycle-1 action is pinned (' + pAction + ')';
end;

function IdControl(const pNm: string): string;
begin
  Result:= 'SWEEP C CONTROL: ' + pNm + ' still converges at cycle 1 (repair branch, unperturbed)';
end;

function IdDConverges(const pNm: string): string;
begin
  Result:= 'SWEEP D: ' + pNm + ' CONVERGES (md5 c2 == c3)';
end;

function IdDSame(const pNm: string): string;
begin
  Result:= 'SWEEP D FIXED (T3h): ' + pNm + ' cycle 2 is IDENTICAL to cycle 1 -- the disclosed residue is gone';
end;

function IdDNoEdit(const pNm: string): string;
begin
  Result:= 'SWEEP D FIXED (T3h): ' + pNm + ' cycle-2 apply makes NO edit';
end;

function IdDStrip(const pNm: string): string;
begin
  Result:= 'SWEEP D FIXED (T3h): ' + pNm + ' --strip RESTORES the pristine bytes -- the round-trip holds';
end;

/// <summary>Records the checks of one whole-unit sweep that SWEEP A and B share in form.</summary>
procedure UnitChecks(pRec: TC4Rec; const pTag: string; const pS: TUnitSweep; const pStripPrefix: string; pCycle2NoEdit: Boolean; pAllFromCycle1: Boolean);
begin
  pRec.Add(pTag + ': symbols enumerated from the index', Length(pS.Symbols) > 0, 'count=' + IntToStr(Length(pS.Symbols)));
  pRec.Add(pTag + ': whole-file md5 is a FIXED POINT from cycle 2 (c2 == c3)', pS.FileMd5[2] = pS.FileMd5[3], 'c2=' + pS.FileMd5[2] + ' c3=' + pS.FileMd5[3]);
  if pCycle2NoEdit then
    pRec.Add(pTag + ': cycle-2 apply reports no edits (the binding criterion: a 2nd apply is a zero-byte diff)', C4Rx(pS.Actions[1], '"edits":0'), pS.Actions[1])
  else
    pRec.Add(pTag + ': whole-file md5 is a fixed point from cycle ONE (c1 == c2)', pS.FileMd5[1] = pS.FileMd5[2], 'c1=' + pS.FileMd5[1] + ' c2=' + pS.FileMd5[2]);
  pRec.Add(pTag + ': cycle-3 apply reports no edits', C4Rx(pS.Actions[2], '"edits":0'), pS.Actions[2]);
  var Unstable: TArray<string>:= nil;
  var Late: TArray<string>:= nil;
  for var N: string in pS.Symbols do
  begin
    if BlockOf(pS, 1, N) <> BlockOf(pS, 2, N) then
      Unstable:= Unstable + [N];
    if BlockOf(pS, 0, N) <> BlockOf(pS, 1, N) then
      Late:= Late + [(if pStripPrefix = '' then N else TRegEx.Replace(N, '^' + TRegEx.Escape(pStripPrefix), ''))];
  end;
  pRec.Add(pTag + ': EVERY symbol block is a fixed point from cycle 2', Length(Unstable) = 0, 'unstable=' + CommaJoin(Unstable));
  if pAllFromCycle1 then
    pRec.Add(pTag + ': EVERY symbol block is a fixed point from cycle 1 (nothing settles late)', Length(Late) = 0, 'settles-late=' + CommaJoin(Late))
  else
  begin
    TArray.Sort<string>(Late, TIStringComparer.Ordinal);
    pRec.Add(pTag + ': the set of symbols that settle at cycle 2 is EXACTLY the pinned set', Length(Late) = 0,
      'actual=' + CommaJoin(Late) + '  pinned=  (a NEW name here is a new non-idempotent shape; a name DISAPPEARING is an improvement -- update the pin)');
  end;
end;

procedure TDLT3s7DocP3IdempotencySweepTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s7idem');
  try
    var FxPreserve: string:= TDLPaths.Repo('tests\autodoc\fixtures\docp3\preserve_tags.pas');
    var FxShapes: string:= TDLPaths.Repo('tests\autodoc\fixtures\docp3\idempotency_shapes.pas');
    // ---- SWEEP A -- preserve_tags.pas, whole-unit apply ----
    var A: TUnitSweep:= UnitSweep(Fx, FxPreserve, 'sweep_preserve', 'preserve_tags.pas');
    var B: TUnitSweep:= Default(TUnitSweep);
    try
      UnitChecks(FRec, 'SWEEP A', A, 'preserve_tags.', False, False);
      // ---- SWEEP B -- idempotency_shapes.pas, whole-unit apply ----
      B:= UnitSweep(Fx, FxShapes, 'sweep_shapes', 'idempotency_shapes.pas');
      UnitChecks(FRec, 'SWEEP B', B, '', True, True);
      // ---- SWEEP C -- idempotency_shapes.pas, --qname-scoped, one scratch per symbol ----
      var CRoot: string:= Fx.P('sweep_qname');
      var ProbeDir: string:= TPath.Combine(CRoot, '_probe');
      TDirectory.CreateDirectory(ProbeDir);
      TFile.Copy(FxShapes, TPath.Combine(ProbeDir, TPath.GetFileName(FxShapes)), True);
      var ProbeDb: string:= TPath.Combine(CRoot, 'probe.sqlite');
      TT3.Go(Fx, ['index', ProbeDir, '--db', ProbeDb]);
      var SLines: TArray<Integer>;
      var ShapeSyms: TArray<string>:= SymbolsOf(Fx, ProbeDb, 'idempotency_shapes.pas', SLines);
      FRec.Add('SWEEP C: symbols enumerated from the index', Length(ShapeSyms) > 0, 'count=' + IntToStr(Length(ShapeSyms)));
      var CUnstable: TArray<string>:= nil;
      var CRes: TDictionary<string, TQSweep>:= TDictionary<string, TQSweep>.Create;
      try
        var Slug: Integer:= 0;
        for var S: string in ShapeSyms do
        begin
          Inc(Slug);
          var R: TQSweep:= QNameSweep(Fx, FxShapes, CRoot, S, Format('s%.2d', [Slug]));
          CRes.AddOrSetValue(S, R);
          if R.Md5s[2] <> R.Md5s[3] then
            CUnstable:= CUnstable + [S];
        end;
        FRec.Add('SWEEP C: EVERY symbol reaches a fixed point from cycle 2 under --qname-scoped apply', Length(CUnstable) = 0, 'unstable=' + CommaJoin(CUnstable));
        for var Nm: string in CRITICAL_SHAPES do
        begin
          var R: TQSweep;
          if not CRes.TryGetValue('idempotency_shapes.' + Nm, R) then
          begin
            FRec.Add('SWEEP C: ' + Nm + ' present in the sweep', False);
            Continue;
          end;
          FRec.Add(IdCritFixed(Nm), R.Md5s[2] = R.Md5s[3], 'sizes=' + string.Join('->', [IntToStr(R.Sizes[0]), IntToStr(R.Sizes[1]), IntToStr(R.Sizes[2]), IntToStr(R.Sizes[3])]) + ' actions=' + string.Join(' ', R.Actions));
          FRec.Add(IdCritNoEdit(Nm), C4Rx(R.Actions[1], '/0$'), string.Join(' ', R.Actions));
          FRec.Add(IdBranch(Nm, 'extended'), R.Actions[0].StartsWith('extended/'), 'actual=' + R.Actions[0]);
        end;
        for var Nm: string in CONTROL_SHAPES do
        begin
          var R: TQSweep;
          if not CRes.TryGetValue('idempotency_shapes.' + Nm, R) then
          begin
            FRec.Add('SWEEP C: ' + Nm + ' present in the sweep', False);
            Continue;
          end;
          FRec.Add(IdControl(Nm), (R.Md5s[1] = R.Md5s[2]) and (R.Md5s[2] = R.Md5s[3]), 'sizes=' + IntToStr(R.Sizes[0]) + '->' + IntToStr(R.Sizes[1]) + '->' + IntToStr(R.Sizes[2]) + '->' + IntToStr(R.Sizes[3]));
          FRec.Add(IdBranch(Nm, 'extended'), R.Actions[0].StartsWith('extended/'), 'actual=' + R.Actions[0]);
        end;
        // Non-destructiveness: the guard suppresses a duplicate INSERT, never a delete+reinsert that cannot represent <value>.
        var RVal: TQSweep;
        if not CRes.TryGetValue('idempotency_shapes.ValuePlusEmptyRemarks', RVal) then
          FRec.Add('SWEEP C: ValuePlusEmptyRemarks present in the sweep', False)
        else
        begin
          FRec.Add('SWEEP C NON-DESTRUCTIVE: ValuePlusEmptyRemarks reaches a fixed point', RVal.Md5s[2] = RVal.Md5s[3], 'sizes=' + IntToStr(RVal.Sizes[0]) + '->' + IntToStr(RVal.Sizes[3]));
          var ValTxt: string:= TFile.ReadAllText(RVal.Target);
          FRec.Add('SWEEP C NON-DESTRUCTIVE: the unmodeled hand-written <value> tag SURVIVES all 3 cycles',
            ValTxt.Contains('<value>Hand-written value tag; unmodeled, must not be destroyed.</value>'));
          FRec.Add('SWEEP C NON-DESTRUCTIVE: the <value> tag appears exactly once (not duplicated either)', C4Occ(ValTxt, '<value>Hand-written value tag') = 1,
            'count=' + IntToStr(C4Occ(ValTxt, '<value>Hand-written value tag')));
        end;
        // Load-bearing in the other direction: the guard must NOT suppress a genuine first insert.
        var RNone: TQSweep;
        if not CRes.TryGetValue('idempotency_shapes.NoCommentAtAll', RNone) then
          FRec.Add('SWEEP C: NoCommentAtAll present in the sweep', False)
        else
        begin
          FRec.Add('SWEEP C GUARD NOT OVER-BROAD: NoCommentAtAll GAINS a comment on cycle 1', (RNone.Actions[0] = 'created/1') and (RNone.Md5s[1] <> RNone.Md5s[0]), string.Join(' ', RNone.Actions));
          FRec.Add('SWEEP C GUARD NOT OVER-BROAD: ...and is then a fixed point from cycle 2', RNone.Md5s[2] = RNone.Md5s[3], 'sizes=' + IntToStr(RNone.Sizes[0]) + '->' + IntToStr(RNone.Sizes[3]));
          var NoneTxt: string:= TFile.ReadAllText(RNone.Target);
          FRec.Add('SWEEP C GUARD NOT OVER-BROAD: a real facts block was written for NoCommentAtAll', C4Rx(NoneTxt, 'Called from:.*CallsNoCommentAtAll'));
          FRec.Add('SWEEP C GUARD NOT OVER-BROAD: exactly ONE facts fence for NoCommentAtAll', C4Occ(NoneTxt, '<!-- drag-lint:auto BEGIN -->') = 1);
        end;
        // Gapped twin of the CRITICAL shape.
        var RGap: TQSweep;
        if not CRes.TryGetValue('idempotency_shapes.GappedEmptyRemarks', RGap) then
          FRec.Add('SWEEP C: GappedEmptyRemarks present in the sweep', False)
        else
          FRec.Add('SWEEP C GAPPED: GappedEmptyRemarks reaches a fixed point', RGap.Md5s[2] = RGap.Md5s[3], 'sizes=' + IntToStr(RGap.Sizes[0]) + '->' + IntToStr(RGap.Sizes[3]));
      finally
        CRes.Free;
      end;
      // Every /// line the sweep produced is 7-bit ASCII (both fixtures, final state).
      var BadA: string:= NonAsciiDocLines(A.Target);
      FRec.Add('SWEEP A: every emitted /// line is 7-bit ASCII', BadA = '', BadA);
      var BadB: string:= NonAsciiDocLines(B.Target);
      FRec.Add('SWEEP B: every emitted /// line is 7-bit ASCII', BadB = '', BadB);
      // ---- SWEEP D -- the two formerly unstable shapes: the pin FLIPPED by T3h ----
      var DRoot: string:= Fx.P('sweep_known');
      for var Nm: string in KNOWN_SHAPES do
      begin
        var R: TQSweep:= QNameSweep(Fx, FxPreserve, DRoot, 'preserve_tags.' + Nm, 'known_' + Nm);
        var Md5s: string:= string.Join(' ', R.Md5s);
        FRec.Add(IdDConverges(Nm), R.Md5s[2] = R.Md5s[3], 'md5=' + Md5s);
        FRec.Add(IdDSame(Nm), R.Md5s[1] = R.Md5s[2], 'md5=' + Md5s);
        FRec.Add(IdDNoEdit(Nm), C4Rx(R.Actions[1], '/0$'), string.Join(' ', R.Actions));
        // THE acceptance criterion: --strip recovers the pristine bytes.
        TT3.Go(Fx, ['index', R.Scratch, '--db', R.Db]);
        TT3.Go(Fx, ['document', '--qname', 'preserve_tags.' + Nm, '--db', R.Db, '--strip', '--apply']);
        var AfterStrip: string:= FileMd5(R.Target);
        FRec.Add(IdDStrip(Nm), AfterStrip = R.Md5s[0], 'pristine=' + R.Md5s[0] + ' afterStrip=' + AfterStrip);
      end;
    finally
      A.Done;
      B.Done;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s7DocP3IdempotencySweepTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s7DocP3IdempotencySweepTest.T1IdempotencyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The 54 check ids in the runner's order (the per-shape ids come from the same functions the checks use).</summary>
function AllIds: TArray<string>;
begin
  Result:= ['SWEEP A: symbols enumerated from the index', 'SWEEP A: whole-file md5 is a FIXED POINT from cycle 2 (c2 == c3)',
    'SWEEP A: whole-file md5 is a fixed point from cycle ONE (c1 == c2)', 'SWEEP A: cycle-3 apply reports no edits',
    'SWEEP A: EVERY symbol block is a fixed point from cycle 2', 'SWEEP A: the set of symbols that settle at cycle 2 is EXACTLY the pinned set',
    'SWEEP B: symbols enumerated from the index', 'SWEEP B: whole-file md5 is a FIXED POINT from cycle 2 (c2 == c3)',
    'SWEEP B: cycle-2 apply reports no edits (the binding criterion: a 2nd apply is a zero-byte diff)', 'SWEEP B: cycle-3 apply reports no edits',
    'SWEEP B: EVERY symbol block is a fixed point from cycle 2', 'SWEEP B: EVERY symbol block is a fixed point from cycle 1 (nothing settles late)',
    'SWEEP C: symbols enumerated from the index', 'SWEEP C: EVERY symbol reaches a fixed point from cycle 2 under --qname-scoped apply'];
  for var Nm: string in CRITICAL_SHAPES do
    Result:= Result + [IdCritFixed(Nm), IdCritNoEdit(Nm), IdBranch(Nm, 'extended')];
  for var Nm: string in CONTROL_SHAPES do
    Result:= Result + [IdControl(Nm), IdBranch(Nm, 'extended')];
  Result:= Result + ['SWEEP C NON-DESTRUCTIVE: ValuePlusEmptyRemarks reaches a fixed point',
    'SWEEP C NON-DESTRUCTIVE: the unmodeled hand-written <value> tag SURVIVES all 3 cycles',
    'SWEEP C NON-DESTRUCTIVE: the <value> tag appears exactly once (not duplicated either)',
    'SWEEP C GUARD NOT OVER-BROAD: NoCommentAtAll GAINS a comment on cycle 1', 'SWEEP C GUARD NOT OVER-BROAD: ...and is then a fixed point from cycle 2',
    'SWEEP C GUARD NOT OVER-BROAD: a real facts block was written for NoCommentAtAll', 'SWEEP C GUARD NOT OVER-BROAD: exactly ONE facts fence for NoCommentAtAll',
    'SWEEP C GAPPED: GappedEmptyRemarks reaches a fixed point', 'SWEEP A: every emitted /// line is 7-bit ASCII', 'SWEEP B: every emitted /// line is 7-bit ASCII'];
  for var Nm: string in KNOWN_SHAPES do
    Result:= Result + [IdDConverges(Nm), IdDSame(Nm), IdDNoEdit(Nm), IdDStrip(Nm)];
end;

initialization
  TC4Registry.Add('T1IdempotencyCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT3s7DocP3IdempotencySweepTest);

end.
