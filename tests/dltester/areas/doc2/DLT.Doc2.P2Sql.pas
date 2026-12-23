unit DLT.Doc2.P2Sql;

/// <summary>Auto-Document phase 2: the "SQL: reads ...; writes ..." fact mined from SQL string literals, and the prose / dynamic cases that must never produce one.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p2_sql.ps1 (30 checks -> 30 tests). Category doc2.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p2_sql.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@1578 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('doc2')]
  TDLD2P2SqlTest = class
  strict private
    FWork: string;
    FTarget: string;
    FDb: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FLines: TArray<string>;
    FBlocks: TDictionary<string, string>;
    FMd5Before: string;
    FMd5After: string;
    FScratch: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>document --apply #1 exits 0.</summary>
    [Test] procedure Apply1ExitsZero;
    /// <summary>SyncOne has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure SyncOneHasBlock;
    /// <summary>SyncOne SQL reads is exactly OPTRLIST.</summary>
    [Test] procedure SyncOneSqlreads;
    /// <summary>SyncOne SQL writes is exactly PDF_SCAN.</summary>
    [Test] procedure SyncOneSqlwrites;
    /// <summary>RunJoinConcat has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure RunJoinConcatHasBlock;
    /// <summary>RunJoinConcat SQL reads is exactly OPTRLIST, SCANQUEUE.</summary>
    [Test] procedure RunJoinConcatSqlreads;
    /// <summary>RunJoinConcat SQL has NO writes side.</summary>
    [Test] procedure RunJoinConcatNoSqlwrites;
    /// <summary>MultiFromList has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure MultiFromListHasBlock;
    /// <summary>MultiFromList SQL reads is exactly CLIENT, VENDOR.</summary>
    [Test] procedure MultiFromListSqlreads;
    /// <summary>MultiFromList SQL has NO writes side.</summary>
    [Test] procedure MultiFromListNoSqlwrites;
    /// <summary>InsertAndDelete has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure InsertAndDeleteHasBlock;
    /// <summary>InsertAndDelete SQL writes is exactly SCAN_LOG, TEMP_ROWS.</summary>
    [Test] procedure InsertAndDeleteSqlwrites;
    /// <summary>InsertAndDelete SQL has NO reads side.</summary>
    [Test] procedure InsertAndDeleteNoSqlreads;
    /// <summary>SelectWithExtractFunction has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure SelectWithExtractFunctionHasBlock;
    /// <summary>SelectWithExtractFunction SQL reads is exactly ORDERS.</summary>
    [Test] procedure SelectWithExtractFunctionSqlreads;
    /// <summary>SelectWithExtractFunction SQL has NO writes side.</summary>
    [Test] procedure SelectWithExtractFunctionNoSqlwrites;
    /// <summary>DynamicQuery has a managed block (AUTO_BEGIN) (via the unrelated Reads fact).</summary>
    [Test] procedure DynamicQueryHasBlock;
    /// <summary>DynamicQuery has NO SQL line (dynamic concat with a non-literal operand is dropped, never guessed).</summary>
    [Test] procedure DynamicQueryNoSqlLine;
    /// <summary>NoSql has NO managed block at all (no fact fires).</summary>
    [Test] procedure NoSqlNoBlock;
    /// <summary>NoSql has NO SQL line.</summary>
    [Test] procedure NoSqlNoSqlLine;
    /// <summary>EnglishSentenceNotSql has NO managed block at all (prose rejected before extraction).</summary>
    [Test] procedure EnglishSentenceNotSqlNoBlock;
    /// <summary>EnglishSentenceNotSql has NO SQL line.</summary>
    [Test] procedure EnglishSentenceNotSqlNoSqlLine;
    /// <summary>UpdateProseNotSql has NO managed block at all (no SET/INTO: the companion-keyword gate rejects).</summary>
    [Test] procedure UpdateProseNotSqlNoBlock;
    /// <summary>UpdateProseNotSql has NO SQL line.</summary>
    [Test] procedure UpdateProseNotSqlNoSqlLine;
    /// <summary>SelectProseNotSql has NO managed block at all (the table token is the stopword THE).</summary>
    [Test] procedure SelectProseNotSqlNoBlock;
    /// <summary>SelectProseNotSql has NO SQL line.</summary>
    [Test] procedure SelectProseNotSqlNoSqlLine;
    /// <summary>DeleteProseNotSql has NO managed block at all (no FROM: the companion-keyword gate rejects).</summary>
    [Test] procedure DeleteProseNotSqlNoBlock;
    /// <summary>DeleteProseNotSql has NO SQL line.</summary>
    [Test] procedure DeleteProseNotSqlNoSqlLine;
    /// <summary>File is byte-identical after a reindex and a second apply.</summary>
    [Test] procedure Idempotent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Doc2.Util,  // dl:unit DLT.Doc2.Util accepted
  DLT.WorkDir;

function Pick(const pDict: TDictionary<string, string>; const pKey: string): string;
begin
  if not pDict.TryGetValue(pKey, Result) then
    Result:= '';
end;

