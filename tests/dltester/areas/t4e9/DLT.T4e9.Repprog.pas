unit DLT.T4e9.Repprog;

/// <summary>Twin of run_v152_REPPROG.ps1: builds tests\ReportProgressTests.dpr (Win32 and Win64) and runs it, then a source guard that every Reports question goes through the progress window (StartReport, package membership).</summary>
/// <remarks>FIXDCC: both builds through TT4e9.GatedBat (gated, scratch output). rsvars.bat missing -> the runner SKIP for every id. The run check id is static (the runner prints the counts into its name). 11 checks -> 11 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_REPPROG.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9RepprogTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e9RepprogCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.RegularExpressions,
  System.Generics.Collections,
  System.DateUtils,
  System.Math,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e9.Common;

const
  TAIL_LINES = 4;
  PLUGIN_SRC = 'src\delphi-plugin';
  C_START = 'StartReport exists (the guard is anchored to something real)';
  C_FORM = 'StartReport opens TDragLintReportProgressForm';
  C_NOENQ = 'StartReport does not enqueue the report on the job queue';
  C_HOLD = 'StartReport holds the report DB for the run (no reindex starts under it)';
  C_INVOKE = 'InvokeReportQuestion calls StartReport';
  C_GONE = 'EnqueueReport is gone';
  C_DPK = 'the package contains DragLint.Plugin.ReportProgress (.dpk and .dproj)';

function BuildId(const pDcc: string): string;
begin
  Result:= 'ReportProgressTests builds (' + pDcc + ')';
end;

function RunId(const pDcc: string): string;
begin
  Result:= 'ReportProgressTests (' + pDcc + '): N passed, 0 failed';
end;

function Ids: TArray<string>;
begin
  Result:= [BuildId('dcc32'), RunId('dcc32'), BuildId('dcc64'), RunId('dcc64'), C_START, C_FORM, C_NOENQ, C_HOLD, C_INVOKE,
    C_GONE, C_DPK];
end;

procedure TDLT4e9RepprogTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9repprog');
  try
    try
      var TestsDir: string:= TDLPaths.Repo('tests');
      var Plug: string:= TDLPaths.Repo(PLUGIN_SRC);
      for var Dcc: string in ['dcc32', 'dcc64'] do
      begin
        var OutDir: string:= Fx.P(Dcc);
        TDirectory.CreateDirectory(OutDir);
        var B: TDLProcResult:= TT4e9.GatedBat(OutDir, 'build.bat', ['cd /d "' + TestsDir + '"',
          Dcc + ' -CC -B -NSSystem;Winapi;Vcl -E"' + OutDir + '" -N0"' + OutDir + '" ReportProgressTests.dpr']);
        var Exe: string:= TPath.Combine(OutDir, 'ReportProgressTests.exe');
        var Ok: Boolean:= TT4e9.BuildOk(B);
        FRec.Add(BuildId(Dcc), Ok, TT4e9.Tail(B.StdOut, TAIL_LINES));
        if not Ok or not TFile.Exists(Exe) then
        begin
          FRec.Add(RunId(Dcc), False, 'not reached: the build failed');
          Continue;
        end;
        var Run: TDLProcResult:= TDLProcess.Run(Exe, [], OutDir);
        var M: TMatch:= TRegEx.Match(Run.Both, '(\d+) passed, (\d+) failed');
        FRec.Add(RunId(Dcc), M.Success and (M.Groups[2].Value = '0') and (Run.ExitCode = 0), M.Value + ' exit ' + Run.ExitCode.ToString);
      end;
      var Src: string:= TFile.ReadAllText(TPath.Combine(Plug, 'DragLint.Plugin.Reports.pas'));
      var Start: Integer:= Src.IndexOf('procedure StartReport(');
      var Body: string:= '';
      if Start >= 0 then
      begin
        var Stop: Integer:= Src.IndexOf(#10'end;', Start);
        Body:= Src.Substring(Start, Max(0, Stop - Start));
      end;
      FRec.Add(C_START, Body <> '');
      FRec.Add(C_FORM, Body.Contains('TDragLintReportProgressForm.CreateRun'));
      FRec.Add(C_NOENQ, not Body.Contains('JobQueue.Enqueue'));
      FRec.Add(C_HOLD, Body.Contains('HoldDb') and Body.Contains('ReleaseDb'));
      FRec.Add(C_INVOKE, C4Rx(Src, 'StartReport\(Q\.Id'));
      FRec.Add(C_GONE, not Src.Contains('EnqueueReport'));
      var Dpk: string:= TFile.ReadAllText(TPath.Combine(Plug, 'dclDragLintWizard.dpk'));
      var Dproj: string:= TFile.ReadAllText(TPath.Combine(Plug, 'dclDragLintWizard.dproj'));
      FRec.Add(C_DPK, Dpk.Contains('DragLint.Plugin.ReportProgress in ''DragLint.Plugin.ReportProgress.pas''') and
        Dproj.Contains('DragLint.Plugin.ReportProgress.pas'));
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9RepprogTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9RepprogTest.TT4e9RepprogCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9RepprogCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9RepprogTest);

end.