unit DLT.T2c1.ConcatInLoopForIn;

/// <summary>concat-in-loop must fire inside a `for X in Y do` loop exactly as inside `for I := A to B do`
/// (the sidecar's require_ancestor list must name the grammar's foreach node), and must stay silent
/// outside a loop and after an L6 reset inside a foreach.</summary>
/// <remarks>Twin of tests\autotest\run_concat_in_loop_for_in.ps1 (5 Checks -> 6 tests incl. the
/// json shape check; same expectations; asserted on `lint --json` start_line). Category t2c1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_concat_in_loop_for_in.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c1')]
  TDLT2cConcatForInTest = class
  strict private
    FWork: string;
    FPas: string;
    FFired: TArray<Integer>;
    FTotal: Integer;
    FShapeOk: Boolean;
  public
    /// <summary>Lints the fixture once with --json.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>All four fixture statements are located.</summary>
    [Test] procedure FixtureStatementsLocated;
    /// <summary>lint --json returns findings carrying a start_line.</summary>
    [Test] procedure JsonShape;
    /// <summary>for X in Arr do S := S + X fires (foreach).</summary>
    [Test] procedure ForInFires;
    /// <summary>for I := 0 to N do S2 := S2 + X fires (positive control).</summary>
    [Test] procedure ForToFires;
    /// <summary>S3 := S3 + X outside any loop stays silent.</summary>
    [Test] procedure OutsideLoopSilent;
    /// <summary>T := 'row '; T := T + X inside a foreach (L6 reset) stays silent.</summary>
    [Test] procedure ResetInForInSilent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c1.Common,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

procedure TDLT2cConcatForInTest.SetupFixture;
begin
  var Src: string;
  FWork:= TT2c.Stage('concatforin', ['ConcatForIn.pas.txt'], Src);
  FPas:= TPath.Combine(Src, 'ConcatForIn.pas');
  var Raw: string:= TDLEngine.Run(['lint', FPas, '--json'], FWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  var Found: TDLFindings:= TDLJson.Findings(Raw.Substring(B));
  FTotal:= Length(Found.Items);
  FShapeOk:= (FTotal > 0) and (Found.Items[0].StartLine > 0);
  FFired:= nil;
  for var F: TDLFinding in Found.Items do
    if (F.Rule = 'concat-in-loop') and not TT2c.Has(FFired, F.StartLine) then
      FFired:= FFired + [F.StartLine];
end;

procedure TDLT2cConcatForInTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2cConcatForInTest.FixtureStatementsLocated;
begin
  Assert.IsTrue(TT2c.LineOf(FPas, 'for X in Arr do S := S + X;') > 0, 'for-in statement');
  Assert.IsTrue(TT2c.LineOf(FPas, 'for I := 0 to N do S2 := S2 + X;') > 0, 'for-to statement');
  Assert.IsTrue(TT2c.LineOf(FPas, 'S3 := S3 + X;') > 0, 'outside-loop statement');
  Assert.IsTrue(TT2c.LineOf(FPas, 'T := T + X;') > 0, 'reset statement');
end;

procedure TDLT2cConcatForInTest.JsonShape;
begin
  Assert.IsTrue(FShapeOk, Format('lint --json returned findings with a start_line (%d findings total)', [FTotal]));
end;

procedure TDLT2cConcatForInTest.ForInFires;
begin
  var L: Integer:= TT2c.LineOf(FPas, 'for X in Arr do S := S + X;');
  Assert.IsTrue(TT2c.Has(FFired, L), Format('foreach concat (line %d) must fire; fired: %s', [L, TT2c.Show(FFired)]));
end;

procedure TDLT2cConcatForInTest.ForToFires;
begin
  var L: Integer:= TT2c.LineOf(FPas, 'for I := 0 to N do S2 := S2 + X;');
  Assert.IsTrue(TT2c.Has(FFired, L), Format('for-to concat (line %d) must fire; fired: %s', [L, TT2c.Show(FFired)]));
end;

procedure TDLT2cConcatForInTest.OutsideLoopSilent;
begin
  var L: Integer:= TT2c.LineOf(FPas, 'S3 := S3 + X;');
  Assert.IsTrue(TT2c.Has(FFired, TT2c.LineOf(FPas, 'for X in Arr do S := S + X;')), 'control: the foreach concat fires in this run, so the silence below is real');
  Assert.IsFalse(TT2c.Has(FFired, L), Format('concat outside a loop (line %d) must not fire; fired: %s', [L, TT2c.Show(FFired)]));
end;

procedure TDLT2cConcatForInTest.ResetInForInSilent;
begin
  var L: Integer:= TT2c.LineOf(FPas, 'T := T + X;');
  Assert.IsTrue(TT2c.Has(FFired, TT2c.LineOf(FPas, 'for X in Arr do S := S + X;')), 'control: the foreach concat fires in this run, so the silence below is real');
  Assert.IsFalse(TT2c.Has(FFired, L), Format('L6 reset in a foreach (line %d) must not fire; fired: %s', [L, TT2c.Show(FFired)]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cConcatForInTest);

end.
