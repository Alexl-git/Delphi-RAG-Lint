unit DLT.T4as3.ResolveStaleReceiverGuard;

/// <summary>Twin of run_resolve_stale_receiver_guard.ps1: a fresh index withholds nothing (positive control: the hash basis matches), a source edited since it was indexed has its receiver write WITHHELD in the full-corpus resolve pass, and the stored resolved caller survives that pass.</summary>
/// <remarks>Same 6 checks as the runner; the engine is SPAWNED, DRAGLINT_NO_SCOPED_RESOLVE=1 is set for the stale `index` call only (TT43.GoEnv). Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_resolve_stale_receiver_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3ResolveStaleReceiverGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1StaleReceiverCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

procedure TDLT4as3ResolveStaleReceiverGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3stalercv');
  try
    Fx.Put('a.pas', TT4.Ln(['unit a;', '', 'interface', '', 'type', '  TThing = class', '    constructor Make(AValue: Integer);', '  end;', '', 'implementation', '',
      'constructor TThing.Make(AValue: Integer);', 'begin', 'end;', '', 'end.']));
    Fx.Put('b.pas', TT4.Ln(['unit b;', '', 'interface', '', 'uses', '  a;', '', 'function Build: TThing;', '', 'implementation', '', 'function Build: TThing;', 'begin',
      '  Result := TThing.Make(1);', 'end;', '', 'end.']));
    var Db: string:= Fx.P('stale.sqlite');
    var R1: string:= TT4.Go(Fx, ['index', Fx.Work, '--db', Db]).Both;
    FRec.Add('SANITY: both units indexed with no errors', TT43.Rx(R1, 'a\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors') and TT43.Rx(R1, 'b\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors'), R1);
    FRec.Add('POSITIVE CONTROL: a FRESH index withholds NOTHING (hash basis matches the indexer)', not TT43.Rx(R1, 'WITHHELD'), R1);
    var Res1: string:= TT4.Go(Fx, ['query', 'find-callers', '--name', 'Make', '--resolved', '--db', Db]).Both;
    FRec.Add('SANITY: Build resolves as a caller before the stale run', TT43.Rx(Res1, 'b\.Build\b'), Res1);
    Fx.Put('b.pas', '{ shifted }'#13#10'{ shifted }'#13#10'{ shifted }'#13#10 + Fx.Text('b.pas'));
    Fx.Put('c.pas', TT4.Ln(['unit c;', '', 'interface', '', 'procedure Unrelated;', '', 'implementation', '', 'procedure Unrelated; begin end;', '', 'end.']));
    var R2: string:= TT43.GoEnv(Fx, ['index', Fx.P('c.pas'), '--db', Db], ['DRAGLINT_NO_SCOPED_RESOLVE=1']).Both;
    FRec.Add('SANITY: the resolve pass actually ran (else the next assert is vacuous)', TT43.Rx(R2, 'resolve: calls\s+\d+ edge'), R2);
    FRec.Add('the guard FIRES: a stale source file has its receiver write withheld', TT43.Rx(R2, 'WITHHELD'), R2);
    var Res2: string:= TT4.Go(Fx, ['query', 'find-callers', '--name', 'Make', '--resolved', '--db', Db]).Both;
    FRec.Add('DATA SURVIVED: Build is STILL a resolved caller after the stale run', TT43.Rx(Res2, 'b\.Build\b'), Res2);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3ResolveStaleReceiverGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3ResolveStaleReceiverGuardTest.T1StaleReceiverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1StaleReceiverCheck', ['SANITY: both units indexed with no errors', 'POSITIVE CONTROL: a FRESH index withholds NOTHING (hash basis matches the indexer)',
    'SANITY: Build resolves as a caller before the stale run', 'SANITY: the resolve pass actually ran (else the next assert is vacuous)',
    'the guard FIRES: a stale source file has its receiver write withheld', 'DATA SURVIVED: Build is STILL a resolved caller after the stale run']);
  TDUnitX.RegisterTestFixture(TDLT4as3ResolveStaleReceiverGuardTest);

end.
