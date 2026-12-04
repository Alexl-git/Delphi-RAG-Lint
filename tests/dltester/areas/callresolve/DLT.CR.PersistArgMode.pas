unit DLT.CR.PersistArgMode;

/// <summary>The var / out ARGUMENT use of a member access is persisted by the calls pass
/// (member_accesses.accessor_kind var-arg / out-arg, mode stays read) and `usages --rw` reads it; the
/// stored value survives a source edit made after indexing.</summary>
/// <remarks>Twin of tests\callresolve\run_persist_arg_mode.ps1 (10 checks -> 10 tests, same
/// expectations; sources in tests\callresolve\fixtures\argmode). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_persist_arg_mode.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrPersistArgModeTest = class
  strict private
    FWork: string;
    FDb: string;
    FSrc: string;
    FWriters: string;
    FReaders: string;
    FWriters2: string;
    FV1Line: Integer;
    FC1Line: Integer;
    FI1Line: Integer;
    FO1Line: Integer;
    function UserLine(const pMarker: string): Integer;
    procedure CheckKind(const pMarker, pName, pKind: string);
    function ArgsOf(const pJson, pSide: string): string;
    function UsagesRw(const pName: string): string;
  public
    /// <summary>Indexes the project, runs usages --rw, rewrites the V1 line, runs it again.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>V1 SetIt(B.FCount): stored accessor_kind = var-arg.</summary>
    [Test] procedure V1VarArgStored;
    /// <summary>O1 GetIt(B.FCount): stored accessor_kind = out-arg.</summary>
    [Test] procedure O1OutArgStored;
    /// <summary>V2 SetIt(GVal): stored accessor_kind = var-arg.</summary>
    [Test] procedure V2UnitVarVarArgStored;
    /// <summary>O2 GetIt(uVals.GVal): stored accessor_kind = out-arg.</summary>
    [Test] procedure O2QualifiedOutArgStored;
    /// <summary>C1 ByVal(B.FCount): stored accessor_kind = NULL (control).</summary>
    [Test] procedure C1ByValueIsNull;
    /// <summary>I1 Inc(B.FCount): stored accessor_kind = NULL.</summary>
    [Test] procedure I1IncIsNull;
    /// <summary>U1 usages --rw FCount writers: V1 var-arg, O1 out-arg, I1 inc-dec.</summary>
    [Test] procedure U1WritersListed;
    /// <summary>U1 usages --rw FCount readers hold V1 (var-arg) and C1.</summary>
    [Test] procedure U1ReadersListed;
    /// <summary>U2 STORED: after the V1 line is rewritten (no reindex), usages --rw still lists V1 as a var-arg writer.</summary>
    [Test] procedure U2StoredModeSurvivesEdit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.CR,
  DLT.CR.G1,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

function TDLCrPersistArgModeTest.UserLine(const pMarker: string): Integer;
begin
  Result:= TG1.LineOfMarker(TPath.Combine(FSrc, 'uUser.pas'), pMarker);
end;

procedure TDLCrPersistArgModeTest.CheckKind(const pMarker, pName, pKind: string);
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT ma.mode AS m, ma.accessor_kind AS k FROM member_accesses ma JOIN refs r ON r.id = ma.ref_id ' +
    'JOIN files f ON f.id = r.file_id WHERE r.name_text = ''' + pName + ''' AND r.start_line = ' + UserLine(pMarker).ToString +
    ' AND f.path LIKE ''%\uUser.pas''');
  Assert.IsTrue((R.RowCount = 1) and (R.Cell(0, 'm') = 'read') and (R.Cell(0, 'k') = pKind),
    'rows=' + R.RowCount.ToString + (if R.RowCount > 0 then ' mode=' + R.Cell(0, 'm') + ' kind=' + R.Cell(0, 'k') else ''));
end;

function TDLCrPersistArgModeTest.UsagesRw(const pName: string): string;
begin
  Result:= TDLEngine.Run(['usages', '--name', pName, '--rw', '--json', '--db', FDb], FWork).StdOut;
end;

