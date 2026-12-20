unit DLT.T2o1.Fibinv;

/// <summary>Twin of run_v161_FIBINV.ps1 (part K and part R): `repo fib-readers` on a real index of tests\fixtures\v161\FIBINV lists exactly the planted FIB$ readers (read, write, pipe, name, message, the DFM TableName) and nothing from the clean / mention units; --all adds the mention; the text summary line; --output writes the file and keeps stdout empty; the verb leaves the index byte-identical in size and mtime; no --db and no --project is exit 2; a missing --db file is exit 1.</summary>
/// <remarks>Part K builds tests\fieldrepo\FibReadersTests.dpr with the build bat (dcc64, through the dcc gate) and runs it (exit 0, fail=0, pass>0). Part R is twinned check for check (R1a, R1b x5, R1c-R1f, R2-R7). The fixture folder is indexed read-only into a scratch DB. The engine runs in-process (TDLEngine). Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_FIBINV.ps1 (parts K and R) twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1FibinvTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure O1FibinvCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.DateUtils,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e2.Common;

const
  SummaryLine = 'readers: 6 (write 1, read 1, pipe 1, name 2, message 1, mention 0)';
  ReaderCount = 6;

type
  /// <summary>The readers whose routine ends in a name (PowerShell -like "*name").</summary>
  TReaders = TArray<TJSONObject>;

/// <summary>The reader objects of a verb answer.</summary>
function ReadersOf(pDoc: TJSONValue): TReaders;
begin
  Result:= nil;
  if pDoc = nil then
    Exit;
  var A: TJSONValue:= pDoc.FindValue('readers');
  if A is TJSONArray then
    for var V: TJSONValue in TJSONArray(A) do
      if V is TJSONObject then
        Result:= Result + [TJSONObject(V)];
end;

