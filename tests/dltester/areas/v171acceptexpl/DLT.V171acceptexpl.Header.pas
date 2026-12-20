unit DLT.V171acceptexpl.Header;

/// <summary>1.71 ACCEPTEXPL: the explain-base release header of tests\autotest\reparse_acceptance.ps1. Two tiny scratch DBs (OLD one unit, NEW two units) drive the tool: a base written for an older release warns, and fails under -StrictExplain; a base with no header fails under the flag; a base with the NEW release header adds no finding (positive control); -PairLayerRows N warns / fails for a delta over N explained by the base alone and is silent below N; -WriteExplain writes the release header.</summary>
/// <remarks>The tool under test is the PowerShell product script (not ported); env DLT_ACCEPTEXPL_TOOL overrides its path (used to show RED against the base version). Category v171acceptexpl.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Checks of the explain release header.</summary>
  [TestFixture]
  [Category('v171acceptexpl')]
  TDLTV171AcceptExplTest = class
  strict private
    FRec: TC4Rec;
    FTool, FEng, FOld, FNew, FWork: string;
    function RunTool(const pExtra: array of string): TDLProcResult;
  public
    /// <summary>Runs the scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name=pId>Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure AcceptExplCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdA1 = 'A: stale base release, no flag: [warn] line, no [FAIL] about the release';
  IdA2 = 'A: stale base release under -StrictExplain: [FAIL] naming the release';
  IdA3 = 'A: CONTROL: a base with the NEW release header: no release finding, with or without the flag';
  IdA4 = 'A: no header under -StrictExplain fails, without the flag only warns';
  IdB1 = 'B: -PairLayerRows below the delta: base-only explanation warns; under the flag [FAIL]';
  IdB2 = 'B: CONTROL: -PairLayerRows above the delta is silent';
  IdC1 = 'C: -WriteExplain writes the NEW DB release header';
  UnitA = 'unit A;'#13#10'interface'#13#10'procedure PA;'#13#10'implementation'#13#10'procedure PA; begin end;'#13#10'end.'#13#10;
  UnitB = 'unit B;'#13#10'interface'#13#10'procedure PB;'#13#10'implementation'#13#10'procedure PB; begin end;'#13#10'end.'#13#10;

function TDLTV171AcceptExplTest.RunTool(const pExtra: array of string): TDLProcResult;
begin
  var Args: TArray<string>:= ['-NoProfile', '-File', FTool, '-Exe', FEng, '-OldDb', FOld, '-NewDb', FNew];
  for var A: string in pExtra do
    Args:= Args + [A];
  Result:= TDLProcess.Run('pwsh.exe', Args, FWork);
end;

