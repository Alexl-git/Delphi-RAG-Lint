unit DLT.CR.SelfQualifiedWrite;

/// <summary>`Self.FFlag := v` is ONE write ref bound to the field (not a read plus a member
/// access), with a shadowing local keeping its own meaning, the indexed Self form matching the
/// bare form, and find-callers --resolved reporting the Self write as a write.</summary>
/// <remarks>Twin of tests\callresolve\run_self_qualified_write.ps1 (13 checks -> 13 tests, same
/// expectations and fixture; index built with `index --project App.dpr`). Category
/// callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_self_qualified_write.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrSelfQualifiedWriteTest = class
  strict private
    FWork: string;
    FDb: string;
    FLines: TArray<string>;
    FIndexExit: Integer;
    FRefs: TDLSqlResult;
    function LineOf(const pNeedle: string): Integer;
    function KindsOn(pLine: Integer): string;
    function CountOn(pLine: Integer; const pKind, pTarget: string): Integer;
  public
    /// <summary>Writes the fixture, indexes it and reads the FFlag / FItems refs once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Fixture statements located.</summary>
    [Test] procedure FixtureStatementsLocated;
    /// <summary>Fixture indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>The refs query returned rows (the fixture is not vacuous).</summary>
    [Test] procedure RefsQueryNotVacuous;
    /// <summary>Exactly ONE ref for FFlag on the Self write line.</summary>
    [Test] procedure SelfWriteOneRef;
    /// <summary>Its kind is write.</summary>
    [Test] procedure SelfWriteKindIsWrite;
    /// <summary>It binds the FIELD uSelfW.TThing.FFlag.</summary>
    [Test] procedure SelfWriteBindsField;
    /// <summary>Control: Result := Self.FFlag is still a READ.</summary>
    [Test] procedure SelfReadStillRead;
    /// <summary>Control: bare FFlag := True is still a WRITE of the field.</summary>
    [Test] procedure BareWriteStillWrite;
    /// <summary>Shadowing: the LHS is a write bound to the FIELD, not the local.</summary>
    [Test] procedure ShadowLhsBindsField;
    /// <summary>Shadowing: the RHS read does NOT bind the FIELD (it is the local).</summary>
    [Test] procedure ShadowRhsIsLocal;
    /// <summary>Self.FItems[0] := 1 has the same ref kinds as FItems[0] := 1.</summary>
    [Test] procedure IndexedSelfMatchesBare;
    /// <summary>find-callers --resolved: TThing.SetViaSelf appears with mode write.</summary>
    [Test] procedure FindCallersReportsSelfWrite;
    /// <summary>Control: TThing.ReadViaSelf still appears, not as a write.</summary>
    [Test] procedure FindCallersReadNotWrite;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G3Util,
  DLT.Engine,
  DLT.WorkDir;

const
  FIELD = 'uSelfW.TThing.FFlag';

procedure TDLCrSelfQualifiedWriteTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('selfwrite');
  var Pas: string:= TPath.Combine(FWork, 'uSelfW.pas');
  TDLWorkDir.WriteAsciiCrlf(Pas, '''
      unit uSelfW;

      interface

      type
        TThing = class
        private
          FFlag: Boolean;
          FItems: TArray<Integer>;
        public
          procedure SetViaSelf;
          procedure SetBare;
          function ReadViaSelf: Boolean;
          procedure Shadowed;
          procedure SetIndexedSelf;
          procedure SetIndexedBare;
        end;

      implementation

      procedure TThing.SetViaSelf;
      begin
        Self.FFlag := False;
      end;

      procedure TThing.SetBare;
      begin
        FFlag := True;
      end;

      function TThing.ReadViaSelf: Boolean;
      begin
        Result := Self.FFlag;
      end;

      procedure TThing.Shadowed;
      var
        FFlag: Boolean;
      begin
        FFlag := True;
        Self.FFlag := FFlag;
      end;

      procedure TThing.SetIndexedSelf;
      begin
        Self.FItems[0] := 1;
      end;

      procedure TThing.SetIndexedBare;
      begin
        FItems[0] := 1;
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'App.dpr'), '''
      program App;

      uses
        uSelfW in 'uSelfW.pas';

      begin
      end.
      ''');
  FLines:= TFile.ReadAllText(Pas).Replace(#13#10, #10).Split([#10]);
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  FIndexExit:= TDLEngine.Run(['index', '--project', TPath.Combine(FWork, 'App.dpr'), '--db', FDb], FWork).ExitCode;
  FRefs:= TCR.Sql(FDb, FWork,
    'SELECT r.start_line AS line, r.start_col AS col, r.kind AS kind, r.name_text AS name, ' +
    'COALESCE(s.qualified_name, '''') AS target, COALESCE(s.kind, '''') AS target_kind, COALESCE(ma.mode, '''') AS mode ' +
    'FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN member_accesses ma ON ma.ref_id = r.id ' +
    'WHERE r.name_text IN (''FFlag'',''FItems'') ORDER BY r.start_line, r.start_col');
end;

procedure TDLCrSelfQualifiedWriteTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrSelfQualifiedWriteTest.LineOf(const pNeedle: string): Integer;
begin
  for Result:= 1 to Length(FLines) do
    if Trim(FLines[Result - 1]) = pNeedle then
      Exit;
  Result:= -1;
