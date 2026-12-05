unit DLT.CR.CallsResolved;

/// <summary>AutoDocument's outgoing "Calls:" facts prefer RESOLVED qualified callees (via call_edges),
/// fall back to the body scan for unresolvable sites, drop intrinsics, and are idempotent.</summary>
/// <remarks>Twin of tests\callresolve\run_calls_resolved.ps1 (9 checks -> 9 tests, same expectations).
/// The Calls line is read only from /// doc lines, as in the runner (the fixture header prose also
/// mentions "Calls:"). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_calls_resolved.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrCallsResolvedTest = class
  strict private
    FWork: string;
    FTarget: string;
    FLine: string;
    FIdempotent: Boolean;
  public
    /// <summary>Indexes the fixture, applies document twice, reads the Calls line.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>apply: .bak written.</summary>
    [Test] procedure BackupWritten;
    /// <summary>Calls: line present.</summary>
    [Test] procedure CallsLinePresent;
    /// <summary>INCLUDES resolved qualified callee callsfacts.TWorker.Run.</summary>
    [Test] procedure IncludesResolvedWorkerRun;
    /// <summary>EXCLUDES bare Run as a separate entry (no double-listing).</summary>
    [Test] procedure ExcludesBareRun;
    /// <summary>STILL INCLUDES ExternalHelper (unresolved, body-scan fallback).</summary>
    [Test] procedure IncludesExternalHelperFallback;
    /// <summary>EXCLUDES SetLength (a compiler intrinsic, not a callee).</summary>
    [Test] procedure ExcludesIntrinsicSetLength;
    /// <summary>INCLUDES resolved qualified callee callsfacts.TOther.Run.</summary>
    [Test] procedure IncludesResolvedOtherRun;
    /// <summary>EXCLUDES bare Run even with two distinct qualified Run targets.</summary>
    [Test] procedure ExcludesBareRunWithTwoTargets;
    /// <summary>idempotent: second apply is byte-identical.</summary>
    [Test] procedure SecondApplyByteIdentical;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.WorkDir;

const
  BARE_RUN = '(?<!\.)\bRun\b';

procedure TDLCrCallsResolvedTest.SetupFixture;  // dl:ok duplicate-code@b604 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  var Src: string;
  FWork:= TCR.Stage('callsresolved', ['callsfacts.pas'], Src);
  FTarget:= TPath.Combine(Src, 'callsfacts.pas');
  var Db: string:= TPath.Combine(FWork, 'cr.sqlite');
  TCR.Index(Src, Db, FWork);
  TCR.Document(['document', '--qname', 'callsfacts.TDriver.DoWork', '--db', Db, '--apply'], FWork);
  FLine:= '';
  for var L: string in TFile.ReadAllText(FTarget).Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, '^\s*///') and L.Contains('Calls:') then
    begin
      FLine:= L;
      Break;
    end;
  var Before: TBytes:= TFile.ReadAllBytes(FTarget);
  TCR.Index(Src, Db, FWork);
  TCR.Document(['document', '--qname', 'callsfacts.TDriver.DoWork', '--db', Db, '--apply'], FWork);
  var After: TBytes:= TFile.ReadAllBytes(FTarget);
  FIdempotent:= (Length(Before) = Length(After)) and CompareMem(Before, After, Length(Before));
end;

procedure TDLCrCallsResolvedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrCallsResolvedTest.BackupWritten;
begin
  Assert.IsTrue(TFile.Exists(FTarget + '.bak'), '.bak missing');
end;

procedure TDLCrCallsResolvedTest.CallsLinePresent;
begin
  Assert.IsTrue(FLine <> '', 'no Calls: line');
end;

procedure TDLCrCallsResolvedTest.IncludesResolvedWorkerRun;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLine, 'callsfacts\.TWorker\.Run'), 'line: ' + FLine);
end;

procedure TDLCrCallsResolvedTest.ExcludesBareRun;
begin
  var Rest: string:= TRegEx.Replace(FLine, 'callsfacts\.TWorker\.Run', '');
  Assert.IsFalse(TRegEx.IsMatch(Rest, BARE_RUN), 'line: ' + FLine);
end;

procedure TDLCrCallsResolvedTest.IncludesExternalHelperFallback;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLine, '\bExternalHelper\b'), 'line: ' + FLine);
end;

procedure TDLCrCallsResolvedTest.ExcludesIntrinsicSetLength;
begin
  Assert.IsFalse(TRegEx.IsMatch(FLine, '\bSetLength\b'), 'line: ' + FLine);
end;

procedure TDLCrCallsResolvedTest.IncludesResolvedOtherRun;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLine, 'callsfacts\.TOther\.Run'), 'line: ' + FLine);
end;

procedure TDLCrCallsResolvedTest.ExcludesBareRunWithTwoTargets;
begin
  var Rest: string:= TRegEx.Replace(TRegEx.Replace(FLine, 'callsfacts\.TWorker\.Run', ''), 'callsfacts\.TOther\.Run', '');
  Assert.IsFalse(TRegEx.IsMatch(Rest, BARE_RUN), 'line: ' + FLine);
end;

procedure TDLCrCallsResolvedTest.SecondApplyByteIdentical;
begin
  Assert.IsTrue(FIdempotent, 'second apply changed the file');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrCallsResolvedTest);

end.
