unit DLT.T2c1.ConcatInLoopTypeAware;

/// <summary>With a STORE present, concat-in-loop must not report an accumulation whose target is PROVEN not to be a
/// string (Integer, Double, TArray, aliases, inline vars, var/out params, array-returning functions with nested
/// routines) while string targets, UNKNOWN types and AMBIGUOUS names keep firing; without a store the rule
/// answers from the declaration alone; and lint with and without --db report the same lines.</summary>
/// <remarks>Twin of tests\autotest\run_concat_in_loop_type_aware.ps1 EXCEPT its `lsp --db` surface (an LSP
/// session over stdin is out of the twin scope): the per-surface Checks run on `lint --db` and `lint-all --db`
/// (20 tests, each asserting both surfaces), plus the located / indexed setup checks, the no-store check and the
/// four parity checks (28 tests). Each "must NOT fire" has a "MUST fire" twin in the same fixture so a run that
/// reports nothing, or a rule that was switched off, fails. Category t2c1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_concat_in_loop_type_aware.ps1 twin (lint --db and lint-all --db surfaces).</summary>
  [TestFixture]  // dl:ok high-response@49ff -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c1')]
  TDLT2cConcatTypeAwareTest = class
  strict private
    FWork: string;
    FPas: string;
    FDb: string;
    FIndexExit: Integer;
    FLintDb: TArray<Integer>;
    FLintAll: TArray<Integer>;
    FNoStore: TArray<Integer>;
    FParPas: string;
    FParIndexExit: Integer;
    FParNo: TArray<Integer>;
    FParWith: TArray<Integer>;
    procedure MustFire(const pNeedle, pWhy: string);
    procedure MustNotFire(const pNeedle, pWhy: string);
    procedure AssertBoth(const pLines: TArray<Integer>; const pSurface, pNeedle, pWhy: string; pFire: Boolean);
  public
    /// <summary>Stages, indexes and lints the fixtures once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>All fixture statements are located and the three TArray Fnd statements found.</summary>
    [Test] procedure FixtureStatementsLocated;
    /// <summary>The fixture indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>String target S := S + Item fires (positive control).</summary>
    [Test] procedure StringTargetFires;
    /// <summary>String Result := Result + Piece fires (positive control, Result path).</summary>
    [Test] procedure StringResultFires;
    /// <summary>UNKNOWN type M := M + Y fires (recall kept).</summary>
    [Test] procedure UnknownTypeFires;
    /// <summary>AMBIGUOUS name Acc (string here, Integer elsewhere) fires.</summary>
    [Test] procedure AmbiguousNameFires;
    /// <summary>Integer Total := Total + Count stays silent.</summary>
    [Test] procedure IntegerTargetSilent;
    /// <summary>Double Sum := Sum + D stays silent.</summary>
    [Test] procedure DoubleTargetSilent;
    /// <summary>TArray&lt;Integer&gt; Arr := Arr + AOther stays silent.</summary>
    [Test] procedure ArrayTargetSilent;
    /// <summary>Integer function Result := Result + N stays silent.</summary>
    [Test] procedure IntegerResultSilent;
    /// <summary>INLINE string var InlS := InlS + Item fires (positive control).</summary>
    [Test] procedure InlineStringFires;
    /// <summary>TArray literal append Lit := Lit + [Count] stays silent.</summary>
    [Test] procedure ArrayLiteralAppendSilent;
    /// <summary>INLINE TArray InlA := InlA + [Count] stays silent.</summary>
    [Test] procedure InlineArrayAppendSilent;
    /// <summary>ALIAS-of-TArray Al := Al + AOther stays silent.</summary>
    [Test] procedure AliasArraySilent;
    /// <summary>TArray local / var / out Fnd := Fnd + MakeRows(..) (name reused as string elsewhere) stays silent.</summary>
    [Test] procedure FndArrayLocalVarOutSilent;
    /// <summary>String Fnd := Fnd + Item in the OTHER routine fires (positive control).</summary>
    [Test] procedure FndStringFires;
    /// <summary>TArray&lt;string&gt; function Result := Result + [Item] stays silent.</summary>
    [Test] procedure StringArrayAppendSilent;
    /// <summary>TArray&lt;string&gt; function Result := Result + AItems stays silent.</summary>
    [Test] procedure StringArrayConcatSilent;
    /// <summary>TArray&lt;string&gt; local Rows := Rows + AItems stays silent.</summary>
    [Test] procedure StringArrayLocalSilent;
    /// <summary>Function with a nested function: Result := Result + [pBefore[VAt]] stays silent.</summary>
    [Test] procedure NestedFunctionAppendSilent;
    /// <summary>Function with a nested function: Result := Result + VHunk.Lines stays silent.</summary>
    [Test] procedure NestedFunctionConcatSilent;
    /// <summary>INLINE Double var Inl := Inl + D stays silent.</summary>
    [Test] procedure InlineDoubleSilent;
    /// <summary>Without a store, the declared Integer Total := Total + Count no longer fires (drag-lint#7).</summary>
    [Test] procedure NoStoreIntegerSilent;
    /// <summary>Parity fixture indexed.</summary>
    [Test] procedure ParityFixtureIndexed;
    /// <summary>Parity: the string Result := Result + S fires WITHOUT --db (positive control).</summary>
    [Test] procedure ParityStringFiresWithoutDb;
    /// <summary>Parity: the string Result := Result + S fires WITH --db (positive control).</summary>
    [Test] procedure ParityStringFiresWithDb;
    /// <summary>Parity: lint with and without --db report the SAME concat-in-loop lines.</summary>
    [Test] procedure ParitySameLines;
    /// <summary>Parity: only the string accumulation fires (array / TBytes / Variant targets dropped on both paths).</summary>
    [Test] procedure ParityOnlyStringFires;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c1.Common,
  DLT.Engine,
  DLT.WorkDir;

