unit DLT.T4e7.FreshFindings;

/// <summary>Twin of run_fresh_findings.ps1: files.last_compiled_unix exists after a migrate, the store-freshness self-test
/// passes, `refresh-findings` compiles a bare .dpr (dcc64), stores H2219 for an unused private method, and walks the
/// full -> noop -> incremental -> noop mode transitions.</summary>
/// <remarks>ENGDCC: every `refresh-findings` run (the engine starts dcc64) goes through TT4eDcc.GatedRun on TDLPaths.EngineExe;
/// index / schema / query / test-store-freshness run on the process route (TT4e7Fx), stdout only where the runner drops
/// stderr; scratch DBs only. The runner has no SKIP. 9 checks -> 9 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fresh_findings.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7FreshFindingsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7FreshFindingsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e7.Common;

const
  C_COL = 'files.last_compiled_unix column exists';
  C_STORE = 'store-freshness self-test OK';
  C_RAN = 'refresh-findings exits 0/1 (ran)';
  C_MODE = 'refresh-findings JSON has a mode field';
  C_COMP = 'compile ran and produced a finding (dcc64 reachable)';
  C_H2219 = 'H2219 stored for the unused private method';
  C_NOOP = 'refresh-findings second run is a noop (nothing stale)';
  C_INC = '1 stale -> incremental mode';
  C_NOOP2 = '0 stale after incremental -> noop mode';
  TOUCH_DELAY_MS = 1100;
  UHINT = 'unit UHint;'#13#10'interface'#13#10'type'#13#10'  TThing = class'#13#10'  private'#13#10 +
    '    procedure NeverCalled;'#13#10'  public'#13#10'    procedure DoIt;'#13#10'  end;'#13#10'implementation'#13#10 +
    'procedure TThing.NeverCalled; begin end;'#13#10'procedure TThing.DoIt; begin end;'#13#10'end.'#13#10;
  FFPROJ = 'program FFProj;'#13#10'uses UHint in ''UHint.pas'';'#13#10'begin'#13#10'end.'#13#10;

function Ids: TArray<string>;
begin
  Result:= [C_COL, C_STORE, C_RAN, C_MODE, C_COMP, C_H2219, C_NOOP, C_INC, C_NOOP2];
end;

/// <summary>`refresh-findings --project &lt;dpr&gt; --db &lt;db&gt; --json`, stdout only, holding a gate slot.</summary>
function Refresh(const pDpr, pDb, pWork: string): TDLProcResult;
begin
  Result:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['refresh-findings', '--project', pDpr, '--db', pDb, '--json'], pWork);
end;

procedure TDLT4e7FreshFindingsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7fresh');
  try
    try
      Fx.OutOnly:= True;
      var Db: string:= Fx.P('ff.sqlite');
      Fx.Put('src\Empty.pas', 'unit Empty;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
      Fx.Run(['index', Fx.P('src'), '--db', Db]);
      var Schema: string:= Fx.Run(['schema', '--json', '--db', Db]).Out;
      FRec.Add(C_COL, C4Rx(Schema, 'last_compiled_unix'), 'schema had no such column');
      var St: TC4Res:= Fx.Run(['test-store-freshness', '--db', Db]);
      FRec.Add(C_STORE, St.Code = 0, 'out=' + St.Out);

      Fx.Put('ffproj\UHint.pas', UHINT);
      Fx.Put('ffproj\FFProj.dpr', FFPROJ);
      var Proj: string:= Fx.P('ffproj');
      var Dpr: string:= TPath.Combine(Proj, 'FFProj.dpr');
      var Db2: string:= Fx.P('ff2.sqlite');
      Fx.Run(['index', Proj, '--db', Db2]);
      var R: TDLProcResult:= Refresh(Dpr, Db2, Fx.Work);
      var Out: string:= R.StdOut;
      FRec.Add(C_RAN, R.ExitCode <= 1, Format('exit=%d out=%s', [R.ExitCode, Out]));
      FRec.Add(C_MODE, C4Rx(Out, '"mode"\s*:\s*"(full|incremental|noop)"'), 'out=' + Out);
      FRec.Add(C_COMP, C4Rx(Out, '"exitCode"\s*:\s*0') and C4Rx(Out, '"findings"\s*:\s*[1-9]'), 'out=' + Out);
      var Dump: string:= Fx.Run(['query', 'hints', '--db', Db2]).Out;
      FRec.Add(C_H2219, C4Rx(Dump, 'NeverCalled') or C4Rx(Dump, 'H2219'), 'dump=' + Dump);

      var Out2: string:= Refresh(Dpr, Db2, Fx.Work).StdOut;
      FRec.Add(C_NOOP, C4Rx(Out2, '"mode"\s*:\s*"noop"'), 'out2=' + Out2);

      Sleep(TOUCH_DELAY_MS);
      TFile.SetLastWriteTime(TPath.Combine(Proj, 'UHint.pas'), Now);
      Fx.Run(['index', Proj, '--db', Db2]);
      var M1: string:= Refresh(Dpr, Db2, Fx.Work).StdOut;
      FRec.Add(C_INC, C4Rx(M1, '"mode"\s*:\s*"incremental"'), 'out=' + M1);
      var M2: string:= Refresh(Dpr, Db2, Fx.Work).StdOut;
      FRec.Add(C_NOOP2, C4Rx(M2, '"mode"\s*:\s*"noop"'), 'out=' + M2);
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7FreshFindingsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7FreshFindingsTest.TT4e7FreshFindingsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7FreshFindingsCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7FreshFindingsTest);

end.
