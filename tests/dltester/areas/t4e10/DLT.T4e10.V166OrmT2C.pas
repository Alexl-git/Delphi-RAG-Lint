unit DLT.T4e10.V166OrmT2C;

/// <summary>Twin of run_v166_ORMT2_C.ps1: 1.66 lane ORMT2-C (ORM redo T11), `repo gen-orm-tests` writes per table a DUnitX unit Test.BinRoundTrip.&lt;T&gt;.pas that fills every stored column, sends the object through BinWrite / BinRead (DB-RAD regions 18 / 19) and compares column by column (FirstDiff names the first column that differs), plus the TDate / TTime cast fix of regions 10 / 11 of uDT. Fixture: BINALL, EN, DT, NOCOL and WEIRD (a column type without a Binary form). A1-A8 (flag refusal, dry run, apply, golden file, FirstDiff covers every written column, WEIRD skipped, idempotent, 7-bit ASCII + CRLF), F1, R1-R3 (compile with the stubs of tests\fieldrepo\ormgen and DUnitX, run OrmBinTestsRun, the mutant whose BinRead skips TITLE fails naming it).</summary>
/// <remarks>The repository is made through DLT.T3s10.Common TT10.MakeRepo, every engine call is a spawned engine, unit text is Windows-1252. Both dcc64 calls (R1, mutant) go through TT4e10.GatedBat. The runner's -SkipCompile switch is off in the battery and not twinned. 13 checks -> 13 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_ORMT2_C.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V166OrmT2CTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10OrmT2CCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s10.Common,
  DLT.T4e10.Common;

const
  C_A1 = 'A1 without --tests-dir: exit 1, the message names the flag';
  C_A2 = 'A2 a dry run lists the four new units and writes nothing';
  C_A3 = 'A3 --apply writes the four units and lists them under add to project';
  C_A4 = 'A4 the BINALL test unit equals the golden file';
  C_A5 = 'A5 FirstDiff and the control cover every column BinWrite writes, in its order';
  C_A6 = 'A6 WEIRD: no unit, the skipped line names the column and its type';
  C_A7 = 'A7 a second --apply writes nothing';
  C_A8 = 'A8 the generated units are 7-bit ASCII with CRLF';
  C_F1 = 'F1 regions 10 / 11 of uDT cast TDate / TTime to TDateTime';
  C_R1A = 'R1a the generated units and test units compile with the stubs and DUnitX';
  C_R1B = 'R1b no compiler hint or warning in the test units or uDT';
  C_R2 = 'R2 every generated test passes (31), the Component round trip of BINALL too';
  C_R3 = 'R3 a BinRead without its last column fails the filled round trip, naming TITLE';
  STAMP = '2026-12-04T00:00:00Z';
  FIELD_ROWS = 24;
  WRITTEN_COLS = 16;
  TABLES = 'BINALL,EN,DT,NOCOL,WEIRD';
  ASCII_MAX = 127;

function Ids: TArray<string>;
begin
  Result:= [C_A1, C_A2, C_A3, C_A4, C_A5, C_A6, C_A7, C_A8, C_F1, C_R1A, C_R1B, C_R2, C_R3];
end;

function Rg(const pText, pId: string): string;
begin
  Result:= TT10.Region(pText, pId, 'DB-RAD');
end;

function Grp(pM: TMatch; pN: Integer): string;
begin
  Result:= (if pM.Groups.Count > pN then pM.Groups[pN].Value else '');
end;

function CellRows: string;
begin
  var Cols: TArray<TArray<string>>:= [['AMOUNT', 'TBcd', 'AsFMTBCD'], ['BIG', 'Int64', 'AsLargeInt'], ['BLOB', 'TBytes', 'AsBytes'],
    ['FLAG', 'Boolean', 'AsBoolean'], ['IMAGE', 'TABZMemoryStream', 'AsBlob'], ['LINES', 'TStringList', 'AsString'],
    ['MOMENT', 'TDateTime', 'AsDateTime'], ['PIC', 'TPicture', 'AsBlob'], ['RATE', 'Double', 'AsFloat'], ['SMALL', 'SmallInt', 'AsSmallInt'],
    ['STAMP', 'TSQLTimeStamp', 'AsSQLTimeStamp'], ['STAMPZ', 'TSQLTimeStampOffset', 'AsSQLTimeStampOffset'], ['TINY', 'Byte', 'AsByte'],
    ['TITLE', 'string', 'AsString']];
  Result:= TT10.FieldA('BINALL', 'ID', 'Integer', 'AsInteger', 'true', 'false', '', '', '') +
    TT10.FieldA('BINALL', 'STATUS', 'TOrderStatus', 'AsByte', 'false', 'true', 'TOrderStatus', '', '');
  for var C: TArray<string> in Cols do
    Result:= Result + TT10.FieldA('BINALL', C[0], C[1], C[2], 'false', 'false', '', '', '');  // dl:ok concat-in-loop@8a22 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
  Result:= Result + TT10.FieldA('EN', 'ID', 'Integer', 'AsInteger', 'true', 'false', '', '', '') +
    TT10.FieldA('EN', 'STATUS', 'TOrderStatus', 'AsByte', 'false', 'true', 'TOrderStatus', '', '') +
    TT10.FieldA('DT', 'ID', 'Integer', 'AsInteger', 'true', 'false', '', '', '') + TT10.FieldA('DT', 'CLOCK', 'TTime', 'AsTime', 'false', 'false', '', '', '') +
    TT10.FieldA('DT', 'DAY', 'TDate', 'AsDate', 'false', 'false', '', '', '') +
    TT10.FieldA('NOCOL', 'ONLYCALC', 'string', 'AsString', 'false', 'false', '', '', '').Replace('ISCALCULATED=false', 'ISCALCULATED=true') +
    TT10.FieldA('WEIRD', 'ID', 'Integer', 'AsInteger', 'true', 'false', '', '', '') + TT10.FieldA('WEIRD', 'ODD', 'TFooBar', 'AsString', 'false', 'false', '', '', '');
