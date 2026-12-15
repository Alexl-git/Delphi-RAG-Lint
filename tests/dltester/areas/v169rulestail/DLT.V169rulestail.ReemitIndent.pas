unit DLT.V169rulestail.ReemitIndent;

/// <summary>P1026-E16 (RESUME-ENGINE-2026-10-11 row A10): converting a nested .dfm component keeps the indentation of a
/// multi-line value. The block was re-emitted in column 1 and shifted back by its own indent, but the continuation
/// lines of a value still carried that indent, so each conversion moved them right again (6 to 8 spaces).</summary>
/// <remarks>Fixture: the t2c3 ancestor_order library and book with a .dfm of its own -- the same component at depth 1
/// and inside a container at depth 2. Category v169rulestail.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>convert-apply --apply on a .dfm with multi-line values.</summary>
  [TestFixture]
  [Category('v169rulestail')]
  TDLTV169RulestailReemitIndentTest = class
  strict private
    FWork: string;
    FDfm : string;
  public
    /// <summary>Indexes the fixture and converts it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: both components were converted.</summary>
    [Test] procedure BothConverted;
    /// <summary>Only the two class names changed: every line keeps its indentation.</summary>
    [Test] procedure OnlyTheClassNamesChanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c3.Common,
  DLT.WorkDir;

const
  SET_NAME = 'ancestor_order';
  BEFORE_DFM =
    'object CvBase: TCvBase'#13#10 +
    '  object Q: TOldQuery'#13#10 +
    '    Sql = ''select 1 '' +'#13#10 +
    '      ''from A'''#13#10 +
    '  end'#13#10 +
    '  object Box: TComponent'#13#10 +
    '    object Q2: TOldQuery'#13#10 +
    '      Sql = ''select 2 '' +'#13#10 +
    '        ''from B'''#13#10 +
    '    end'#13#10 +
    '  end'#13#10 +
    'end'#13#10;

procedure TDLTV169RulestailReemitIndentTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v169rt-indent');
  var Src: string:= TPath.Combine(FWork, 'src');
  var Db: string:= TPath.Combine(FWork, 'indent.sqlite');
  TDirectory.CreateDirectory(Src);
  TCA.Put(Src, SET_NAME, ['CvLib.pas', 'CvBase.pas', 'book.rules']);
  var UnitFile: string:= TPath.Combine(Src, 'CvBase.pas');
  TCA.Write(UnitFile, TCA.Text(UnitFile).Replace('F: TOldField;', 'Q2: TOldQuery;'));
  TCA.Write(TPath.Combine(Src, 'CvBase.dfm'), BEFORE_DFM);
  TCA.Index(Src, Db, FWork);
  TCA.Run(TCA.Conv(Src, ['CvBase.pas'], ['--rules', TPath.Combine(Src, 'book.rules'), '--db', Db, '--apply', '--no-backup']), FWork);
  FDfm:= TCA.Text(TPath.Combine(Src, 'CvBase.dfm'));
end;

procedure TDLTV169RulestailReemitIndentTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV169RulestailReemitIndentTest.BothConverted;
begin
  Assert.IsTrue(FDfm.Contains('object Q: TNewQuery') and FDfm.Contains('object Q2: TNewQuery'), FDfm);
end;

procedure TDLTV169RulestailReemitIndentTest.OnlyTheClassNamesChanged;
begin
  Assert.AreEqual(BEFORE_DFM.Replace('TOldQuery', 'TNewQuery').TrimRight, FDfm.TrimRight);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169RulestailReemitIndentTest);

end.