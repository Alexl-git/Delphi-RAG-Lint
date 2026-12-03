unit DLT.CR.GlobalReceiverForwardBind;

/// <summary>A unit-global receiver whose declared type has a forward declaration binds the
/// FULL declaration (member access, call edge, write); it stays unbound when the type is not
/// indexed or has two FULL declarations.</summary>
/// <remarks>Twin of tests\callresolve\run_global_receiver_forward_bind.ps1 (7 checks, the old
/// loop over N1/N2 counted per case -> 8 tests, same expectations and fixture; index built with
/// `index --project App.dpr`). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_global_receiver_forward_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrGlobalReceiverForwardBindTest = class
  strict private
    FWork: string;
    FDb: string;
    function RefAt(const pFile, pMarker, pName: string): TDLSqlResult;
    procedure ExpectUnbound(const pMarker: string);
  public
    /// <summary>Writes the inline fixture and indexes it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure IndexWasBuilt;
    /// <summary>R1: spoke X := GH.F1 binds uHub.TH.F1 with a member_accesses row.</summary>
    [Test] procedure R1SpokeReadBinds;
    /// <summary>R2: spoke GH.M binds uHub.TH.M with one call edge.</summary>
    [Test] procedure R2SpokeCallBinds;
    /// <summary>R3: hub unit GH.F1 := 1 binds uHub.TH.F1.</summary>
    [Test] procedure R3HubWriteBinds;
    /// <summary>C1: control GK.F1 (no forward declaration) binds uHub.TK.F1.</summary>
    [Test] procedure C1ControlBinds;
    /// <summary>N1: F1 stays unbound, GU has an unindexed type.</summary>
    [Test] procedure N1UnindexedTypeUnbound;
    /// <summary>N2: F1 stays unbound, TD has two FULL declarations.</summary>
    [Test] procedure N2TwoFullDeclsUnbound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G3Util,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLCrGlobalReceiverForwardBindTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('globalfwd');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uHub.pas'), '''
      unit uHub;

      interface

      type
        TH = class;

        TK = class
        public
          F1: Integer;
        end;

        TH = class
        public
          F1: Integer;
          F2: string;
          procedure M;
        end;

      var
        GH: TH;
        GK: TK;
        GU: TNotIndexed;

      procedure Touch;

      implementation

      procedure TH.M;
      begin
      end;

      procedure Touch;
      begin
        GH.F1 := 1; // R3
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uDupA.pas'), '''
      unit uDupA;

      interface

      type
        TD = class
        public
          F1: Integer;
        end;

        TD = class
        public
          F1: Integer;
        end;

      var
        GD: TD;

      implementation

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uSpoke.pas'), '''
      unit uSpoke;

      interface

      procedure Run;

      implementation

      uses uHub, uDupA;

      procedure Run;
      var
        X: Integer;
      begin
        X := GH.F1; // R1
        GH.M; // R2
        X := GK.F1; // C1
        X := GU.F1; // N1
        X := GD.F1; // N2
        if X > 0 then
          Exit;
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'App.dpr'), '''
      program App;

      uses
        uHub in 'uHub.pas',
        uDupA in 'uDupA.pas',
        uSpoke in 'uSpoke.pas';

      begin
      end.
      ''');
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(FWork, 'App.dpr'), '--db', FDb], FWork);
end;

procedure TDLCrGlobalReceiverForwardBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrGlobalReceiverForwardBindTest.RefAt(const pFile, pMarker, pName: string): TDLSqlResult;
begin
  var Ln: Integer:= TG3.LineOfMarker(TPath.Combine(FWork, pFile), pMarker);
  Result:= TCR.Sql(FDb, FWork,
    'SELECT r.id AS id, r.kind AS kind, coalesce(s.qualified_name, '''') AS sq, ' +
    'coalesce((SELECT m.qualified_name FROM member_accesses ma JOIN symbols m ON m.id = ma.member_symbol_id WHERE ma.ref_id = r.id), '''') AS mq, ' +
    'coalesce((SELECT t.qualified_name FROM call_edges ce JOIN symbols t ON t.id = ce.target_symbol_id WHERE ce.ref_id = r.id), '''') AS tq ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind IN (''member-access'', ''call'') AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(Ln) +
    ' AND f.path LIKE ''%\' + pFile + '''');
end;

procedure TDLCrGlobalReceiverForwardBindTest.ExpectUnbound(const pMarker: string);
begin
  var R: TDLSqlResult:= RefAt('uSpoke.pas', pMarker, 'F1');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('', R.Cell(0, 'sq'), 'bound symbol');
  Assert.AreEqual('', R.Cell(0, 'mq'), 'member access');
end;

procedure TDLCrGlobalReceiverForwardBindTest.IndexWasBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), FDb);
end;

procedure TDLCrGlobalReceiverForwardBindTest.R1SpokeReadBinds;
begin
  var R: TDLSqlResult:= RefAt('uSpoke.pas', 'R1', 'F1');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('uHub.TH.F1', R.Cell(0, 'sq'), 'bound symbol');
  Assert.AreEqual('uHub.TH.F1', R.Cell(0, 'mq'), 'member access');
end;

procedure TDLCrGlobalReceiverForwardBindTest.R2SpokeCallBinds;
begin
  var Ln: Integer:= TG3.LineOfMarker(TPath.Combine(FWork, 'uSpoke.pas'), 'R2');
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT coalesce((SELECT t.qualified_name FROM call_edges ce JOIN symbols t ON t.id = ce.target_symbol_id WHERE ce.ref_id = r.id), '''') AS tq ' +
    'FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.kind = ''call'' AND r.name_text = ''M'' AND r.start_line = ' + IntToStr(Ln) + ' AND f.path LIKE ''%\uSpoke.pas''');
  Assert.AreEqual(1, R.RowCount, 'call rows');
  Assert.AreEqual('uHub.TH.M', R.Cell(0, 'tq'), 'call edge target');
end;

procedure TDLCrGlobalReceiverForwardBindTest.R3HubWriteBinds;
begin
  var R: TDLSqlResult:= RefAt('uHub.pas', 'R3', 'F1');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('uHub.TH.F1', R.Cell(0, 'sq'), 'bound symbol');
end;

procedure TDLCrGlobalReceiverForwardBindTest.C1ControlBinds;
begin
  var R: TDLSqlResult:= RefAt('uSpoke.pas', 'C1', 'F1');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('uHub.TK.F1', R.Cell(0, 'sq'), 'bound symbol');
end;

procedure TDLCrGlobalReceiverForwardBindTest.N1UnindexedTypeUnbound;
begin
  ExpectUnbound('N1');
end;

procedure TDLCrGlobalReceiverForwardBindTest.N2TwoFullDeclsUnbound;
begin
  ExpectUnbound('N2');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrGlobalReceiverForwardBindTest);

end.
