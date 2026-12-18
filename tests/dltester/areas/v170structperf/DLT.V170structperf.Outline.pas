unit DLT.V170structperf.Outline;

/// <summary>1.70 STRUCTPERF: `outline --file` is what fills the IDE Structure panel. A large unit is
/// answered from its index well inside a time budget, and a unit the index does not hold yet because
/// an index run is writing that index RIGHT NOW is outlined from the file instead of answering empty.</summary>
/// <remarks>Measured 2026-12-18 on copies of the DL and ORM3 indexes: 0.1-0.3 s per largest unit
/// (DRagLint.CLI.pas 1.7 MB, iSetupDefaults.pas, dxRibbon.pas), unchanged while an index run writes
/// the same index; during a --rebuild the file walk leaves a unit out of the index for minutes and
/// outline exited 2 "no index that resolves here contains", so the panel stayed empty until the next
/// visit fetched again.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Outline latency on a large unit, and the answer while an index run writes the index.</summary>
  [TestFixture]
  [Category('v170structperf')]
  TDLV170StructPerfOutlineTest = class
  strict private
    FFx   : TC4Fx;
    FBig  : string;
    FBigDb: string;
    FRbDb : string;
  public
    /// <summary>Writes the synthetic large unit and indexes it; builds a second index without it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The large unit is outlined from its index, every routine listed, inside the budget.</summary>
    [Test] procedure T1_LargeUnitFromIndexInsideBudget;
    /// <summary>While an index run writes the index and the unit is not in it yet: outlined from the file, exit 0, said on stderr.</summary>
    [Test] procedure T2_UnitMissingWhileIndexRunWritesIsOutlinedFromFile;
    /// <summary>Positive control: the same index with no run writing it still refuses the unit (exit 2).</summary>
    [Test] procedure T3_UnitMissingWithNoRunIsStillRefused;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

const
  Routines     = 1500;   { ~300 KB of source: large enough that a full-file parse is seconds, an index read is not }
  BudgetMs     = 3000;   { measured 0.28 s for twice this unit; process start included }
  RunNote      = 'is being written by an index run';
  RefusedText  = 'no index that resolves here contains';
  ShowChars    = 300;    { how much of the answer a failure message quotes }

procedure TDLV170StructPerfOutlineTest.SetupFixture;
var
  SB: TStringBuilder;
begin
  FFx:= TC4Fx.Create('v170-structperf');
  SB:= TStringBuilder.Create;
  try
    SB.AppendLine('unit SynBig;').AppendLine.AppendLine('interface').AppendLine.AppendLine('type');
    SB.AppendLine('  TBig = class').AppendLine('  public');
    for var I:= 0 to Routines - 1 do
      SB.AppendFormat('    function M%d(const pA: Integer; const pB: string): Integer;', [I]).AppendLine;
    SB.AppendLine('  end;').AppendLine.AppendLine('implementation').AppendLine;
    for var I:= 0 to Routines - 1 do
    begin
      SB.AppendFormat('function TBig.M%d(const pA: Integer; const pB: string): Integer;', [I]).AppendLine;
      SB.AppendLine('begin');
      SB.AppendFormat('  Result:= (pA + Length(pB)) * %d;', [I]).AppendLine;
      SB.AppendLine('end;').AppendLine;
    end;
    SB.AppendLine('end.');
    FFx.Put('big\SynBig.pas', SB.ToString);
  finally
    SB.Free;
  end;
  FFx.Put('other\SynSmall.pas', 'unit SynSmall;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  FBig  := FFx.P('big\SynBig.pas');
  FBigDb:= FFx.P('big.sqlite');
  FRbDb := FFx.P('rb.sqlite');
  var R: TDLProcResult:= TT4S10.Eng(['index', FFx.P('big'), '--db', TT4fDb.Guard(FBigDb)], FFx.Work);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  R:= TT4S10.Eng(['index', FFx.P('other'), '--db', TT4fDb.Guard(FRbDb)], FFx.Work);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

procedure TDLV170StructPerfOutlineTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV170StructPerfOutlineTest.T1_LargeUnitFromIndexInsideBudget;
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  var R: TDLProcResult:= TT4S10.Eng(['outline', '--file', FBig, '--format', 'json', '--db', FBigDb], FFx.Work);
  Sw.Stop;
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.IsTrue(TT4S10.Rx(R.StdOut, '"qname": "SynBig\.TBig\.M' + IntToStr(Routines - 1) + '"'), 'the last routine must be listed');
  Assert.IsTrue(Sw.ElapsedMilliseconds < BudgetMs,
    Format('outline of a %d-routine unit from its index took %d ms (budget %d ms)', [Routines, Sw.ElapsedMilliseconds, BudgetMs]));
end;

procedure TDLV170StructPerfOutlineTest.T2_UnitMissingWhileIndexRunWritesIsOutlinedFromFile;
begin
  { <db>.indexing.lock exists exactly while an index run holds the database (AcquireIndexLock) }
  TFile.WriteAllText(FRbDb + '.indexing.lock', '');
  try
    var R: TDLProcResult:= TT4S10.Eng(['outline', '--file', FBig, '--format', 'json', '--db', FRbDb], FFx.Work);
    Assert.AreEqual(0, R.ExitCode, R.Both);
    Assert.IsTrue(TT4S10.Rx(R.StdOut, '"qname": "SynBig\.TBig\.M0"'), 'outlined from the file: ' + Copy(R.StdOut, 1, ShowChars));
    Assert.Contains(R.StdErr, RunNote);
  finally
    TFile.Delete(FRbDb + '.indexing.lock');
  end;
end;

procedure TDLV170StructPerfOutlineTest.T3_UnitMissingWithNoRunIsStillRefused;
begin
  var R: TDLProcResult:= TT4S10.Eng(['outline', '--file', FBig, '--format', 'json', '--db', FRbDb], FFx.Work);
  Assert.AreEqual(2, R.ExitCode, R.Both);
  Assert.Contains(R.Both, RefusedText);
  Assert.DoesNotContain(R.Both, RunNote);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170StructPerfOutlineTest);

end.
