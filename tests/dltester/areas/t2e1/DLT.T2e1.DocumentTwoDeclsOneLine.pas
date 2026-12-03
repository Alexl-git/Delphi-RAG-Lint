unit DLT.T2e1.DocumentTwoDeclsOneLine;

/// <summary>Two documentable declarations on ONE line (`TC = class class function Go...; end;`): `document --apply` skips them with a note naming the line, never stacks two blocks, never refuses a stacked leftover, and `lint-all --fix --apply` keeps a block it cannot attribute.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (7 Checks -> 7 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_document_two_decls_one_line.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eDocumentTwoDeclsOneLineTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1 control: the same declarations on two lines ARE documented.</summary>
    [Test] procedure SplitDeclarationsDocumented;
    /// <summary>T1a: an undocumented one-line pair is left unchanged.</summary>
    [Test] procedure OneLinePairUnchanged;
    /// <summary>T1b: the skip is reported, naming the line.</summary>
    [Test] procedure SkipNamesLine;
    /// <summary>T2a: no 'overlapping' refusal and exit 0 on the stacked leftover.</summary>
    [Test] procedure StackedNotRefused;
    /// <summary>T2b: document leaves the stacked block alone.</summary>
    [Test] procedure StackedLeftAlone;
    /// <summary>T4: lint-all reports no doc-drift / doc-engine-refresh on the shared-line block.</summary>
    [Test] procedure NoDocDriftOnSharedLine;
    /// <summary>T3: lint-all --fix --apply keeps the block it cannot attribute.</summary>
    [Test] procedure FixKeepsUnattributable;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  TAIL = '''

    implementation

    class function TC.Go(const A: Integer): Integer;
    begin
      if A > 0 then Result:= 1 else Result:= 0;
    end;

    end.
    ''';

function Fixture(const pWork, pName, pText: string; out pDb: string): string;
begin
  var D: string:= TPath.Combine(pWork, pName);
  Result:= TPath.Combine(D, 'uTwo.pas');
  TT2e.Put(Result, pText);
  pDb:= TPath.Combine(D, 'fx.sqlite');
  TT2e.Idx(D, pDb);
end;

function DocUnit(const pUnit, pDb: string): TDLRunResult;
begin
  Result:= TT2e.Eng(['document', '--unit', pUnit, '--db', pDb, '--apply', '--no-backup'], ExtractFilePath(pUnit));
end;

procedure TDLT2eDocumentTwoDeclsOneLineTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('doc2dl');
  var Head: string:= 'unit uTwo;' + sLineBreak + sLineBreak + 'interface' + sLineBreak + sLineBreak + 'type' + sLineBreak;
  var OneLine: string:= Head + '  TC = class class function Go(const A: Integer): Integer; end;' + sLineBreak + '  TD = class(TC) end;' + sLineBreak + TAIL;
  var TwoLine: string:= Head + '  TC = class' + sLineBreak + '    class function Go(const A: Integer): Integer;' + sLineBreak + '  end;' + sLineBreak + '  TD = class(TC) end;' + sLineBreak + TAIL;
  var Stacked: string:= Head +
    '  /// <remarks>' + sLineBreak + '  /// <!-- drag-lint:auto BEGIN -->' + sLineBreak + '  /// <para>Used by: declaration (uTwo.pas)</para>' + sLineBreak +
    '  /// <para>Used in units: uTwo</para>' + sLineBreak + '  /// <!-- drag-lint:auto END -->' + sLineBreak + '  /// </remarks>' + sLineBreak +
    '  /// <param name="A"><!-- drag-lint:auto type -->const Integer</param>' + sLineBreak +
    '  /// <returns><!-- drag-lint:auto -->Integer -- Observed: 1.</returns>' + sLineBreak +
    '  TC = class class function Go(const A: Integer): Integer; end;' + sLineBreak + '  TD = class(TC) end;' + sLineBreak + TAIL;
  var Db: string;
  var P: string:= Fixture(FWork, 'twoline', TwoLine, Db);
  var Before: string:= TFile.ReadAllText(P);
  var R: TDLRunResult:= DocUnit(P, Db);
  FO.Rec('SplitDeclarationsDocumented', (TFile.ReadAllText(P) <> Before) and (R.ExitCode = 0), 'document wrote nothing on the split fixture, exit ' + IntToStr(R.ExitCode) + ' ' + R.Both);
  var A: string:= Fixture(FWork, 'oneline', OneLine, Db);
  Before:= TFile.ReadAllText(A);
  R:= DocUnit(A, Db);
  FO.Rec('OneLinePairUnchanged', TFile.ReadAllText(A) = Before, 'document stacked two blocks above the shared line');
  FO.Rec('SkipNamesLine', R.Both.Contains('one line') and R.Both.Contains('uTwo.pas:6'), 'no skip note: ' + R.Both);
  var B: string:= Fixture(FWork, 'stacked', Stacked, Db);
  Before:= TFile.ReadAllText(B);
  R:= DocUnit(B, Db);
  FO.Rec('StackedNotRefused', (not R.Both.Contains('overlapping')) and (R.ExitCode = 0), 'exit ' + IntToStr(R.ExitCode) + ': ' + R.Both);
  FO.Rec('StackedLeftAlone', TFile.ReadAllText(B) = Before, 'the block was rewritten');
  var Drift: Integer:= 0;
  var F: TDLFindings:= TDLJson.Findings(TT2e.Eng(['lint-all', '--db', Db, '--json'], FWork).StdOut);
  Drift:= F.CountOf('doc-drift') + F.CountOf('doc-engine-refresh');
  FO.Rec('NoDocDriftOnSharedLine', Drift = 0, 'doc-drift fired ' + IntToStr(Drift) + 'x');
  TT2e.Eng(['lint-all', '--db', Db, '--fix', '--apply'], FWork);
  FO.Rec('FixKeepsUnattributable', TFile.ReadAllText(B).Contains('Used in units: uTwo'), 'doc-drift --fix deleted the remarks');
end;

procedure TDLT2eDocumentTwoDeclsOneLineTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eDocumentTwoDeclsOneLineTest.SplitDeclarationsDocumented;
begin
  FO.Expect('SplitDeclarationsDocumented');
end;

procedure TDLT2eDocumentTwoDeclsOneLineTest.OneLinePairUnchanged;
begin
  FO.Expect('OneLinePairUnchanged');
end;

procedure TDLT2eDocumentTwoDeclsOneLineTest.SkipNamesLine;
begin
  FO.Expect('SkipNamesLine');
end;

procedure TDLT2eDocumentTwoDeclsOneLineTest.StackedNotRefused;
begin
  FO.Expect('StackedNotRefused');
end;

procedure TDLT2eDocumentTwoDeclsOneLineTest.StackedLeftAlone;
begin
  FO.Expect('StackedLeftAlone');
end;

procedure TDLT2eDocumentTwoDeclsOneLineTest.NoDocDriftOnSharedLine;
begin
  FO.Expect('NoDocDriftOnSharedLine');
end;

procedure TDLT2eDocumentTwoDeclsOneLineTest.FixKeepsUnattributable;
begin
  FO.Expect('FixKeepsUnattributable');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eDocumentTwoDeclsOneLineTest);

end.
