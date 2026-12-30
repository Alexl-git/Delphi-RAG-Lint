unit DLT.V314small.Callers;

/// <summary>2.14 SMALL314. character-of-empty-string and unsigned-loop-wraps-at-zero are silent for a parameter when every caller is
/// known and passes a value that is filled or that it tested.</summary>
/// <remarks>RED on the base: the routines Ok... were reported. Each has a Hit... beside it: one open caller, an empty literal, no caller, a
/// routine taken as a value, a virtual method, a parameter that changes. Category v314small.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>What the callers pass.</summary>
  [TestFixture]
  [Category('v314small')]
  TDLTV314smallCallersTest = class
  strict private
    FWork: string;
    function Lines(const pRule, pUnit: string; const pArguments: TArray<string>): string;
    function Marked(const pUnit, pMark: string): string;
  public
    /// <summary>Copies and indexes the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>With the index only the marked lines are reported.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pUnit">Unit of the fixture.</param>
    [Test]
    [TestCase('Text', 'character-of-empty-string,uTexts')]
    [TestCase('Loop', 'unsigned-loop-wraps-at-zero,uCounts')]
    procedure WithIndex(const pRule, pUnit: string);
    /// <summary>Without an index no caller is known, so every place is reported.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pUnit">Unit of the fixture.</param>
    /// <param name="pCode">The code of a place.</param>
    [Test]
    [TestCase('Text', 'character-of-empty-string,uTexts,Text[')]
    [TestCase('Loop', 'unsigned-loop-wraps-at-zero,uCounts,for I:=')]
    procedure WithoutIndex(const pRule, pUnit, pCode: string);
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v314small';
  FIXTURE = 'tests\dltester\areas\v314small\fixture\callers';

procedure TDLTV314smallCallersTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'c.sqlite'), '--library-db', 'none'], FWork);
end;

procedure TDLTV314smallCallersTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The reported lines in ascending order, each once. }
function TDLTV314smallCallersTest.Lines(const pRule, pUnit: string; const pArguments: TArray<string>): string;
begin
  Result:= '';
  var Found: string:= TDLEngine.Run(pArguments + ['--rule', pRule, '--enable', pRule, '--json', '--library-db', 'none'], FWork).StdOut;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Found);
  try
    Assert.IsTrue(Doc is TJSONArray, Found);
    for var I: Integer:= 1 to Length(TFile.ReadAllLines(TPath.Combine(FWork, 'src\' + pUnit + '.pas'))) do
      for var Item: TJSONValue in TJSONArray(Doc) do
        if (Item.GetValue<string>('rule', '') = pRule) and (Item.GetValue<Integer>('start_line', 0) = I) and
          SameText(TPath.GetFileNameWithoutExtension(Item.GetValue<string>('file_path', '')), pUnit) then
        begin
          Result:= Trim(Result + ' ' + I.ToString);
          Break;
        end;
  finally
    Doc.Free;
  end;
end;

function TDLTV314smallCallersTest.Marked(const pUnit, pMark: string): string;
begin
  Result:= '';
  var Text: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FWork, 'src\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].Contains(pMark) then Result:= Trim(Result + ' ' + (I + 1).ToString);
  Assert.AreNotEqual('', Result);
end;

procedure TDLTV314smallCallersTest.WithIndex(const pRule, pUnit: string);
begin
  Assert.AreEqual(Marked(pUnit, '// HIT'), Lines(pRule, pUnit, ['lint-all', '--quiet', '--db', TPath.Combine(FWork, 'c.sqlite')]));
end;

procedure TDLTV314smallCallersTest.WithoutIndex(const pRule, pUnit, pCode: string);
begin
  Assert.AreEqual(Marked(pUnit, pCode), Lines(pRule, pUnit, ['lint', TPath.Combine(FWork, 'src\' + pUnit + '.pas')]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314smallCallersTest);

end.
