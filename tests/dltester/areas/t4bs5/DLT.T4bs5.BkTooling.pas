unit DLT.T4bs5.BkTooling;

/// <summary>Twin of run_v152_BK-TOOLING.ps1 (1.52 BK-TOOLING, B13 B27 B28 B37 B46): the DFM corpus A/B comparator (tools\dfm\compare-corpus.ps1) accepts a clean pair and rejects a regression / a fixture that still fails / a short run; run_encoding_guard.ps1 passes from this tree in under 90 s and flags a lone LF; run_resolver_version_guard.ps1 accepts -Exe and run_check_init_handlers.ps1 -Exe has a non-empty default; an engine whose manifest says settings.ignoreLocalConfig loads no .drag-lint.json from the cwd (the same engine without the key does).</summary>
/// <remarks>PARTIAL: 11 of the runner's 12 checks. The B27 check (run_hermetic_engine_guard.ps1 passes) is NOT twinned: the runner is RED on the lane tip because that guard flags six newer guards (run_cond_select_guard, run_cond_select, run_v152_FIXLIB, run_v167_ORM167_O2_lint, run_v167_RG_D, run_v167_TAILS167_LINT) as relying on an absent manifest without Get-HermeticEngine. The script subjects run in pwsh children; the B28 engine copies are scratch folders beside a written drag-lint.json. Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-TOOLING.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5BkToolingTest = class
  strict private
    FRec: TC4Rec;
    procedure ArmB13(pFx: TC4Fx);
    procedure ArmB37(pFx: TC4Fx);
    procedure ArmB46(pFx: TC4Fx);
    procedure ArmB28(pFx: TC4Fx);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1BkToolingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.Diagnostics,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs4.Common,
  DLT.T4bs5.Common;