const
  FND_ARRAY_STATEMENT = 'Fnd := Fnd + MakeRows(Count);';
  EXPECTED_FND_ARRAY_COUNT = 3;
  SURFACE_LINT = 'lint --db';
  SURFACE_ALL = 'lint-all --db';

procedure TDLT2cConcatTypeAwareTest.SetupFixture;
begin
  var Src: string;
  FWork:= TT2c.Stage('concattyped', ['ConcatTyped.pas.txt', 'ConcatParity.pas.txt'], Src);
  FPas:= TPath.Combine(Src, 'ConcatTyped.pas');
  FParPas:= TPath.Combine(Src, 'ConcatParity.pas');
  var Dpr: string:= TPath.Combine(Src, 'App.dpr');
  TDLWorkDir.WriteAsciiCrlf(Dpr, 'program App;'#10#10'uses'#10'  ConcatTyped in ''ConcatTyped.pas'';'#10#10'begin'#10'end.'#10);
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  FIndexExit:= TDLEngine.Run(['index', '--project', Dpr, '--db', FDb], FWork).ExitCode;
  FLintDb:= TT2c.Fired(TDLEngine.Run(['lint', FPas, '--db', FDb], FWork).StdOut, 'concat-in-loop');
  FLintAll:= TT2c.Fired(TDLEngine.Run(['lint-all', '--db', FDb, '--json', '--rule', 'concat-in-loop'], FWork).StdOut, 'concat-in-loop');
  FNoStore:= TT2c.Fired(TDLEngine.Run(['lint', FPas], FWork).StdOut, 'concat-in-loop');

  var ParDir: string:= TPath.Combine(FWork, 'parity');
  TDirectory.CreateDirectory(ParDir);
  var ParPasCopy: string:= TPath.Combine(ParDir, 'ConcatParity.pas');
  TFile.Copy(FParPas, ParPasCopy);
  FParPas:= ParPasCopy;
  var ParDpr: string:= TPath.Combine(ParDir, 'Par.dpr');
  TDLWorkDir.WriteAsciiCrlf(ParDpr, 'program Par;'#10#10'uses'#10'  ConcatParity in ''ConcatParity.pas'';'#10#10'begin'#10'end.'#10);
  var ParDb: string:= TPath.Combine(ParDir, 'Par.sqlite');
  FParIndexExit:= TDLEngine.Run(['index', '--project', ParDpr, '--db', ParDb], FWork).ExitCode;
  FParNo:= TT2c.Fired(TDLEngine.Run(['lint', FParPas, '--rule', 'concat-in-loop'], FWork).StdOut, 'concat-in-loop');
  FParWith:= TT2c.Fired(TDLEngine.Run(['lint', FParPas, '--rule', 'concat-in-loop', '--db', ParDb], FWork).StdOut, 'concat-in-loop');
end;

procedure TDLT2cConcatTypeAwareTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2cConcatTypeAwareTest.AssertBoth(const pLines: TArray<Integer>; const pSurface, pNeedle, pWhy: string; pFire: Boolean);
begin
  var L: Integer:= TT2c.LineOf(FPas, pNeedle);
  Assert.IsTrue(L > 0, 'fixture statement located: ' + pNeedle);
  if not pFire then Assert.IsTrue(Length(pLines) > 0, pSurface + ': control: the rule reported something on this surface, so a silent line is not an empty run');
  var Fired: Boolean:= TT2c.Has(pLines, L);
  Assert.AreEqual(pFire, Fired, Format('%s: %s (line %d) %s; fired: %s', [pSurface, pWhy, L, if pFire then 'MUST fire' else 'must NOT fire', TT2c.Show(pLines)]));
end;

procedure TDLT2cConcatTypeAwareTest.MustFire(const pNeedle, pWhy: string);
begin
  AssertBoth(FLintDb, SURFACE_LINT, pNeedle, pWhy, True);
  AssertBoth(FLintAll, SURFACE_ALL, pNeedle, pWhy, True);
end;

procedure TDLT2cConcatTypeAwareTest.MustNotFire(const pNeedle, pWhy: string);
begin
  AssertBoth(FLintDb, SURFACE_LINT, pNeedle, pWhy, False);
  AssertBoth(FLintAll, SURFACE_ALL, pNeedle, pWhy, False);
end;

procedure TDLT2cConcatTypeAwareTest.FixtureStatementsLocated;
begin
  var Count: Integer:= 0;
  for var L: string in TFile.ReadAllLines(FPas) do
    if L.Trim = FND_ARRAY_STATEMENT then
      Inc(Count);
  Assert.AreEqual(EXPECTED_FND_ARRAY_COUNT, Count, 'three TArray Fnd statements located');
  for var N: string in ['S := S + Item;', 'Total := Total + Count;', 'Sum := Sum + D;', 'Arr := Arr + AOther;', 'M := M + Y;',
    'Result := Result + N;', 'Result := Result + Piece;', 'Acc := Acc + W;', 'Inl := Inl + D;', 'InlS := InlS + Item;',
    'Lit := Lit + [Count];', 'Al := Al + AOther;', 'Fnd := Fnd + Item;', 'InlA := InlA + [Count];',
    'Result := Result + [Item];', 'Result := Result + AItems;', 'Rows := Rows + AItems;',
    'Result := Result + [pBefore[VAt]];', 'Result := Result + VHunk.Lines;'] do
    Assert.IsTrue(TT2c.LineOf(FPas, N) > 0, 'fixture statement located: ' + N);
end;

procedure TDLT2cConcatTypeAwareTest.FixtureIndexed;
begin
  Assert.AreEqual(0, FIndexExit, 'fixture index exit code');
  Assert.IsTrue(TFile.Exists(FDb), 'the DB exists');
end;

procedure TDLT2cConcatTypeAwareTest.StringTargetFires;
begin
  MustFire('S := S + Item;', 'string target S := S + Item (positive control)');
end;

procedure TDLT2cConcatTypeAwareTest.StringResultFires;
begin
  MustFire('Result := Result + Piece;', 'string Result := Result + Piece (positive control, Result path)');
end;

procedure TDLT2cConcatTypeAwareTest.UnknownTypeFires;
begin
  MustFire('M := M + Y;', 'UNKNOWN type M := M + Y (recall kept)');
end;

procedure TDLT2cConcatTypeAwareTest.AmbiguousNameFires;
begin
  MustFire('Acc := Acc + W;', 'AMBIGUOUS name Acc (string here, Integer elsewhere)');
end;

procedure TDLT2cConcatTypeAwareTest.IntegerTargetSilent;
begin
  MustNotFire('Total := Total + Count;', 'Integer Total := Total + Count');
end;

procedure TDLT2cConcatTypeAwareTest.DoubleTargetSilent;
begin
  MustNotFire('Sum := Sum + D;', 'Double Sum := Sum + D');
end;

procedure TDLT2cConcatTypeAwareTest.ArrayTargetSilent;
begin
  MustNotFire('Arr := Arr + AOther;', 'TArray<Integer> Arr := Arr + AOther');
end;

procedure TDLT2cConcatTypeAwareTest.IntegerResultSilent;
begin
  MustNotFire('Result := Result + N;', 'Integer function Result := Result + N');
end;

procedure TDLT2cConcatTypeAwareTest.InlineStringFires;
begin
  MustFire('InlS := InlS + Item;', 'INLINE string var InlS := InlS + Item (positive control)');
end;

procedure TDLT2cConcatTypeAwareTest.ArrayLiteralAppendSilent;
begin
  MustNotFire('Lit := Lit + [Count];', 'TArray literal append Lit := Lit + [Count]');
end;

procedure TDLT2cConcatTypeAwareTest.InlineArrayAppendSilent;
begin
  MustNotFire('InlA := InlA + [Count];', 'INLINE TArray InlA := InlA + [Count]');
end;

procedure TDLT2cConcatTypeAwareTest.AliasArraySilent;
begin
  MustNotFire('Al := Al + AOther;', 'ALIAS-of-TArray Al := Al + AOther');
end;

procedure TDLT2cConcatTypeAwareTest.FndArrayLocalVarOutSilent;
begin
  var Lines: TArray<Integer>:= nil;
  var N: Integer:= 0;
  for var L: string in TFile.ReadAllLines(FPas) do
  begin
    Inc(N);
    if L.Trim = FND_ARRAY_STATEMENT then
      Lines:= Lines + [N];
  end;
  for var Surface: Integer:= 0 to 1 do
  begin
    var Fired: TArray<Integer>:= if Surface = 0 then FLintDb else FLintAll;
    Assert.IsTrue(Length(Fired) > 0, 'control: the rule reported something on this surface, so the silence below is real');
    for var Ln: Integer in Lines do
      Assert.IsFalse(TT2c.Has(Fired, Ln), Format('%s: TArray local/var/out Fnd (name reused as string elsewhere) line %d must NOT fire; fired: %s',
        [if Surface = 0 then SURFACE_LINT else SURFACE_ALL, Ln, TT2c.Show(Fired)]));
  end;
end;

procedure TDLT2cConcatTypeAwareTest.FndStringFires;
begin
  MustFire('Fnd := Fnd + Item;', 'string Fnd := Fnd + Item in the OTHER routine (positive control)');
end;

procedure TDLT2cConcatTypeAwareTest.StringArrayAppendSilent;
begin
  MustNotFire('Result := Result + [Item];', 'TArray<string> function Result := Result + [Item]');
end;

procedure TDLT2cConcatTypeAwareTest.StringArrayConcatSilent;
begin
  MustNotFire('Result := Result + AItems;', 'TArray<string> function Result := Result + AItems');
end;

procedure TDLT2cConcatTypeAwareTest.StringArrayLocalSilent;
begin
  MustNotFire('Rows := Rows + AItems;', 'TArray<string> local Rows := Rows + AItems');
end;

procedure TDLT2cConcatTypeAwareTest.NestedFunctionAppendSilent;
begin
  MustNotFire('Result := Result + [pBefore[VAt]];', 'TArray<string> function with a nested function: Result := Result + [pBefore[VAt]]');
end;

procedure TDLT2cConcatTypeAwareTest.NestedFunctionConcatSilent;
begin
  MustNotFire('Result := Result + VHunk.Lines;', 'TArray<string> function with a nested function: Result := Result + VHunk.Lines');
end;

procedure TDLT2cConcatTypeAwareTest.InlineDoubleSilent;
begin
  MustNotFire('Inl := Inl + D;', 'INLINE Double var Inl := Inl + D');
end;

procedure TDLT2cConcatTypeAwareTest.NoStoreIntegerSilent;
begin
  var L: Integer:= TT2c.LineOf(FPas, 'Total := Total + Count;');
  Assert.IsTrue(Length(FNoStore) > 0, 'control: the rule reported something without --db, so the silence below is real');
  Assert.IsFalse(TT2c.Has(FNoStore, L), Format('lint (no --db): declared Integer Total := Total + Count (line %d) must not fire; fired: %s', [L, TT2c.Show(FNoStore)]));
end;

procedure TDLT2cConcatTypeAwareTest.ParityFixtureIndexed;
begin
  Assert.AreEqual(0, FParIndexExit, 'parity fixture index exit code');
end;

procedure TDLT2cConcatTypeAwareTest.ParityStringFiresWithoutDb;
begin
  var L: Integer:= TT2c.LineOf(FParPas, 'Result := Result + S;');
  Assert.IsTrue(TT2c.Has(FParNo, L), Format('string Result := Result + S (line %d) fires WITHOUT --db; fired: %s', [L, TT2c.Show(FParNo)]));
end;

procedure TDLT2cConcatTypeAwareTest.ParityStringFiresWithDb;
begin
  var L: Integer:= TT2c.LineOf(FParPas, 'Result := Result + S;');
  Assert.IsTrue(TT2c.Has(FParWith, L), Format('string Result := Result + S (line %d) fires WITH --db; fired: %s', [L, TT2c.Show(FParWith)]));
end;

procedure TDLT2cConcatTypeAwareTest.ParitySameLines;
begin
  Assert.AreEqual(TT2c.Show(FParNo), TT2c.Show(FParWith), 'lint with and without --db report the SAME concat-in-loop lines');
end;

procedure TDLT2cConcatTypeAwareTest.ParityOnlyStringFires;
begin
  var L: Integer:= TT2c.LineOf(FParPas, 'Result := Result + S;');
  Assert.AreEqual(IntToStr(L), TT2c.Show(FParNo), 'only the string accumulation fires (no-db)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cConcatTypeAwareTest);

end.
