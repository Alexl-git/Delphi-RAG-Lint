unit DLT.T4e9.BkScopeui;

/// <summary>Twin of run_v152_BK-SCOPEUI.ps1: lane BK-SCOPEUI (1.52): static guards on the plugin sources (butterfly under the progress window, report text windows freed on unload, Search page scope combo and full-path Location) and the headless ScopeUiHarness (Win64, stub ToolsAPI) built and run.</summary>
/// <remarks>FIXDCC: the harness build runs through TT4e9.GatedBat (gated, scratch output). The runner's optional -Build switch (BPL builds) is not twinned: it is off in the battery. rsvars missing -> the runner's harness SKIP (both harness ids pass with the SKIP text). 9 checks -> 9 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-SCOPEUI.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9BkScopeuiTest = class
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
    procedure TT4e9BkScopeuiCheck(const pId: string);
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
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e9.Common;

const
  TAIL_LINES = 4;
  PLUGIN_SRC = 'src\delphi-plugin';
  C_B39A = 'B39 butterfly runs under the progress window';
  C_B39B = 'B39 butterfly no longer blocks on an uncancellable thread';
  C_B39C = 'B39 stage holds the DB for the run and releases it on done/cancel';
  C_B39D = 'B39 finalization frees the open report text windows';
  C_B39E = 'B39 report text window is not owned by Application';
  C_B31A = 'B31 Search page passes --scope from its scope combo';
  C_B31B = 'B31 Location column shows the full path';
  C_BUILD = 'ScopeUiHarness builds';
  C_PASS = 'harness all pass';
  HARNESS_TIMEOUT_MS = 300000;

function Ids: TArray<string>;
begin
  Result:= [C_B39A, C_B39B, C_B39C, C_B39D, C_B39E, C_B31A, C_B31B, C_BUILD, C_PASS];
end;

// the runner's Code(): {...} and // comments removed before the static matches
function CodeOnly(const pText: string): string;
begin
  Result:= TRegEx.Replace(TRegEx.Replace(pText, '\{[^}]*\}', ''), '//[^\r\n]*', '');
end;

// the runner's Body(): the shortest span from the start pattern to the end pattern (Singleline)
function BodyOf(const pText, pStart, pEnd: string): string;
begin
  Result:= TRegEx.Match(pText, pStart + '.*?' + pEnd, [roSingleLine]).Value;
end;

procedure TDLT4e9BkScopeuiTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9scopeui');
  try
    try
      var Plug: string:= TDLPaths.Repo(PLUGIN_SRC);
      var Fix: string:= TDLPaths.Repo('tests\autotest\fixtures\scopeui');
      var Ed: string:= CodeOnly(TFile.ReadAllText(TPath.Combine(Plug, 'DragLint.Plugin.Editor.pas')));
      var Bf: string:= BodyOf(Ed, 'procedure ShowButterflyForQName\(const AQName, ADb: string\);\s*(?:var.*?)?begin', '\r?\nend;');
      FRec.Add(C_B39A, C4Rx(Bf, 'TDragLintReportProgressForm') or C4Rx(Bf, 'RunGraphStage'));
      FRec.Add(C_B39B, not C4Rx(Bf, 'RunAndCaptureStdout') and not C4Rx(Bf, 'CreateAnonymousThread'));
      var Gs: string:= BodyOf(Ed, 'procedure RunGraphStage', '\r?\nend;');
      FRec.Add(C_B39C, C4Rx(Gs, 'TDragLintReportProgressForm\.CreateRun') and C4Rx(Gs, 'HoldDb') and C4Rx(Gs, 'ReleaseDb'));
      var Rp: string:= CodeOnly(TFile.ReadAllText(TPath.Combine(Plug, 'DragLint.Plugin.Reports.pas')));
      FRec.Add(C_B39D, C4Rx(BodyOf(Rp, 'finalization', '\r?\nend\.'), 'GReportTexts'));
      FRec.Add(C_B39E, not C4Rx(Rp, 'CreateReport\(\s*Application'));
      var Sf: string:= CodeOnly(TFile.ReadAllText(TPath.Combine(Plug, 'DragLint.Plugin.SearchForm.pas')));
      FRec.Add(C_B31A, C4Rx(Sf, 'SearchUsagesScopeArgs') and C4Rx(Sf, 'FScope'));
      FRec.Add(C_B31B, C4Rx(Sf, 'SearchLocationText') and not C4Rx(Sf, 'ExtractFileName\(ARows'));
      if not TT4eDcc.Available then
      begin
        FRec.Add(C_BUILD, True, 'SKIP harness: no rsvars');
        FRec.Add(C_PASS, True, 'SKIP harness: no rsvars');
        Exit;
      end;
      var Pub: string:= Fx.P('pub');
      TDirectory.CreateDirectory(Pub);
      var Src: string:= TFile.ReadAllText(TPath.Combine(Plug, 'DragLint.Plugin.LintOptionsFrame.pas'));
      TFile.WriteAllText(TPath.Combine(Pub, 'DragLint.Plugin.LintOptionsFrame.pas'),
        TRegEx.Replace(Src, '(?m)^  private\r?$', '  public'), TEncoding.ASCII);
      var S: string:= TDLPaths.Repo('src');
      var U: string:= Pub + ';' + Plug + ';' + Fix + '\stub;' + S + '\core;' + S + '\lint;' + S + '\parser;' + S + '\index;' + S +
        '\doc;' + S + '\config;' + S + '\project';
      var OutDir: string:= Fx.P('h');
      TDirectory.CreateDirectory(OutDir);
      var B: TDLProcResult:= TT4e9.GatedBat(OutDir, 'harness_build.bat', ['cd /d "' + Fix + '"',
        'dcc64 -CC -B -NSSystem;Winapi;Vcl;Vcl.Imaging;Data -U"' + U + '" -E"' + OutDir + '" -N0"' + OutDir + '" ScopeUiHarness.dpr']);
      var Built: Boolean:= C4Rx(B.StdOut, 'BUILD_EXITCODE=0') and not C4Rx(B.StdOut, 'Error:|Fatal:');
      FRec.Add(C_BUILD, Built, TT4e9.Tail(B.StdOut, TAIL_LINES));
      if not Built then
      begin
        FRec.Add(C_PASS, False, 'not reached: the harness did not build');
        Exit;
      end;
      var H: TDLProcResult:= TDLProcess.Run(TPath.Combine(OutDir, 'ScopeUiHarness.exe'), [TPath.Combine(Fix, 'rules-sample.json')],
        OutDir, HARNESS_TIMEOUT_MS);
      var Red: string:= '';
      for var M: TMatch in TRegEx.Matches(H.Both, '\[FAIL\][^\r\n]*') do
        Red:= Red + ' ' + M.Value;  // dl:ok concat-in-loop@1ba9 -- REVIEWED 2026-12-27 TESTS311: a handful of lines of one test program
      FRec.Add(C_PASS, H.ExitCode = 0, 'exit ' + H.ExitCode.ToString + Red + ' ' + TT4e9.Tail(H.Both, TAIL_LINES));
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9BkScopeuiTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9BkScopeuiTest.TT4e9BkScopeuiCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9BkScopeuiCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9BkScopeuiTest);

end.
