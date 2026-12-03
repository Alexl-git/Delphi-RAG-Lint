unit DLT.CR.ValueUseEdges;

/// <summary>Reads / writes of unit-level vars, consts, enum values and class vars own a
/// member_accesses row (mode, receiver type) while routine-local reads and writes own none; the
/// qualified enum value binds too and the index log shows resolver and store agreeing.</summary>
/// <remarks>Twin of tests\callresolve\run_value_use_edges.ps1 (12 checks -> 12 tests, same
/// expectations and fixture; index built with `index --project App.dpr`). Category
/// callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_value_use_edges.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrValueUseEdgesTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexLog: string;
    FRows: TDLSqlResult;
    function Site(const pFile, pTag, pName, pKind: string): Integer;
    function Show(pRow: Integer): string;
  public
    /// <summary>Writes the fixture, indexes it and reads every read/write/member-access ref once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the index was built.</summary>
    [Test] procedure IndexWasBuilt;
    /// <summary>V: read/write refs were read (at least 7).</summary>
    [Test] procedure RefsWereRead;
    /// <summary>A1: GCount read -> member_accesses read, no receiver.</summary>
    [Test] procedure A1GCountRead;
    /// <summary>A2: GCount write -> member_accesses write.</summary>
    [Test] procedure A2GCountWrite;
    /// <summary>A3: MAX_N read -> member_accesses read.</summary>
    [Test] procedure A3ConstRead;
    /// <summary>A4: vkTwo read -> read, receiver uVals.TValKind.</summary>
    [Test] procedure A4EnumRead;
    /// <summary>A5: class var Shared write -> write, receiver uVals.TBox.</summary>
    [Test] procedure A5ClassVarWrite;
    /// <summary>A6 control: routine-local const read is bound, NO row.</summary>
    [Test] procedure A6LocalConstNoRow;
    /// <summary>A7 control: local var write has NO row.</summary>
    [Test] procedure A7LocalVarNoRow;
    /// <summary>A8 control: the five pinned sites are bound.</summary>
    [Test] procedure A8PinnedSitesBound;
    /// <summary>A9: TValKind.vkOne (qualified) -> read, receiver uVals.TValKind.</summary>
    [Test] procedure A9QualifiedEnumRead;
    /// <summary>A10 control: enum-values log line says resolver and store agree, no WARNING.</summary>
    [Test] procedure A10EnumValuesAgree;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G3Util,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLCrValueUseEdgesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('valueuse');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uVals.pas'), '''
      unit uVals;
      interface
      type
        TValKind = (vkOne, vkTwo);
        TBox = class
        public
          class var Shared: Integer;
          procedure Bump;
        end;
      const
        MAX_N = 10;
      var
        GCount: Integer;
      implementation
      procedure TBox.Bump;
      begin
        Shared:= 1; // A5
      end;
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uUser.pas'), '''
      unit uUser;
      interface
      procedure Go;
      implementation
      uses uVals;
      procedure Go;
      const
        LOCAL_C = 3;
      var
        L: Integer;
        K: TValKind;
      begin
        L:= GCount; // A1
        GCount:= 2; // A2
        L:= MAX_N; // A3
        K:= vkTwo; // A4
        L:= LOCAL_C; // A6
        L:= 5; // A7
        K:= TValKind.vkOne; // A9
        if K = vkOne then L:= L + 1;
      end;
      end.
      ''');
  var Dpr: string:= TPath.Combine(FWork, 'App.dpr');
  TDLWorkDir.WriteAsciiCrlf(Dpr, '''
      program App;
      uses
        uVals in 'uVals.pas',
        uUser in 'uUser.pas';
      begin
      end.
      ''');
  FDb:= TPath.Combine(FWork, 'app.sqlite');
  FIndexLog:= TDLEngine.Run(['index', '--project', Dpr, '--db', FDb], FWork).Both;
  FRows:= TCR.Sql(FDb, FWork,
    'SELECT f.path AS path, r.start_line AS line, r.kind AS kind, r.name_text AS name, ' +
    'CASE WHEN r.symbol_id IS NULL THEN 0 ELSE 1 END AS bound, coalesce(m.mode, '''') AS mode, coalesce(t.qualified_name, '''') AS rcv ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN member_accesses m ON m.ref_id = r.id ' +
    'LEFT JOIN symbols t ON t.id = m.receiver_type_symbol_id WHERE r.kind IN (''read'',''write'',''member-access'') ORDER BY f.path, r.start_line');
end;

procedure TDLCrValueUseEdgesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrValueUseEdgesTest.Site(const pFile, pTag, pName, pKind: string): Integer;
begin
  var Ln: Integer:= TG3.LineOf(TPath.Combine(FWork, pFile + '.pas'), '// ' + pTag);
  for Result:= 0 to FRows.RowCount - 1 do
    if SameText(TPath.GetFileNameWithoutExtension(FRows.Cell(Result, 'path')), pFile) and (FRows.Cell(Result, 'line') = IntToStr(Ln))
       and (FRows.Cell(Result, 'name') = pName) and (FRows.Cell(Result, 'kind') = pKind) then
      Exit;
  Result:= -1;
end;

function TDLCrValueUseEdgesTest.Show(pRow: Integer): string;
begin
  Result:= if pRow < 0 then '<no ref>' else Format('bound=%s mode=''%s'' rcv=''%s''', [FRows.Cell(pRow, 'bound'), FRows.Cell(pRow, 'mode'), FRows.Cell(pRow, 'rcv')]);
