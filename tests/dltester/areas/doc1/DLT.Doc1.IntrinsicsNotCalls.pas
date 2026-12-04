unit DLT.Doc1.IntrinsicsNotCalls;

/// <summary>The Calls: fact lists project callees, keeps unresolved non-intrinsic names, and never lists Delphi intrinsics (run_doc_intrinsics_not_calls.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_intrinsics_not_calls.ps1 (10 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>The Calls: fact lists project callees, keeps unresolved non-intrinsic names, and never lists Delphi intrinsics (run_doc_intrinsics_not_calls.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1IntrinsicsNotCallsTest = class
  strict private
    FWork: string;
    FIdxRc: Integer;
    FTally: string;
    FRun: string;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>CONTROL: a Calls: line was rendered for Tally.</summary>
    [Test] procedure CallsLineRendered;
    /// <summary>CONTROL: the real callee intr.Helper is listed.</summary>
    [Test] procedure RealCalleeListed;
    /// <summary>CONTROL: a NON-intrinsic unresolved bare call still survives the filter.</summary>
    [Test] procedure UnresolvedNonIntrinsicSurvives;
    /// <summary>intrinsic 'Assigned' is NOT listed as a callee.</summary>
    [Test] procedure AssignedNotListed;
    /// <summary>intrinsic 'High' is NOT listed as a callee.</summary>
    [Test] procedure HighNotListed;
    /// <summary>intrinsic 'Low' is NOT listed as a callee.</summary>
    [Test] procedure LowNotListed;
    /// <summary>intrinsic 'Inc' is NOT listed as a callee.</summary>
    [Test] procedure IncNotListed;
    /// <summary>intrinsic 'SetLength' is NOT listed as a callee.</summary>
    [Test] procedure SetLengthNotListed;
    /// <summary>SAFETY: a resolved PROJECT routine named Abs is still listed (qualified).</summary>
    [Test] procedure ProjectAbsStillListed;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir;

const
  SOURCE =
    'unit intr;' + #10 +
    'interface' + #10 +
    'type' + #10 +
    '  TMath = class' + #10 +
    '  public' + #10 +
    '    function Abs(const A: Integer): Integer;' + #10 +
    '    function Run: Integer;' + #10 +
    '  end;' + #10 +
    'function Tally(const AItems: array of Integer): Integer;' + #10 +
    'procedure Helper;' + #10 +
    'implementation' + #10 +
    'procedure Helper;' + #10 +
    'begin' + #10 +
    'end;' + #10 +
    'function TMath.Abs(const A: Integer): Integer;' + #10 +
    'begin' + #10 +
    '  Result:= A;' + #10 +
    'end;' + #10 +
    'function TMath.Run: Integer;' + #10 +
    'begin' + #10 +
    '  Result:= Abs(1);' + #10 +
    'end;' + #10 +
    'function Tally(const AItems: array of Integer): Integer;' + #10 +
    'var' + #10 +
    '  I  : Integer;' + #10 +
    '  Buf: string ;' + #10 +
    'begin' + #10 +
    '  Result:= 0;' + #10 +
    '  SetLength(Buf, 10);' + #10 +
    '  for I:= Low(AItems) to High(AItems) do' + #10 +
    '    Inc(Result, AItems[I]);' + #10 +
    '  Helper;' + #10 +
    '  NotAnywhereDeclared(3);' + #10 +
    '  if Assigned(Buf) then Exit;' + #10 +
    'end;' + #10 +
    'end.' + #10;

  function CallsLine(const pDb, pWork, pQname: string): string;
  begin
    Result:= TD1.FirstLine(TD1.Spawn(['document', '--qname', pQname, '--db', pDb], pWork).StdOut, 'Calls:').Trim;
  end;

procedure TDLDoc1IntrinsicsNotCallsTest.SetupFixture;
begin
  var Dir: string;
  FWork:= TD1.NewWork('intr', Dir);
  var Db: string:= FWork + '\i.sqlite';
  TD1.Put(Dir + '\intr.pas', SOURCE);
  FIdxRc:= TD1.Idx(Dir, Db, FWork);
  FTally:= CallsLine(Db, FWork, 'intr.Tally');
  FRun:= CallsLine(Db, FWork, 'intr.TMath.Run');
end;

procedure TDLDoc1IntrinsicsNotCallsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1IntrinsicsNotCallsTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLDoc1IntrinsicsNotCallsTest.CallsLineRendered;
begin
  Assert.AreNotEqual('', FTally, 'Calls line');
end;

procedure TDLDoc1IntrinsicsNotCallsTest.RealCalleeListed;
begin
  Assert.IsTrue(TD1.M(FTally, 'intr\.Helper'), FTally);
end;

procedure TDLDoc1IntrinsicsNotCallsTest.UnresolvedNonIntrinsicSurvives;
begin
  Assert.IsTrue(TD1.M(FTally, 'NotAnywhereDeclared'), FTally);
end;

procedure TDLDoc1IntrinsicsNotCallsTest.AssignedNotListed;
begin
  Assert.IsFalse(TD1.M(FTally, '\bAssigned\b'), FTally);
end;

procedure TDLDoc1IntrinsicsNotCallsTest.HighNotListed;
begin
  Assert.IsFalse(TD1.M(FTally, '\bHigh\b'), FTally);
end;

procedure TDLDoc1IntrinsicsNotCallsTest.LowNotListed;
begin
  Assert.IsFalse(TD1.M(FTally, '\bLow\b'), FTally);
end;

procedure TDLDoc1IntrinsicsNotCallsTest.IncNotListed;
begin
  Assert.IsFalse(TD1.M(FTally, '\bInc\b'), FTally);
end;

procedure TDLDoc1IntrinsicsNotCallsTest.SetLengthNotListed;
begin
  Assert.IsFalse(TD1.M(FTally, '\bSetLength\b'), FTally);
end;

procedure TDLDoc1IntrinsicsNotCallsTest.ProjectAbsStillListed;
begin
  Assert.IsTrue(TD1.M(FRun, 'intr\.TMath\.Abs'), FRun);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1IntrinsicsNotCallsTest);

end.