end;

function JoinMatches(const pText, pPattern: string; pBoth: Boolean): string;
begin
  Result:= '';
  for var M: TMatch in TRegEx.Matches(pText, pPattern) do
    Result:= Result + (if Result = '' then '' else ',') + M.Groups[1].Value + (if pBoth then Grp(M, 2) else '');
end;

function Compile(const pWork, pTag, pUnitPath, pDpr, pBin: string): TDLProcResult;
begin
  TDirectory.CreateDirectory(pBin);
  Result:= TT4e10.GatedBat(pWork, 'compile-' + pTag + '.bat', ['dcc64 -B -Q -NU"' + pBin + '" -E"' + pBin + '" -U"' + pUnitPath +
    '" -NSSystem;Winapi;System.Win;Data;Vcl "' + pDpr + '"']);
end;

function CoverChecks(const pU, pT: string): string;
begin
  var Wr: TMatch:= TRegEx.Match(Rg(pU, '19'), '(?s)BinWrite\(AWriter: TMicBinaryWriter\);\r\nbegin\r\n(.*?)\r\nend;');
  var W: string:= JoinMatches(Grp(Wr, 1), '(?m)^  AWriter\.\w+\((?:Double\()?f(\w+)', False);
  var Fd: string:= TRegEx.Match(pT, '(?s)function TOrmFixture\w+\.FirstDiff\(.*?\nend;').Value;
  var SameCols: string:= JoinMatches(Fd, '(?m)^(?:  Same:= \[|    )\S*?pA\.(\w+)', False);
  var Names: string:= '';
  for var M: TMatch in TRegEx.Matches(TRegEx.Match(pT, '(?s)COLUMN_NAMES: TArray<string> = \[(.*?)\];').Groups[1].Value, '''(\w+)''') do
    Names:= Names + (if Names = '' then '' else ',') + M.Groups[1].Value;
  var D: string:= (if SameCols = Names then SameCols else 'mismatch,' + SameCols);
  var Cc: string:= TRegEx.Match(pT, '(?s)procedure TBinRoundTripBINALLTests\.FirstDiffNamesEachColumn;.*?\nend;').Value;
  var C: string:= JoinMatches(Cc, '(?m)^    (?:Assert\.AreEqual\(''(\w+)'', FirstDiff\w*\(A, B\)\)|Expect\(''(\w+)''\));\r$', True);
  Result:= (if (TRegEx.Matches(W, ',').Count = WRITTEN_COLS - 1) and (W = D) and (W = C) then '' else 'w=' + W + ' d=' + D + ' c=' + C);
end;

