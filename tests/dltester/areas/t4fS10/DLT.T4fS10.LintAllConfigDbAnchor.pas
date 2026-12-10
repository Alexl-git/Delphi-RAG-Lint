unit DLT.T4fS10.LintAllConfigDbAnchor;

/// <summary>Twin of run_lint_all_config_db_anchor.ps1: `lint-all --db &lt;db&gt;` honours the config of the INDEXED project (the drag-lint-lint.json beside the DB's project folder), not the config of the directory the operator stands in. The answer must not depend on the current directory (A1, a differential), and an explicit --config still overrides the DB anchor (A2).</summary>
/// <remarks>Twin of run_lint_all_config_db_anchor.ps1, check for check (VACUITY, CONTROL, A1 x2, A2). The fixture is written by the twin, the DB sits at the documented layout proj\_D-RAG\p.sqlite (scratch, guarded), the private engine is spawned; the foreign directory is a scratch folder that holds no config. Never touches a real DB.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_all_config_db_anchor.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10LintAllConfigDbAnchorTest = class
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
    procedure T1CfgDbAnchorCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  MagicSrc = 'unit uMagic;'#13#10#13#10'interface'#13#10#13#10'function Scale(AValue: Integer): Integer;'#13#10#13#10'implementation'#13#10#13#10 +
    'function Scale(AValue: Integer): Integer;'#13#10'begin'#13#10'  Result := AValue * 8675309;'#13#10'end;'#13#10#13#10'end.'#13#10;
  FindingPattern = ':\d+:\d+\s+\[(error|warning|info|hint)\]';

{ The runner's FindingsOnly: the finding lines of a lint-all text, sorted, joined. }
function FindingsOnly(const pText: string; out pCount: Integer): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var Ln: string in pText.Replace(#13#10, #10).Split([#10]) do
      if TRegEx.IsMatch(Ln, FindingPattern) then L.Add(Ln);
    L.Sort;
    Result:= string.Join(#10, L.ToArray);
    pCount:= L.Count;
  finally
    L.Free;
  end;
end;

procedure TDLT4fS10LintAllConfigDbAnchorTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fS10-anchor');
  try
    var Eng: string:= TT3.Exe;
    var Rules: string:= TDLPaths.Repo('rules');
    var Proj: string:= Fx.P('proj');
    var Foreign: string:= Fx.P('foreign');
    TDirectory.CreateDirectory(Foreign);
    Fx.Put('proj\uMagic.pas', MagicSrc);
    Fx.Put('proj\drag-lint-lint.json', '{ "enabled": ["magic-literal"] }');
    var Db: string:= TT4fDb.Guard(TPath.Combine(TPath.Combine(Proj, '_D-RAG'), 'p.sqlite'));
    TDirectory.CreateDirectory(ExtractFileDir(Db));
    TDLProcess.Run(Eng, ['index', Proj, '--db', Db], Fx.Work);
    var FromProj: string:= TDLProcess.Run(Eng, ['lint-all', '--db', Db, '--rules-dir', Rules], Proj).StdOut;
    var FromForeign: string:= TDLProcess.Run(Eng, ['lint-all', '--db', Db, '--rules-dir', Rules], Foreign).StdOut;
    var CountP, CountF: Integer;
    var FP: string:= FindingsOnly(FromProj, CountP);
    var FF: string:= FindingsOnly(FromForeign, CountF);
    FRec.Add('VACUITY the fixture produces findings from the project directory', CountP > 0, 'no findings at all');
    FRec.Add('CONTROL the project config is actually in effect somewhere', FromProj.Contains('magic-literal'), 'magic-literal never fired even from the project directory');
    FRec.Add('A1 lint-all reports magic-literal from a FOREIGN cwd (config anchored to --db)', FromForeign.Contains('magic-literal'), 'the project config was ignored because the run was launched elsewhere');
    FRec.Add('A1 the finding SET is identical from both directories', FP = FF, 'project cwd=' + IntToStr(CountP) + ' foreign cwd=' + IntToStr(CountF));
    var OtherCfg: string:= Fx.P('other-lint.json');
    Fx.Put('other-lint.json', '{ "disabled": ["magic-literal"] }');
    var WithCfg: string:= TDLProcess.Run(Eng, ['lint-all', '--db', Db, '--rules-dir', Rules, '--config', OtherCfg], Foreign).StdOut;
    FRec.Add('A2 an explicit --config still overrides the --db anchor', not WithCfg.Contains('magic-literal'), 'the DB anchor overrode an explicitly named config');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fS10LintAllConfigDbAnchorTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10LintAllConfigDbAnchorTest.T1CfgDbAnchorCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CfgDbAnchorCheck', ['VACUITY the fixture produces findings from the project directory', 'CONTROL the project config is actually in effect somewhere',
    'A1 lint-all reports magic-literal from a FOREIGN cwd (config anchored to --db)', 'A1 the finding SET is identical from both directories',
    'A2 an explicit --config still overrides the --db anchor']);
  TDUnitX.RegisterTestFixture(TDLT4fS10LintAllConfigDbAnchorTest);

end.
