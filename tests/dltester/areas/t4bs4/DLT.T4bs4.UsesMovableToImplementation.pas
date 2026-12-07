unit DLT.T4bs4.UsesMovableToImplementation;

/// <summary>Twin of run_uses_movable_to_implementation.ps1: uses-movable-to-implementation (G8/IMOV/IATOM): positive and negative findings on the fixture, the --fix result byte-identical to expected\*.fixed.pas, idempotence, the UTF-8 atomic whole fix (uJ), ON by default and via config.</summary>
/// <remarks>Same 25 checks as the runner (one test per Check line). The fixture tests\lint-project\uses-movable-to-implementation is copied WITHOUT its expected folder (top-level files only) and indexed there; expected files are read in place. uJ is written as UTF-8 at run time with the non-ASCII comment built from char codes. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uses_movable_to_implementation.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4UsesMovableToImplementationTest = class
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
    procedure T1UsesMovableToImplementationCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4UsesMovableToImplementationTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4umi');
  try
    var Rule: string:= 'uses-movable-to-implementation';
    var Exp: string:= 'tests\lint-project\' + Rule + '\expected\';
    TT4s.CopyTop(Fx, 'tests\lint-project\' + Rule, 'fx');
    FRec.Add('index exits 0', TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]).ExitCode = 0);
    var Off: TArray<TS4Find>:= TT4s.LintAll(Fx, Fx.Db, Rule, False, []);
    var ViaCfg: TArray<TS4Find>:= TT4s.LintAll(Fx, Fx.Db, Rule, False, ['--config', TT4s.Repo(Exp + 'config.json')]);
    var F: TArray<TS4Find>:= TT4s.LintAll(Fx, Fx.Db, Rule, True, []);
    FRec.Add('positive: uB flagged on uA.pas line 6', (Length(TT4s.InFile(F, 'uA.pas')) = 1) and (TT4s.InFile(F, 'uA.pas')[0].Line = 6));  // dl:ok magic-literal@cb29 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('positive: uB flagged on uE.pas line 11 (last entry)', (Length(TT4s.InFile(F, 'uE.pas')) = 1) and (TT4s.InFile(F, 'uE.pas')[0].Line = 11));  // dl:ok magic-literal@1b5a -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var Lc: Integer:= 0;
    for var R: TS4Find in TT4s.FileMatch(F, 'u[FGHI]\.pas$') do
      if R.Line = 10 then  // dl:ok magic-literal@eaff -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
        Inc(Lc);
    FRec.Add('positive: leading-comma uB flagged in uF/uG/uH/uI (line 10)', Lc = 4, 'count=' + IntToStr(Lc));  // dl:ok magic-literal@3663 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('positive: aligned dotted name + trailing comment, and the next entry, flagged in uL', Length(TT4s.InFile(F, 'uL.pas')) = 2);
    FRec.Add('negative: uC (used in the interface) and uD (unused) not flagged', Length(F) = 9, 'count=' + IntToStr(Length(F)));  // dl:ok magic-literal@8973 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('message names the unit and points at uses-fix', (Length(F) = 9) and TT4s.Rx(F[0].Msg, 'uB') and TT4s.Rx(F[0].Msg, 'uses-fix'));  // dl:ok magic-literal@d861 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('severity is hint', (Length(F) = 9) and (F[0].Severity = 'hint'));  // dl:ok magic-literal@f4aa -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var Fix: TArray<string>:= ['lint-all', '--db', Fx.Db, '--rule', Rule, '--fix', '--fix-rule', Rule, '--apply', '--no-compile-gate', '--no-backup'];
    TT3.Go(Fx, Fix);
    FRec.Add('fix: result is byte-identical to expected\uA.fixed.pas', TT4s.SameBytes(Fx.P('fx\uA.pas'), TT4s.Repo(Exp + 'uA.fixed.pas')));
    FRec.Add('fix: last entry -- result is byte-identical to expected\uE.fixed.pas', TT4s.SameBytes(Fx.P('fx\uE.pas'), TT4s.Repo(Exp + 'uE.fixed.pas')));
    for var U: string in ['uF', 'uG', 'uH', 'uI', 'uL', 'uN'] do
      FRec.Add('fix: leading-comma -- result is byte-identical to expected\' + U + '.fixed.pas', TT4s.SameBytes(Fx.P('fx\' + U + '.pas'), TT4s.Repo(Exp + U + '.fixed.pas')));
    var Before: TBytes:= Fx.Bytes('fx\uA.pas');
    TT3.Go(Fx, Fix);
    var After: TBytes:= Fx.Bytes('fx\uA.pas');
    FRec.Add('fix: second run leaves the bytes unchanged', (Length(Before) = Length(After)) and CompareMem(@Before[0], @After[0], Length(Before)));
    FRec.Add('fix: reindexed fixed file no longer fires', (TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]).ExitCode = 0) and (Length(TT4s.LintAll(Fx, Fx.Db, Rule, True, [])) = 0));
    // atomicity (lane IATOM): uJ is UTF-8 with a non-ASCII comment on the line above the movable entry
    TDirectory.CreateDirectory(Fx.P('drift'));
    for var U: string in ['uB', 'uC'] do
      TFile.Copy(Fx.P('fx\' + U + '.pas'), Fx.P('drift\' + U + '.pas'), True);
    var NonAscii: string:= Char($00E4) + Char($00DF);  // dl:ok magic-literal@0c03 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var Src: string:= 'unit uJ;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  uC {' + NonAscii + '},'#13#10'  uB;'#13#10#13#10'type'#13#10'  TJ = class'#13#10'    FC: TC;'#13#10'  end;'#13#10#13#10 +
      'implementation'#13#10#13#10'uses'#13#10'  uC;'#13#10#13#10'procedure DoJ;'#13#10'begin'#13#10'  BProc;'#13#10'end;'#13#10#13#10'end.'#13#10;
    TFile.WriteAllText(Fx.P('drift\uJ.pas'), Src, TUTF8Encoding.Create(False));
    var DjDb: string:= Fx.P('drift.sqlite');
    FRec.Add('drift: index exits 0', TT3.Go(Fx, ['index', Fx.P('drift'), '--db', DjDb]).ExitCode = 0);
    var Dj: TArray<TS4Find>:= TT4s.InFile(TT4s.LintAll(Fx, DjDb, Rule, True, []), 'uJ.pas');
    FRec.Add('drift: uB flagged on uJ.pas line 7 (positive control)', (Length(Dj) = 1) and (Dj[0].Line = 7));  // dl:ok magic-literal@475d -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var JRaw: string:= TT3.Go(Fx, ['lint-all', '--db', DjDb, '--rule', Rule, '--fix', '--fix-rule', Rule, '--apply', '--no-compile-gate', '--no-backup', '--json']).StdOut;
    var JTxt: string:= TEncoding.UTF8.GetString(Fx.Bytes('drift\uJ.pas'));
    var Valid: Boolean:= JTxt.IndexOf(#$FFFD) < 0;
    FRec.Add('utf8: the file is still valid UTF-8 and keeps its non-ASCII comment', Valid and JTxt.Contains(NonAscii));
    var Cut: Integer:= JTxt.IndexOf('implementation');
    var JIntf: string:= (if Cut >= 0 then JTxt.Substring(0, Cut) else '');
    var JImpl: string:= (if Cut >= 0 then JTxt.Substring(Cut + Length('implementation')) else '');
    FRec.Add('utf8: uB left the interface uses AND joined the implementation uses (whole fix, no half)', (not TT4s.Rx(JIntf, '\buB\b')) and TT4s.Rx(JImpl, '\buB\b'));
    var JRow: TArray<TS4Find>:= TT4s.FileMatch(TT4s.Parse(JRaw, Rule), 'uJ\.pas$');
    FRec.Add('utf8: --json row says applied, not declined', (Length(JRow) = 1) and JRow[0].Applied and not JRow[0].Declined, JRaw.Trim);
    FRec.Add('ON by default: no config, no --rule -> fires', Length(Off) = 9, 'count=' + IntToStr(Length(Off)));  // dl:ok magic-literal@b023 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('config enabled -> fires without --rule', Length(ViaCfg) = 9, 'count=' + IntToStr(Length(ViaCfg)));  // dl:ok magic-literal@9260 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4UsesMovableToImplementationTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4UsesMovableToImplementationTest.T1UsesMovableToImplementationCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsesMovableToImplementationCheck', ['index exits 0',
    'positive: uB flagged on uA.pas line 6',
    'positive: uB flagged on uE.pas line 11 (last entry)',
    'positive: leading-comma uB flagged in uF/uG/uH/uI (line 10)',
    'positive: aligned dotted name + trailing comment, and the next entry, flagged in uL',
    'negative: uC (used in the interface) and uD (unused) not flagged',
    'message names the unit and points at uses-fix',
    'severity is hint',
    'fix: result is byte-identical to expected\uA.fixed.pas',
    'fix: last entry -- result is byte-identical to expected\uE.fixed.pas',
    'fix: leading-comma -- result is byte-identical to expected\uF.fixed.pas',
    'fix: leading-comma -- result is byte-identical to expected\uG.fixed.pas',
    'fix: leading-comma -- result is byte-identical to expected\uH.fixed.pas',
    'fix: leading-comma -- result is byte-identical to expected\uI.fixed.pas',
    'fix: leading-comma -- result is byte-identical to expected\uL.fixed.pas',
    'fix: leading-comma -- result is byte-identical to expected\uN.fixed.pas',
    'fix: second run leaves the bytes unchanged',
    'fix: reindexed fixed file no longer fires',
    'drift: index exits 0',
    'drift: uB flagged on uJ.pas line 7 (positive control)',
    'utf8: the file is still valid UTF-8 and keeps its non-ASCII comment',
    'utf8: uB left the interface uses AND joined the implementation uses (whole fix, no half)',
    'utf8: --json row says applied, not declined',
    'ON by default: no config, no --rule -> fires',
    'config enabled -> fires without --rule']);
  TDUnitX.RegisterTestFixture(TDLT4bs4UsesMovableToImplementationTest);

end.