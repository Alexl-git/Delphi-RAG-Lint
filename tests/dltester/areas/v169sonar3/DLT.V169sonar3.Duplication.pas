unit DLT.V169sonar3.Duplication;

/// <summary>1.69 SONAR-3 SQ-7: `metrics --duplication` adds the duplicated-lines percentage, blocks and files
/// to the metrics output (JSON member "duplication", one text line).</summary>
/// <remarks>Fixture tests\fixtures\v169\sonar3\Dup169: uDupA.RunA and uDupB.RunB are one routine with renamed
/// identifiers, uUnique has no clone. The count rides the duplicate-code engine, so D4 pins blocks to the
/// number of duplicate-code findings of lint-all. D3 is the positive control's negative twin (unique unit only
/// -> 0), D1 the positive control. Every engine call is a spawned engine (DLT.T3s1.Common). Category v169sonar3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The duplication figures of metrics.</summary>
  [TestFixture]
  [Category('v169sonar3')]
  TDLV169sonar3DuplicationTest = class
  strict private
    FFx: TC4Fx;
    FDupJson: string;
    FPlainJson: string;
    FUniqJson: string;
    FText: string;
    FBlockFindings: Integer;
  public
    /// <summary>Indexes the clone fixture and the unique-only copy; runs every engine call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>D1 (positive control): the clone fixture reports blocks, lines, two files and a percentage.</summary>
    [Test] procedure D1_CloneFixtureMeasured;
    /// <summary>D2: without --duplication the JSON has no "duplication" member (opt-in, no parse cost).</summary>
    [Test] procedure D2_OptIn;
    /// <summary>D3: the unique-only copy reports 0 blocks, 0 lines, 0 percent.</summary>
    [Test] procedure D3_UniqueIsZero;
    /// <summary>D4: duplicated_blocks equals the duplicate-code findings of lint-all on the same DB.</summary>
    [Test] procedure D4_BlocksMatchFindings;
    /// <summary>D5: the text output carries one "duplication:" line with the percentage.</summary>
    [Test] procedure D5_TextLine;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

const
  MIN_DUP_LINES = 40;
  MIN_PERCENT   = 10;
  MAX_PERCENT   = 100;
  HEAD_CHARS    = 300;

function Head(const pText: string): string;
begin
  Result:= Copy(pText, 1, HEAD_CHARS);
end;

function DupOf(const pJson: string): TJSONObject;
begin
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Result:= nil;
    if Root is TJSONObject then
    begin
      var D: TJSONValue:= (Root as TJSONObject).GetValue('duplication');
      if D is TJSONObject then
        Result:= D.Clone as TJSONObject;
    end;
  finally
    Root.Free;
  end;
end;

procedure TDLV169sonar3DuplicationTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169sonar3dup');
  TT4s.CopyTop(FFx, 'tests\fixtures\v169\sonar3\Dup169', 'dup');
  TT4s.CopyTop(FFx, 'tests\fixtures\v169\sonar3\Dup169', 'uniq');
  TFile.Delete(FFx.P('uniq\uDupA.pas'));
  TFile.Delete(FFx.P('uniq\uDupB.pas'));
  TT3.Go(FFx, ['index', FFx.P('dup'), '--db', FFx.P('dup.sqlite')]);
  TT3.Go(FFx, ['index', FFx.P('uniq'), '--db', FFx.P('uniq.sqlite')]);
  FDupJson:= TT3.Go(FFx, ['metrics', '--db', FFx.P('dup.sqlite'), '--duplication', '--json']).StdOut;
  FPlainJson:= TT3.Go(FFx, ['metrics', '--db', FFx.P('dup.sqlite'), '--json']).StdOut;
  FUniqJson:= TT3.Go(FFx, ['metrics', '--db', FFx.P('uniq.sqlite'), '--duplication', '--json']).StdOut;
  FText:= TT3.Go(FFx, ['metrics', '--db', FFx.P('dup.sqlite'), '--duplication']).StdOut;
  FBlockFindings:= 0;
  for var F: TTwinFind in TT3.Finds(FFx, ['lint-all', '--db', FFx.P('dup.sqlite'), '--quiet', '--enable', 'duplicate-code']) do
    if F.Rule = 'duplicate-code' then
      Inc(FBlockFindings);
end;

procedure TDLV169sonar3DuplicationTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV169sonar3DuplicationTest.D1_CloneFixtureMeasured;
begin
  var D: TJSONObject:= DupOf(FDupJson);
  Assert.IsNotNull(D, 'no duplication member in: ' + Head(FDupJson));
  try
    Assert.IsTrue(D.GetValue<Integer>('duplicated_blocks') >= 1, 'blocks');
    Assert.AreEqual(2, D.GetValue<Integer>('duplicated_files'), 'files');
    Assert.AreEqual(3, D.GetValue<Integer>('files_scanned'), 'scanned');
    Assert.IsTrue(D.GetValue<Integer>('duplicated_lines') >= MIN_DUP_LINES, 'lines ' + D.GetValue<string>('duplicated_lines'));
    Assert.IsTrue(D.GetValue<Integer>('duplicated_lines') <= D.GetValue<Integer>('lines'), 'lines <= total');
    var P: Double:= D.GetValue<Double>('duplicated_percent');
    Assert.IsTrue((P > MIN_PERCENT) and (P <= MAX_PERCENT), 'percent ' + FormatFloat('0.0', P, TFormatSettings.Invariant));
  finally
    D.Free;
  end;
end;

procedure TDLV169sonar3DuplicationTest.D2_OptIn;
begin
  var D: TJSONObject:= DupOf(FPlainJson);
  try
    Assert.IsNull(D, 'a plain metrics run must not carry the duplication member');
    Assert.IsTrue(FPlainJson.Contains('"schema":"metrics/1"'), 'plain run answered: ' + Head(FPlainJson));
  finally
    D.Free;
  end;
end;

procedure TDLV169sonar3DuplicationTest.D3_UniqueIsZero;
begin
  var D: TJSONObject:= DupOf(FUniqJson);
  Assert.IsNotNull(D, 'no duplication member in: ' + Head(FUniqJson));
  try
    Assert.AreEqual(0, D.GetValue<Integer>('duplicated_blocks'));
    Assert.AreEqual(0, D.GetValue<Integer>('duplicated_lines'));
    Assert.AreEqual(1, D.GetValue<Integer>('files_scanned'));
    Assert.AreEqual(Double(0), D.GetValue<Double>('duplicated_percent'));
  finally
    D.Free;
  end;
end;

procedure TDLV169sonar3DuplicationTest.D4_BlocksMatchFindings;
begin
  var D: TJSONObject:= DupOf(FDupJson);
  Assert.IsNotNull(D);
  try
    Assert.IsTrue(FBlockFindings >= 1, 'positive control: lint-all duplicate-code fires on the fixture');
    Assert.AreEqual(FBlockFindings, D.GetValue<Integer>('duplicated_blocks'));
  finally
    D.Free;
  end;
end;

procedure TDLV169sonar3DuplicationTest.D5_TextLine;
begin
  Assert.IsTrue(FText.Contains('duplication: '), 'text: ' + Head(FText));
  Assert.IsTrue(FText.Contains('% of '), 'percentage in the line');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169sonar3DuplicationTest);

end.