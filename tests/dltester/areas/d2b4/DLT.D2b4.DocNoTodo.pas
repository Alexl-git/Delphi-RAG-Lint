unit DLT.D2b4.DocNoTodo;

/// <summary>document emits no TODO placeholder, stays idempotent, and heals legacy TODO docs (run_doc_no_todo.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_no_todo.ps1 (15 checks -> 15 tests). Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>ADP1 "remove TODO placeholder" regression (twin of run_doc_no_todo.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocNoTodoTest = class
  strict private
    FA: TD4Fx;
    FB: TD4Fx;
    FC: TD4Fx;
    FTextA: string;
    FSame: Boolean;
    FR2: string;
    FTextB2: string;
    FTextC: string;
    function Tags(const pText, pPattern: string): TArray<string>;
  public
    /// <summary>Runs the three scenarios.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A: ZERO "TODO" occurrences anywhere in the file.</summary>
    [Test] procedure AZeroTodo;
    /// <summary>A: NO summary tag at all.</summary>
    [Test] procedure ANoSummaryTag;
    /// <summary>A: exactly ONE param AWidth tag, carrying its TYPE.</summary>
    [Test] procedure AParamTagWithType;
    /// <summary>A: exactly one returns tag.</summary>
    [Test] procedure AOneReturnsTag;
    /// <summary>A: returns carries marker then mined Observed fact.</summary>
    [Test] procedure AReturnsObserved;
    /// <summary>A: managed facts fence present.</summary>
    [Test] procedure AFactsFence;
    /// <summary>A: facts name uNoTodo.UseGrab.</summary>
    [Test] procedure ACalledFrom;
    /// <summary>B: run2 action=unchanged.</summary>
    [Test] procedure BRun2Unchanged;
    /// <summary>B: run2 edits=0.</summary>
    [Test] procedure BRun2NoEdits;
    /// <summary>B: apply is idempotent (byte-identical).</summary>
    [Test] procedure BIdempotent;
    /// <summary>B: still ZERO TODO after the 2nd apply.</summary>
    [Test] procedure BStillZeroTodo;
    /// <summary>C: ZERO TODO after re-run over legacy docs.</summary>
    [Test] procedure CZeroTodo;
    /// <summary>C: legacy summary self-heals to no tag at all.</summary>
    [Test] procedure CSummaryGone;
    /// <summary>C: returns regenerated to marker + fresh Observed.</summary>
    [Test] procedure CReturnsRegenerated;
    /// <summary>C: facts fence refreshed with the real Called from.</summary>
    [Test] procedure CFactsRefreshed;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  RETURNS_OBSERVED = '<returns><!-- drag-lint:auto -->Boolean -- Observed: rlines &lt;&gt; 0.</returns>';

function Fixture: TArray<string>;
begin
  Result:= ['unit uNoTodo;', 'interface', 'function Grab(const AWidth: Integer): Boolean;', 'function UseGrab: Boolean;',
    'implementation', 'function Grab(const AWidth: Integer): Boolean;', 'var rlines: Integer;', 'begin',
    '  rlines := AWidth;', '  Result := rlines <> 0;', 'end;', 'function UseGrab: Boolean;', 'begin',
    '  Result := Grab(3);', 'end;', 'end.'];
end;

function TDLD2b4DocNoTodoTest.Tags(const pText, pPattern: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pText, pPattern) do
    Result:= Result + [M.Value];
end;

procedure TDLD2b4DocNoTodoTest.SetupFixture;
begin
  var Ec: Integer;
  FA:= TD4.Stage('notodoA', 'uNoTodo', Fixture, 'a');
  TD4.Doc(FA, ['--qname', 'uNoTodo.Grab', '--apply', '--no-backup'], Ec);
  FTextA:= TD1.Get(FA.Pas);

  FB:= TD4.Stage('notodoB', 'uNoTodo', Fixture, 'b');
  TD4.Doc(FB, ['--qname', 'uNoTodo.Grab', '--apply', '--no-backup'], Ec);
  var Bytes1: string:= TD1.Md5(FB.Pas);
  TD4.Reindex(FB);
  FR2:= TD4.Doc(FB, ['--qname', 'uNoTodo.Grab', '--apply', '--no-backup', '--json'], Ec);
  FSame:= Bytes1 = TD1.Md5(FB.Pas);
  FTextB2:= TD1.Get(FB.Pas);

  FC:= TD4.Stage('notodoC', 'uNoTodo', [
    'unit uNoTodo;', 'interface',
    '/// <summary>TODO: describe.</summary>',
    '/// <param name="AWidth">TODO: describe.</param><!-- drag-lint:auto param -->',
    '/// <returns>TODO: describe.</returns>',
    '/// <remarks>',
    '/// <!-- drag-lint:auto BEGIN -->',
    '/// Called from: (none)',
    '/// <!-- drag-lint:auto END -->',
    '/// </remarks>',
    'function Grab(const AWidth: Integer): Boolean;', 'function UseGrab: Boolean;',
    'implementation', 'function Grab(const AWidth: Integer): Boolean;', 'var rlines: Integer;', 'begin',
    '  rlines := AWidth;', '  Result := rlines <> 0;', 'end;', 'function UseGrab: Boolean;', 'begin',
    '  Result := Grab(3);', 'end;', 'end.'], 'c');
  TD4.Doc(FC, ['--qname', 'uNoTodo.Grab', '--apply', '--no-backup'], Ec);
  FTextC:= TD1.Get(FC.Pas);
