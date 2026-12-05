unit DLT.D2b4.DocUnitStaleCalleeRefused;

/// <summary>document refuses to render or apply from a unit whose callee file changed since indexing, and does not refuse an own-file shift (run_doc_unit_stale_callee_refused.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_unit_stale_callee_refused.ps1 (11 checks -> 11 tests). Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Stale-callee refusal (twin of run_doc_unit_stale_callee_refused.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocUnitStaleCalleeRefusedTest = class
  strict private
    FFx: TD4Fx;
    FP1Exit: Integer;
    FP1Block: string;
    FDcExit: Integer;
    FDc: string;
    FR1Exit: Integer;
    FR1: string;
    FR2Exit: Integer;
    FSame: Boolean;
    FQ1Exit: Integer;
    FQ1: string;
    FR3Exit: Integer;
    FR3Block: string;
    FC1Exit: Integer;
    FC1: string;
    class function EditBlock(const pText: string): string; static;
  public
    /// <summary>Runs the whole scenario.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1 fresh index: App block cites EAlpha via Core.Alpha.</summary>
    [Test] procedure P1CitesAlpha;
    /// <summary>P1 fresh index: no other exception tag.</summary>
    [Test] procedure P1NoOtherException;
    /// <summary>setup: Core.pas documented.</summary>
    [Test] procedure SetupCoreDocumented;
    /// <summary>R1 stale callee: dry run exits 1.</summary>
    [Test] procedure R1Exit1;
    /// <summary>R1 stale callee: refusal names Core.pas.</summary>
    [Test] procedure R1NamesCore;
    /// <summary>R1 stale callee: no edit rendered.</summary>
    [Test] procedure R1NoEdit;
    /// <summary>R2 stale callee: --apply exits 1.</summary>
    [Test] procedure R2Exit1;
    /// <summary>R2 stale callee: App.pas byte-identical.</summary>
    [Test] procedure R2Identical;
    /// <summary>Q1 stale callee: --qname refused, exit 1.</summary>
    [Test] procedure Q1Refused;
    /// <summary>R3 after reindex: exit 0, edit identical to P1.</summary>
    [Test] procedure R3AfterReindex;
    /// <summary>C1 own file stale: not refused by the callee check.</summary>
    [Test] procedure C1OwnFileNotRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

class function TDLD2b4DocUnitStaleCalleeRefusedTest.EditBlock(const pText: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, 'insert after line.*?(?=\r?\ndoc: )', [roSingleLine]);
  Result:= (if M.Success then M.Value.Trim else '');
end;

