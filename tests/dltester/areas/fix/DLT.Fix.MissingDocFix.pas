unit DLT.Fix.MissingDocFix;

/// <summary>The missing-doc fixer inserts a managed drag-lint:auto DocInsight block on one decl, is idempotent, and
/// is excluded from the blanket batch fix (single-fix only).</summary>
/// <remarks>Twin of tests\autofix\run_missing_doc_fix.ps1 (13 checks -> 13 tests, same expectations: A0-A7, B1, B2,
/// the FIXTURE guard, C2, D1). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_missing_doc_fix.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixMissingDocTest = class
  strict private
    FWork: string;
    FFoundBefore: Boolean;
    FText: string;
    FDeclIx: Integer;
    FBlock: string;
    FFoundAfter: Boolean;
    FSecondSame: Boolean;
    FPristineClean: Boolean;
    FBatchSame: Boolean;
    FRuleFixable: Boolean;
  public
    /// <summary>Runs the single fix, the re-lint, the second fix and the blanket batch once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A0 missing-doc finding present on the Undocumented line (25).</summary>
    [Test] procedure A0FindingPresent;
    /// <summary>A1 inserted a /// DocInsight comment.</summary>
    [Test] procedure A1InsertedComment;
    /// <summary>A6 the Undocumented decl still exists after the fix.</summary>
    [Test] procedure A6DeclStillExists;
    /// <summary>A7 a /// comment precedes the Undocumented decl.</summary>
    [Test] procedure A7CommentPrecedesDecl;
    /// <summary>A2 inserted a managed drag-lint:auto block.</summary>
    [Test] procedure A2ManagedBlock;
    /// <summary>A3 block has NO summary but DOES carry the structural param.</summary>
    [Test] procedure A3NoSummaryButParam;
    /// <summary>A4 comment carries returns.</summary>
    [Test] procedure A4Returns;
    /// <summary>A5 comment carries a Called-from fact (CallsIt).</summary>
    [Test] procedure A5CalledFrom;
    /// <summary>B1 no missing-doc finding on the now-documented decl (idempotent).</summary>
    [Test] procedure B1NoFindingAfterFix;
    /// <summary>B2 2nd single-fix is byte-identical (no-op).</summary>
    [Test] procedure B2SecondFixNoOp;
    /// <summary>FIXTURE: the pristine fixture carries no drag-lint marker.</summary>
    [Test] procedure FixtureHasNoMarker;
    /// <summary>C2 the blanket batch leaves the file unchanged (single-fix-only rule excluded).</summary>
    [Test] procedure C2BatchLeavesFileAlone;
    /// <summary>D1 missing-doc fixable=true in `rules --json`.</summary>
    [Test] procedure D1RuleFixable;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.Fix.Common,
  DLT.FX;

const
  DECL_LINE = 25;
  MISSING_DOC = 'missing-doc';

function HasMissingDoc(const pDb, pCfg, pWork: string): Boolean;
begin
  var Rows: TFixRows:= TFix.Rows(TDLEngine.Run(['lint-all', '--db', pDb, '--config', pCfg, '--json'], pWork).StdOut);
  Result:= False;
  for var R: TFixRow in Rows.Items do
    if (R.Rule = MISSING_DOC) and (R.Line = DECL_LINE) then
      Exit(True);
end;

