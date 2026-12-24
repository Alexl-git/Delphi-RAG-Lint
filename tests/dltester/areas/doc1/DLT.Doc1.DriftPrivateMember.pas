unit DLT.Doc1.DriftPrivateMember;

/// <summary>doc-engine-refresh covers private members (document writes their block, drift flags and --fix repairs it) while implementation-only routines are not graded (run_doc_drift_private_member.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_drift_private_member.ps1 (9 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>doc-engine-refresh covers private members (document writes their block, drift flags and --fix repairs it) while implementation-only routines are not graded (run_doc_drift_private_member.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1DriftPrivateMemberTest = class
  strict private
    FWork: string;
    FPas: string;
    FBlockA: string;
    FRefreshOnPrivate: Integer;
    FRefreshOnHelper: Integer;
    FRefreshLines: string;
    FImplHits: Integer;
    FImplText: string;
    FTotal: Integer;
    FBlockD: string;
    FLeft: Integer;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A: document --unit wrote a managed block on the PRIVATE RefreshList.</summary>
    [Test] procedure DocumentWritesPrivateBlock;
    /// <summary>A: ...whose Calls: line names its callee Helper.</summary>
    [Test] procedure BlockCallsHelper;
    /// <summary>B: doc-engine-refresh reports the stale block on the private method.</summary>
    [Test] procedure RefreshStaleOnPrivate;
    /// <summary>B: ...and on private Helper, whose Called from: changed.</summary>
    [Test] procedure RefreshStaleOnHelper;
    /// <summary>C: CONTROL: the implementation-only routine is not graded.</summary>
    [Test] procedure ImplOnlyNotGraded;
    /// <summary>C: non-vacuity: lint-all produced findings at all.</summary>
    [Test] procedure LintAllNotVacuous;
    /// <summary>D: --fix rewrote the Calls: line to name Other.</summary>
    [Test] procedure FixRewritesCallsToOther;
    /// <summary>D: ...and it no longer names Helper.</summary>
    [Test] procedure FixDropsHelper;
    /// <summary>D: a second lint-all reports no drift on RefreshList.</summary>
    [Test] procedure SecondLintAllNoDrift;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir;

  const
    SOURCE =
      'unit uDriftPriv;' + #10 +
      'interface' + #10 +
      'type' + #10 +
      '  TFoo = class' + #10 +
      '  private' + #10 +
      '    /// <summary>Refreshes the list.</summary>' + #10 +
      '    procedure RefreshList;' + #10 +
      '    function Helper: Integer;' + #10 +
      '    function Other: Integer;' + #10 +
      '  public' + #10 +
      '    procedure Run;' + #10 +
      '  end;' + #10 +
      'implementation' + #10 +
      '/// <summary>Implementation-only; its prose is not on the documented surface.</summary>' + #10 +
      '/// <param name="Z">A parameter this routine does not have.</param>' + #10 +
      'procedure ImplOnly(A: Integer);' + #10 +
      'begin' + #10 +
      '  if A > 0 then Exit;' + #10 +
      'end;' + #10 +
      'function TFoo.Helper: Integer;' + #10 +
      'begin' + #10 +
      '  Result := 1;' + #10 +
      'end;' + #10 +
      'function TFoo.Other: Integer;' + #10 +
      'begin' + #10 +
      '  Result := 2;' + #10 +
      'end;' + #10 +
      'procedure TFoo.RefreshList;' + #10 +
      'begin' + #10 +
      '  if Helper > 0 then ImplOnly(1);' + #10 +
      'end;' + #10 +
      'procedure TFoo.Run;' + #10 +
      'begin' + #10 +
      '  RefreshList;' + #10 +
      'end;' + #10 +
      'end.' + #10;

  function LineOf(const pPath, pPattern: string): Integer;
  begin
    Result:= 0;
    var Ls: TArray<string>:= TD1.Lines(TD1.Get(pPath));
    for var I: Integer:= 0 to High(Ls) do
      if TD1.M(Ls[I], pPattern) then
        Exit(I + 1);
  end;

  function DocStartAbove(const pPath: string; pDeclLine: Integer): Integer;
  begin
    var Ls: TArray<string>:= TD1.Lines(TD1.Get(pPath));
    var I: Integer:= pDeclLine - 2;
    while (I >= 0) and Ls[I].TrimLeft.StartsWith('///') do
      Dec(I);
    Result:= I + 2;
  end;

  function LastManagedBlock(const pPath: string; pDeclLine: Integer): string;
  begin
    var Ls: TArray<string>:= TD1.Lines(TD1.Get(pPath));
    var Above: string:= '';
    for var I: Integer:= 0 to pDeclLine - 2 do
      Above:= Above + (if I = 0 then '' else #10) + Ls[I];
    var P: Integer:= Above.LastIndexOf('drag-lint:auto BEGIN');
    Result:= (if P >= 0 then Above.Substring(P) else '');
  end;

  function CountRefreshAt(const pFound: TArray<TD1Finding>; pLine: Integer): Integer;
  begin
    Result:= 0;
    for var F: TD1Finding in pFound do
      if (F.Rule = 'doc-engine-refresh') and (F.Line = pLine) then
        Inc(Result);
  end;

procedure TDLDoc1DriftPrivateMemberTest.SetupFixture;
begin
  var Dir: string;
  FWork:= TD1.NewWork('drift-priv', Dir);
  FPas:= Dir + '\uDriftPriv.pas';
  var Db: string:= FWork + '\drift.sqlite';
  TD1.Put(FPas, SOURCE);
  TD1.Idx(Dir, Db, FWork);
  TD1.Spawn(['document', '--unit', FPas, '--db', Db, '--apply', '--no-backup'], FWork);
  FBlockA:= LastManagedBlock(FPas, LineOf(FPas, '^\s*procedure RefreshList;'));
  TD1.Put(FPas, TD1.Get(FPas).Replace('if Helper > 0 then ImplOnly(1);', 'if Other > 0 then ImplOnly(1);'));
  TD1.Idx(Dir, Db, FWork);
  var DeclLine: Integer:= LineOf(FPas, '^\s*procedure RefreshList;');
  var DocLine: Integer:= DocStartAbove(FPas, DeclLine);
  var HelpDoc: Integer:= DocStartAbove(FPas, LineOf(FPas, '^\s*function Helper: Integer;'));
  var F: TArray<TD1Finding>:= TD1.Findings(Db, FWork);
  FTotal:= Length(F);
  FRefreshOnPrivate:= CountRefreshAt(F, DocLine);
  FRefreshOnHelper:= CountRefreshAt(F, HelpDoc);
  for var R: TD1Finding in F do
    if R.Rule = 'doc-engine-refresh' then
      FRefreshLines:= FRefreshLines + IntToStr(R.Line) + ',';
  var ImplLine: Integer:= LineOf(FPas, '^procedure ImplOnly\(');
  for var R: TD1Finding in F do
    if R.Rule.StartsWith('doc-') and (R.Line = ImplLine) then
    begin
      Inc(FImplHits);
      FImplText:= FImplText + R.Rule + '@' + IntToStr(R.Line) + ',';
    end;
  TD1.Spawn(['lint-all', '--db', Db, '--fix', '--apply', '--no-compile-gate', '--no-backup'], FWork);
  TD1.Idx(Dir, Db, FWork);
  DeclLine:= LineOf(FPas, '^\s*procedure RefreshList;');
  FBlockD:= LastManagedBlock(FPas, DeclLine);
  DocLine:= DocStartAbove(FPas, DeclLine);
  for var R: TD1Finding in TD1.Findings(Db, FWork) do
    if ((R.Rule = 'doc-drift') or (R.Rule = 'doc-engine-refresh')) and (R.Line = DocLine) then
      Inc(FLeft);
end;

procedure TDLDoc1DriftPrivateMemberTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1DriftPrivateMemberTest.DocumentWritesPrivateBlock;
begin
  Assert.AreNotEqual('', FBlockA, 'managed block');
end;

procedure TDLDoc1DriftPrivateMemberTest.BlockCallsHelper;
begin
  Assert.IsTrue(TD1.M(FBlockA, 'Calls:[^<]*Helper'), FBlockA);
end;

procedure TDLDoc1DriftPrivateMemberTest.RefreshStaleOnPrivate;
begin
  Assert.IsTrue(FRefreshOnPrivate >= 1, 'doc-engine-refresh lines: ' + FRefreshLines);
end;

procedure TDLDoc1DriftPrivateMemberTest.RefreshStaleOnHelper;
begin
  Assert.IsTrue(FRefreshOnHelper >= 1, 'doc-engine-refresh lines: ' + FRefreshLines);
end;

procedure TDLDoc1DriftPrivateMemberTest.ImplOnlyNotGraded;
begin
  Assert.IsTrue(FTotal > 0, 'control: lint-all reported findings in this run, so 0 impl-only hits is not an empty run');
  Assert.AreEqual(0, FImplHits, FImplText);
end;

procedure TDLDoc1DriftPrivateMemberTest.LintAllNotVacuous;
begin
  Assert.IsTrue(FTotal > 0, 'findings');
end;

procedure TDLDoc1DriftPrivateMemberTest.FixRewritesCallsToOther;
begin
  Assert.IsTrue(TD1.M(FBlockD, 'Calls:[^<]*Other'), FBlockD);
end;

procedure TDLDoc1DriftPrivateMemberTest.FixDropsHelper;
begin
  Assert.IsFalse(TD1.M(FBlockD, 'Calls:[^<]*Helper'), FBlockD);
end;

procedure TDLDoc1DriftPrivateMemberTest.SecondLintAllNoDrift;
begin
  Assert.IsTrue(FTotal > 0, 'control: the first lint-all reported findings, so the 0 below is a fix, not a silent rule');
  Assert.AreEqual(0, FLeft, 'drift findings left');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1DriftPrivateMemberTest);

end.