end;

procedure TDLCrValueUseEdgesTest.IndexWasBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), FDb);
end;

procedure TDLCrValueUseEdgesTest.RefsWereRead;
begin
  Assert.IsTrue(FRows.RowCount >= 7, 'refs: ' + IntToStr(FRows.RowCount));  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1a: minimum ref count from the old runner check
end;

procedure TDLCrValueUseEdgesTest.A1GCountRead;
begin
  var S: Integer:= Site('uUser', 'A1', 'GCount', 'read');
  Assert.IsTrue((S >= 0) and (FRows.Cell(S, 'mode') = 'read') and (FRows.Cell(S, 'rcv') = ''), Show(S));
end;

procedure TDLCrValueUseEdgesTest.A2GCountWrite;
begin
  var S: Integer:= Site('uUser', 'A2', 'GCount', 'write');
  Assert.IsTrue((S >= 0) and (FRows.Cell(S, 'mode') = 'write'), Show(S));
end;

procedure TDLCrValueUseEdgesTest.A3ConstRead;
begin
  var S: Integer:= Site('uUser', 'A3', 'MAX_N', 'read');
  Assert.IsTrue((S >= 0) and (FRows.Cell(S, 'mode') = 'read'), Show(S));
end;

procedure TDLCrValueUseEdgesTest.A4EnumRead;
begin
  var S: Integer:= Site('uUser', 'A4', 'vkTwo', 'read');
  Assert.IsTrue((S >= 0) and (FRows.Cell(S, 'mode') = 'read') and (FRows.Cell(S, 'rcv') = 'uVals.TValKind'), Show(S));
end;

procedure TDLCrValueUseEdgesTest.A5ClassVarWrite;
begin
  var S: Integer:= Site('uVals', 'A5', 'Shared', 'write');
  Assert.IsTrue((S >= 0) and (FRows.Cell(S, 'mode') = 'write') and (FRows.Cell(S, 'rcv') = 'uVals.TBox'), Show(S));
end;

procedure TDLCrValueUseEdgesTest.A6LocalConstNoRow;
begin
  var S: Integer:= Site('uUser', 'A6', 'LOCAL_C', 'read');
  Assert.IsTrue((S >= 0) and (FRows.Cell(S, 'bound') = '1') and (FRows.Cell(S, 'mode') = ''), Show(S));
end;

procedure TDLCrValueUseEdgesTest.A7LocalVarNoRow;
begin
  var S: Integer:= Site('uUser', 'A7', 'L', 'write');
  Assert.IsTrue((S >= 0) and (FRows.Cell(S, 'mode') = ''), Show(S));
end;

procedure TDLCrValueUseEdgesTest.A8PinnedSitesBound;
begin
  var Bound: Integer:= 0;
  for var P: TArray<string> in [['uUser', 'A1', 'GCount', 'read'], ['uUser', 'A2', 'GCount', 'write'], ['uUser', 'A3', 'MAX_N', 'read'],
    ['uUser', 'A4', 'vkTwo', 'read'], ['uVals', 'A5', 'Shared', 'write']] do
  begin
    var S: Integer:= Site(P[0], P[1], P[2], P[3]);
    if (S >= 0) and (FRows.Cell(S, 'bound') = '1') then
      Inc(Bound);
  end;
  Assert.AreEqual(5, Bound, 'bound pinned sites');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1a: the five sites pinned by A1-A5
end;

procedure TDLCrValueUseEdgesTest.A9QualifiedEnumRead;
begin
  var S: Integer:= Site('uUser', 'A9', 'vkOne', 'member-access');
  Assert.IsTrue((S >= 0) and (FRows.Cell(S, 'bound') = '1') and (FRows.Cell(S, 'mode') = 'read') and (FRows.Cell(S, 'rcv') = 'uVals.TValKind'), Show(S));
end;

procedure TDLCrValueUseEdgesTest.A10EnumValuesAgree;
begin
  var Agree: Integer:= 0;
  var Warn: Integer:= 0;
  for var L: string in FIndexLog.Replace(#13#10, #10).Split([#10]) do
    if L.Contains('enum-values') then
    begin
      if L.Contains('resolver and store agree') then
        Inc(Agree);
      if L.Contains('WARNING') then
        Inc(Warn);
    end;
  Assert.IsTrue((Agree = 1) and (Warn = 0), 'agree lines=' + IntToStr(Agree) + ' warnings=' + IntToStr(Warn));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrValueUseEdgesTest);

end.