procedure TDLTV171AcceptExplTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v171acceptexpl');
  try
    var Eng: string:= TT3.Exe;
    var Tool: string:= GetEnvironmentVariable('DLT_ACCEPTEXPL_TOOL');
    if Tool = '' then
      Tool:= TDLPaths.Repo('tests\autotest\reparse_acceptance.ps1');
    var Fa: string:= Fx.P('fxa');
    var Fb: string:= Fx.P('fxb');
    TDirectory.CreateDirectory(Fa);
    TDirectory.CreateDirectory(Fb);
    TFile.WriteAllText(TPath.Combine(Fa, 'A.pas'), UnitA, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Fb, 'A.pas'), UnitA, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Fb, 'B.pas'), UnitB, TEncoding.ASCII);
    var Old: string:= TT4fDb.Guard(Fx.P('old.sqlite'));
    var New: string:= TT4fDb.Guard(Fx.P('new.sqlite'));
    TDLProcess.Run(Eng, ['index', Fa, '--db', Old], Fx.Work);
    TDLProcess.Run(Eng, ['index', Fb, '--db', New], Fx.Work);
    FTool:= Tool;
    FEng:= Eng;
    FOld:= Old;
    FNew:= New;
    FWork:= Fx.Work;

    // a draft names every changed table and the NEW release; the rows are re-labelled any-direction below
    var Draft: string:= Fx.P('draft.txt');
    TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', Tool, '-Exe', Eng, '-OldDb', Old, '-NewDb', New, '-WriteExplain', Draft], Fx.Work);
    var Dt: string:= if TFile.Exists(Draft) then TFile.ReadAllText(Draft) else '';
    var Rel: string:= TRegEx.Match(Dt, '^# release:\s*(\S+)', [roMultiLine]).Groups[1].Value;
    FRec.Add(IdC1, Rel <> '', 'draft=' + Dt.Substring(0, Min(80, Dt.Length)));
    var Rules: string:= '';
    for var M: TMatch in TRegEx.Matches(TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', Tool, '-Exe', Eng, '-OldDb', Old, '-NewDb', New], Fx.Work).Both,
      '^\s{2}(\S+)\s+\d+\s+\d+\s+(-?\d+)\s+changed UNEXPLAINED', [roMultiLine]) do
      Rules:= Rules + M.Groups[1].Value + '|X-TEST|any'#13#10;
    var Stale: string:= Fx.P('stale.txt');
    var Fresh: string:= Fx.P('fresh.txt');
    var NoHdr: string:= Fx.P('nohdr.txt');
    TFile.WriteAllText(Stale, '# release: 1.0.0-alpha'#13#10 + Rules, TEncoding.ASCII);
    TFile.WriteAllText(Fresh, '# release: ' + Rel + #13#10 + Rules, TEncoding.ASCII);
    TFile.WriteAllText(NoHdr, Rules, TEncoding.ASCII);
    var R1: TDLProcResult:= RunTool(['-Explain', Stale]);
    FRec.Add(IdA1, TRegEx.IsMatch(R1.Both, '\[warn\].*written for release 1\.0\.0') and not TRegEx.IsMatch(R1.Both, '\[FAIL\].*written for release') and (R1.ExitCode = 0), 'exit=' + IntToStr(R1.ExitCode));
    var R2: TDLProcResult:= RunTool(['-Explain', Stale, '-StrictExplain']);
    FRec.Add(IdA2, TRegEx.IsMatch(R2.Both, '\[FAIL\].*written for release 1\.0\.0') and (R2.ExitCode = 1), 'exit=' + IntToStr(R2.ExitCode));
    var R3: TDLProcResult:= RunTool(['-Explain', Fresh, '-StrictExplain']);
    var R3b: TDLProcResult:= RunTool(['-Explain', Fresh]);
    FRec.Add(IdA3, not TRegEx.IsMatch(R3.Both + R3b.Both, 'written for release|names no release|\[warn\]') and (R3.ExitCode = 0) and (R3b.ExitCode = 0), 'exit=' + IntToStr(R3.ExitCode));
    var R4: TDLProcResult:= RunTool(['-Explain', NoHdr, '-StrictExplain']);
    var R4b: TDLProcResult:= RunTool(['-Explain', NoHdr]);
    FRec.Add(IdA4, (R4.ExitCode = 1) and TRegEx.IsMatch(R4.Both, '\[FAIL\].*names no release') and (R4b.ExitCode = 0) and TRegEx.IsMatch(R4b.Both, '\[warn\].*names no release'),
      'exit=' + IntToStr(R4.ExitCode) + '/' + IntToStr(R4b.ExitCode));
    var R5: TDLProcResult:= RunTool(['-Explain', Fresh, '-PairLayerRows', '1']);
    var R5b: TDLProcResult:= RunTool(['-Explain', Fresh, '-PairLayerRows', '1', '-StrictExplain']);
    FRec.Add(IdB1, TRegEx.IsMatch(R5.Both, '\[warn\].*base layer alone') and (R5.ExitCode = 0) and TRegEx.IsMatch(R5b.Both, '\[FAIL\].*base layer alone') and (R5b.ExitCode = 1),
      'exit=' + IntToStr(R5.ExitCode) + '/' + IntToStr(R5b.ExitCode));
    var R6: TDLProcResult:= RunTool(['-Explain', Fresh, '-PairLayerRows', '1000000', '-StrictExplain']);
    FRec.Add(IdB2, not TRegEx.IsMatch(R6.Both, 'base layer alone') and (R6.ExitCode = 0), 'exit=' + IntToStr(R6.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV171AcceptExplTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV171AcceptExplTest.AcceptExplCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('AcceptExplCheck', [IdA1, IdA2, IdA3, IdA4, IdB1, IdB2, IdC1]);
  TDUnitX.RegisterTestFixture(TDLTV171AcceptExplTest);

end.