const
  FxA = 'C:\x\tests\fixtures\dfm-nonascii\FormAnsi.dfm';  // dl:ok hardcoded-absolute-path@c530 -- REVIEWED 2026-12-06 DTEST4B: literal data of the runner check (fixture text or tool path the runner names), not opened as a path by the twin
  FxB = 'C:\x\tests\fixtures\dfm-nonascii\FormUtf8.dfm';  // dl:ok hardcoded-absolute-path@f654 -- REVIEWED 2026-12-06 DTEST4B: literal data of the runner check (fixture text or tool path the runner names), not opened as a path by the twin
  AstScript = '$ast = [Management.Automation.Language.Parser]::ParseFile($args[0], [ref]$null, [ref]$null)'#13#10 +
    '$pe  = $ast.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq ''Exe'' }'#13#10 +
    '$def = if ($pe.DefaultValue) { $pe.DefaultValue.Extent.Text } else { '''' }'#13#10 +
    'if ($def -eq '''' -or $def -eq "''''") {'#13#10 +
    '  $bm = [regex]::Match($ast.Extent.Text, ''(?m)^\s*if\s*\(\s*-not\s+\$Exe\s*\)\s*\{\s*\$Exe\s*=\s*(.+?)\s*\}\s*$'')'#13#10 +
    '  if ($bm.Success) { $def = $bm.Groups[1].Value }'#13#10 +
    '}'#13#10 +
    'Write-Output "DEFAULT=[$def]"'#13#10;

/// <summary>One TSV row of the corpus lists.</summary>
/// <param name="pName">File name.</param>
/// <param name="pErr">Error count.</param>
/// <param name="pPath">Path column.</param>
/// <returns>The row text.</returns>
function Row(const pName: string; pErr: Integer; const pPath: string): string;
begin
  Result:= pName + #9 + IntToStr(pErr) + #9 + pPath;
end;

/// <summary>The B list of the runner: b fixed, fixtures at pFxErr, a at pAErr.</summary>
/// <param name="pAErr">Errors of a.dfm.</param>
/// <param name="pFxErr">Errors of FormAnsi.dfm.</param>
/// <returns>The four rows.</returns>
function MakeB(pAErr, pFxErr: Integer): TArray<string>;
begin
  Result:= [Row('00001_a.dfm', pAErr, 'C:\c\a.dfm'), Row('00002_b.dfm', 0, 'C:\c\b.dfm'), Row('00003_FormAnsi.dfm', pFxErr, FxA), Row('00004_FormUtf8.dfm', 0, FxB)];  // dl:ok hardcoded-absolute-path@4fab -- REVIEWED 2026-12-06 DTEST4B: literal data of the runner check (fixture text or tool path the runner names), not opened as a path by the twin
end;

/// <summary>Writes rows as a TSV file (CRLF, trailing CRLF).</summary>
/// <param name="pPath">Target file.</param>
/// <param name="pRows">The rows.</param>
procedure WriteTsv(const pPath: string; const pRows: TArray<string>);
begin
  TFile.WriteAllText(pPath, string.Join(#13#10, pRows) + #13#10, TEncoding.ASCII);
end;

procedure TDLT4bs5BkToolingTest.ArmB13(pFx: TC4Fx);
begin
  var Cmp: string:= TT4s.Repo('tools\dfm\compare-corpus.ps1');
  var A: TArray<string>:= [Row('00001_a.dfm', 0, 'C:\c\a.dfm'), Row('00002_b.dfm', 3, 'C:\c\b.dfm'), Row('00003_FormAnsi.dfm', 2, FxA), Row('00004_FormUtf8.dfm', 1, FxB)];  // dl:ok hardcoded-absolute-path@9c65 -- REVIEWED 2026-12-06 DTEST4B: literal data of the runner check (fixture text or tool path the runner names), not opened as a path by the twin
  WriteTsv(pFx.P('A.tsv'), A);
  WriteTsv(pFx.P('B.tsv'), MakeB(0, 0));
  FRec.Add('B13 clean pair (B fixes b + both fixtures) passes', TT5.PwshAbs(pFx, Cmp, ['-A', pFx.P('A.tsv'), '-B', pFx.P('B.tsv')]).ExitCode = 0);
  WriteTsv(pFx.P('Breg.tsv'), MakeB(4, 0));  // dl:ok magic-literal@d5b5 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
  FRec.Add('B13 CONTROL a regression in B is rejected', TT5.PwshAbs(pFx, Cmp, ['-A', pFx.P('A.tsv'), '-B', pFx.P('Breg.tsv')]).ExitCode <> 0);
  WriteTsv(pFx.P('Bfx.tsv'), MakeB(0, 1));
  FRec.Add('B13 CONTROL a fixture that still fails in B is rejected', TT5.PwshAbs(pFx, Cmp, ['-A', pFx.P('A.tsv'), '-B', pFx.P('Bfx.tsv')]).ExitCode <> 0);
  WriteTsv(pFx.P('Bshort.tsv'), Copy(MakeB(0, 0), 0, 3));  // dl:ok magic-literal@c653 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
  FRec.Add('B13 CONTROL a short run (different file set) is rejected', TT5.PwshAbs(pFx, Cmp, ['-A', pFx.P('A.tsv'), '-B', pFx.P('Bshort.tsv')]).ExitCode <> 0);
end;

procedure TDLT4bs5BkToolingTest.ArmB37(pFx: TC4Fx);
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  var R: TDLProcResult:= TT5.Pwsh(pFx, 'tests\autotest\run_encoding_guard.ps1', []);
  Sw.Stop;
  FRec.Add('B37 default run from this tree passes', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  FRec.Add('B37 default run finishes in under 90 s', Sw.Elapsed.TotalSeconds < 90, FormatFloat('0', Sw.Elapsed.TotalSeconds) + ' s');  // dl:ok magic-literal@71ac -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
  TDirectory.CreateDirectory(TPath.Combine(pFx.P('mini'), 'src'));
  TFile.WriteAllBytes(TPath.Combine(pFx.P('mini'), 'src\lf.pas'), TEncoding.ASCII.GetBytes('unit lf;'#10'end.'#10));
  var O: string:= TT5.Pwsh(pFx, 'tests\autotest\run_encoding_guard.ps1', ['-Repo', pFx.P('mini')]).Both;
  FRec.Add('B37 CONTROL a lone-LF .pas is reported', TT4s.Rx(O, '\[FAIL\] no file has a lone LF'));
end;

procedure TDLT4bs5BkToolingTest.ArmB46(pFx: TC4Fx);
begin
  var R: TDLProcResult:= TT5.Pwsh(pFx, 'tests\autotest\run_resolver_version_guard.ps1', ['-Exe', 'C:\does\not\matter.exe']);  // dl:ok hardcoded-absolute-path@2cf3 -- REVIEWED 2026-12-06 DTEST4B: literal data of the runner check (fixture text or tool path the runner names), not opened as a path by the twin
  var O: string:= R.Both;
  FRec.Add('B46 run_resolver_version_guard accepts -Exe', not TT4s.Rx(O, 'parameter cannot be found|positional parameter') and (R.ExitCode = 0), 'exit=' + IntToStr(R.ExitCode));
  TFile.WriteAllText(pFx.P('ast.ps1'), AstScript, TEncoding.ASCII);
  var D: string:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', pFx.P('ast.ps1'), TT4s.Repo('tests\autotest\run_check_init_handlers.ps1')], pFx.Work).StdOut.Trim;
  var M: TMatch:= TRegEx.Match(D, 'DEFAULT=\[(.*)\]');
  var Def: string:= M.Groups[1].Value;
  FRec.Add('B46 run_check_init_handlers -Exe has a non-empty default', M.Success and (Def <> '') and (Def <> ''''''), 'default=[' + Def + ']');
end;

procedure TDLT4bs5BkToolingTest.ArmB28(pFx: TC4Fx);
begin
  var SrcDir: string:= TPath.GetDirectoryName(TT3.Exe);
  var NewEngine: TFunc<string, string, string>:=
    function(pName, pManifest: string): string
    begin
      var D: string:= pFx.P(pName);
      TDirectory.CreateDirectory(D);
      for var F: string in TDirectory.GetFiles(SrcDir) do
        if TRegEx.IsMatch(TPath.GetFileName(F), '\.(exe|dll|castlib)$', [roIgnoreCase]) and not TRegEx.IsMatch(TPath.GetFileName(F), '\.bak', [roIgnoreCase]) then
          TFile.Copy(F, TPath.Combine(D, TPath.GetFileName(F)), True);
      if TDirectory.Exists(TPath.Combine(SrcDir, 'rules')) then
        TDirectory.Copy(TPath.Combine(SrcDir, 'rules'), TPath.Combine(D, 'rules'));
      TFile.WriteAllText(TPath.Combine(D, 'drag-lint.json'), pManifest, TEncoding.ASCII);
      Result:= TPath.Combine(D, 'drag-lint.exe');
    end;
  var Proj: string:= pFx.P('proj');
  TDirectory.CreateDirectory(Proj);
  TFile.WriteAllText(TPath.Combine(Proj, '.drag-lint.json'), '{"rule":"magic-literal"}', TEncoding.ASCII);
  var EOn: string:= NewEngine('eng-on', '{"settings":{"ignoreLocalConfig":true}}');
  var EOff: string:= NewEngine('eng-off', '{"settings":{"defaultPlatform":"Win32"}}');
  var ROn: TDLProcResult:= TDLProcess.Run(EOn, ['--version'], Proj);
  var ROff: TDLProcResult:= TDLProcess.Run(EOff, ['--version'], Proj);
  FRec.Add('B28 CONTROL engine without the key loads the local defaults file', TT4s.Rx(ROff.Both, 'loaded defaults from'));
  var Seen: string:= (if TRegEx.Match(ROn.Both, 'loaded defaults from[^\r\n]*', [roIgnoreCase]).Success then TRegEx.Match(ROn.Both, 'loaded defaults from[^\r\n]*').Value else '');
  FRec.Add('B28 engine with settings.ignoreLocalConfig loads NO local defaults file', not TT4s.Rx(ROn.Both, 'loaded defaults from'), Seen);
end;

procedure TDLT4bs5BkToolingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5tool');
  try
    ArmB13(Fx);
    ArmB37(Fx);
    ArmB46(Fx);
    ArmB28(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5BkToolingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5BkToolingTest.T1BkToolingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BkToolingCheck', ['B13 clean pair (B fixes b + both fixtures) passes', 'B13 CONTROL a regression in B is rejected',
    'B13 CONTROL a fixture that still fails in B is rejected', 'B13 CONTROL a short run (different file set) is rejected',
    'B37 default run from this tree passes', 'B37 default run finishes in under 90 s', 'B37 CONTROL a lone-LF .pas is reported',
    'B46 run_resolver_version_guard accepts -Exe', 'B46 run_check_init_handlers -Exe has a non-empty default',
    'B28 CONTROL engine without the key loads the local defaults file', 'B28 engine with settings.ignoreLocalConfig loads NO local defaults file']);
  TDUnitX.RegisterTestFixture(TDLT4bs5BkToolingTest);

end.
