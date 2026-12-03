unit DLT.CR.CalledFromResolved;

/// <summary>`document --apply` writes a "Called from:" line that includes certain callers plain,
/// excludes callers resolved to a sibling, and marks untypable callers with a trailing "?".</summary>
/// <remarks>Twin of tests\callresolve\run_calledfrom_resolved.ps1 (6 checks -> 6 tests, same
/// expectations). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_calledfrom_resolved.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrCalledFromResolvedTest = class
  strict private
    FWork: string;
    FTarget: string;
    FLine: string;
  public
    /// <summary>Indexes the fixture, runs document --apply once, reads the Called from line.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>apply: .bak written.</summary>
    [Test] procedure BackupWritten;
    /// <summary>Called from: line present.</summary>
    [Test] procedure CalledFromLinePresent;
    /// <summary>INCLUDES CallsAlpha (resolved certain to TAlpha.Run).</summary>
    [Test] procedure IncludesCallsAlpha;
    /// <summary>CallsAlpha is PLAIN (no trailing ?).</summary>
    [Test] procedure CallsAlphaIsPlain;
    /// <summary>EXCLUDES CallsBeta (resolved certain to TBeta.Run).</summary>
    [Test] procedure ExcludesCallsBeta;
    /// <summary>INCLUDES CallsUnknown WITH trailing ? (untypable receiver).</summary>
    [Test] procedure IncludesCallsUnknownMarked;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLCrCalledFromResolvedTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('calledfrom', ['calledfrom.pas'], Src);
  FTarget:= TPath.Combine(Src, 'calledfrom.pas');
  var Db: string:= TPath.Combine(FWork, 'cf.sqlite');
  TCR.Index(Src, Db, FWork);
  TDLEngine.Run(['document', '--qname', 'calledfrom.TAlpha.Run', '--db', Db, '--apply'], FWork);
  FLine:= '';
  for var L: string in TFile.ReadAllText(FTarget).Replace(#13#10, #10).Split([#10]) do
    if L.Contains('Called from:') then
    begin
      FLine:= L;
      Break;
    end;
end;

procedure TDLCrCalledFromResolvedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrCalledFromResolvedTest.BackupWritten;
begin
  Assert.IsTrue(TFile.Exists(FTarget + '.bak'), '.bak missing');
end;

procedure TDLCrCalledFromResolvedTest.CalledFromLinePresent;
begin
  Assert.IsTrue(FLine <> '', 'no "Called from:" line');
end;

procedure TDLCrCalledFromResolvedTest.IncludesCallsAlpha;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLine, 'calledfrom\.TDispatcher\.CallsAlpha \(calledfrom\.pas\)'), 'line: ' + FLine);
end;

procedure TDLCrCalledFromResolvedTest.CallsAlphaIsPlain;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLine, 'calledfrom\.TDispatcher\.CallsAlpha \(calledfrom\.pas\)(?! \?)'), 'line: ' + FLine);
end;

procedure TDLCrCalledFromResolvedTest.ExcludesCallsBeta;
begin
  Assert.IsTrue(FLine <> '', 'positive control: the line exists');
  Assert.IsFalse(FLine.Contains('CallsBeta'), 'line: ' + FLine);
end;

procedure TDLCrCalledFromResolvedTest.IncludesCallsUnknownMarked;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLine, 'calledfrom\.TDispatcher\.CallsUnknown \(calledfrom\.pas\) \?'), 'line: ' + FLine);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrCalledFromResolvedTest);

end.
