unit DLT.V280prec28b.StoredFlow;

/// <summary>PREC28-B (2.8): what the lint walk stopped tracking stays tracked in the index.</summary>
/// <remarks>A local that is `absolute` over a field is no variable of its own for the lint rules. The stored data flow keeps
/// the field as the origin, as in 2.7. Fixture tests\lint-project\prec28b_index. Category v280prec28b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>data_flows of the fixture.</summary>
  [TestFixture]
  [Category('v280prec28b')]
  TDLTV280Prec28BStoredFlowTest = class
  strict private
    function Rows(const pWhere: string): Integer;
  strict private
    FWork: string;
    FDb  : string;
  public
    /// <summary>Indexes the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>`FCount := P.Hi` with `P: TPair absolute FRaw`: one row, its origin is the field FRaw.</summary>
    [Test] procedure OverlayKeepsTheFieldAsOrigin;
    /// <summary>No row names the record field Hi as the origin.</summary>
    [Test] procedure OverlayHasNoRowWithoutOrigin;
    /// <summary>Control: a plain parameter is the origin of the field it is stored in.</summary>
    [Test] procedure ControlParameterIsOrigin;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

function TDLTV280Prec28BStoredFlowTest.Rows(const pWhere: string): Integer;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(
    ['sql', '--query', 'SELECT dst_line FROM data_flows WHERE ' + pWhere, '--db', FDb, '--json'], FWork).StdOut);
  try
    Assert.IsTrue(Doc is TJSONObject, 'sql --json parsed');
    Result:= (TJSONObject(Doc).GetValue('rows') as TJSONArray).Count;
  finally
    Doc.Free;
  end;
end;

procedure TDLTV280Prec28BStoredFlowTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v280prec28bflow');
  FDb  := TPath.Combine(FWork, 'f.sqlite');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\prec28b_index'), Src);
  TDLEngine.Run(['index', Src, '--db', FDb, '--library-db', 'none'], FWork);
end;

procedure TDLTV280Prec28BStoredFlowTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV280Prec28BStoredFlowTest.OverlayKeepsTheFieldAsOrigin;
begin
  Assert.AreEqual(1, Rows('dst_name = ''FCount'' AND src_kind = ''field'' AND src_name = ''FRaw'''));
end;

procedure TDLTV280Prec28BStoredFlowTest.OverlayHasNoRowWithoutOrigin;
begin
  Assert.AreEqual(0, Rows('src_name = ''Hi'''));
end;

procedure TDLTV280Prec28BStoredFlowTest.ControlParameterIsOrigin;
begin
  Assert.AreEqual(1, Rows('dst_name = ''FRaw'' AND src_kind = ''param'' AND src_name = ''AIn'''));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280Prec28BStoredFlowTest);

end.
