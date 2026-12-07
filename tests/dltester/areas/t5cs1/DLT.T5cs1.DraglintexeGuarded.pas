unit DLT.T5cs1.DraglintexeGuarded;

/// <summary>Twin of run_draglintexe_guarded.ps1: every plugin spawn site goes through RequireEngine / EngineExeOrEmpty (DragLint.Plugin.ExeResolver): no code outside ExeResolver.pas names DragLintExe (comments and strings stripped first), ExeResolver declares RequireEngine, EngineExeOrEmpty and ENGINE_NOT_FOUND_MSG, the plugin version literals equal v + DRAGLINT_VERSION, and the stripping counter has a positive control. SOURCE-anchor guard.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1. Pure source-text reads (no engine). The runner's -SrcDir RED switch has no twin; the tree under test is the worktree. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_draglintexe_guarded.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1DraglintexeGuardedTest = class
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
    procedure T1DraglintexeGuardedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T5cs1.Common;

const
  ID_01 = 'no raw DragLintExe call site outside ExeResolver.pas';
  ID_02 = 'ExeResolver declares RequireEngine';
  ID_03 = 'ExeResolver declares EngineExeOrEmpty';
  ID_04 = 'ExeResolver carries ENGINE_NOT_FOUND_MSG';
  ID_05 = 'DRAGLINT_VERSION located';
  ID_06 = 'Editor.pas PLUGIN_VERSION = v + DRAGLINT_VERSION';
  ID_07 = 'UsagesForm.pas version literals = v + DRAGLINT_VERSION';
  ID_08 = 'positive control: counter sees 2 raw calls, ignores comment/string mentions';

procedure TDLT5cs1DraglintexeGuardedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Dir: string:= 'src\delphi-plugin';
  var Total: Integer:= 0;
  var Where: string:= '';
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(Dir), 'DragLint.Plugin.*.pas') do
  begin
    if SameText(ExtractFileName(F), 'DragLint.Plugin.ExeResolver.pas') then
      Continue;
    var Cnt: Integer:= TT5.CsCount(TT5.StripPas(TFile.ReadAllText(F)), '\bDragLintExe\b');
    if Cnt > 0 then
    begin
      Inc(Total, Cnt);
      Where:= Where + ExtractFileName(F) + '=' + IntToStr(Cnt) + ' ';
    end;
  end;
  FRec.Add(ID_01, Total = 0, 'count=' + IntToStr(Total) + ' ' + Where);
  var R: string:= TT5.Src(Dir + '\DragLint.Plugin.ExeResolver.pas');
  FRec.Add(ID_02, C4Rx(R, 'function\s+RequireEngine\s*\('));
  FRec.Add(ID_03, C4Rx(R, 'function\s+EngineExeOrEmpty\s*:'));
  FRec.Add(ID_04, C4Rx(R, 'ENGINE_NOT_FOUND_MSG\s*='));
  var Pv: TMatch:= TT5.Cs(TT5.Src('src\core\DRagLint.Core.Model.pas'), 'DRAGLINT_VERSION\s*=\s*''([^'']+)''');
  FRec.Add(ID_05, Pv.Success);
  var Want: string:= 'v' + TT5.GrpI(Pv, 1);
  var Ed: TMatch:= TT5.Cs(TT5.Src(Dir + '\DragLint.Plugin.Editor.pas'), 'PLUGIN_VERSION\s*=\s*''([^'']+)''');
  FRec.Add(ID_06, Ed.Success and (TT5.GrpI(Ed, 1) = Want), 'want ' + Want + ' got ' + TT5.GrpI(Ed, 1));
  var Uf: TMatchCollection:= TRegEx.Matches(TT5.Src(Dir + '\DragLint.Plugin.UsagesForm.pas'), '''(v\d+\.\d+\.\d+-alpha)[ '']');
  var Stale: Integer:= 0;
  for var M: TMatch in Uf do
    if TT5.GrpI(M, 1) <> Want then
      Inc(Stale);
  FRec.Add(ID_07, (Uf.Count > 0) and (Stale = 0), 'literals=' + IntToStr(Uf.Count) + ' stale=' + IntToStr(Stale));
  var Synth: string:= 'unit X;'#13#10'{ DragLintExe in a brace comment }'#13#10'// DragLintExe in a line comment'#13#10
    + 'var s: string = ''DragLintExe'';'#13#10'begin'#13#10'  e:= DragLintExe;'#13#10'  f:= DragLintExe;'#13#10'end.';
  var Sc: Integer:= TT5.CsCount(TT5.StripPas(Synth), '\bDragLintExe\b');
  FRec.Add(ID_08, Sc = 2, 'got ' + IntToStr(Sc));
end;

procedure TDLT5cs1DraglintexeGuardedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1DraglintexeGuardedTest.T1DraglintexeGuardedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DraglintexeGuardedCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06, ID_07, ID_08]);
  TDUnitX.RegisterTestFixture(TDLT5cs1DraglintexeGuardedTest);

end.
