unit DLT.T2e1.DocumentGluedBlockSkips;

/// <summary>`document --qname ... --apply` on a declaration whose /// block is glued onto the end of the
/// previous declaration's line: the documenter SKIPS it (names the line, writes nothing, exits 0) while the
/// neighbour with its own block is still documented.</summary>
/// <remarks>Twin of tests\autotest\run_document_glued_block_skips.ps1 (5 Checks -> 5 tests, same expectations).
/// Builds its own fixture in a TDLWorkDir scratch folder; no shared index. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_document_glued_block_skips.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eDocumentGluedBlockSkipsTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>T1: documenting the glued Beta exits 0, not the REFUSED defect exit.</summary>
    [Test] procedure GluedExitsZero;
    /// <summary>T2: the skip is reported, naming line 9.</summary>
    [Test] procedure SkipNamesLine;
    /// <summary>T3: nothing was written for the glued declaration.</summary>
    [Test] procedure NothingWritten;
    /// <summary>P1 control: the neighbour with its own block is still documented.</summary>
    [Test] procedure NeighbourDocumented;
    /// <summary>T4: the glued block and the code line survive.</summary>
    [Test] procedure GluedBlockSurvives;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLT2eDocumentGluedBlockSkipsTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('docglue');
  var U: string:= TPath.Combine(FWork, 'uGlue.pas');
  TT2e.Put(U, '''
    unit uGlue;

    interface

    type
      TStore = class
      public
        /// <summary>AlphaOwnDoc text.</summary>
        procedure Alpha;      /// <summary>BetaOwnDoc text,
        /// continued here.</summary>
        /// <param name="X">The x.</param>
        procedure Beta(X: Integer);
      end;

    implementation

    procedure TStore.Alpha;
    begin
    end;

    procedure TStore.Beta(X: Integer);
    begin
      Alpha;
    end;

    end.
    ''');
  var Db: string:= TPath.Combine(FWork, 'fx.sqlite');
  TT2e.Idx(FWork, Db);
  var Before: string:= TFile.ReadAllText(U);
  var Rb: TDLRunResult:= TT2e.Eng(['document', '--qname', 'uGlue.TStore.Beta', '--db', Db, '--apply', '--no-backup'], FWork);
  var R1: string:= Rb.Both;
  var Code: Integer:= Rb.ExitCode;
  FO.Rec('T1', Code = 0, 'exit ' + IntToStr(Code) + ' : ' + R1);
  FO.Rec('T2', TRegEx.IsMatch(R1, 'skipped uGlue\.TStore\.Beta.*line 9', [roSingleLine]), R1);
  FO.Rec('T3', TFile.ReadAllText(U) = Before, 'file changed');
  var R2: TDLRunResult:= TT2e.Eng(['document', '--qname', 'uGlue.TStore.Alpha', '--db', Db, '--apply', '--no-backup'], FWork);
  var After: string:= TFile.ReadAllText(U);
  FO.Rec('P1', (R2.ExitCode = 0) and (After <> Before) and TRegEx.IsMatch(After, 'procedure Alpha;\s+/// <summary>BetaOwnDoc'), R2.Both);
  FO.Rec('T4', After.Contains('BetaOwnDoc') and After.Contains('procedure Alpha;') and After.Contains('procedure Beta(X: Integer);'), '');
end;

procedure TDLT2eDocumentGluedBlockSkipsTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eDocumentGluedBlockSkipsTest.GluedExitsZero;
begin
  FO.Expect('T1');
end;

procedure TDLT2eDocumentGluedBlockSkipsTest.SkipNamesLine;
begin
  FO.Expect('T2');
end;

procedure TDLT2eDocumentGluedBlockSkipsTest.NothingWritten;
begin
  FO.Expect('T3');
end;

procedure TDLT2eDocumentGluedBlockSkipsTest.NeighbourDocumented;
begin
  FO.Expect('P1');
end;

procedure TDLT2eDocumentGluedBlockSkipsTest.GluedBlockSurvives;
begin
  FO.Expect('T4');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eDocumentGluedBlockSkipsTest);

end.
