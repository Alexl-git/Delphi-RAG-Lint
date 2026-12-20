unit DLT.T4e3.V163X6Readers;

/// <summary>Twin of run_v163_X6_readers.ps1 : V163FactReadersTests.exe (reader exe, built gated) asked about fixture indexes the engine builds (X6-1 member, X6-2 param, X6-3 sqltext, X6-5 argcount, each with a positive control, plus the pre-1.63 version gate); 25 checks -> 25 tests.</summary>
/// <remarks>Port of run_v163_X6_readers.ps1 (DTEST4E slice 3): the reader exe is built through the dcc gate (DLT.T4e.Dcc) or reused when fresh; the engine is the lane's private copy (TDLPaths.EngineExe) and only ever indexes scratch copies of the fixtures into scratch DBs. The two "pre-1.63 (index of ... copy)" checks need DRAGLINT_OLD_EXE naming a pre-1.63 engine: without one the runner prints SKIP and records no check, the twin records them PASS with a "SKIP" detail. Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_X6_readers.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3V163X6ReadersTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3V163X6ReadersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e3.Common;

const
  CUT_LINES: array[0..7] of Integer = (39, 38, 37, 34, 33, 32, 31, 30);
  CHECKS: array[0..19] of string = (
    'the engine exists', 'the test runner builds (gated dcc)', 'the test exe exists',
    'X6-1 x61 Filtered is written -> doubt', 'X6-1 positive control: reads-only copy -> proved',
    'X6-2 BuildKey TABLE= -> parameter 0', 'X6-2 BuildKey WHERE= -> parameter 1', 'X6-2 BuildSql '' WHERE '' -> parameter 1',
    'X6-2 positive control: non-literal format -> doubt',
    'X6-3 x63 has unfoldable writes -> doubt', 'X6-3 positive control: foldable-only copy -> proved, four texts',
    'X6-5 Q.Open(sql) at 30:5 -> 1', 'X6-5 negative: no call at 29:3 -> doubt (never 0)', 'X6-5 positive control: `Q.Open;` at 30:5 -> 0',
    'pre-1.63 (version gate) member -> doubt', 'pre-1.63 (version gate) param -> doubt', 'pre-1.63 (version gate) sqltext -> doubt',
    'pre-1.63 (version gate) argcount -> doubt',
    'pre-1.63 (index of drag-lint.exe copy) member -> doubt', 'pre-1.63 (index of drag-lint.exe copy) argcount -> doubt');

type
  TAnswer = record
    V, Val, Why: string;
  end;

var
  GReader: string;
  GWork: string;

