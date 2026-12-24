unit DLT.Doc1.DriftFixOverloads;

/// <summary>lint-all --fix refreshes two overloads' managed blocks independently, keeping hand prose and every code line (run_doc_drift_fix_overloads.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_drift_fix_overloads.ps1 (11 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>lint-all --fix refreshes two overloads' managed blocks independently, keeping hand prose and every code line (run_doc_drift_fix_overloads.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1DriftFixOverloadsTest = class
  strict private
    FWork: string;
    FPas: string;
    FDecls0: TArray<Integer>;
    FStale: Integer;
    FStaleLines: string;
    FSame: Boolean;
    FMissing: string;
    FDecls1: TArray<Integer>;
    FB1: string;
    FB2: string;
    FBlocksOne: Boolean;
    FLeft: Integer;
    FLeftText: string;
    FA1: string;
    FA2: string;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A: two Query declarations after document.</summary>
    [Test] procedure TwoDeclsAfterDocument;
    /// <summary>A: overload 1 has its own managed block.</summary>
    [Test] procedure Overload1OwnBlock;
    /// <summary>A: overload 2 has its own managed block.</summary>
    [Test] procedure Overload2OwnBlock;
    /// <summary>B: doc-engine-refresh reports stale blocks.</summary>
    [Test] procedure RefreshReportsStaleBlocks;
    /// <summary>C: --fix left every non-/// line intact and in order.</summary>
    [Test] procedure FixKeepsCodeLines;
    /// <summary>C: both overload declarations survive.</summary>
    [Test] procedure BothDeclsSurvive;
    /// <summary>D: block 1 says Overload 1 of 2 and calls Gamma.</summary>
    [Test] procedure Block1CallsGamma;
    /// <summary>D: block 2 says Overload 2 of 2 and calls Delta.</summary>
    [Test] procedure Block2CallsDelta;
    /// <summary>D: hand prose kept -- overload 2 still documents ACode.</summary>
    [Test] procedure HandProseKept;
    /// <summary>D: exactly one managed block above each declaration.</summary>
    [Test] procedure OneManagedBlockEach;
    /// <summary>E: a second lint-all reports no doc-drift / doc-engine-refresh.</summary>
    [Test] procedure SecondLintAllClean;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  System.RegularExpressions;

  const
    SOURCE =
      'unit uOvl;' + #10 +
      'interface' + #10 +
      'type' + #10 +
      '  TOvl = class' + #10 +
      '  public' + #10 +
      '    /// <summary>Asks by name.</summary>' + #10 +
      '    function Query(const AName: string): Integer; overload;' + #10 +
      '    /// <summary>Asks by name, reporting a code.</summary>' + #10 +
      '    /// <param name="ACode">0 ok; anything else is a failure.</param>' + #10 +
      '    function Query(const AName: string; out ACode: Integer): Integer; overload;' + #10 +
      '    function Alpha: Integer;' + #10 +
      '    function Beta: Integer;' + #10 +
      '    function Gamma: Integer;' + #10 +
      '    function Delta: Integer;' + #10 +
      '  end;' + #10 +
      'implementation' + #10 +
      'function TOvl.Alpha: Integer;' + #10 +
      'begin' + #10 +
      '  Result := 1;' + #10 +
      'end;' + #10 +
      'function TOvl.Beta: Integer;' + #10 +
      'begin' + #10 +
      '  Result := 2;' + #10 +
      'end;' + #10 +
      'function TOvl.Gamma: Integer;' + #10 +
      'begin' + #10 +
      '  Result := 3;' + #10 +
      'end;' + #10 +
      'function TOvl.Delta: Integer;' + #10 +
      'begin' + #10 +
      '  Result := 4;' + #10 +
      'end;' + #10 +
      'function TOvl.Query(const AName: string): Integer;' + #10 +
      'begin' + #10 +
      '  Result := Length(AName) + Alpha;' + #10 +
      'end;' + #10 +
      'function TOvl.Query(const AName: string; out ACode: Integer): Integer;' + #10 +
      'begin' + #10 +
      '  ACode := Beta;' + #10 +
      '  Result := Length(AName);' + #10 +
      'end;' + #10 +
      'end.' + #10;

  function CodeLines(const pPath: string): TArray<string>;
  begin
    Result:= nil;
    for var L: string in TD1.Lines(TD1.Get(pPath)) do
      if not L.TrimLeft.StartsWith('///') then
        Result:= Result + [L];
  end;

  function DeclLines(const pPath: string): TArray<Integer>;
  begin
    Result:= nil;
    var Ls: TArray<string>:= TD1.Lines(TD1.Get(pPath));
    for var I: Integer:= 0 to High(Ls) do
      if TD1.M(Ls[I], '^\s*function Query\(') then
        Result:= Result + [I + 1];
  end;

  function DocAbove(const pPath: string; pDeclLine: Integer): string;
  begin
    Result:= '';
    var Ls: TArray<string>:= TD1.Lines(TD1.Get(pPath));
    var I: Integer:= pDeclLine - 2;
    while (I >= 0) and Ls[I].TrimLeft.StartsWith('///') do
    begin
      Result:= Ls[I] + #10 + Result;
      Dec(I);
    end;
  end;

  function Count(const pFound: TArray<TD1Finding>; const pRules: array of string): Integer;
  begin
    Result:= 0;
    for var F: TD1Finding in pFound do
      for var R: string in pRules do
        if F.Rule = R then
          Inc(Result);
  end;

  function SameSeq(const pA, pB: TArray<string>; out pMissing: string): Boolean;
  begin
    pMissing:= '';
    Result:= Length(pA) = Length(pB);
    if Result then
      for var I: Integer:= 0 to High(pA) do
        if (I > High(pB)) or (pA[I] <> pB[I]) then
        begin
          pMissing:= pA[I].Trim;
          Exit(False);
        end;
  end;

