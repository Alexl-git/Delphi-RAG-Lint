unit DLT.D2b2.DocBodyCallSiteLabel;

/// <summary>A call from a main block or an initialization section is not labelled "declaration" (run_doc_body_call_site_label.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_body_call_site_label.ps1 (6 checks -> 6 tests). Category d2b2.
/// Ping is called from UsePing, from uBody's initialization and from app.dpr's main block; TRec is used only
/// in declaration position (B11 keeps the word "declaration" there).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Called-from / Used-by site labels.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocBodyCallSiteLabelTest = class
  strict private
    FWork: string;
    FExit1: Integer;
    FExit2: Integer;
    FCalled: string;
    FUsed: string;
  public
    /// <summary>Stages the fixture, indexes it and documents Ping and TRec.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>document Ping / TRec exit 0.</summary>
    [Test] procedure DocumentExitsZero;
    /// <summary>Called from: names UsePing (positive control).</summary>
    [Test] procedure CalledFromNamesUsePing;
    /// <summary>Called from: names main block (app.dpr).</summary>
    [Test] procedure CalledFromNamesMainBlock;
    /// <summary>Called from: names uBody.initialization (uBody.pas).</summary>
    [Test] procedure CalledFromNamesInitialization;
    /// <summary>Called from: does NOT name declaration.</summary>
    [Test] procedure CalledFromNotDeclaration;
    /// <summary>Used by: names declaration (uBody.pas).</summary>
    [Test] procedure UsedByNamesDeclaration;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

procedure TDLD2b2DocBodyCallSiteLabelTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.NewWork('d2b2bodysite', Src);
  var UnitFile: string:= Src + '\uBody.pas';
  TD1.Put(UnitFile, 'unit uBody;'#10'interface'#10'type'#10'  TRec = record'#10'    A: Integer;'#10'  end;'#10 +
    'procedure Ping;'#10'procedure UsePing;'#10'implementation'#10'var'#10'  GRec: TRec;'#10 +
    'procedure Ping;'#10'begin'#10'end;'#10'procedure UsePing;'#10'begin'#10'  Ping;'#10'end;'#10 +
    'initialization'#10'  Ping;'#10'end.'#10);
  TD1.Put(Src + '\app.dpr', 'program app;'#10'uses'#10'  uBody in ''uBody.pas'';'#10'begin'#10'  Ping;'#10'end.'#10);
  var Db: string:= Src + '\fx.sqlite';
  TD1.Spawn(['index', Src, '--db', Db], FWork);
  FExit1:= TD1.Spawn(['document', '--qname', 'uBody.Ping', '--db', Db, '--apply', '--no-backup'], Src).ExitCode;
  FExit2:= TD1.Spawn(['document', '--qname', 'uBody.TRec', '--db', Db, '--apply', '--no-backup'], Src).ExitCode;
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(UnitFile));
  var Ping: string:= TD1.BlockAbove(Lines, '^\s*procedure\s+Ping;');
  var Rec: string:= TD1.BlockAbove(Lines, '^\s*TRec\s*=\s*record');
  FCalled:= TRegEx.Match(Ping, 'Called from:[^\r\n]*', [roIgnoreCase]).Value;
  FUsed:= TRegEx.Match(Rec, 'Used by:[^\r\n]*', [roIgnoreCase]).Value;
end;

procedure TDLD2b2DocBodyCallSiteLabelTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocBodyCallSiteLabelTest.DocumentExitsZero;
begin
  Assert.IsTrue((FExit1 = 0) and (FExit2 = 0), Format('ec=%d/%d', [FExit1, FExit2]));
end;

procedure TDLD2b2DocBodyCallSiteLabelTest.CalledFromNamesUsePing;
begin
  Assert.IsTrue(TD1.M(FCalled, '\bUsePing\b'), FCalled);
end;

procedure TDLD2b2DocBodyCallSiteLabelTest.CalledFromNamesMainBlock;
begin
  Assert.IsTrue(TD1.M(FCalled, 'main block \(app\.dpr\)'), FCalled);
end;

procedure TDLD2b2DocBodyCallSiteLabelTest.CalledFromNamesInitialization;
begin
  Assert.IsTrue(TD1.M(FCalled, 'uBody\.initialization \(uBody\.pas\)'), FCalled);
end;

procedure TDLD2b2DocBodyCallSiteLabelTest.CalledFromNotDeclaration;
begin
  Assert.IsFalse(TD1.M(FCalled, '\bdeclaration\b'), FCalled);
end;

procedure TDLD2b2DocBodyCallSiteLabelTest.UsedByNamesDeclaration;
begin
  Assert.IsTrue(TD1.M(FUsed, 'declaration \(uBody\.pas\)'), FUsed);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocBodyCallSiteLabelTest);

end.
