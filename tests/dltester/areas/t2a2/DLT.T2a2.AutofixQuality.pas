unit DLT.T2a2.AutofixQuality;

/// <summary>Quality of `lint --fix --apply` edits: comma-first uses clauses stay comma-first, an else-if ladder stays
/// one arm per line, redundant parentheses are dropped (call parentheses kept), --no-backup writes no .bak (default
/// still does), and unused-local keeps every dl:bk anchor.</summary>
/// <remarks>Twin of tests\autotest\run_autofix_quality.ps1 (17 checks -> 17 tests, same expectations). Category
/// t2a2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_autofix_quality.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a2')]
  TT2a2AutofixQualityTest = class
  strict private
    FWork: string;
    FCommaFirst: string;
    FCommaLast: string;
    FLadder: string;
    FParens: string;
    FNoBackupText: string;
    FNoBackupBak: Boolean;
    FDefaultBak: Boolean;
    FBookmark: string;
    function Put(const pName, pText: string): string;
    procedure Fix(const pPath, pRules: string; pNoBackup: Boolean = False);
  public
    /// <summary>Writes every fixture, runs lint --fix --apply on each.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>comma-first: the new unit is added on its own comma-first line.</summary>
    [Test] procedure CommaFirstOwnLine;
    /// <summary>comma-first: no trailing-comma entry.</summary>
    [Test] procedure CommaFirstNoTrailingComma;
    /// <summary>comma-last control: the new unit is still added and the file changed.</summary>
    [Test] procedure CommaLastControl;
    /// <summary>ladder: no joined long line.</summary>
    [Test] procedure LadderNoJoinedLongLine;
    /// <summary>ladder: the else-if arms are still one per line.</summary>
    [Test] procedure LadderElseIfArms;
    /// <summary>parens: the redundant outer pair after := is dropped.</summary>
    [Test] procedure ParensOuterPairDropped;
    /// <summary>parens: the call parentheses are kept.</summary>
    [Test] procedure ParensCallKept;
    /// <summary>parens: a doubled pair inside a call collapses to the call pair.</summary>
    [Test] procedure ParensDoubledPairCollapses;
    /// <summary>parens: the pair after if is dropped.</summary>
    [Test] procedure ParensAfterIfDropped;
    /// <summary>no-backup: the file was fixed.</summary>
    [Test] procedure NoBackupFileFixed;
    /// <summary>no-backup: no .bak written.</summary>
    [Test] procedure NoBackupNoBak;
    /// <summary>no-backup control: the default still writes the .bak.</summary>
    [Test] procedure DefaultStillWritesBak;
    /// <summary>bookmark: the // anchor survives.</summary>
    [Test] procedure BookmarkSlashAnchorSurvives;
    /// <summary>bookmark: the brace anchor survives.</summary>
    [Test] procedure BookmarkBraceAnchorSurvives;
    /// <summary>bookmark: the var-keyword-line anchor survives.</summary>
    [Test] procedure BookmarkVarLineAnchorSurvives;
    /// <summary>bookmark control: dead declarations removed.</summary>
    [Test] procedure BookmarkControlDeadDeclsRemoved;
    /// <summary>bookmark control: a plain trailing comment is still deleted.</summary>
    [Test] procedure BookmarkControlPlainCommentDeleted;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a2;

