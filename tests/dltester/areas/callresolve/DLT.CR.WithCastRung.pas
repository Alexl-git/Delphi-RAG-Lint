unit DLT.CR.WithCastRung;

/// <summary>A type-cast call `TBox(O)` inside a `with` is recorded as a cast type use unless
/// the with target is untypable (TBox may then be a member of it).</summary>
/// <remarks>Twin of tests\callresolve\run_with_cast_rung.ps1 (4 checks -> 4 tests, same
/// expectations and fixture; index built with `index --project App.dpr`). Category
/// callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_with_cast_rung.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrWithCastRungTest = class
  strict private
    FWork: string;
    FDb: string;
    function CastAt(const pMarker: string): TDLSqlResult;
  public
    /// <summary>Writes the fixture and indexes it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure IndexWasBuilt;
    /// <summary>W1: with U (untypable) do TBox(1): no cast row.</summary>
    [Test] procedure W1UntypableWithNoCastRow;
    /// <summary>C1: TBox(O).V outside any with: ref_types via cast uW.TBox (positive control).</summary>
    [Test] procedure C1CastOutsideWith;
    /// <summary>C2: with H (typed, no member TBox) do TBox(O).V: still via cast uW.TBox.</summary>
    [Test] procedure C2CastInsideTypedWith;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G3Util,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLCrWithCastRungTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('withcast');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uW.pas'), '''
      unit uW;

      interface

      type
        TBox = class
        public
          V: Integer;
        end;

        THost = class
        public
          N: Integer;
        end;

      procedure Run(H: THost; U: TNotIndexed; O: TObject);

      implementation

      procedure Run(H: THost; U: TNotIndexed; O: TObject);
      var
        X: Integer;
      begin
        with U do
          X := TBox(1); // W1
        X := TBox(O).V; // C1
        with H do
          X := TBox(O).V; // C2
        if X > 0 then
          Exit;
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'App.dpr'), '''
      program App;

      uses
        uW in 'uW.pas';

      begin
      end.
      ''');
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(FWork, 'App.dpr'), '--db', FDb], FWork);
end;

procedure TDLCrWithCastRungTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrWithCastRungTest.CastAt(const pMarker: string): TDLSqlResult;
begin
  Result:= TCR.Sql(FDb, FWork,
    'SELECT r.id AS id, coalesce(r.symbol_id, '''') AS sid, coalesce(t.via, '''') AS via, coalesce(t.type_qname, '''') AS tq ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN ref_types t ON t.ref_id = r.id ' +
    'WHERE r.kind = ''call'' AND r.name_text = ''TBox'' AND r.start_line = ' + IntToStr(TG3.LineOfMarker(TPath.Combine(FWork, 'uW.pas'), pMarker)) +
    ' AND f.path LIKE ''%\uW.pas''');
end;

procedure TDLCrWithCastRungTest.IndexWasBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), FDb);
end;

procedure TDLCrWithCastRungTest.W1UntypableWithNoCastRow;
begin
  var R: TDLSqlResult:= CastAt('W1');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('', R.Cell(0, 'via'), 'via (tq=' + R.Cell(0, 'tq') + ')');
end;

procedure TDLCrWithCastRungTest.C1CastOutsideWith;
begin
  var R: TDLSqlResult:= CastAt('C1');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('cast', R.Cell(0, 'via'), 'via');
  Assert.AreEqual('uW.TBox', R.Cell(0, 'tq'), 'type_qname');
end;

procedure TDLCrWithCastRungTest.C2CastInsideTypedWith;
begin
  var R: TDLSqlResult:= CastAt('C2');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('cast', R.Cell(0, 'via'), 'via');
  Assert.AreEqual('uW.TBox', R.Cell(0, 'tq'), 'type_qname');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrWithCastRungTest);

end.