procedure ApplyChecks(pRec: TC4Rec; pFx: TC4Fx; const pRp, pTd, pO, pGolden: string; out pT: string);  // dl:ok data-clump@093e -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: the same argument group is the runner command line, repeated per scenario
begin
  var Names: TArray<string>:= ['Test.BinRoundTrip.BINALL.pas', 'Test.BinRoundTrip.EN.pas', 'Test.BinRoundTrip.DT.pas', 'Test.BinRoundTrip.NOCOL.pas'];
  var R: TOrmRun:= TT10.Run(pFx, ['repo', 'gen-orm-tests', '--stream-form', 'both', '--repo', pRp, '--table', TABLES]);
  pRec.Add(C_A1, (R.Code = 1) and C4Rx(R.Out, '--tests-dir'), R.Out);
  R:= TT10.Run(pFx, ['repo', 'gen-orm-tests', '--stream-form', 'both', '--repo', pRp, '--tests-dir', pTd, '--table', TABLES]);
  var NewCnt: Integer:= 0;
  for var N: string in Names do
    if C4Rx(R.Out, '(?m)^new .*' + TRegEx.Escape(N) + '$') then
      Inc(NewCnt);
  pRec.Add(C_A2, (R.Code = 0) and (NewCnt = 4) and (Length(TDirectory.GetFileSystemEntries(pTd)) = 0) and  // dl:ok magic-literal@d23a -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    C4Rx(R.Out, 'repo gen-orm-tests: 7 new, 0 changed, 0 unchanged, 2 skipped; dry run'), R.Out);
  R:= TT10.Run(pFx, ['repo', 'gen-orm-tests', '--stream-form', 'both', '--repo', pRp, '--tests-dir', pTd, '--table', TABLES, '--apply', '--no-backup']);
  var Present: Integer:= 0;
  var Added: Integer:= 0;
  for var N: string in Names do
  begin
    if TFile.Exists(TPath.Combine(pTd, N)) then
      Inc(Present);
    if C4Rx(R.Out, '(?m)^add to project: .*' + TRegEx.Escape(N) + '$') then
      Inc(Added);
  end;
  pRec.Add(C_A3, (R.Code = 0) and (Present = 4) and (Added = 4) and C4Rx(R.Out, 'repo gen-orm-tests: 7 new, 0 changed, 0 unchanged, 2 skipped; 7 written'), R.Out);  // dl:ok magic-literal@d40c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Tb: string:= TPath.Combine(pTd, 'Test.BinRoundTrip.BINALL.pas');
  pT:= (if TFile.Exists(Tb) then TT10.ReadText(Tb) else '');
  var Gf: string:= TPath.Combine(pGolden, 'Test.BinRoundTrip.BINALL.golden.txt');
  var G: string:= (if TFile.Exists(Gf) then TT10.ReadText(Gf) else '<no golden file>');
  pRec.Add(C_A4, pT = G, 'diff ' + Tb + ' against ' + Gf);
  var Cover: string:= CoverChecks(TT10.ReadText(TPath.Combine(pO, 'uBINALL.PAS')), pT);
  pRec.Add(C_A5, Cover = '', Cover);
  pRec.Add(C_A6, (not TFile.Exists(TPath.Combine(pTd, 'Test.BinRoundTrip.WEIRD.pas'))) and
    C4Rx(R.Out, '(?m)^skipped .*Test\.BinRoundTrip\.WEIRD\.pas: column ODD has no Binary form \(VAR_TYPE TFooBar\)'), R.Out);
  var H1: string:= '';
  for var N: string in Names do
    H1:= H1 + TT10.Hash(TPath.Combine(pTd, N)) + ',';
  R:= TT10.Run(pFx, ['repo', 'gen-orm-tests', '--stream-form', 'both', '--repo', pRp, '--tests-dir', pTd, '--table', TABLES, '--apply', '--no-backup']);
  var H2: string:= '';
  for var N: string in Names do
    H2:= H2 + TT10.Hash(TPath.Combine(pTd, N)) + ',';
  pRec.Add(C_A7, (R.Code = 0) and C4Rx(R.Out, 'repo gen-orm-tests: 0 new, 0 changed, 7 unchanged, 2 skipped') and (H1 = H2), R.Out);
  var Bad: string:= '';
  for var N: string in Names do
  begin
    var F: string:= TPath.Combine(pTd, N);
    var Isbad: Boolean:= not TFile.Exists(F);
    if not Isbad then
    begin
      var B: TBytes:= TFile.ReadAllBytes(F);
      for var X: Byte in B do
        if X > ASCII_MAX then
          Isbad:= True;
      Isbad:= Isbad or TRegEx.IsMatch(TEncoding.ASCII.GetString(B), '(?<!\r)\n');
    end;
    if Isbad then
      Bad:= Bad + N + ', ';
  end;
  pRec.Add(C_A8, Bad = '', Bad);
end;

procedure CompileChecks(pRec: TC4Rec; pFx: TC4Fx; const pStubs, pO, pTd, pU: string);  // dl:ok data-clump@8f5a -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: the same argument group is the runner command line, repeated per scenario
begin
  var Dpr: string:= TPath.Combine(pStubs, 'OrmBinTestsRun.dpr');
  var Bin: string:= pFx.P('bin');
  var B: TDLProcResult:= Compile(pFx.Work, 'run', pStubs + ';' + pO + ';' + pTd, Dpr, Bin);  // dl:ok duplicate-code@98fb -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  var Built: Boolean:= C4Rx(B.StdOut, 'BUILD_EXITCODE=0');
  var Errs: string:= '';
  var Gmsg: Integer:= 0;
  for var L: string in TT4e10.Lines(B.StdOut) do
  begin
    if C4Rx(L, 'Error|Fatal') and (Length(Errs) < 800) then  // dl:ok magic-literal@4cff, large-magic-number@4cff -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      Errs:= Errs + L + ' | ';
    if C4Rx(L, '(Test\.BinRoundTrip\.\w+|uDT)\.pas\(\d+\).*(Hint|Warning)') then
      Inc(Gmsg);
  end;
  pRec.Add(C_R1A, Built, Errs);
  pRec.Add(C_R1B, Built and (Gmsg = 0), Gmsg.ToString + ' hint/warning lines');
  var Exe: string:= TPath.Combine(Bin, 'OrmBinTestsRun.exe');
  if TFile.Exists(Exe) then
  begin
    var Rn: TDLProcResult:= TDLProcess.Run(Exe, [], Bin);
    pRec.Add(C_R2, C4Rx(Rn.Both, '(?m)^31 passed, 0 failed\r?$') and TT10.ReadText(TPath.Combine(pTd, 'Test.BinRoundTrip.BINALL.pas')).Contains('procedure ComponentRoundTrip'),
      TT4e10.Tail(Rn.Both, 6));  // dl:ok magic-literal@8b50 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  end
  else
    pRec.Add(C_R2, False, 'OrmBinTestsRun built: ' + Exe);
  // the mutant: BinRead of BINALL forgets its last column (TITLE)
  var Mo: string:= pFx.P('mutant');
  TDirectory.CreateDirectory(Mo);
  var Mu: string:= TRegEx.Replace(pU, '(?m)^  fTITLE\s*:= AReader\.ReadUStr\(''TITLE''\);\r\n', '');
  TT10.WriteText(TPath.Combine(Mo, 'uBINALL.PAS'), Mu);
  var Mbin: string:= pFx.P('mbin');
  var Mb: TDLProcResult:= Compile(pFx.Work, 'mutant', pStubs + ';' + Mo + ';' + pO + ';' + pTd, Dpr, Mbin);
  var Mexe: string:= TPath.Combine(Mbin, 'OrmBinTestsRun.exe');
  if (Mu <> pU) and C4Rx(Mb.StdOut, 'BUILD_EXITCODE=0') and TFile.Exists(Mexe) then
  begin
    var Mr: TDLProcResult:= TDLProcess.Run(Mexe, [], Mbin);
    pRec.Add(C_R3, (Mr.ExitCode <> 0) and C4Rx(Mr.Both, 'FilledRoundTrip') and C4Rx(Mr.Both, 'first column that differs: TITLE'), TT4e10.Tail(Mr.Both, 6));  // dl:ok magic-literal@89df -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  end
  else
    pRec.Add(C_R3, False, 'the mutant was built: changed=' + (Mu <> pU).ToString + ' ' + TT4e10.Tail(Mb.StdOut, 4));  // dl:ok magic-literal@b856 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
end;

procedure TDLT4e10V166OrmT2CTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e10ormt2c');
  var Mine: TArray<string>:= Ids;
  try
    try
      var Stubs: string:= TDLPaths.Repo('tests\fieldrepo\ormgen');
      var Rp: string:= TT10.MakeRepo(Fx, CellRows, FIELD_ROWS, STAMP);
      var O: string:= Fx.P('orm');
      TDirectory.CreateDirectory(O);
      var R: TOrmRun:= TT10.Run(Fx, ['repo', 'gen-orm', '--stream-form', 'both', '--repo', Rp, '--code-dir', O, '--table', 'BINALL,EN,DT,NOCOL', '--apply', '--no-backup']);
      if (R.Code <> 0) or (not TFile.Exists(TPath.Combine(O, 'uDT.PAS'))) then
        raise ET4e10.Create('gen-orm failed: ' + R.Out);
      var Td: string:= Fx.P('tests');
      TDirectory.CreateDirectory(Td);
      var T: string;
      ApplyChecks(FRec, Fx, Rp, Td, O, TPath.Combine(Stubs, 'golden'), T);
      var U: string:= TT10.ReadText(TPath.Combine(O, 'uBINALL.PAS'));
      var Ud: string:= TT10.ReadText(TPath.Combine(O, 'uDT.PAS'));
      var R10: string:= Rg(Ud, '10');
      var R11: string:= Rg(Ud, '11');
      FRec.Add(C_F1, R10.Contains('StreamOut(Result, AStream, TDateTime(fCLOCK));') and R10.Contains('StreamOut(Result, AStream, TDateTime(fDAY));') and
        R11.Contains('StreamIn(Result, AStream, TDateTime(fCLOCK));') and R11.Contains('StreamIn(Result, AStream, TDateTime(fDAY));'), R10 + ' ' + R11);
      CompileChecks(FRec, Fx, Stubs, O, Td, U);
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Mine, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e10V166OrmT2CTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V166OrmT2CTest.TT4e10OrmT2CCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10OrmT2CCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V166OrmT2CTest);

end.