/// <summary>A string field; empty when absent.</summary>
function FieldOf(pO: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  var V: TJSONValue:= pO.FindValue(pKey);
  if V is TJSONString then
    Result:= TJSONString(V).Value;
end;

/// <summary>An array field joined by commas; empty when absent.</summary>
function ListOf(pO: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  var V: TJSONValue:= pO.FindValue(pKey);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + (if Result = '' then '' else ',') + E.Value;
end;

/// <summary>The readers whose routine ends with the name.</summary>
function ByRoutine(const pAll: TReaders; const pName: string): TReaders;
begin
  Result:= nil;
  for var R: TJSONObject in pAll do
    if FieldOf(R, 'routine').EndsWith(pName, True) then
      Result:= Result + [R];
end;

/// <summary>The readers of a file name pattern: the path ends with the name.</summary>
function ByFile(const pAll: TReaders; const pName: string): TReaders;
begin
  Result:= nil;
  for var R: TJSONObject in pAll do
    if FieldOf(R, 'file').EndsWith('\' + pName, True) then
      Result:= Result + [R];
end;

procedure TDLT2o1FibinvTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2ofibinv');
  try
    var KBat: string:= TDLPaths.Repo('build\_build_fieldrepo_fibreaders_tests_local.bat');
    var KBin: string:= Fx.P('FibReadersTests.exe');
    var KOk: Boolean:= False;
    var KDetail: string:= 'build script missing: ' + KBat;
    if TFile.Exists(KBat) then
    begin
      var KB: TDLProcResult:= TT4eDcc.RunRepoBat(KBat, [Fx.Work]);
      if not TT4eDcc.BuildOk(KB.Both, ['BUILD_EXITCODE=0'], '\[dcc\w*\] Error|Error: E\d+') then
        KDetail:= 'the test runner did not build'
      else if not TFile.Exists(KBin) then
        KDetail:= 'test exe not found: ' + KBin
      else
      begin
        var KRun: TDLProcResult:= TT4e2.RunExe(KBin, [], Fx.Work);
        var KSum: string:= TT4e2.LastLine(KRun.StdOut, '^SUMMARY ');
        KOk:= (KRun.ExitCode = 0) and (KSum <> '') and TT4e2.Rx(KSum, 'fail=0\b') and not TT4e2.Rx(KSum, 'pass=0\b');
        KDetail:= KSum;
      end;
    end;
    FRec.Add('K unit tests', KOk, KDetail);
    var Db: string:= Fx.P('fibinv-fixture.sqlite');
    var Ix: TDLRunResult:= TDLEngine.Run(['index', TDLPaths.Repo('tests\fixtures\v161\FIBINV'), '--db', Db], Fx.Work);
    var Fix: Boolean:= (Ix.ExitCode = 0) and TFile.Exists(Db);
    FRec.Add('the fixture indexes', Fix, 'exit=' + IntToStr(Ix.ExitCode));
    if not Fix then
      Exit;  // the runner stops at a fixture that did not index (FAIL, exit 1): the later checks are not reached
    var SizeBefore: Int64:= TFile.GetSize(Db);
    var TimeBefore: TDateTime:= TFile.GetLastWriteTimeUtc(Db);

    var J: TDLRunResult:= TDLEngine.Run(['repo', 'fib-readers', '--db', Db, '--json'], Fx.Work);
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(J.StdOut);
    try
      FRec.Add('R1a exit 0 + JSON', (J.ExitCode = 0) and (Doc <> nil), 'exit=' + IntToStr(J.ExitCode) + ' out=' + J.StdOut);
      var R: TReaders:= ReadersOf(Doc);
      var Want: TArray<TArray<string>>:= [['TReaderA.LoadSql', 'read'], ['TReaderA.SaveSql', 'write'], ['PipeSpec', 'pipe'], ['GeneratorSql', 'name'], ['FailNoRow', 'message']];
      for var W: TArray<string> in Want do
      begin
        var Hit: TReaders:= ByRoutine(R, W[0]);
        FRec.Add('R1b ' + W[0] + ' is ' + W[1], (Length(Hit) = 1) and (ListOf(Hit[0], 'classes') = W[1]), 'hits=' + IntToStr(Length(Hit)));
      end;
      var Dfm: TReaders:= ByFile(R, 'uFbForm.dfm');
      FRec.Add('R1c DFM TableName is a name reader', (Length(Dfm) = 1) and (ListOf(Dfm[0], 'classes') = 'name') and (ListOf(Dfm[0], 'tables') = 'FIB$FIELDS_INFO') and
        (FieldOf(Dfm[0], 'routine') = 'FbForm.tblFields.TableName'), 'hits=' + IntToStr(Length(Dfm)));
      var Clean: Integer:= Length(ByFile(R, 'uFbClean.pas')) + Length(ByFile(R, 'uFbMention.pas'));
      FRec.Add('R1d nothing from uFbClean / uFbMention', Clean = 0, IntToStr(Clean));
      var Counts: TJSONValue:= (if Doc = nil then nil else Doc.FindValue('counts.readers'));
      var Capped: TJSONValue:= (if Doc = nil then nil else Doc.FindValue('capped'));
      FRec.Add('R1e exactly 6 readers, not capped', (Length(R) = ReaderCount) and (Counts <> nil) and (Counts.Value = IntToStr(ReaderCount)) and ((Capped = nil) or (Capped is TJSONFalse)), 'count=' + IntToStr(Length(R)));
      var Save: TReaders:= ByRoutine(R, 'TReaderA.SaveSql');
      FRec.Add('R1f tables of the write reader', (Length(Save) > 0) and (ListOf(Save[0], 'tables') = 'FIB$FIELDS_INFO'), 'hits=' + IntToStr(Length(Save)));
    finally
      Doc.Free;
    end;

    var A: TDLRunResult:= TDLEngine.Run(['repo', 'fib-readers', '--db', Db, '--json', '--all'], Fx.Work);
    var AllDoc: TJSONValue:= TJSONObject.ParseJSONValue(A.StdOut);
    try
      var Men: TReaders:= ByFile(ReadersOf(AllDoc), 'uFbMention.pas');
      FRec.Add('R2 --all adds the mention', (AllDoc <> nil) and (Length(Men) = 1) and (ListOf(Men[0], 'classes') = 'mention'), A.StdOut);
    finally
      AllDoc.Free;
    end;

    var T: TDLRunResult:= TDLEngine.Run(['repo', 'fib-readers', '--db', Db], Fx.Work);
    var HasLine: Boolean:= False;
    for var L: string in T.OutLines do
      if L = SummaryLine then
        HasLine:= True;
    FRec.Add('R3 text summary', (T.ExitCode = 0) and HasLine, T.StdOut);

    var OutFile: string:= Fx.P('report.txt');
    var Q: TDLRunResult:= TDLEngine.Run(['repo', 'fib-readers', '--db', Db, '--output', OutFile], Fx.Work);
    var InFile: Boolean:= False;
    if TFile.Exists(OutFile) then
      for var L: string in TFile.ReadAllLines(OutFile) do
        if L = SummaryLine then
          InFile:= True;
    FRec.Add('R4 --output writes the file', (Q.ExitCode = 0) and (Length(Q.OutLines) = 0) and InFile, 'stdout lines=' + IntToStr(Length(Q.OutLines)));

    FRec.Add('R5 index unchanged (size + mtime)', (TFile.GetSize(Db) = SizeBefore) and (CompareDateTime(TFile.GetLastWriteTimeUtc(Db), TimeBefore) = 0), 'size ' + IntToStr(SizeBefore) + '/' + IntToStr(TFile.GetSize(Db)));
    var N6: TDLRunResult:= TDLEngine.Run(['repo', 'fib-readers'], Fx.Work);
    FRec.Add('R6 no --db / --project -> exit 2', N6.ExitCode = 2, 'exit=' + IntToStr(N6.ExitCode));
    var N7: TDLRunResult:= TDLEngine.Run(['repo', 'fib-readers', '--db', Fx.P('missing.sqlite')], Fx.Work);
    FRec.Add('R7 missing --db file -> exit 1', N7.ExitCode = 1, 'exit=' + IntToStr(N7.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2o1FibinvTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1FibinvTest.O1FibinvCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1FibinvCheck', ['K unit tests', 'the fixture indexes', 'R1a exit 0 + JSON', 'R1b TReaderA.LoadSql is read', 'R1b TReaderA.SaveSql is write', 'R1b PipeSpec is pipe',
    'R1b GeneratorSql is name', 'R1b FailNoRow is message', 'R1c DFM TableName is a name reader', 'R1d nothing from uFbClean / uFbMention', 'R1e exactly 6 readers, not capped',
    'R1f tables of the write reader', 'R2 --all adds the mention', 'R3 text summary', 'R4 --output writes the file', 'R5 index unchanged (size + mtime)',
    'R6 no --db / --project -> exit 2', 'R7 missing --db file -> exit 1']);
  TDUnitX.RegisterTestFixture(TDLT2o1FibinvTest);

end.
