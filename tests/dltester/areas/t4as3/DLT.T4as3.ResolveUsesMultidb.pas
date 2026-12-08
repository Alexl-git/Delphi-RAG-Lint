unit DLT.T4as3.ResolveUsesMultidb;

/// <summary>Twin of run_resolve_uses_multidb.ps1: `resolve-uses` reads EVERY --db, and its "already in uses" detection works when the target file lives in a different index (project DB) from the symbol (library-style DB), in either --db order.</summary>
/// <remarks>Same 9 checks as the runner; the engine is SPAWNED and the two indexes are built from fixtures written into the scratch folder. Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_resolve_uses_multidb.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3ResolveUsesMultidbTest = class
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
    procedure T1ResolveUsesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

procedure TDLT4as3ResolveUsesMultidbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3resuses');
  try
    Fx.Put('libsrc\ProviderUnit.pas', TT4.Ln(['unit ProviderUnit;', '', 'interface', '', 'const', '  MAGIC_CONST = 42;', '', 'implementation', '', 'end.']));
    Fx.Put('projsrc\ConsumerUnit.pas', TT4.Ln(['unit ConsumerUnit;', '', 'interface', '', 'uses ProviderUnit;', '', 'implementation', '', 'end.']));
    Fx.Put('projsrc\StrangerUnit.pas', TT4.Ln(['unit StrangerUnit;', '', 'interface', '', 'implementation', '', 'end.']));
    var LibDb: string:= Fx.P('library-Test.sqlite');
    var ProjDb: string:= Fx.P('proj.sqlite');
    var Ix1: TDLProcResult:= TT4.Go(Fx, ['index', Fx.P('libsrc'), '--db', LibDb, '--quiet']);
    FRec.Add('index library-Test.sqlite', Ix1.ExitCode = 0, 'exit=' + IntToStr(Ix1.ExitCode) + '; ' + Ix1.Both);
    var Ix2: TDLProcResult:= TT4.Go(Fx, ['index', Fx.P('projsrc'), '--db', ProjDb, '--quiet']);
    FRec.Add('index proj.sqlite', Ix2.ExitCode = 0, 'exit=' + IntToStr(Ix2.ExitCode) + '; ' + Ix2.Both);
    var Consumer: string:= Fx.P('projsrc\ConsumerUnit.pas');
    var Stranger: string:= Fx.P('projsrc\StrangerUnit.pas');
    var R: TDLProcResult:= TT4.Go(Fx, ['resolve-uses', '--name', 'MAGIC_CONST', '--in', Consumer, '--db', LibDb, '--db', ProjDb, '--quiet']);
    FRec.Add('ASSERT: ProviderUnit is found at all', TT43.Rx(R.Both, 'ProviderUnit') and (R.ExitCode = 0), 'exit=' + IntToStr(R.ExitCode) + '; ' + R.Both);
    FRec.Add('ASSERT: ProviderUnit is reported as ALREADY in ConsumerUnit''s uses', TT43.Rx(R.Both, 'already in uses'), R.Both);
    FRec.Add('ASSERT: and it is therefore NOT suggested as an add', not TT43.Rx(R.Both, 'Suggestion:'), R.Both);
    var RS: TDLProcResult:= TT4.Go(Fx, ['resolve-uses', '--name', 'MAGIC_CONST', '--in', Stranger, '--db', LibDb, '--db', ProjDb, '--quiet']);
    FRec.Add('ASSERT: StrangerUnit IS offered the suggestion', TT43.Rx(RS.Both, 'Suggestion:') and TT43.Rx(RS.Both, 'ProviderUnit'), RS.Both);
    FRec.Add('ASSERT: and StrangerUnit is NOT told it already uses it', not TT43.Rx(RS.Both, 'already in uses'), RS.Both);
    var Swap: TDLProcResult:= TT4.Go(Fx, ['resolve-uses', '--name', 'MAGIC_CONST', '--in', Consumer, '--db', ProjDb, '--db', LibDb, '--quiet']);
    FRec.Add('ASSERT: swapping --db order gives the same answer', SameText(Swap.Both, R.Both), 'swapped=' + Swap.Both + ' original=' + R.Both);
    var None: TDLProcResult:= TT4.Go(Fx, ['resolve-uses', '--name', 'ZZZ_NoSuchSymbol', '--db', LibDb, '--db', ProjDb, '--quiet']);
    FRec.Add('control: an absent symbol still reports "No unit" and exits 1', TT43.Rx(None.Both, 'No unit') and (None.ExitCode = 1), 'exit=' + IntToStr(None.ExitCode) + '; ' + None.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3ResolveUsesMultidbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3ResolveUsesMultidbTest.T1ResolveUsesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ResolveUsesCheck', ['index library-Test.sqlite', 'index proj.sqlite', 'ASSERT: ProviderUnit is found at all',
    'ASSERT: ProviderUnit is reported as ALREADY in ConsumerUnit''s uses', 'ASSERT: and it is therefore NOT suggested as an add', 'ASSERT: StrangerUnit IS offered the suggestion',
    'ASSERT: and StrangerUnit is NOT told it already uses it', 'ASSERT: swapping --db order gives the same answer', 'control: an absent symbol still reports "No unit" and exits 1']);
  TDUnitX.RegisterTestFixture(TDLT4as3ResolveUsesMultidbTest);

end.