procedure TDLDoc1DriftFixOverloadsTest.SetupFixture;
begin
  var Dir: string;
  FWork:= TD1.NewWork('drift-ovl', Dir);
  FPas:= Dir + '\uOvl.pas';
  var Db: string:= FWork + '\ovl.sqlite';
  TD1.Put(FPas, SOURCE);
  TD1.Idx(Dir, Db, FWork);
  TD1.Spawn(['document', '--unit', FPas, '--db', Db, '--apply', '--no-backup'], FWork);
  FDecls0:= DeclLines(FPas);
  if Length(FDecls0) = 2 then
  begin
    FA1:= DocAbove(FPas, FDecls0[0]);
    FA2:= DocAbove(FPas, FDecls0[1]);
  end;
  var Src: string:= TD1.Get(FPas);
  Src:= Src.Replace('Result := Length(AName) + Alpha;', 'Result := Length(AName) + Gamma;');
  Src:= Src.Replace('ACode := Beta;', 'ACode := Delta;');
  TD1.Put(FPas, Src);
  TD1.Idx(Dir, Db, FWork);
  var CodeBefore: TArray<string>:= CodeLines(FPas);
  var F: TArray<TD1Finding>:= TD1.Findings(Db, FWork);
  FStale:= Count(F, ['doc-engine-refresh']);
  for var R: TD1Finding in F do
    if R.Rule = 'doc-engine-refresh' then
      FStaleLines:= FStaleLines + IntToStr(R.Line) + ',';
  TD1.Spawn(['lint-all', '--db', Db, '--rule', 'doc-drift,doc-engine-refresh', '--fix', '--apply', '--no-compile-gate', '--no-backup'], FWork);
  FSame:= SameSeq(CodeBefore, CodeLines(FPas), FMissing);
  FDecls1:= DeclLines(FPas);
  if Length(FDecls1) = 2 then
  begin
    FB1:= DocAbove(FPas, FDecls1[0]);
    FB2:= DocAbove(FPas, FDecls1[1]);
    FBlocksOne:= (TRegEx.Matches(FB1, 'drag-lint:auto BEGIN').Count = 1) and (TRegEx.Matches(FB2, 'drag-lint:auto BEGIN').Count = 1);
  end;
  TD1.Idx(Dir, Db, FWork);
  var F2: TArray<TD1Finding>:= TD1.Findings(Db, FWork);
  FLeft:= Count(F2, ['doc-drift', 'doc-engine-refresh']);
  for var R: TD1Finding in F2 do
    if (R.Rule = 'doc-drift') or (R.Rule = 'doc-engine-refresh') then
      FLeftText:= FLeftText + IntToStr(R.Line) + ': ' + R.Message + ' | ';
end;

procedure TDLDoc1DriftFixOverloadsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1DriftFixOverloadsTest.TwoDeclsAfterDocument;
begin
  Assert.AreEqual(2, Integer(Length(FDecls0)), 'decls');
end;

procedure TDLDoc1DriftFixOverloadsTest.Overload1OwnBlock;
begin
  Assert.IsTrue(TD1.M(FA1, 'Overload 1 of 2'), FA1);
end;

procedure TDLDoc1DriftFixOverloadsTest.Overload2OwnBlock;
begin
  Assert.IsTrue(TD1.M(FA2, 'Overload 2 of 2'), FA2);
end;

procedure TDLDoc1DriftFixOverloadsTest.RefreshReportsStaleBlocks;
begin
  Assert.IsTrue(FStale >= 2, 'lines=' + FStaleLines);
end;

procedure TDLDoc1DriftFixOverloadsTest.FixKeepsCodeLines;
begin
  Assert.IsTrue(FSame, 'missing: ' + FMissing);
end;

procedure TDLDoc1DriftFixOverloadsTest.BothDeclsSurvive;
begin
  Assert.AreEqual(2, Integer(Length(FDecls1)), 'decls');
end;

procedure TDLDoc1DriftFixOverloadsTest.Block1CallsGamma;
begin
  Assert.IsTrue(TD1.M(FB1, 'Overload 1 of 2') and TD1.M(FB1, 'Calls:[^<]*Gamma'), FB1);
end;

procedure TDLDoc1DriftFixOverloadsTest.Block2CallsDelta;
begin
  Assert.IsTrue(TD1.M(FB2, 'Overload 2 of 2') and TD1.M(FB2, 'Calls:[^<]*Delta'), FB2);
end;

procedure TDLDoc1DriftFixOverloadsTest.HandProseKept;
begin
  Assert.IsTrue(TD1.M(FB2, 'anything else is a failure'), FB2);
end;

procedure TDLDoc1DriftFixOverloadsTest.OneManagedBlockEach;
begin
  Assert.IsTrue(FBlocksOne, 'managed block count per declaration');
end;

procedure TDLDoc1DriftFixOverloadsTest.SecondLintAllClean;
begin
  Assert.IsTrue(FStale >= 2, 'control: the first lint-all reported the stale blocks, so the 0 below is a fix, not a silent rule; lines=' + FStaleLines);
  Assert.AreEqual(0, FLeft, 'left: ' + FLeftText);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1DriftFixOverloadsTest);

end.