end;

function TDLCrSelfQualifiedWriteTest.KindsOn(pLine: Integer): string;
begin
  Result:= '';
  for var I: Integer:= 0 to FRefs.RowCount - 1 do
    if FRefs.Cell(I, 'line') = IntToStr(pLine) then
      Result:= Result + (if Result = '' then '' else ',') + FRefs.Cell(I, 'kind');
end;

function TDLCrSelfQualifiedWriteTest.CountOn(pLine: Integer; const pKind, pTarget: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to FRefs.RowCount - 1 do
    if (FRefs.Cell(I, 'line') = IntToStr(pLine)) and ((pKind = '') or (FRefs.Cell(I, 'kind') = pKind))
       and ((pTarget = '') or (FRefs.Cell(I, 'target') = pTarget)) then
      Inc(Result);
end;

procedure TDLCrSelfQualifiedWriteTest.FixtureStatementsLocated;
begin
  for var S: string in ['Self.FFlag := False;', 'FFlag := True;', 'Result := Self.FFlag;', 'Self.FFlag := FFlag;',
    'Self.FItems[0] := 1;', 'FItems[0] := 1;'] do
    Assert.AreNotEqual(-1, LineOf(S), 'not found: ' + S);
end;

procedure TDLCrSelfQualifiedWriteTest.FixtureIndexed;
begin
  Assert.IsTrue(TFile.Exists(FDb) and (FIndexExit = 0), 'exit=' + IntToStr(FIndexExit));
end;

procedure TDLCrSelfQualifiedWriteTest.RefsQueryNotVacuous;
begin
  Assert.IsTrue(FRefs.RowCount > 0, 'rows=' + IntToStr(FRefs.RowCount));
end;

procedure TDLCrSelfQualifiedWriteTest.SelfWriteOneRef;
begin
  Assert.AreEqual(1, CountOn(LineOf('Self.FFlag := False;'), '', ''), 'refs: ' + KindsOn(LineOf('Self.FFlag := False;')));
end;

procedure TDLCrSelfQualifiedWriteTest.SelfWriteKindIsWrite;
begin
  Assert.AreEqual(1, CountOn(LineOf('Self.FFlag := False;'), 'write', ''), 'kinds: ' + KindsOn(LineOf('Self.FFlag := False;')));
end;

procedure TDLCrSelfQualifiedWriteTest.SelfWriteBindsField;
begin
  Assert.AreEqual(1, CountOn(LineOf('Self.FFlag := False;'), '', FIELD), 'refs bound to the field');
end;

procedure TDLCrSelfQualifiedWriteTest.SelfReadStillRead;
begin
  var L: Integer:= LineOf('Result := Self.FFlag;');
  Assert.IsTrue((CountOn(L, '', '') >= 1) and (CountOn(L, 'write', '') = 0), 'kinds=' + KindsOn(L));
end;

procedure TDLCrSelfQualifiedWriteTest.BareWriteStillWrite;
begin
  Assert.AreEqual(1, CountOn(LineOf('FFlag := True;'), 'write', FIELD), 'write refs bound to the field');
end;

procedure TDLCrSelfQualifiedWriteTest.ShadowLhsBindsField;
begin
  var L: Integer:= LineOf('Self.FFlag := FFlag;');
  Assert.AreEqual(1, CountOn(L, 'write', ''), 'write refs');
  Assert.AreEqual(1, CountOn(L, 'write', FIELD), 'write refs bound to the field');
end;

procedure TDLCrSelfQualifiedWriteTest.ShadowRhsIsLocal;
begin
  var L: Integer:= LineOf('Self.FFlag := FFlag;');
  Assert.AreEqual(1, CountOn(L, 'read', ''), 'read refs');
  Assert.AreEqual(0, CountOn(L, 'read', FIELD), 'read refs bound to the field');
end;

procedure TDLCrSelfQualifiedWriteTest.IndexedSelfMatchesBare;
begin
  var S: string:= KindsOn(LineOf('Self.FItems[0] := 1;'));
  var B: string:= KindsOn(LineOf('FItems[0] := 1;'));
  Assert.AreEqual(B, S, 'self=[' + S + '] bare=[' + B + ']');
end;

procedure TDLCrSelfQualifiedWriteTest.FindCallersReportsSelfWrite;
begin
  var N: Integer:= 0;
  for var R: TG3Caller in TG3.FindCallers(FDb, FWork, 'FFlag') do
    if (R.Line = LineOf('Self.FFlag := False;')) and (R.Mode = 'write') then
      Inc(N);
  Assert.IsTrue(N >= 1, 'no write row on the Self write line');
end;

procedure TDLCrSelfQualifiedWriteTest.FindCallersReadNotWrite;
begin
  var Rows: Integer:= 0;
  var Writes: Integer:= 0;
  for var R: TG3Caller in TG3.FindCallers(FDb, FWork, 'FFlag') do
    if R.Line = LineOf('Result := Self.FFlag;') then
    begin
      Inc(Rows);
      if R.Mode = 'write' then
        Inc(Writes);
    end;
  Assert.IsTrue((Rows >= 1) and (Writes = 0), 'rows=' + IntToStr(Rows) + ' writes=' + IntToStr(Writes));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrSelfQualifiedWriteTest);

end.