function TDLCrPersistArgModeTest.ArgsOf(const pJson, pSide: string): string;
begin
  var Items: TList<string>:= TList<string>.Create;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(V is TJSONObject, 'usages --json is not an object');
    var Targets: TJSONArray:= (V as TJSONObject).GetValue<TJSONArray>('targets');
    for var T: TJSONValue in Targets do
    begin
      var Side: TJSONArray:= (T as TJSONObject).GetValue<TJSONArray>(pSide);
      if Side <> nil then
        for var R: TJSONValue in Side do
          Items.Add((R as TJSONObject).GetValue<string>('line', '') + ':' + (R as TJSONObject).GetValue<string>('arg', ''));
    end;
    Items.Sort(TStringComparer.Ordinal);
    Result:= string.Join(' ', Items.ToArray);
  finally
    V.Free;
    Items.Free;
  end;
end;

procedure TDLCrPersistArgModeTest.SetupFixture;
begin
  FWork:= TG1.StageFolder('argmode', 'argmode', FSrc);
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  TG1.IndexProject(TPath.Combine(FSrc, 'App.dpr'), FDb, FWork);
  FV1Line:= UserLine('V1');
  FO1Line:= UserLine('O1');
  FI1Line:= UserLine('I1');
  FC1Line:= UserLine('C1');
  var U1: string:= UsagesRw('FCount');
  FWriters:= ArgsOf(U1, 'writers');
  FReaders:= ArgsOf(U1, 'readers');
  var Path: string:= TPath.Combine(FSrc, 'uUser.pas');
  var Ls: TArray<string>:= TFile.ReadAllLines(Path);
  Ls[FV1Line - 1]:= Ls[FV1Line - 1].Replace('SetIt(B.FCount);', 'SetIt(B.FCount+0);');
  TFile.WriteAllText(Path, string.Join(#13#10, Ls) + #13#10, TEncoding.ASCII);
  FWriters2:= ArgsOf(UsagesRw('FCount'), 'writers');
end;

procedure TDLCrPersistArgModeTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrPersistArgModeTest.IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), 'no db: ' + FDb);
end;

procedure TDLCrPersistArgModeTest.V1VarArgStored;
begin
  CheckKind('V1', 'FCount', 'var-arg');
end;

procedure TDLCrPersistArgModeTest.O1OutArgStored;
begin
  CheckKind('O1', 'FCount', 'out-arg');
end;

procedure TDLCrPersistArgModeTest.V2UnitVarVarArgStored;
begin
  CheckKind('V2', 'GVal', 'var-arg');
end;

procedure TDLCrPersistArgModeTest.O2QualifiedOutArgStored;
begin
  CheckKind('O2', 'GVal', 'out-arg');
end;

procedure TDLCrPersistArgModeTest.C1ByValueIsNull;
begin
  CheckKind('C1', 'FCount', '');
end;

procedure TDLCrPersistArgModeTest.I1IncIsNull;
begin
  CheckKind('I1', 'FCount', '');
end;

procedure TDLCrPersistArgModeTest.U1WritersListed;
begin
  Assert.IsTrue(FWriters.Contains(FV1Line.ToString + ':var-arg') and FWriters.Contains(FO1Line.ToString + ':out-arg') and
    FWriters.Contains(FI1Line.ToString + ':inc-dec'), 'writers=[' + FWriters + '] readers=[' + FReaders + ']');
end;

procedure TDLCrPersistArgModeTest.U1ReadersListed;
begin
  var C1Hit: Boolean:= False;
  for var T: string in FReaders.Split([' ']) do
    if T.StartsWith(FC1Line.ToString + ':') then
      C1Hit:= True;
  Assert.IsTrue(FReaders.Contains(FV1Line.ToString + ':var-arg') and C1Hit, 'readers=[' + FReaders + ']');
end;

procedure TDLCrPersistArgModeTest.U2StoredModeSurvivesEdit;
begin
  Assert.IsTrue(FWriters2.Contains(FV1Line.ToString + ':var-arg'), 'writers=[' + FWriters2 + ']');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrPersistArgModeTest);

end.
