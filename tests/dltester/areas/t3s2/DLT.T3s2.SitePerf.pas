unit DLT.T3s2.SitePerf;

/// <summary>Twin of run_v163_SITEPERF.ps1 (1.63 SITE-PERF): `drag-lint site` reads each symbol's resolved callers once (ReadCallers cache + cached impact walk). P1 DRAGLINT_PROFILE reports "&lt;n&gt; distinct symbol(s) read"; P2 the cache read at least one and at most 40 symbols (what the 9-page fixture can hold) and the TStore page still lists callers and impact rows.</summary>
/// <remarks>Same 5 checks as the runner without -BaseExe (fixture indexed, site exits 0, P1, P2, P2 control -> 5 tests). The runner's P3 (byte-identical tree against an older engine) exists only with -BaseExe and has no twin. Fixture tests\fixtures\site2 is copied into a scratch folder; index and `site --full` are SPAWNED with DRAGLINT_DOT (graphviz dot.exe at C:\Projects\GraphWiz, a tool, never a project DB) and DRAGLINT_PROFILE=1 set for the call, as the runner does for every call. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_SITEPERF.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2SitePerfTest = class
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
    procedure T1SitePerfCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s2.Common;

const
  DotExe = 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin\dot.exe';  // dl-hyg:ok a graphviz tool path (the runner's -Dot default), not a temp location
  MaxSymbols = 40;

procedure TDLT3s2SitePerfTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2siteperf');
  try
    if not TFile.Exists(DotExe) then
      raise EFileNotFoundException.Create('no dot.exe at ' + DotExe);
    Fx.CopyFixture('tests\fixtures\site2');
    var Db: string:= Fx.P('site2.sqlite');
    var Env: TArray<string>:= ['DRAGLINT_DOT', DotExe, 'DRAGLINT_PROFILE', '1'];
    var Ix: TDLProcResult:= TT3s2.GoEnv(Fx, ['index', '--project', Fx.P('SiteFix2.dproj'), '--db', Db], Env);
    FRec.Add('fixture indexed', TFile.Exists(Db) and (Ix.ExitCode = 0), 'exit=' + IntToStr(Ix.ExitCode));

    var Out1: string:= Fx.P('new');
    var R: TDLProcResult:= TT3s2.GoEnv(Fx, ['site', '--db', Db, '--output', Out1, '--full'], Env);
    FRec.Add('site exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' err=' + R.StdErr.Trim);
    var M: TMatch:= TRegEx.Match(R.StdErr, 'impact (\d+) walk\(s\) [\d.,]+s, (\d+) distinct symbol\(s\) read');
    FRec.Add('P1 profile line reports the distinct symbols read', M.Success, R.StdErr.Trim);
    FRec.Add('P2 positive control: the cache read at least one symbol and at most the 40 the fixture can hold',
      M.Success and (StrToIntDef(M.Groups[2].Value, 0) >= 1) and (StrToIntDef(M.Groups[2].Value, 0) <= MaxSymbols), M.Value);
    var Page: string:= TFile.ReadAllText(TPath.Combine(Out1, 'types\SiteCore.TStore.html'), TEncoding.ASCII);
    FRec.Add('P2 control: TStore page lists callers and impact rows', Page.Contains('class="caller"') and Page.Contains('data-depth="1"'), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s2SitePerfTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2SitePerfTest.T1SitePerfCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SitePerfCheck', ['fixture indexed', 'site exits 0', 'P1 profile line reports the distinct symbols read',
    'P2 positive control: the cache read at least one symbol and at most the 40 the fixture can hold', 'P2 control: TStore page lists callers and impact rows']);
  TDUnitX.RegisterTestFixture(TDLT3s2SitePerfTest);

end.