procedure TDLD2b4DocUnitStaleCalleeRefusedTest.SetupFixture;
begin
  FFx:= TD4.NewFx('stalecallee');
  TD4.Put(FFx, 'Core.pas', [
    'unit Core;', 'interface', 'uses SysUtils;', 'type', '  EAlpha = class(Exception);', '  EBeta = class(Exception);',
    '  EGamma = class(Exception);', 'procedure Gamma(const A: Integer);', 'procedure Beta(const A: Integer);',
    'procedure Alpha(const A: Integer);', 'implementation', 'procedure Gamma(const A: Integer);', 'begin',
    '  if A > 0 then', '    raise EGamma.Create(''gamma'');', 'end;', 'procedure Beta(const A: Integer);', 'begin',
    '  if A > 0 then', '    raise EBeta.Create(''beta'');', 'end;', 'procedure Alpha(const A: Integer);', 'begin',
    '  if A > 0 then', '    raise EAlpha.Create(''alpha'');', 'end;', 'end.']);
  TD4.Put(FFx, 'App.pas', ['unit App;', 'interface', 'procedure UseAlpha(const A: Integer);', 'implementation',
    'uses Core;', 'procedure UseAlpha(const A: Integer);', 'begin', '  Alpha(A);', 'end;', 'end.']);
  TD4.Put(FFx, 'Fx.dpr', ['program Fx;', 'uses', '  Core in ''Core.pas'',', '  App in ''App.pas'';', 'begin', 'end.']);
  var Core: string:= TPath.Combine(FFx.Dir, 'Core.pas');
  var App: string:= TPath.Combine(FFx.Dir, 'App.pas');
  TD4.IndexProject(FFx, 'Fx.dpr');
  var P1: string:= TD4.Run(FFx, ['document', '--unit', App, '--db', FFx.Db], FP1Exit);
  FP1Block:= EditBlock(P1);
  FDc:= TD4.Run(FFx, ['document', '--unit', Core, '--db', FFx.Db, '--apply', '--no-backup'], FDcExit);
  FR1:= TD4.Run(FFx, ['document', '--unit', App, '--db', FFx.Db], FR1Exit);
  var Before: string:= TD1.Md5(App);
  TD4.Run(FFx, ['document', '--unit', App, '--db', FFx.Db, '--apply', '--no-backup'], FR2Exit);
  FSame:= Before = TD1.Md5(App);
  FQ1:= TD4.Run(FFx, ['document', '--qname', 'App.UseAlpha', '--db', FFx.Db], FQ1Exit);
  TD4.IndexProject(FFx, 'Fx.dpr');
  FR3Block:= EditBlock(TD4.Run(FFx, ['document', '--unit', App, '--db', FFx.Db], FR3Exit));
  TD1.Put(Core, TD1.Get(Core).Replace('implementation' + #13#10, 'implementation' + #13#10#13#10 + '// shifted' + #13#10));
  FC1:= TD4.Run(FFx, ['document', '--unit', Core, '--db', FFx.Db, '--apply', '--no-backup'], FC1Exit);
end;

procedure TDLD2b4DocUnitStaleCalleeRefusedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FFx.Work);
end;

procedure TDLD2b4DocUnitStaleCalleeRefusedTest.P1CitesAlpha;
begin
  Assert.IsTrue((FP1Exit = 0) and TD1.M(FP1Block, '<exception cref="EAlpha">[^\r\n]*via Core\.Alpha'), 'exit ' + IntToStr(FP1Exit) + ' ' + FP1Block);
end;

procedure TDLD2b4DocUnitStaleCalleeRefusedTest.P1NoOtherException;
begin
  Assert.IsFalse(TD1.M(FP1Block, '<exception cref="E(Beta|Gamma)"'), FP1Block);
end;

procedure TDLD2b4DocUnitStaleCalleeRefusedTest.SetupCoreDocumented;
begin
  Assert.IsTrue((FDcExit = 0) and TD1.M(FDc, 'edit\(s\) applied'), 'exit ' + IntToStr(FDcExit) + ' ' + FDc);
end;

procedure TDLD2b4DocUnitStaleCalleeRefusedTest.R1Exit1;
begin
  Assert.AreEqual(1, FR1Exit, 'exit');
end;

procedure TDLD2b4DocUnitStaleCalleeRefusedTest.R1NamesCore;
begin
  Assert.IsTrue(TD1.M(FR1, 'REFUSED[^\r\n]*changed since[^\r\n]*Core\.pas'), FR1);
end;

procedure TDLD2b4DocUnitStaleCalleeRefusedTest.R1NoEdit;
begin
  Assert.IsFalse(TD1.M(FR1, 'insert after line'), FR1);
end;

procedure TDLD2b4DocUnitStaleCalleeRefusedTest.R2Exit1;
begin
  Assert.AreEqual(1, FR2Exit, 'exit');
end;

procedure TDLD2b4DocUnitStaleCalleeRefusedTest.R2Identical;
begin
  Assert.IsTrue(FSame, 'App.pas changed');
end;

procedure TDLD2b4DocUnitStaleCalleeRefusedTest.Q1Refused;
begin
  Assert.IsTrue((FQ1Exit = 1) and TD1.M(FQ1, 'REFUSED[^\r\n]*Core\.pas'), 'exit ' + IntToStr(FQ1Exit) + ' ' + FQ1);
end;

procedure TDLD2b4DocUnitStaleCalleeRefusedTest.R3AfterReindex;
begin
  Assert.IsTrue((FR3Exit = 0) and (FP1Block <> '') and (FR3Block = FP1Block), 'exit ' + IntToStr(FR3Exit));
end;

procedure TDLD2b4DocUnitStaleCalleeRefusedTest.C1OwnFileNotRefused;
begin
  Assert.IsTrue((FC1Exit = 0) and not TD1.M(FC1, 'changed since it was indexed'), 'exit ' + IntToStr(FC1Exit) + ' ' + FC1);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocUnitStaleCalleeRefusedTest);

end.