function SqlSide(const pBlock, pSide: string): string;
begin
  Result:= '<absent>';
  var Line: string;
  if not TD2.LabelLine(pBlock, 'SQL', Line) then Exit;
  for var Part: string in TRegEx.Split(Line, ';\s*') do
  begin
    var M: TMatch:= TRegEx.Match(Part, '^' + pSide + '\s+(.*)$');
    if M.Success then Exit(M.Groups[1].Value);
  end;
end;

procedure TDLD2P2SqlTest.SetupFixture;  // dl:ok duplicate-code@1afb -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  var Src: string;
  FWork:= TFX.Stage('d2p2sql', ['tests\autodoc\fixtures\docp2\sql.pas'], Src);
  FTarget:= TPath.Combine(Src, 'sql.pas');
  FDb:= TPath.Combine(FWork, 'docp2sql.sqlite');
  FIdxRc:= TFX.Index(Src, FDb, FWork).ExitCode;
  FApplyRc:= TD2.Apply(FTarget, FDb, FWork).ExitCode;
  FLines:= TFile.ReadAllLines(FTarget);
  FBlocks:= TDictionary<string, string>.Create;
  for var N: string in ['SyncOne', 'RunJoinConcat', 'MultiFromList', 'InsertAndDelete', 'SelectWithExtractFunction', 'DynamicQuery', 'NoSql', 'EnglishSentenceNotSql', 'UpdateProseNotSql', 'SelectProseNotSql', 'DeleteProseNotSql'] do
    FBlocks.Add(N, TD2.BlockAbove(FLines, '^\s*procedure ' + N + ';\s*$'));
  FMd5Before:= TD2.Md5(FTarget);
  TFX.Index(Src, FDb, FWork);
  TD2.Apply(FTarget, FDb, FWork);
  FMd5After:= TD2.Md5(FTarget);
end;

procedure TDLD2P2SqlTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FBlocks.Free;
end;

procedure TDLD2P2SqlTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLD2P2SqlTest.Apply1ExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLD2P2SqlTest.SyncOneHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'SyncOne').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'SyncOne')));
end;

procedure TDLD2P2SqlTest.SyncOneSqlreads;
begin
  Assert.IsTrue(TD2.SameNames(SqlSide(Pick(FBlocks, 'SyncOne'), 'reads'), 'OPTRLIST'), TD2.Flat(Pick(FBlocks, 'SyncOne')));
end;

procedure TDLD2P2SqlTest.SyncOneSqlwrites;
begin
  Assert.IsTrue(TD2.SameNames(SqlSide(Pick(FBlocks, 'SyncOne'), 'writes'), 'PDF_SCAN'), TD2.Flat(Pick(FBlocks, 'SyncOne')));
end;

procedure TDLD2P2SqlTest.RunJoinConcatHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'RunJoinConcat').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'RunJoinConcat')));
end;

procedure TDLD2P2SqlTest.RunJoinConcatSqlreads;
begin
  Assert.IsTrue(TD2.SameNames(SqlSide(Pick(FBlocks, 'RunJoinConcat'), 'reads'), 'OPTRLIST|SCANQUEUE'), TD2.Flat(Pick(FBlocks, 'RunJoinConcat')));
end;

procedure TDLD2P2SqlTest.RunJoinConcatNoSqlwrites;
begin
  Assert.AreEqual('<absent>', SqlSide(Pick(FBlocks, 'RunJoinConcat'), 'writes'), TD2.Flat(Pick(FBlocks, 'RunJoinConcat')));
end;

procedure TDLD2P2SqlTest.MultiFromListHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'MultiFromList').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'MultiFromList')));
end;

procedure TDLD2P2SqlTest.MultiFromListSqlreads;
begin
  Assert.IsTrue(TD2.SameNames(SqlSide(Pick(FBlocks, 'MultiFromList'), 'reads'), 'CLIENT|VENDOR'), TD2.Flat(Pick(FBlocks, 'MultiFromList')));
end;

procedure TDLD2P2SqlTest.MultiFromListNoSqlwrites;
begin
  Assert.AreEqual('<absent>', SqlSide(Pick(FBlocks, 'MultiFromList'), 'writes'), TD2.Flat(Pick(FBlocks, 'MultiFromList')));
end;

procedure TDLD2P2SqlTest.InsertAndDeleteHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'InsertAndDelete').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'InsertAndDelete')));
end;

procedure TDLD2P2SqlTest.InsertAndDeleteSqlwrites;
begin
  Assert.IsTrue(TD2.SameNames(SqlSide(Pick(FBlocks, 'InsertAndDelete'), 'writes'), 'SCAN_LOG|TEMP_ROWS'), TD2.Flat(Pick(FBlocks, 'InsertAndDelete')));
end;

procedure TDLD2P2SqlTest.InsertAndDeleteNoSqlreads;
begin
  Assert.AreEqual('<absent>', SqlSide(Pick(FBlocks, 'InsertAndDelete'), 'reads'), TD2.Flat(Pick(FBlocks, 'InsertAndDelete')));
end;

procedure TDLD2P2SqlTest.SelectWithExtractFunctionHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'SelectWithExtractFunction').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'SelectWithExtractFunction')));
end;

