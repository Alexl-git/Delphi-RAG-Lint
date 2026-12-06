unit DLT.T4as3.ResolveReasonText;

/// <summary>Twin of run_resolve_reason_text.ps1: the log text of an `index --resolve-only` pass tells the truth (the clear is the named reason; the WITHHELD line says the clear removed the edges, not that they were left alone).</summary>
/// <remarks>Same 6 checks as the runner; the engine is SPAWNED (text output of a fresh process). Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_resolve_reason_text.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3ResolveReasonTextTest = class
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
    procedure T1ResolveReasonCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

procedure TDLT4as3ResolveReasonTextTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3resreason');
  try
    Fx.Put('src\uCallee.pas', TT4.Ln(['unit uCallee;', 'interface', 'procedure Target;', 'implementation', 'procedure Target;', 'begin', 'end;', 'end.']));
    Fx.Put('src\uCaller.pas', TT4.Ln(['unit uCaller;', 'interface', 'uses uCallee;', 'procedure Go;', 'implementation', 'procedure Go;', 'begin', '  Target;', 'end;', 'end.']));
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('r.sqlite');
    TT4.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('fixture indexed', TFile.Exists(Db));
    var Plain: string:= TT4.Go(Fx, ['index', Src, '--db', Db, '--resolve-only']).Both;
    FRec.Add('unchanged DB: reason names the clear', TT43.Rx(Plain, 'whole database because a full edge clear was asked for'));
    FRec.Add('unchanged DB: the vague reason is gone', not TT43.Rx(Plain, 'recorded no file writes'));
    Fx.Put('src\uCaller.pas', TT4.Ln(['unit uCaller;', 'interface', 'uses uCallee;', 'procedure Go;', 'implementation', 'procedure Go;', 'begin', '  Target;', '  Target;', 'end;', 'end.']));
    var Stale: string:= TT4.Go(Fx, ['index', Src, '--db', Db, '--resolve-only']).Both;
    FRec.Add('stale file: WITHHELD line present (control that the scenario fires)', TT43.Rx(Stale, 'WITHHELD'));
    FRec.Add('stale file: text does not claim edges were left alone', not TT43.Rx(Stale, 'WITHHELD[^\r\n]*left alone'));
    FRec.Add('stale file: text says the clear removed them', TT43.Rx(Stale, 'WITHHELD[^\r\n]*cleared all call edges'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3ResolveReasonTextTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3ResolveReasonTextTest.T1ResolveReasonCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ResolveReasonCheck', ['fixture indexed', 'unchanged DB: reason names the clear', 'unchanged DB: the vague reason is gone',
    'stale file: WITHHELD line present (control that the scenario fires)', 'stale file: text does not claim edges were left alone', 'stale file: text says the clear removed them']);
  TDUnitX.RegisterTestFixture(TDLT4as3ResolveReasonTextTest);

end.
