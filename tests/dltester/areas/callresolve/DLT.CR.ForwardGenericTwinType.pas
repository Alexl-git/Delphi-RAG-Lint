unit DLT.CR.ForwardGenericTwinType;

/// <summary>A type use binds the FULL declaration, never the forward declaration or the
/// non-generic twin of a generic; a name with two FULL declarations stays unbound.</summary>
/// <remarks>Twin of tests\callresolve\run_forward_generic_twin_type.ps1 (6 checks -> 6 tests,
/// same expectations and fixture; the fixture index is built with `index --project App.dpr`).
/// Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_forward_generic_twin_type.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrForwardGenericTwinTypeTest = class
  strict private
    FWork: string;
    FDb: string;
    function TypeUseAt(const pMarker, pName: string): TDLSqlResult;
  public
    /// <summary>Writes the inline fixture and indexes it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure IndexWasBuilt;
    /// <summary>T1: var X: IDataService binds the FULL non-generic declaration.</summary>
    [Test] procedure T1FullNonGeneric;
    /// <summary>T2: X.Go binds uS.IDataService.Go.</summary>
    [Test] procedure T2CallBindsGo;
    /// <summary>T3: Y: IDataService&lt;IMicObject&gt; binds the FULL generic declaration.</summary>
    [Test] procedure T3FullGeneric;
    /// <summary>T4: Z: IMicObject binds the FULL declaration over its forward.</summary>
    [Test] procedure T4FullOverForward;
    /// <summary>N1: TDup (two FULL declarations) stays unbound (positive control).</summary>
    [Test] procedure N1DuplicateStaysUnbound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G3Util,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLCrForwardGenericTwinTypeTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('fwdtwin');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uS.pas'), '''
      unit uS;

      interface

      type
        IDataService = interface;
        IDataService<I> = interface;
        IMicObject = interface;

        IMicObject = interface // FULLM
          function Svc: IDataService;
        end;

        IDataService = interface // FULL
          procedure Go;
        end;

        IDataService<I> = interface(IDataService) // FULLG
          function Get: I;
        end;

        TDup = class
        end;

        TDup = class
          procedure Run;
        end;

      implementation

      procedure TDup.Run;
      begin
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uUse.pas'), '''
      unit uUse;

      interface

      uses
        uS;

      procedure Work;

      implementation

      procedure Work;
      var
        X: IDataService; // T1
        Y: IDataService<IMicObject>; // T3
        Z: IMicObject; // T4
        D: TDup; // N1
      begin
        X.Go; // T2
        if (Y = nil) or (Z = nil) or (D = nil) then
          Exit;
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'App.dpr'), '''
      program App;

      uses
        uS in 'uS.pas',
        uUse in 'uUse.pas';

      begin
        Work;
      end.
      ''');
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(FWork, 'App.dpr'), '--db', FDb], FWork);
end;

procedure TDLCrForwardGenericTwinTypeTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrForwardGenericTwinTypeTest.TypeUseAt(const pMarker, pName: string): TDLSqlResult;
begin
  var Ln: Integer:= TG3.LineOfMarker(TPath.Combine(FWork, 'uUse.pas'), pMarker);
  Result:= TCR.Sql(FDb, FWork,
    'SELECT r.id AS id, coalesce(r.symbol_id, '''') AS sid, coalesce(s.qualified_name, '''') AS sq, coalesce(s.start_line, 0) AS sl ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind = ''type_use'' AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(Ln) +
    ' AND f.path LIKE ''%\uUse.pas''');
end;

procedure TDLCrForwardGenericTwinTypeTest.IndexWasBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), FDb);
end;

procedure TDLCrForwardGenericTwinTypeTest.T1FullNonGeneric;
begin
  var R: TDLSqlResult:= TypeUseAt('T1', 'IDataService');
  var Want: Integer:= TG3.LineOfMarker(TPath.Combine(FWork, 'uS.pas'), 'FULL');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('uS.IDataService', R.Cell(0, 'sq'), 'bound symbol');
  Assert.AreEqual(IntToStr(Want), R.Cell(0, 'sl'), 'start line, want ' + IntToStr(Want));
end;

procedure TDLCrForwardGenericTwinTypeTest.T2CallBindsGo;
begin
  var Ln: Integer:= TG3.LineOfMarker(TPath.Combine(FWork, 'uUse.pas'), 'T2');
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT coalesce(t.qualified_name, '''') AS tq FROM refs r JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN call_edges ce ON ce.ref_id = r.id LEFT JOIN symbols t ON t.id = ce.target_symbol_id ' +
    'WHERE r.kind = ''call'' AND r.name_text = ''Go'' AND r.start_line = ' + IntToStr(Ln) + ' AND f.path LIKE ''%\uUse.pas''');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('uS.IDataService.Go', R.Cell(0, 'tq'), 'call target');
end;

procedure TDLCrForwardGenericTwinTypeTest.T3FullGeneric;
begin
  var R: TDLSqlResult:= TypeUseAt('T3', 'IDataService');
  var Want: Integer:= TG3.LineOfMarker(TPath.Combine(FWork, 'uS.pas'), 'FULLG');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual(IntToStr(Want), R.Cell(0, 'sl'), 'start line of ' + R.Cell(0, 'sq'));
end;

procedure TDLCrForwardGenericTwinTypeTest.T4FullOverForward;
begin
  var R: TDLSqlResult:= TypeUseAt('T4', 'IMicObject');
  var Want: Integer:= TG3.LineOfMarker(TPath.Combine(FWork, 'uS.pas'), 'FULLM');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual(IntToStr(Want), R.Cell(0, 'sl'), 'start line of ' + R.Cell(0, 'sq'));
end;

procedure TDLCrForwardGenericTwinTypeTest.N1DuplicateStaysUnbound;
begin
  var R: TDLSqlResult:= TypeUseAt('N1', 'TDup');
  Assert.AreEqual(1, R.RowCount, 'rows (positive control: the use was indexed)');
  Assert.AreEqual('', R.Cell(0, 'sid'), 'bound symbol id of ' + R.Cell(0, 'sq'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrForwardGenericTwinTypeTest);

end.