procedure TDLD2P2SqlTest.SelectWithExtractFunctionSqlreads;
begin
  Assert.IsTrue(TD2.SameNames(SqlSide(Pick(FBlocks, 'SelectWithExtractFunction'), 'reads'), 'ORDERS'), TD2.Flat(Pick(FBlocks, 'SelectWithExtractFunction')));
end;

procedure TDLD2P2SqlTest.SelectWithExtractFunctionNoSqlwrites;
begin
  Assert.AreEqual('<absent>', SqlSide(Pick(FBlocks, 'SelectWithExtractFunction'), 'writes'), TD2.Flat(Pick(FBlocks, 'SelectWithExtractFunction')));
end;

procedure TDLD2P2SqlTest.DynamicQueryHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'DynamicQuery').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'DynamicQuery')));
end;

procedure TDLD2P2SqlTest.DynamicQueryNoSqlLine;
begin
  Assert.IsTrue(TD2.LabelLine(Pick(FBlocks, 'SyncOne'), 'SQL', FScratch), 'control: a SQL line is produced for SyncOne, so the absence below is not a dead SQL harvest');
  Assert.IsFalse(TD2.LabelLine(Pick(FBlocks, 'DynamicQuery'), 'SQL', FScratch), FScratch);
end;

procedure TDLD2P2SqlTest.NoSqlNoBlock;
begin
  Assert.AreEqual('', Pick(FBlocks, 'NoSql'), TD2.Flat(Pick(FBlocks, 'NoSql')));
end;

procedure TDLD2P2SqlTest.NoSqlNoSqlLine;
begin
  Assert.IsTrue(TD2.LabelLine(Pick(FBlocks, 'SyncOne'), 'SQL', FScratch), 'control: a SQL line is produced for SyncOne, so the absence below is not a dead SQL harvest');
  Assert.IsFalse(TD2.LabelLine(Pick(FBlocks, 'NoSql'), 'SQL', FScratch), FScratch);
end;

procedure TDLD2P2SqlTest.EnglishSentenceNotSqlNoBlock;
begin
  Assert.AreEqual('', Pick(FBlocks, 'EnglishSentenceNotSql'), TD2.Flat(Pick(FBlocks, 'EnglishSentenceNotSql')));
end;

procedure TDLD2P2SqlTest.EnglishSentenceNotSqlNoSqlLine;
begin
  Assert.IsTrue(TD2.LabelLine(Pick(FBlocks, 'SyncOne'), 'SQL', FScratch), 'control: a SQL line is produced for SyncOne, so the absence below is not a dead SQL harvest');
  Assert.IsFalse(TD2.LabelLine(Pick(FBlocks, 'EnglishSentenceNotSql'), 'SQL', FScratch), FScratch);
end;

procedure TDLD2P2SqlTest.UpdateProseNotSqlNoBlock;
begin
  Assert.AreEqual('', Pick(FBlocks, 'UpdateProseNotSql'), TD2.Flat(Pick(FBlocks, 'UpdateProseNotSql')));
end;

procedure TDLD2P2SqlTest.UpdateProseNotSqlNoSqlLine;
begin
  Assert.IsTrue(TD2.LabelLine(Pick(FBlocks, 'SyncOne'), 'SQL', FScratch), 'control: a SQL line is produced for SyncOne, so the absence below is not a dead SQL harvest');
  Assert.IsFalse(TD2.LabelLine(Pick(FBlocks, 'UpdateProseNotSql'), 'SQL', FScratch), FScratch);
end;

procedure TDLD2P2SqlTest.SelectProseNotSqlNoBlock;
begin
  Assert.AreEqual('', Pick(FBlocks, 'SelectProseNotSql'), TD2.Flat(Pick(FBlocks, 'SelectProseNotSql')));
end;

procedure TDLD2P2SqlTest.SelectProseNotSqlNoSqlLine;
begin
  Assert.IsTrue(TD2.LabelLine(Pick(FBlocks, 'SyncOne'), 'SQL', FScratch), 'control: a SQL line is produced for SyncOne, so the absence below is not a dead SQL harvest');
  Assert.IsFalse(TD2.LabelLine(Pick(FBlocks, 'SelectProseNotSql'), 'SQL', FScratch), FScratch);
end;

procedure TDLD2P2SqlTest.DeleteProseNotSqlNoBlock;
begin
  Assert.AreEqual('', Pick(FBlocks, 'DeleteProseNotSql'), TD2.Flat(Pick(FBlocks, 'DeleteProseNotSql')));
end;

procedure TDLD2P2SqlTest.DeleteProseNotSqlNoSqlLine;
begin
  Assert.IsTrue(TD2.LabelLine(Pick(FBlocks, 'SyncOne'), 'SQL', FScratch), 'control: a SQL line is produced for SyncOne, so the absence below is not a dead SQL harvest');
  Assert.IsFalse(TD2.LabelLine(Pick(FBlocks, 'DeleteProseNotSql'), 'SQL', FScratch), FScratch);
end;

procedure TDLD2P2SqlTest.Idempotent;
begin
  Assert.AreEqual(FMd5Before, FMd5After, 'md5 changed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2P2SqlTest);

end.
