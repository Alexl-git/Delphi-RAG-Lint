unit DLT.D2b2.DiagContextNoDbargsGuard;

/// <summary>TDragLintDiagContext carries no dead DbArgs field (run_diag_context_no_dbargs_guard.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_diag_context_no_dbargs_guard.ps1 (4 checks -> 4 tests). Category d2b2.
/// Reads src\delphi-plugin\DragLint.Plugin.Providers.pas from the repo; no engine call.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Source guard on the plugin provider records.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DiagContextNoDbargsGuardTest = class
  strict private
    FDiag: string;
    FComp: string;
    FFoundDiag: Boolean;
    FFoundComp: Boolean;
    FUseHits: Integer;
  public
    /// <summary>Reads the provider unit and scans the plugin folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>found the TDragLintDiagContext record.</summary>
    [Test] procedure FoundDiagRecord;
    /// <summary>TDragLintDiagContext declares no DbArgs field.</summary>
    [Test] procedure DiagHasNoDbArgs;
    /// <summary>no unit reads or writes Ctx.DbArgs.</summary>
    [Test] procedure NoUnitUsesCtxDbArgs;
    /// <summary>POSITIVE CONTROL: TDragLintCompletionContext still declares DbArgs.</summary>
    [Test] procedure ControlCompletionHasDbArgs;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

function RecordBody(const pSrc, pName: string; out pBody: string): Boolean;
begin
  var M: TMatch:= TRegEx.Match(pSrc, pName + '\s*=\s*record(.*?)\bend;', [roSingleLine]);
  Result:= M.Success;
  pBody:= (if Result then M.Groups[1].Value else '');
end;

procedure TDLD2b2DiagContextNoDbargsGuardTest.SetupFixture;
begin
  var Plug: string:= TDLPaths.Repo('src\delphi-plugin');
  var Src: string:= TFile.ReadAllText(Plug + '\DragLint.Plugin.Providers.pas', TEncoding.ANSI);
  FFoundDiag:= RecordBody(Src, 'TDragLintDiagContext', FDiag);
  FFoundComp:= RecordBody(Src, 'TDragLintCompletionContext', FComp);
  FUseHits:= 0;
  for var F: string in TDirectory.GetFiles(Plug, '*.pas') do
    FUseHits:= FUseHits + TRegEx.Matches(TFile.ReadAllText(F, TEncoding.ANSI), '\bACtx\.DbArgs\b|\bCtx\.DbArgs\b').Count;
end;

procedure TDLD2b2DiagContextNoDbargsGuardTest.FoundDiagRecord;
begin
  Assert.IsTrue(FFoundDiag, 'TDragLintDiagContext record not found');
end;

procedure TDLD2b2DiagContextNoDbargsGuardTest.DiagHasNoDbArgs;
begin
  Assert.IsTrue(FFoundDiag and not TRegEx.IsMatch(FDiag, '^\s*DbArgs\b', [roMultiLine]), 'DiagContext declares DbArgs');
end;

procedure TDLD2b2DiagContextNoDbargsGuardTest.NoUnitUsesCtxDbArgs;
begin
  Assert.AreEqual(0, FUseHits, 'hits');
end;

procedure TDLD2b2DiagContextNoDbargsGuardTest.ControlCompletionHasDbArgs;
begin
  Assert.IsTrue(FFoundComp and TRegEx.IsMatch(FComp, '^\s*DbArgs\b', [roMultiLine]), 'regex cannot see DbArgs in the completion context');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DiagContextNoDbargsGuardTest);

end.