function Ask(const pDb, pMin: string; const pArgs: array of string): TAnswer;
begin
  var A: TArray<string>:= [pDb, pMin];
  for var S: string in pArgs do
    A:= A + [S];
  var R: TDLProcResult:= TT4e3.RunExe(GReader, A, GWork);
  var Ln: TArray<string>:= TT4e3.Lines(R.StdOut.TrimRight([#13, #10]));
  var Line: string:= '';
  if Length(Ln) > 0 then
    Line:= Ln[High(Ln)];
  var F: TArray<string>:= Line.Split([#9]);
  Result.V:= F[0];
  Result.Val:= '';
  Result.Why:= Line;
  if Length(F) > 1 then
    Result.Val:= F[1];
  if Length(F) > 2 then
    Result.Why:= F[2];
end;

function IndexFixture(const pExe, pFixture, pName: string; out pDb: string): string;
begin
  var Dir: string:= TPath.Combine(GWork, pName);
  TDirectory.Copy(pFixture, Dir);
  pDb:= TPath.Combine(GWork, pName + '.sqlite');
  var R: TDLProcResult:= TDLProcess.Run(pExe, ['index', Dir, '--db', pDb], GWork);
  Result:= R.Both;
end;

function Variant(const pFixture, pFile: string; pEdit: TProc<TList<string>>; const pName: string): string;
begin
  var Dir: string:= TPath.Combine(GWork, pName + '-src');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\v163\' + pFixture), Dir);
  var P: string:= TPath.Combine(Dir, pFile);
  var L: TList<string>:= TList<string>.Create;
  try
    L.AddRange(TFile.ReadAllLines(P));
    pEdit(L);
    TFile.WriteAllText(P, string.Join(#13#10, L.ToArray) + #13#10, TEncoding.ASCII);
  finally
    L.Free;
  end;
  var Db: string;
  IndexFixture(TDLPaths.EngineExe, Dir, pName, Db);
  Result:= Db;
end;

function Stamp(const pDb: string): string;
begin
  Result:= '';
  var R: TDLProcResult:= TT4e3.Eng(['sql', '--query', 'SELECT value AS v FROM schema_meta WHERE key = ''indexer_fingerprint''', '--db', pDb, '--json'], GWork);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Copy(R.StdOut, Pos('{', R.StdOut), MaxInt));
  try
    if V is TJSONObject then
    begin
      var Rows: TJSONValue:= TJSONObject(V).FindValue('rows');
      if (Rows is TJSONArray) and (TJSONArray(Rows).Count > 0) and (TJSONArray(Rows).Items[0] is TJSONArray) then
        for var Limb: string in TJSONArray(TJSONArray(Rows).Items[0]).Items[0].Value.Split([';']) do
          if Limb.StartsWith('v=') then
            Exit(Copy(Limb, 3, MaxInt));  // dl:ok magic-literal@81f4 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    end;
  finally
    V.Free;
  end;
end;

function OldExePath: string;
begin
  // runner: OldEngineBelow.ps1 -Below 1.63.0 -- DRAGLINT_OLD_EXE when its --version is below 1.63.0 (the sibling-release search is not ported: no frozen engines on a lane box)
  Result:= GetEnvironmentVariable('DRAGLINT_OLD_EXE');
  if (Result = '') or not TFile.Exists(Result) then
    Exit('');
  var R: TDLProcResult:= TDLProcess.Run(Result, ['--version'], GWork);
  var Mt: TMatch:= TRegEx.Match(R.Both, '(\d+)\.(\d+)\.\d+');
  if (not Mt.Success) or (StrToInt(Mt.Groups[1].Value) > 1) or ((StrToInt(Mt.Groups[1].Value) = 1) and (StrToInt(Mt.Groups[2].Value) >= 63)) then  // dl:ok magic-literal@42d3, large-magic-number@42d3 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    Result:= '';
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GWork:= pWork;
  if not pSeq.Add(TDLPaths.EngineExe <> '', 'no engine', True) then
    Exit;
  var Exe: string:= TDLPaths.EngineExe;
  GReader:= TDLPaths.Repo('tests\V163FactReadersTests.exe');
  if not TT4e3.Build(pSeq, 'build\_build_v163_fact_readers_tests_local.bat', [], '\[dcc\w*\] Error|: error ', GReader) then
    Exit;
  if not TT4e3.ExeThere(pSeq, GReader) then
    Exit;
  var OldPath: string:= GetEnvironmentVariable('PATH');
  TT4e3.Env('PATH', TPath.GetDirectoryName(Exe) + ';' + OldPath);
  try
    var Db61, Db62, Db63, Db65: string;
    IndexFixture(Exe, TDLPaths.Repo('tests\fixtures\v163\x61-member-mode'), 'x61', Db61);
    var Ver: string:= Stamp(Db61);
    var Min: string:= '-';
    var VerParts: TArray<string>:= (Ver + '-').Split(['-'])[0].Split(['.']);
    if (Length(VerParts) >= 2) and ((StrToIntDef(VerParts[0], 99) < 1) or ((StrToIntDef(VerParts[0], 99) = 1) and (StrToIntDef(VerParts[1], 99) < 63))) then  // dl:ok magic-literal@42a8, large-magic-number@42a8 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      Min:= Ver;
    var A: TAnswer:= Ask(Db61, Min, ['member', 'Filtered']);
    pSeq.Add((A.V = 'doubt') and TT4e3.Rx(A.Why, 'write'), 'got=' + A.V + ' ' + A.Why);
    var Ro: string:= Variant('x61-member-mode', 'uMode.pas', procedure(L: TList<string>)
      begin
        for var N: Integer in CUT_LINES do
          L.Delete(N - 1);
      end, 'x61ro');
    A:= Ask(Ro, Min, ['member', 'Filtered']);
    pSeq.Add(A.V = 'proved', 'got=' + A.V + ' ' + A.Why);

    IndexFixture(Exe, TDLPaths.Repo('tests\fixtures\v163\x62-concat'), 'x62', Db62);
    A:= Ask(Db62, Min, ['param', 'BuildKey', 'TABLE=']);
    pSeq.Add((A.V = 'proved') and (A.Val = '0'), 'got=' + A.V + '/' + A.Val + ' ' + A.Why);
    A:= Ask(Db62, Min, ['param', 'BuildKey', 'WHERE=']);
    pSeq.Add((A.V = 'proved') and (A.Val = '1'), 'got=' + A.V + '/' + A.Val + ' ' + A.Why);
    A:= Ask(Db62, Min, ['param', 'BuildSql', ' WHERE ']);
    pSeq.Add((A.V = 'proved') and (A.Val = '1'), 'got=' + A.V + '/' + A.Val + ' ' + A.Why);
    var Nf: string:= Variant('x62-concat', 'uConcat.pas', procedure(L: TList<string>)
      begin
        L[22]:= '  Result := Format(T, [W]);';
      end, 'x62nf');
    A:= Ask(Nf, Min, ['param', 'BuildKey', 'TABLE=']);
    pSeq.Add(A.V = 'doubt', 'got=' + A.V + '/' + A.Val + ' ' + A.Why);

    IndexFixture(Exe, TDLPaths.Repo('tests\fixtures\v163\x63-sql-text'), 'x63', Db63);
    A:= Ask(Db63, Min, ['sqltext', 'Q.SQL.Text']);
    pSeq.Add((A.V = 'doubt') and TT4e3.Rx(A.Why, ':25$'), 'got=' + A.V + ' ' + A.Why);
    var Fo: string:= Variant('x63-sql-text', 'uSqlText.pas', procedure(L: TList<string>)
      begin
        L.Delete(25);  // dl:ok magic-literal@d39d, large-magic-number@d39d -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
        L.Delete(24);  // dl:ok magic-literal@8f1c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      end, 'x63fo');
    A:= Ask(Fo, Min, ['sqltext', 'Q.SQL.Text']);
    pSeq.Add((A.V = 'proved') and (A.Val = 'SELECT * FROM ORDERS|SELECT ID, NAME FROM CUSTOMER|SELECT ID, NAME FROM CUSTOMER WHERE ID = 1|SELECT A FROM ITEMS WHERE A > 0'),
      'got=' + A.V + '/' + A.Val);

    IndexFixture(Exe, TDLPaths.Repo('tests\fixtures\v163\x65-argcount'), 'x65', Db65);
    A:= Ask(Db65, Min, ['argcount', 'uArgCount.pas', '30', '5']);
    pSeq.Add((A.V = 'proved') and (A.Val = '1'), 'got=' + A.V + '/' + A.Val + ' ' + A.Why);
    A:= Ask(Db65, Min, ['argcount', 'uArgCount.pas', '29', '3']);
    pSeq.Add(A.V = 'doubt', 'got=' + A.V + '/' + A.Val);
    var Pl: string:= Variant('x65-argcount', 'uArgCount.pas', procedure(L: TList<string>)
      begin
        L[29]:= '  Q.Open;';
      end, 'x65pl');
    A:= Ask(Pl, Min, ['argcount', 'uArgCount.pas', '30', '5']);
    pSeq.Add((A.V = 'proved') and (A.Val = '0'), 'got=' + A.V + '/' + A.Val);

    var Qs: TArray<TArray<string>>:= [[Db61, 'member', 'Filtered'], [Db62, 'param', 'BuildKey', 'TABLE='], [Db63, 'sqltext', 'Q.SQL.Text'],
      [Db65, 'argcount', 'uArgCount.pas', '30', '5']];
    for var One: TArray<string> in Qs do
    begin
      A:= Ask(One[0], '99.0.0', Copy(One, 1, Length(One) - 1));
      pSeq.Add((A.V = 'doubt') and TT4e3.Rx(A.Why, 'pre-1.63'), 'got=' + A.V + ' ' + A.Why);
    end;
    var Old: string:= OldExePath;
    if Old = '' then
    begin
      pSeq.Add(True, 'SKIP pre-1.63 engine index (set DRAGLINT_OLD_EXE to a 1.61/1.62 drag-lint.exe): the runner records no check here');
      pSeq.Add(True, 'SKIP pre-1.63 engine index (set DRAGLINT_OLD_EXE to a 1.61/1.62 drag-lint.exe): the runner records no check here');
    end
    else
    begin
      var O61, O65: string;
      IndexFixture(Old, TDLPaths.Repo('tests\fixtures\v163\x61-member-mode'), 'o61', O61);
      IndexFixture(Old, TDLPaths.Repo('tests\fixtures\v163\x65-argcount'), 'o65', O65);
      A:= Ask(O61, '-', ['member', 'Filtered']);
      pSeq.Add((A.V = 'doubt') and TT4e3.Rx(A.Why, 'pre-1.63'), 'got=' + A.V + ' ' + A.Why);
      A:= Ask(O65, '-', ['argcount', 'uArgCount.pas', '30', '5']);
      pSeq.Add((A.V = 'doubt') and TT4e3.Rx(A.Why, 'pre-1.63'), 'got=' + A.V + ' ' + A.Why);
    end;
  finally
    TT4e3.Env('PATH', OldPath);
  end;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3x6readers');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3V163X6ReadersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3V163X6ReadersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3V163X6ReadersTest.T4e3V163X6ReadersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3V163X6ReadersCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3V163X6ReadersTest);

end.
