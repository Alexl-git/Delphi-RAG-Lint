unit DLT.V210tailsf.Tails;

/// <summary>2.1 tails, second round (lane TAILS21F): a routine whose impl_start_line is 0 (no body in this unit) must show its
/// declaration line where a report names it, not line 0 (the COALESCE(impl_start_line, ...) queries that predate the 0 value).</summary>
/// <remarks>Process route (the engine is SPAWNED, DLT.T3s1.Common). Every test writes its own scratch folder. Category v210tailsf.
/// The rename post-apply re-index forwarding --library-db has no test here: it needs a stale owner project and the compile gate
/// (msbuild); the forwarding is the same TUsesReindex.LibraryDbs path convert-apply uses.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The TAILS21F items, one test per surface that shows a line.</summary>
  [TestFixture]
  [Category('v210tailsf')]
  TDLV210TailsfTest = class
  public
    /// <summary>ask crosses-boundary: a transport routine with no body (external) is named at its declaration line, not without one.</summary>
    [Test] procedure CrossesBoundaryTransportCallWithoutBodyHasItsLine;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

procedure TDLV210TailsfTest.CrossesBoundaryTransportCallWithoutBodyHasItsLine;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v210tailsf-cb');
  try
    Fx.Put('fx\Pipes.Core.pas', 'unit Pipes.Core;'#10'interface'#10'procedure SendIt;'#10'procedure Ext; external ''x.dll'';'#10 +
      'implementation'#10'procedure SendIt;'#10'begin'#10'end;'#10'end.'#10);
    Fx.Put('fx\Work.pas', 'unit Work;'#10'interface'#10'type'#10'  TW = class'#10'    procedure Go;'#10'  end;'#10'implementation'#10 +
      'uses Pipes.Core;'#10'procedure TW.Go;'#10'begin'#10'  Ext;'#10'  SendIt;'#10'end;'#10'end.'#10);
    var Db: string:= Fx.P('fx.sqlite');
    Assert.AreEqual(0, TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db, '--library-db', 'none']).ExitCode, 'index');
    var R: TDLProcResult:= TT3.Go(Fx, ['ask', 'crosses-boundary', '--target', 'Work.TW.Go', '--db', Db, '--plain', '--out-root', Fx.P('out')]);
    { positive control: the routine with a body shows its body line 6 }
    Assert.IsTrue(TRegEx.IsMatch(R.Both, 'Pipes\.Core\.SendIt @Pipes\.Core\.pas:6'), 'positive control: ' + R.Both);
    Assert.IsTrue(TRegEx.IsMatch(R.Both, 'Pipes\.Core\.Ext @Pipes\.Core\.pas:4'), 'the bodiless routine has no line: ' + R.Both);
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210TailsfTest);

end.