procedure TDLFixMissingDocTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('fixmissdoc');
  var Fixture: string:= TFX.Fixture('tests\autofix\fixtures\missingdocfix\missfix.pas');
  var Target: string:= TDLWorkDir.CopyInto(Fixture, FWork);
  var Db: string:= TPath.Combine(FWork, 'missfix.sqlite');
  var Cfg: string:= TPath.Combine(FWork, 'missfix.config.json');
  TFile.WriteAllText(Cfg, '{ "enabled": ["missing-doc"] }', TEncoding.ASCII);
  TFX.Index(FWork, Db, FWork);
  FFoundBefore:= HasMissingDoc(Db, Cfg, FWork);
  TDLEngine.Run(['lint-all', '--db', Db, '--config', Cfg, '--fix', '--fix-line', IntToStr(DECL_LINE), '--fix-rule',
    MISSING_DOC, '--apply', '--no-compile-gate', '--no-backup'], FWork);
  FText:= TFile.ReadAllText(Target);
  var Lines: TArray<string>:= TFile.ReadAllLines(Target);
  FDeclIx:= -1;
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], 'function Undocumented\(Value: Integer\): Integer;') and not Lines[I].Contains('///') then
    begin
      FDeclIx:= I;
      Break;
    end;
  FBlock:= '';
  if FDeclIx >= 1 then
  begin
    var J: Integer:= FDeclIx - 1;
    while (J >= 0) and Lines[J].TrimLeft.StartsWith('///') do
    begin
      FBlock:= Lines[J] + #10 + FBlock;
      Dec(J);
    end;
    FBlock:= FBlock.TrimRight([#10]);
  end;
  TFX.Index(FWork, Db, FWork);
  FFoundAfter:= HasMissingDoc(Db, Cfg, FWork);
  var Before2: string:= TFile.ReadAllText(Target);
  TDLEngine.Run(['lint-all', '--db', Db, '--config', Cfg, '--fix', '--fix-line', IntToStr(DECL_LINE), '--fix-rule',
    MISSING_DOC, '--apply', '--no-compile-gate', '--no-backup'], FWork);
  FSecondSame:= Before2 = TFile.ReadAllText(Target);

  var WorkB: string:= TDLWorkDir.New('fixmissdocb');
  try
    var TargetB: string:= TDLWorkDir.CopyInto(Fixture, WorkB);
    var DbB: string:= TPath.Combine(WorkB, 'missfix.sqlite');
    var CfgB: string:= TPath.Combine(WorkB, 'missfix.config.json');
    TFile.WriteAllText(CfgB, '{ "enabled": ["missing-doc"], "disabled": ["unused-public-symbol"] }', TEncoding.ASCII);
    TFX.Index(WorkB, DbB, WorkB);
    var BeforeBatch: string:= TFile.ReadAllText(TargetB);
    FPristineClean:= not BeforeBatch.Contains('<!-- drag-lint:auto BEGIN -->');
    TDLEngine.Run(['lint-all', '--db', DbB, '--config', CfgB, '--fix', '--apply', '--no-compile-gate', '--no-backup'], WorkB);
    FBatchSame:= BeforeBatch = TFile.ReadAllText(TargetB);
  finally
    TDLWorkDir.Drop(WorkB);
  end;

  FRuleFixable:= False;
  var Root: TJSONValue:= TFix.JsonFrom(TDLEngine.Run(['rules', '--json'], FWork).StdOut, '{');
  try
    if Root is TJSONObject then
    begin
      var Rules: TJSONArray:= TJSONObject(Root).GetValue('rules') as TJSONArray;
      if Rules <> nil then
        for var N: TJSONValue in Rules do
          if (N is TJSONObject) and (TJSONObject(N).GetValue('id') <> nil) and
             (TJSONObject(N).GetValue('id').Value = MISSING_DOC) then
            FRuleFixable:= TJSONObject(N).GetValue('fixable') is TJSONTrue;
    end;
  finally
    Root.Free;
  end;
end;

procedure TDLFixMissingDocTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixMissingDocTest.A0FindingPresent;
begin
  Assert.IsTrue(FFoundBefore, 'missing-doc finding on line ' + IntToStr(DECL_LINE));
end;

procedure TDLFixMissingDocTest.A1InsertedComment;
begin
  Assert.IsTrue(TRegEx.IsMatch(FText, '(?m)^\s*///\s'), 'a /// comment');
end;

procedure TDLFixMissingDocTest.A6DeclStillExists;
begin
  Assert.IsTrue(FDeclIx >= 1, 'the Undocumented decl must still exist');
end;

procedure TDLFixMissingDocTest.A7CommentPrecedesDecl;
begin
  Assert.IsTrue(TRegEx.IsMatch(FBlock, '(?m)^\s*///\s'), 'a /// comment precedes the decl');
end;

procedure TDLFixMissingDocTest.A2ManagedBlock;
begin
  Assert.IsTrue(FBlock.Contains('<!-- drag-lint:auto BEGIN -->') and FBlock.Contains('<!-- drag-lint:auto END -->'),
    'managed drag-lint:auto block');
end;

procedure TDLFixMissingDocTest.A3NoSummaryButParam;
begin
  Assert.IsTrue(TRegEx.IsMatch(FBlock, '(?m)^\s*///\s'), 'positive control: the block exists');
  Assert.IsFalse(TRegEx.IsMatch(FBlock, '<summary>'), 'no <summary>');
  Assert.IsTrue(TRegEx.IsMatch(FBlock, '<param name='), 'structural <param>');
end;

procedure TDLFixMissingDocTest.A4Returns;
begin
  Assert.IsTrue(TRegEx.IsMatch(FBlock, '///\s*<returns>'), '<returns>');
end;

procedure TDLFixMissingDocTest.A5CalledFrom;
begin
  Assert.IsTrue(TRegEx.IsMatch(FBlock, 'Called from:.*missfix\.CallsIt'), 'Called-from fact');
end;

procedure TDLFixMissingDocTest.B1NoFindingAfterFix;
begin
  Assert.IsFalse(FFoundAfter, 'missing-doc finding still on line ' + IntToStr(DECL_LINE));
end;

procedure TDLFixMissingDocTest.B2SecondFixNoOp;
begin
  Assert.IsTrue(FSecondSame, 'the second single fix changed the file');
end;

procedure TDLFixMissingDocTest.FixtureHasNoMarker;
begin
  Assert.IsTrue(FPristineClean, 'the pristine fixture carries a drag-lint marker');
end;

procedure TDLFixMissingDocTest.C2BatchLeavesFileAlone;
begin
  Assert.IsTrue(FBatchSame, 'the blanket batch changed the file');
end;

procedure TDLFixMissingDocTest.D1RuleFixable;
begin
  Assert.IsTrue(FRuleFixable, 'missing-doc fixable=true');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixMissingDocTest);

end.