function TT2a2AutofixQualityTest.Put(const pName, pText: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TDLWorkDir.WriteAsciiCrlf(Result, pText);
end;

procedure TT2a2AutofixQualityTest.Fix(const pPath, pRules: string; pNoBackup: Boolean);
begin
  var Args: TArray<string>:= ['lint', '--in', pPath, '--fix', '--apply', '--enable', pRules];
  if pNoBackup then
    Args:= Args + ['--no-backup'];
  TDLEngine.Run(Args, FWork);
end;

procedure TT2a2AutofixQualityTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a2autofixq');
  var Cf: string:= TT2.Join([
    'unit CF;',
    '',
    'interface',
    '',
    'uses',
    '  System.SysUtils',
    '  , System.Classes',
    '  ;',
    '',
    'function Chk(Cp: Integer): Boolean;',
    '',
    'implementation',
    '',
    'function Chk(Cp: Integer): Boolean;',
    'begin',
    '  Result:= (Cp >= 1) and (Cp <= 9);',
    'end;',
    '',
    'end.'
    ]);
  var P: string:= Put('CF.pas', Cf);
  Fix(P, 'manual-inrange');
  FCommaFirst:= TFile.ReadAllText(P);
  var Cl: string:= TRegEx.Replace(Cf, '(?s)uses.*?;\r?\n', 'uses'#10'  System.SysUtils,'#10'  System.Classes;'#10).Replace('unit CF', 'unit CL');
  P:= Put('CL.pas', Cl);
  Fix(P, 'manual-inrange');
  FCommaLast:= TFile.ReadAllText(P);
  P:= Put('LD.pas', TT2.Join([
    'unit LD;',
    '',
    'interface',
    '',
    'function Pick(A, B, C: Boolean): Integer;',
    '',
    'implementation',
    '',
    'function Pick(A, B, C: Boolean): Integer;',
    'begin',
    '  if A then',
    '    Result:= 1',
    '  else if B then',
    '    Result:= 2',
    '  else if C then',
    '    Result:= 3',
    '  else',
    '    Result:= 4;',
    'end;',
    '',
    'end.'
    ]));
  Fix(P, 'ifthen-to-if-expression');
  FLadder:= TFile.ReadAllText(P);
  P:= Put('PR.pas', TT2.Join([
    'unit PR;',
    '',
    'interface',
    '',
    'function Chk(Cp: Integer): Boolean;',
    'function Wrap(X: Boolean): Boolean;',
    '',
    'implementation',
    '',
    'uses System.Math;', { the fix writes InRange and adds no unit }
    '',
    'function Wrap(X: Boolean): Boolean;',
    'begin',
    '  Result:= X;',
    'end;',
    '',
    'function Chk(Cp: Integer): Boolean;',
    'begin',
    '  Result:= ((Cp >= $D800) and (Cp <= $DFFF));',
    '  Result:= Wrap((Cp >= 1) and (Cp <= 9));',
    '  Result:= Wrap(((Cp >= 2) and (Cp <= 8)));',
    '  if ((Cp >= 3) and (Cp <= 7)) then Result:= True;',
    'end;',
    '',
    'end.'
    ]));
  Fix(P, 'manual-inrange');
  FParens:= TFile.ReadAllText(P);
  P:= Put('NB.pas', Cf.Replace('unit CF', 'unit NB'));
  Fix(P, 'manual-inrange', True);
  FNoBackupText:= TFile.ReadAllText(P);
  FNoBackupBak:= TFile.Exists(P + '.bak');
  P:= Put('BK.pas', Cf.Replace('unit CF', 'unit BK'));
  Fix(P, 'manual-inrange');
  FDefaultBak:= TFile.Exists(P + '.bak');
  P:= Put('BM.pas', TT2.Join([
    'unit BM;',
    '',
    'interface',
    '',
    'procedure Foo;',
    '',
    'implementation',
    '',
    'procedure Foo;',
    'var',
    '  A, B: Integer; // dl:bk anchor-a',
    '  D: Integer; { dl:bk anchor-d }',
    '  G: Integer; // plain-gone',
    '  C: Integer;',
    'begin',
    '  C:= 1;',
    '  if C = 1 then C:= 2;',
    'end;',
    '',
    'procedure Baz;',
    'var // dl:bk anchor-v',
    '  E: Integer;',
    'begin',
    'end;',
    '',
    'end.'
    ]));
  Fix(P, 'unused-local', True);
  FBookmark:= TFile.ReadAllText(P);
end;

procedure TT2a2AutofixQualityTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TT2a2AutofixQualityTest.CommaFirstOwnLine;
begin
  Assert.IsTrue(TT2.Rx(FCommaFirst, '(?m)^\s*, System\.Math\r?\n\s*;'), FCommaFirst);
end;

procedure TT2a2AutofixQualityTest.CommaFirstNoTrailingComma;
begin
  Assert.IsFalse(TT2.Rx(FCommaFirst, 'System\.Math,'), FCommaFirst);
end;

procedure TT2a2AutofixQualityTest.CommaLastControl;
begin
  Assert.IsTrue(TT2.Rx(FCommaLast, 'System\.Math') and TT2.Rx(FCommaLast, 'InRange\('), FCommaLast);
end;

procedure TT2a2AutofixQualityTest.LadderNoJoinedLongLine;
begin
  var Long: Integer:= 0;
  for var L: string in TT2.SplitLines(FLadder) do
    if L.Length > 60 then  // dl:ok magic-literal@6a1c -- REVIEWED 2026-12-03 DTEST2a: expected count/line/exit code copied from the old runner check, a test fixture value
      Inc(Long);
  Assert.AreEqual(0, Long, FLadder);
end;

procedure TT2a2AutofixQualityTest.LadderElseIfArms;
begin
  Assert.IsTrue(TT2.CountRx(FLadder, '(?m)^\s*else if ') >= 1, FLadder);
end;

procedure TT2a2AutofixQualityTest.ParensOuterPairDropped;
begin
  Assert.IsTrue(TT2.Rx(FParens, 'Result:= InRange\(Cp, \$D800, \$DFFF\);'), FParens);
end;

procedure TT2a2AutofixQualityTest.ParensCallKept;
begin
  Assert.IsTrue(TT2.Rx(FParens, 'Result:= Wrap\(InRange\(Cp, 1, 9\)\);'), FParens);
end;

procedure TT2a2AutofixQualityTest.ParensDoubledPairCollapses;
begin
  Assert.IsTrue(TT2.Rx(FParens, 'Result:= Wrap\(InRange\(Cp, 2, 8\)\);'), FParens);
end;

procedure TT2a2AutofixQualityTest.ParensAfterIfDropped;
begin
  Assert.IsTrue(TT2.Rx(FParens, 'if InRange\(Cp, 3, 7\) then'), FParens);
end;

procedure TT2a2AutofixQualityTest.NoBackupFileFixed;
begin
  Assert.IsTrue(TT2.Rx(FNoBackupText, 'InRange\('), 'file not fixed');
end;

procedure TT2a2AutofixQualityTest.NoBackupNoBak;
begin
  Assert.IsFalse(FNoBackupBak, '.bak written despite --no-backup');
end;

procedure TT2a2AutofixQualityTest.DefaultStillWritesBak;
begin
  Assert.IsTrue(FDefaultBak, 'default run wrote no .bak');
end;

procedure TT2a2AutofixQualityTest.BookmarkSlashAnchorSurvives;
begin
  Assert.IsTrue(TT2.Rx(FBookmark, 'dl:bk anchor-a'), FBookmark);
end;

procedure TT2a2AutofixQualityTest.BookmarkBraceAnchorSurvives;
begin
  Assert.IsTrue(TT2.Rx(FBookmark, 'dl:bk anchor-d'), FBookmark);
end;

procedure TT2a2AutofixQualityTest.BookmarkVarLineAnchorSurvives;
begin
  Assert.IsTrue(TT2.Rx(FBookmark, 'dl:bk anchor-v'), FBookmark);
end;

procedure TT2a2AutofixQualityTest.BookmarkControlDeadDeclsRemoved;
begin
  Assert.IsFalse(TT2.Rx(FBookmark, '(?m)^\s*(A, B|D|G|E): Integer'), FBookmark);
end;

procedure TT2a2AutofixQualityTest.BookmarkControlPlainCommentDeleted;
begin
  Assert.IsFalse(TT2.Rx(FBookmark, 'plain-gone'), FBookmark);
end;

initialization
  TDUnitX.RegisterTestFixture(TT2a2AutofixQualityTest);

end.