end;

procedure TDLD2b4DocNoTodoTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FA.Work);
  TDLWorkDir.Drop(FB.Work);
  TDLWorkDir.Drop(FC.Work);
end;

procedure TDLD2b4DocNoTodoTest.AZeroTodo;
begin
  Assert.IsFalse(FTextA.Contains('TODO'), FTextA);
end;

procedure TDLD2b4DocNoTodoTest.ANoSummaryTag;
begin
  Assert.AreEqual(0, Integer(Length(Tags(FTextA, '<summary>.*?</summary>'))), 'summary tag count');
end;

procedure TDLD2b4DocNoTodoTest.AParamTagWithType;
begin
  var P: TArray<string>:= Tags(FTextA, '<param name="AWidth">.*?</param>');
  Assert.AreEqual(1, Integer(Length(P)), 'param tag count');
  Assert.AreEqual('<param name="AWidth"><!-- drag-lint:auto type -->const Integer</param>', P[0]);
end;

procedure TDLD2b4DocNoTodoTest.AOneReturnsTag;
begin
  Assert.AreEqual(1, Integer(Length(Tags(FTextA, '<returns>.*?</returns>'))), 'returns tag count');
end;

procedure TDLD2b4DocNoTodoTest.AReturnsObserved;
begin
  var R: TArray<string>:= Tags(FTextA, '<returns>.*?</returns>');
  Assert.IsTrue(Length(R) > 0, 'no returns tag');
  Assert.AreEqual(RETURNS_OBSERVED, R[0]);
end;

procedure TDLD2b4DocNoTodoTest.AFactsFence;
begin
  Assert.IsTrue(FTextA.Contains('<!-- drag-lint:auto BEGIN -->') and FTextA.Contains('<!-- drag-lint:auto END -->'), 'fence missing');
end;

procedure TDLD2b4DocNoTodoTest.ACalledFrom;
begin
  Assert.IsTrue(TD1.M(FTextA, 'Called from:.*uNoTodo\.UseGrab'), 'Called from fact missing');
end;

procedure TDLD2b4DocNoTodoTest.BRun2Unchanged;
begin
  Assert.AreEqual('unchanged', TD1.JField(FR2, 'action'), FR2);
end;

procedure TDLD2b4DocNoTodoTest.BRun2NoEdits;
begin
  Assert.AreEqual('0', TD1.JField(FR2, 'edits'), FR2);
end;

procedure TDLD2b4DocNoTodoTest.BIdempotent;
begin
  Assert.IsTrue(FSame, 'bytes differ after run 2');
end;

procedure TDLD2b4DocNoTodoTest.BStillZeroTodo;
begin
  Assert.IsFalse(FTextB2.Contains('TODO'), FTextB2);
end;

procedure TDLD2b4DocNoTodoTest.CZeroTodo;
begin
  Assert.IsFalse(FTextC.Contains('TODO'), FTextC);
end;

procedure TDLD2b4DocNoTodoTest.CSummaryGone;
begin
  Assert.AreEqual(0, Integer(Length(Tags(FTextC, '<summary>.*?</summary>'))), 'summary tag count');
end;

procedure TDLD2b4DocNoTodoTest.CReturnsRegenerated;
begin
  var R: TArray<string>:= Tags(FTextC, '<returns>.*?</returns>');
  Assert.IsTrue(Length(R) > 0, 'no returns tag');
  Assert.AreEqual(RETURNS_OBSERVED, R[0]);
end;

procedure TDLD2b4DocNoTodoTest.CFactsRefreshed;
begin
  Assert.IsTrue(TD1.M(FTextC, 'Called from:.*uNoTodo\.UseGrab'), 'Called from fact missing');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocNoTodoTest);

end.
