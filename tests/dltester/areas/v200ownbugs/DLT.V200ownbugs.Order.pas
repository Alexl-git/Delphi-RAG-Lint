unit DLT.V200ownbugs.Order;

/// <summary>Two defects our own lint rules found in the engine: GetLastError read after CloseHandle, and a call that fills a
/// variable standing in the same expression as a read of that variable.</summary>
/// <remarks>The compilers happen to run the call first for the argument lists, and CloseHandle normally keeps the error code, so no
/// engine run shows a difference; the tests read the source instead. SourceCheckSeesTheOldShape is the positive control: the
/// same check finds both defects in a text that holds them. Category v200ownbugs.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Source checks on the repaired units.</summary>
  [TestFixture]
  [Category('v200ownbugs')]
  TDLV200OwnBugsTest = class
  strict private
    function CodeOf(const pFile: string): string;
    function LateReads(const pText: string): Integer;
    function NestedFill(const pText, pCall, pVariable: string): Boolean;
  public
    /// <summary>No CloseHandle stands right before a read of GetLastError.</summary>
    /// <param name="pFile">Unit, relative to src.</param>
    [Test]
    [TestCase('GitSince', 'doc\DRagLint.Doc.GitSince.pas')]
    [TestCase('CompileCheck', 'diagnostics\DRagLint.Diagnostics.CompileCheck.pas')]
    [TestCase('VerifyClient', 'lsp\DRagLint.LSP.VerifyClient.pas')]
    procedure ErrorCodeIsReadFirst(const pFile: string);
    /// <summary>The call that fills the variable is a statement of its own.</summary>
    /// <param name="pFile">Unit, relative to src.</param>
    /// <param name="pCall">The routine that fills the variable.</param>
    /// <param name="pVariable">The variable.</param>
    [Test]
    [TestCase('Storage', 'storage\DRagLint.Storage.SQLite.pas,ByRoutineWhere,Params')]
    [TestCase('CallResolver', 'index\DRagLint.Index.CallResolver.pas,TypeOfOrdinaryName,OrdText')]
    [TestCase('Handlers', 'sql\DRagLint.FieldRepo.Handlers.pas,FindDlfrRegion,VRegion')]
    [TestCase('LookupSource', 'sql\DRagLint.FieldRepo.LookupSource.pas,ScanDfm,VWarnings')]
    procedure FillingCallStandsAlone(const pFile, pCall, pVariable: string);
    /// <summary>Positive control: both checks report the shapes that were repaired.</summary>
    [Test] procedure SourceCheckSeesTheOldShape;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

{ The unit without its doc comments, which quote expressions. }
function TDLV200OwnBugsTest.CodeOf(const pFile: string): string;
begin
  Result:= TRegEx.Replace(TFile.ReadAllText(TDLPaths.Repo('src\' + pFile), TEncoding.ANSI), '^\s*///.*$', '', [roMultiLine]);
end;

{ How often `CloseHandle(X); <one statement>` reads GetLastError in that statement. }
function TDLV200OwnBugsTest.LateReads(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(pText, '\bCloseHandle\s*\([^;]*\)\s*;\s*[^;]*\bGetLastError\b', [roIgnoreCase]).Count;
end;

{ True when one statement calls pCall(.., pVariable) and names pVariable again after that call. }
function TDLV200OwnBugsTest.NestedFill(const pText, pCall, pVariable: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '\b' + pCall + '\s*\([^;()]*\b' + pVariable + '\b[^;()]*\)[^;{]*\b' + pVariable + '\b', [roIgnoreCase]);
end;

procedure TDLV200OwnBugsTest.ErrorCodeIsReadFirst(const pFile: string);
begin
  var LText: string:= CodeOf(pFile);
  Assert.IsTrue(LText.Contains('GetLastError'), pFile + ' no longer reads GetLastError: the check would pass on nothing');
  Assert.AreEqual(0, LateReads(LText), pFile);
end;

procedure TDLV200OwnBugsTest.FillingCallStandsAlone(const pFile, pCall, pVariable: string);
begin
  var LText: string:= CodeOf(pFile);
  Assert.IsTrue(LText.Contains(pVariable + ')'), pFile + ' no longer passes ' + pVariable + ': the check would pass on nothing');
  Assert.IsFalse(NestedFill(LText, pCall, pVariable), pFile + ': ' + pCall + ' fills ' + pVariable + ' inside a larger expression');
end;

procedure TDLV200OwnBugsTest.SourceCheckSeesTheOldShape;
begin
  Assert.AreEqual(1, LateReads('CloseHandle(WritePipe);'#13#10'raise E.CreateFmt(''failed: %d'', [GetLastError]);'));
  Assert.IsTrue(NestedFill('Q:= NewExtQuery(S + ByRoutineWhere(A, B, Params) + T, Params);', 'ByRoutineWhere', 'Params'));
  Assert.IsFalse(NestedFill('W:= ByRoutineWhere(A, B, Params); Q:= NewExtQuery(S + W, Params);', 'ByRoutineWhere', 'Params'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV200OwnBugsTest);

end.
