unit DLT.V250markerunusedfp25.MagicMarker;

/// <summary>2.5 MARKERUNUSEDFP25: large-magic-number exempts a literal whose own line carries a comment
/// (FPFIX24-8, "exclude_if_followed_by"), and the engine counted the `// dl:ok large-magic-number@..` marker itself
/// as that comment. The marker then silenced its own finding, review-marker-unused called it unused, and
/// `lint --fix --apply` removed it -- after which the finding came back (DL-self FieldRepo.Schema 34 markers,
/// Lint.ClassMetrics 2). A line comment that IS a review marker (dl:ok / drag-lint:ignore) no longer counts as an
/// explaining comment, so the marker is judged on the finding the line would have without it.</summary>
/// <remarks>Category v250markerunusedfp25. Every case writes its fixture into its own folder and removes it.
/// Notes: C:\TEMP\claude\lanes\v250\MARKERUNUSEDFP25\NOTES.md.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Review markers on large-magic-number lines against the "comment on the line" exemption.</summary>
  [TestFixture]
  [Category('v250markerunusedfp25')]
  TDLV250MarkerUnusedFp25Test = class
  public
    /// <summary>RED on 2.4 INT24: after `allow` writes a large-magic-number marker on a firing literal, the marker is
    /// NOT reported review-marker-unused -- with the rule enabled, with default rules and with the rule disabled --
    /// and the finding stays suppressed. Positive controls: the unmarked literal fires; a literal explained by a real
    /// comment stays exempt (FPFIX24-8 behaviour kept).</summary>
    [Test] procedure MarkerOnFiringLiteralIsUsed;
    /// <summary>A marker whose literal was removed from the line IS reported review-marker-unused when the rule runs
    /// (the meta-rule still works; GREEN on 2.4 too).</summary>
    [Test] procedure MarkerWithoutLiteralIsUnused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Engine;

const
  { fixture line numbers the assertions name }
  LIT_BARE      = 11; { T := 37211; -- no comment, fires }
  LIT_EXPLAINED = 12; { T := 41113; // an explained delay -- exempt }
  RULE_ID       = 'large-magic-number';
  UNUSED_ID     = 'review-marker-unused';

function Fixture: TArray<string>;
begin
  Result:= [
    'unit Mu25;',
    '',
    'interface',
    '',
    'implementation',
    '',
    'procedure P;',
    'var',
    '  T: Integer;',
    'begin',
    '  T := 37211;',
    '  T := 41113; // an explained delay',
    'end;',
    '',
    'end.'];
end;

procedure WriteUnit(const pFile: string; const pLines: TArray<string>);
begin
  TFile.WriteAllText(pFile, string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

/// <summary>True when pOut holds a row of pRule at Mu25.pas line pLine.</summary>
function Has(const pOut: string; pLine: Integer; const pRule: string): Boolean;
begin
  Result:= False;
  for var LLine: string in pOut.Split([#10]) do
    if LLine.Contains('Mu25.pas:' + IntToStr(pLine) + ':') and LLine.Contains(' ' + pRule + ':') then Exit(True);
end;

/// <summary>Writes the fixture into pDir, then a large-magic-number marker on LIT_BARE through `allow`.</summary>
/// <returns>The marked line as written.</returns>
function WriteMarked(const pDir, pFile: string): string;
begin
  WriteUnit(pFile, Fixture);
  var LOut: string:= TDLEngine.Run(['lint', pFile, '--enable', RULE_ID], pDir).Both;
  Assert.IsTrue(Has(LOut, LIT_BARE, RULE_ID), 'positive control, the bare literal fires: ' + LOut);
  Assert.IsFalse(Has(LOut, LIT_EXPLAINED, RULE_ID), 'control, a real comment still exempts: ' + LOut);
  var LAllow: string:= TDLEngine.Run(['allow', pFile, '--fix-line', IntToStr(LIT_BARE), '--fix-rule', RULE_ID,
    '--reason', 'REVIEWED 2026-12-23 port number', '--apply'], pDir).Both;
  Result:= TFile.ReadAllLines(pFile)[LIT_BARE - 1];
  Assert.IsTrue(Result.Contains('dl:ok ' + RULE_ID + '@'), 'allow wrote the marker: ' + LAllow + ' / ' + Result);
end;

procedure TDLV250MarkerUnusedFp25Test.MarkerOnFiringLiteralIsUsed;
begin
  var LDir: string:= TDLWorkDir.New('v250markerunusedfp25');
  try
    var LFile: string:= TPath.Combine(LDir, 'Mu25.pas');
    Assert.IsTrue(WriteMarked(LDir, LFile).Contains('37211'), 'the marked line keeps its literal');
    var LEnabled: string:= TDLEngine.Run(['lint', LFile, '--enable', RULE_ID], LDir).Both;
    Assert.IsFalse(Has(LEnabled, LIT_BARE, RULE_ID), 'rule enabled: the marker suppresses: ' + LEnabled);
    Assert.IsFalse(Has(LEnabled, LIT_BARE, UNUSED_ID), 'RED: rule enabled, a used marker reported unused: ' + LEnabled);
    var LDefault: string:= TDLEngine.Run(['lint', LFile], LDir).Both;
    Assert.IsFalse(Has(LDefault, LIT_BARE, UNUSED_ID), 'RED: default rules, a used marker reported unused: ' + LDefault);
    var LDisabled: string:= TDLEngine.Run(['lint', LFile, '--disable', RULE_ID], LDir).Both;
    Assert.IsFalse(Has(LDisabled, LIT_BARE, UNUSED_ID), 'RED: rule disabled, a used marker reported unused: ' + LDisabled);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

procedure TDLV250MarkerUnusedFp25Test.MarkerWithoutLiteralIsUnused;
begin
  var LDir: string:= TDLWorkDir.New('v250markerunusedfp25');
  try
    var LFile: string:= TPath.Combine(LDir, 'Mu25.pas');
    var LLines: TArray<string>:= Fixture;
    LLines[LIT_BARE - 1]:= WriteMarked(LDir, LFile).Replace('37211', 'T');
    Assert.IsFalse(LLines[LIT_BARE - 1].Contains('37211'), 'the literal is gone: ' + LLines[LIT_BARE - 1]);
    WriteUnit(LFile, LLines);
    var LOut: string:= TDLEngine.Run(['lint', LFile, '--enable', RULE_ID], LDir).Both;
    Assert.IsFalse(Has(LOut, LIT_BARE, RULE_ID), 'no literal, no finding: ' + LOut);
    Assert.IsTrue(Has(LOut, LIT_BARE, UNUSED_ID), 'the marker suppresses nothing: unused: ' + LOut);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250MarkerUnusedFp25Test);

end.
