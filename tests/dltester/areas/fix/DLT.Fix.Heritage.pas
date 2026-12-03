unit DLT.Fix.Heritage;

/// <summary>The index keeps a type's heritage list verbatim: `query --name X --json` carries the "heritage" text.</summary>
/// <remarks>Twin of tests\heritage\run_heritage_test.ps1 (5 checks -> 5 tests, same expectations). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_heritage_test.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixHeritageTest = class
  strict private
    FWork: string;
    FDb: string;
    function Heritage(const pName: string): string;
  public
    /// <summary>Indexes tests\heritage once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>TFoo heritage = "TBar, IBaz".</summary>
    [Test] procedure FooHeritage;
    /// <summary>IFoo heritage = "IBar".</summary>
    [Test] procedure IFooHeritage;
    /// <summary>TLone heritage empty.</summary>
    [Test] procedure LoneHeritageEmpty;
    /// <summary>TQual heritage verbatim.</summary>
    [Test] procedure QualHeritageVerbatim;
    /// <summary>TGen heritage verbatim.</summary>
    [Test] procedure GenHeritageVerbatim;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.WorkDir,
  DLT.Fix.Common,
  DLT.FX;

const
  NO_JSON = '<no-json>';
  NO_ROW = '<no-row>';
  NO_FIELD = '<no-field>';

function TDLFixHeritageTest.Heritage(const pName: string): string;
begin
  Result:= NO_JSON;
  var Root: TJSONValue:= TFix.JsonFrom(TDLEngine.Run(['query', '--name', pName, '--db', FDb, '--json'], FWork).StdOut, '[');
  try
    if Root is not TJSONArray then
      Exit;
    Result:= NO_ROW;
    for var N: TJSONValue in TJSONArray(Root) do
      if (N is TJSONObject) and (TJSONObject(N).GetValue('name') <> nil) and
         (TJSONObject(N).GetValue('name').Value = pName) then
      begin
        var H: TJSONValue:= TJSONObject(N).GetValue('heritage');
        Exit(if H = nil then NO_FIELD else H.Value);
      end;
  finally
    Root.Free;
  end;
end;

procedure TDLFixHeritageTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('heritage');
  FDb:= TPath.Combine(FWork, 'heritage.sqlite');
  TFX.Index(TFX.Fixture('tests\heritage'), FDb, FWork);
end;

procedure TDLFixHeritageTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixHeritageTest.FooHeritage;
begin
  Assert.AreEqual('TBar, IBaz', Heritage('TFoo'), True, 'TFoo heritage');
end;

procedure TDLFixHeritageTest.IFooHeritage;
begin
  Assert.AreEqual('IBar', Heritage('IFoo'), True, 'IFoo heritage');
end;

procedure TDLFixHeritageTest.LoneHeritageEmpty;
begin
  var H: string:= Heritage('TLone');
  Assert.IsTrue((H = '') or (H = NO_FIELD), 'TLone heritage: ' + H);
end;

procedure TDLFixHeritageTest.QualHeritageVerbatim;
begin
  Assert.AreEqual('System.Classes.TComponent', Heritage('TQual'), True, 'TQual heritage');
end;

procedure TDLFixHeritageTest.GenHeritageVerbatim;
begin
  Assert.AreEqual('TBar, IList<IBaz>', Heritage('TGen'), True, 'TGen heritage');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixHeritageTest);

end.
