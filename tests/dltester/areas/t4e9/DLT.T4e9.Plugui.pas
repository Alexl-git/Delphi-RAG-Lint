unit DLT.T4e9.Plugui;

/// <summary>Twin of run_v152_PLUGUI.ps1: lane PLUGUI (1.52): static guards on the plugin sources (PlugUiCore in .dpk/.dproj, themed Find Usages, clear button / debounce / wait cursor) and the headless PlugUiHarness (Win64, stub ToolsAPI) built and run.</summary>
/// <remarks>FIXDCC: the harness build runs through TT4e9.GatedBat (gated, scratch output; the frame unit copy goes to scratch). The runner's optional -Build switch (BPL builds of the plugin) is not twinned: it is off in the battery. rsvars missing -> the runner's harness SKIP (both harness ids pass with the SKIP text). 8 checks -> 8 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_PLUGUI.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9PluguiTest = class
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
    procedure TT4e9PluguiCheck(const pId: string);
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
  System.Generics.Defaults,
  System.DateUtils,
  System.Math,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e9.Common;

const
  TAIL_LINES = 4;
  PLUGIN_SRC = 'src\delphi-plugin';
  C_DPK = 'PlugUiCore in .dpk contains';
  C_DPROJ = 'PlugUiCore in .dproj';
  C_THEME = 'UsagesForm applies the IDE theme';
  C_COLORS = 'UsagesForm draws rows with themed colours';
  C_DRAW = 'custom draw has no bare system colours';
  C_FRAME = 'frame has clear button, timer, wait cursor';
  C_BUILD = 'PlugUiHarness builds';
  C_PASS = 'harness all pass';
  HARNESS_TIMEOUT_MS = 300000;

function Ids: TArray<string>;
begin
  Result:= [C_DPK, C_DPROJ, C_THEME, C_COLORS, C_DRAW, C_FRAME, C_BUILD, C_PASS];
end;

/// Code(): the runner strips {...} comments and // comments before the static matches.
function CodeOnly(const pText: string): string;
begin
  Result:= TRegEx.Replace(TRegEx.Replace(pText, '\{[^}]*\}', ''), '//[^\r\n]*', '');
end;

procedure TDLT4e9PluguiTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9plugui');
  try
    try
      var Plug: string:= TDLPaths.Repo(PLUGIN_SRC);
      var Fix: string:= TDLPaths.Repo('tests\autotest\fixtures\plugui');
      var Dpk: string:= TFile.ReadAllText(TPath.Combine(Plug, 'dclDragLintWizard.dpk'));
      var Dproj: string:= TFile.ReadAllText(TPath.Combine(Plug, 'dclDragLintWizard.dproj'));
      FRec.Add(C_DPK, C4Rx(Dpk, 'DragLint\.Plugin\.PlugUiCore in'));
      FRec.Add(C_DPROJ, C4Rx(Dproj, 'DragLint\.Plugin\.PlugUiCore\.pas'));
      var Us: string:= CodeOnly(TFile.ReadAllText(TPath.Combine(Plug, 'DragLint.Plugin.UsagesForm.pas')));
      FRec.Add(C_THEME, C4Rx(Us, 'ApplyIdeTheme\s*\(\s*Self\s*,\s*TDragLintUsagesForm'));
      FRec.Add(C_COLORS, C4Rx(Us, 'UsageRowColors'));
      var Draw: string:= TRegEx.Match(Us, 'procedure TDragLintUsagesForm\.TreeAdvancedCustomDrawItem.*?procedure TDragLintUsagesForm\.SetWidth',
        [roSingleLine]).Value;
      FRec.Add(C_DRAW, (Draw <> '') and not C4Rx(Draw, '\bcl(Window|WindowText|Highlight|HighlightText)\b'));
      var Lo: string:= CodeOnly(TFile.ReadAllText(TPath.Combine(Plug, 'DragLint.Plugin.LintOptionsFrame.pas')));
      FRec.Add(C_FRAME, C4Rx(Lo, 'FBtnSearchClear') and C4Rx(Lo, 'FSearchTimer') and C4Rx(Lo, 'crHourGlass'));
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
        '\doc;' + S + '\config';
      var OutDir: string:= Fx.P('h');
      TDirectory.CreateDirectory(OutDir);
      var B: TDLProcResult:= TT4e9.GatedBat(OutDir, 'harness_build.bat', ['cd /d "' + Fix + '"',
        'dcc64 -CC -B -NSSystem;Winapi;Vcl;Vcl.Imaging;Data -U"' + U + '" -E"' + OutDir + '" -N0"' + OutDir + '" PlugUiHarness.dpr']);
      var Built: Boolean:= C4Rx(B.StdOut, 'BUILD_EXITCODE=0') and not C4Rx(B.StdOut, 'Error:|Fatal:');
      FRec.Add(C_BUILD, Built, TT4e9.Tail(B.StdOut, TAIL_LINES));
      if not Built then
      begin
        FRec.Add(C_PASS, False, 'not reached: the harness did not build');
        Exit;
      end;
      var H: TDLProcResult:= TDLProcess.Run(TPath.Combine(OutDir, 'PlugUiHarness.exe'), [TPath.Combine(Fix, 'rules-sample.json')],
        OutDir, HARNESS_TIMEOUT_MS);
      FRec.Add(C_PASS, H.ExitCode = 0, 'exit ' + H.ExitCode.ToString + ' ' + TT4e9.Tail(H.Both, TAIL_LINES));
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9PluguiTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9PluguiTest.TT4e9PluguiCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9PluguiCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9PluguiTest);

end.