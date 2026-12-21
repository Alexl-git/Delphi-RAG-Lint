unit DLT.T4fs18.V156G51;

/// <summary>Twin of run_v156_G51.ps1: `import-coverage` and `ask risk` (gap G-51) on the fixture tests\fixtures\g51 (Calc.pas and a DelphiCodeCoverage EMMA coverage.xml). Import: 5 records, 3 matched, 2 unmatched records, 1 unmatched file, the sidecar keeps all 5 records. Risk: score = cc^2 * (1-cov)^3 + cc, hand computed (Branchy 42.000, Middling 12.192, Untracked 6.000, Simple 1.000), ranked in that order; four positive controls (Branchy covered fully, a comparer that rejects a table one score off, an index without a sidecar, a file that is no coverage report).</summary>
/// <remarks>14 checks as the runner (1:1). The runner's -ExpectRed arm (the engine is the BASE engine: the verb and the question must be refused) is the two SKIP-arm checks "RED ...": they run only when DLTESTER_V156_BASE_EXE names a base engine, else the test passes with a SKIP note. Every engine call is a spawned process on scratch DBs (the sidecar lands next to the scratch DB). Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_G51.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18V156G51Test = class
  strict private
    FRec: TC4Rec;
    FSkipRed: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18G51Check(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.IOUtils,
  System.JSON,
  System.Math,
  DLT.DotExe,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs18.H3Common;

const
  RedVerbId = 'RED import-coverage is not a verb of the base engine';
  RedAskId = 'RED ask risk refused as unknown question';
  BaseEnv = 'DLTESTER_V156_BASE_EXE';
  ScoreTol = 0.001;
  HandBranchy = 42.0;
  HandMiddling = 12.192;
  HandUntracked = 6.0;
  HandSimple = 1.0;
  BranchyFull = 6.0;
  MiddlingNoCov = 20.0;
  NoNumber = -1.0E9;

type
  TWant = record
    Name: string;
    Score: Double;
  end;

function Want(const pName: string; pScore: Double): TWant;
begin
  Result.Name:= pName;
  Result.Score:= pScore;
end;

function ShortName(const pName: string): string;
begin
  var P: TArray<string>:= pName.Split(['.']);
  Result:= if Length(P) > 0 then P[High(P)] else pName;
end;

function Num(const pText: string): Double;
begin
  Result:= StrToFloatDef(pText, NoNumber, TFormatSettings.Invariant);
end;

{ Import-Csv: the first record names the columns; quoted fields may hold commas, quotes ("") and line breaks. }
function CsvRows(const pText: string): TObjectList<TH3Row>;
begin
  Result:= TObjectList<TH3Row>.Create(True);
  var Recs: TList<TArray<string>>:= TList<TArray<string>>.Create;
  try
    var Cur: TArray<string>:= nil;
    var Field: string:= '';
    var Quoted: Boolean:= False;
    var AnyChar: Boolean:= False;
    var I: Integer:= 1;
    while I <= Length(pText) do
    begin
      var C: Char:= pText[I];
      if Quoted then
      begin
        if C <> '"' then
          Field:= Field + C  // dl:ok concat-in-loop@e65b -- REVIEWED 2026-12-09 DTEST4F: char-by-char CSV field of a few-line file
        else if (I < Length(pText)) and (pText[I + 1] = '"') then
        begin
          Field:= Field + '"';  // dl:ok concat-in-loop@daf9 -- REVIEWED 2026-12-09 DTEST4F: char-by-char CSV field of a few-line file
          Inc(I);
        end
        else
          Quoted:= False;
      end
      else if C = '"' then
      begin
        Quoted:= True;
        AnyChar:= True;
      end
      else if C = ',' then
      begin
        Cur:= Cur + [Field];
        Field:= '';
        AnyChar:= True;
      end
      else if (C = #13) or (C = #10) then
      begin
        if (C = #13) and (I < Length(pText)) and (pText[I + 1] = #10) then
          Inc(I);
        if AnyChar or (Field <> '') or (Length(Cur) > 0) then
        begin
          Cur:= Cur + [Field];
          Recs.Add(Cur);
        end;
        Cur:= nil;
        Field:= '';
        AnyChar:= False;
      end
      else
      begin
        Field:= Field + C;  // dl:ok concat-in-loop@ad71 -- REVIEWED 2026-12-09 DTEST4F: char-by-char CSV field of a few-line file
        AnyChar:= True;
      end;
      Inc(I);
    end;
    if AnyChar or (Field <> '') or (Length(Cur) > 0) then
    begin
      Cur:= Cur + [Field];
      Recs.Add(Cur);
    end;
    for var K: Integer:= 1 to Recs.Count - 1 do
    begin
      var Row: TH3Row:= TH3Row.Create(TIStringComparer.Ordinal);
      Result.Add(Row);
      for var J: Integer:= 0 to High(Recs[0]) do
        if J < Length(Recs[K]) then
          Row.AddOrSetValue(Recs[0][J], Recs[K][J]);
    end;
  finally
    Recs.Free;
  end;
end;

function ReadRisk(const pOut: string): TObjectList<TH3Row>;
begin
  var Csv: string:= TH3.Newest(pOut, 'risk.csv');
  Result:= if Csv = '' then TObjectList<TH3Row>.Create(True) else CsvRows(TFile.ReadAllText(Csv, TEncoding.UTF8));
end;

function ScoresMatch(pRows: TObjectList<TH3Row>; const pWant: array of TWant): Boolean;
begin
  if pRows.Count <> Length(pWant) then
    Exit(False);
  for var I: Integer:= 0 to High(pWant) do
  begin
    if not TH3.Eq(ShortName(TH3.Cell(pRows[I], 'routine')), pWant[I].Name) then
      Exit(False);
    if Abs(Num(TH3.Cell(pRows[I], 'score')) - pWant[I].Score) > ScoreTol then
      Exit(False);
  end;
  Result:= True;
end;

function RowsText(pRows: TObjectList<TH3Row>): string;
begin
  Result:= '';
  for var R: TH3Row in pRows do
    Result:= Result + (if Result = '' then '' else ' ') + TH3.Cell(R, 'rank') + ':' + TH3.Cell(R, 'routine') + '=' + TH3.Cell(R, 'score');
end;

function Ask(pFx: TC4Fx; const pExe, pDb, pOut: string): TDLProcResult;
begin
  Result:= TH3.Go(pFx, pExe, ['ask', 'risk', '--target', 'project', '--db', TT4fDb.Guard(pDb), '--plain', '--out-root', pOut]);
end;

function ImportCov(pFx: TC4Fx; const pExe, pDb: string; const pArgs: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['import-coverage'];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= TH3.Go(pFx, pExe, A + ['--db', TT4fDb.Guard(pDb)]);
end;

function EmitterOf(const pOut: string; out pHolder: TJSONValue): TJSONValue;
begin
  pHolder:= nil;
  Result:= nil;
  var M: string:= TH3.Newest(pOut, 'meta.json');
  if M = '' then
    Exit;
  pHolder:= TH3.ParseJson(TFile.ReadAllText(M, TEncoding.UTF8));
  Result:= TH3.Get(pHolder, 'emitter');
end;

procedure TDLT4fs18V156G51Test.SetupFixture;  // dl:ok cyclomatic-complexity@7bce -- REVIEWED 2026-12-09 DTEST4F: one setup routine = the runner script top to bottom (check-for-check parity)
begin
  FRec:= TC4Rec.Create;
  var Base: string:= GetEnvironmentVariable(BaseEnv);
  FSkipRed:= (Base = '') or not TFile.Exists(Base);
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-g51');
  var OldDot: string:= GetEnvironmentVariable('DRAGLINT_DOT');
  var DotPath: string:= DotExe;
  if DotPath <> '' then
    SetEnvironmentVariable('DRAGLINT_DOT', PChar(DotPath));  // the spawned engines draw with Graphviz, as the runner's environment does
  try
    var Exe: string:= TT3.Exe;
    var FxDir: string:= TDLPaths.Repo('tests\fixtures\g51');
    var Xml: string:= TPath.Combine(FxDir, 'coverage.xml');
    var Db: string:= TT4fDb.Guard(Fx.P('g51.sqlite'));
    var IndexFixture: TProc<string>:= procedure(pDb: string)
      begin
        var Ix: TDLProcResult:= TH3.Index(Fx, Exe, FxDir, pDb);
        if Ix.ExitCode <> 0 then
          raise EInOutError.Create('index failed: ' + Ix.Both);
      end;
    IndexFixture(Db);

    // ---- import ----
    var R: TDLProcResult:= ImportCov(Fx, Exe, Db, ['--in', Xml, '--json']);
    FRec.Add('import: the canonical --in spelling works as --file does', R.ExitCode = 0, R.Both);
    R:= ImportCov(Fx, Exe, Db, ['--file', Xml, '--json']);
    FRec.Add('import exits 0', R.ExitCode = 0, R.Both);
    var JText: string:= R.StdOut;
    var Brace: Integer:= JText.IndexOf('{');
    var J: TJSONValue:= if Brace >= 0 then TH3.ParseJson(JText.Substring(Brace)) else nil;
    try
      FRec.Add('import counts: 5 records, 3 matched, 2 unmatched records, 1 indexed routine without a record',
        (J <> nil) and (TH3.IntOf(TH3.Get(J, 'records'), -1) = 5) and (TH3.IntOf(TH3.Get(J, 'matched'), -1) = 3)  // dl:ok magic-literal@a178 -- REVIEWED 2026-12-09 DTEST4F: the runner's own expected counts (5 records, 3 matched, 2 unmatched, 1 without record)
        and (TH3.IntOf(TH3.Get(J, 'unmatched_records'), -1) = 2) and (TH3.IntOf(TH3.Get(J, 'indexed_routines_without_record'), -1) = 1), R.Both);
      FRec.Add('unmatched file is named: Ghost.pas', (J <> nil) and TH3.ArrContains(TH3.Get(J, 'unmatched_files'), 'Ghost.pas'), R.Both);
      var Names: string:= TH3.ArrJoin(TH3.Get(J, 'unmatched_routines'), ';');
      FRec.Add('unmatched records are named (TCalc.Removed, TGhost.Boo)', (J <> nil) and TH3.Rx(Names, 'TCalc\.Removed') and TH3.Rx(Names, 'TGhost\.Boo'), R.Both);
    finally
      J.Free;
    end;
    var Side: string:= Db + '.coverage.json';
    var Sj: TJSONValue:= nil;
    if TFile.Exists(Side) then
      Sj:= TH3.ParseJson(TFile.ReadAllText(Side, TEncoding.UTF8));
    try
      { v210 TAILS21B: the sidecar is coverage/2 since N23 (359af57a5, line hits); coverage/1 is only still READ }
      FRec.Add('sidecar keeps all 5 records (nothing dropped)', (Sj <> nil) and TH3.Eq(TH3.StrOf(TH3.Get(Sj, 'schema')), 'coverage/2') and (TH3.ArrCount(TH3.Get(Sj, 'routines')) = 5));  // dl:ok magic-literal@8269 -- REVIEWED 2026-12-09 DTEST4F: the runner's own expected counts
    finally
      Sj.Free;
    end;
    var T: TDLProcResult:= ImportCov(Fx, Exe, Db, ['--file', Xml]);
    FRec.Add('text output lists the unmatched file and record', TH3.Rx(T.Both, 'file Ghost\.pas') and TH3.Rx(T.Both, 'record Calc\.pas: TCalc\.Removed'), T.Both);

    // ---- risk ----
    var Wanted: TArray<TWant>:= [Want('Branchy', HandBranchy), Want('Middling', HandMiddling), Want('Untracked', HandUntracked), Want('Simple', HandSimple)];
    var O1: string:= Fx.P('r1');
    var A: TDLProcResult:= Ask(Fx, Exe, Db, O1);
    FRec.Add('ask risk exits 0', A.ExitCode = 0, A.Both);
    var Rows: TObjectList<TH3Row>:= ReadRisk(O1);
    try
      FRec.Add('risk ranking and scores equal the hand-computed table', ScoresMatch(Rows, Wanted), RowsText(Rows));
      var H1: TJSONValue;
      var E: TJSONValue:= EmitterOf(O1, H1);
      try
        FRec.Add('meta: Scored=4, WithCoverage=3, WithoutCoverage=1, CoverageImported', (E <> nil) and (TH3.IntOf(TH3.Get(E, 'Scored'), -1) = 4) and (TH3.IntOf(TH3.Get(E, 'WithCoverage'), -1) = 3)  // dl:ok magic-literal@12b0 -- REVIEWED 2026-12-09 DTEST4F: the runner's own expected counts
          and (TH3.IntOf(TH3.Get(E, 'WithoutCoverage'), -1) = 1) and TH3.IsTrue(TH3.Get(E, 'CoverageImported')), if E <> nil then E.ToJSON else '');
      finally
        H1.Free;
      end;
      var Bad: TArray<TWant>:= [Want('Branchy', HandBranchy + 1), Want('Middling', HandMiddling), Want('Untracked', HandUntracked), Want('Simple', HandSimple)];
      FRec.Add('PC-2 the score comparer rejects the table with one score changed by 1', not ScoresMatch(Rows, Bad));
    finally
      Rows.Free;
    end;

    // PC-1: cover the riskiest routine fully
    var X2: string:= Fx.P('cov-branchy-full.xml');
    TFile.WriteAllBytes(X2, TEncoding.UTF8.GetBytes(TFile.ReadAllText(Xml, TEncoding.UTF8).Replace('0% (0/8)', '100% (8/8)')));
    var R2: TDLProcResult:= ImportCov(Fx, Exe, Db, ['--file', X2]);
    var O2: string:= Fx.P('r2');
    Ask(Fx, Exe, Db, O2);
    var Rows2: TObjectList<TH3Row>:= ReadRisk(O2);
    try
      var BranchyRow: TH3Row:= nil;
      for var Q: TH3Row in Rows2 do
        if TH3.Eq(ShortName(TH3.Cell(Q, 'routine')), 'Branchy') then
        begin
          BranchyRow:= Q;
          Break;
        end;
      FRec.Add('PC-1 Branchy at 100% leaves rank 1, scores its cc (6.000); Middling is rank 1',
        (R2.ExitCode = 0) and (BranchyRow <> nil) and (StrToIntDef(TH3.Cell(BranchyRow, 'rank'), 0) > 1) and (Abs(Num(TH3.Cell(BranchyRow, 'score')) - BranchyFull) < ScoreTol)  // dl:ok boolean-expression-complexity@b520 -- REVIEWED 2026-12-09 DTEST4F: one runner check condition ported 1:1
        and (Rows2.Count > 0) and TH3.Eq(ShortName(TH3.Cell(Rows2[0], 'routine')), 'Middling'), RowsText(Rows2));
    finally
      Rows2.Free;
    end;

    // PC-3: no sidecar
    var Db3: string:= TT4fDb.Guard(Fx.P('g51-nocov.sqlite'));
    IndexFixture(Db3);
    var O3: string:= Fx.P('r3');
    Ask(Fx, Exe, Db3, O3);
    var Rows3: TObjectList<TH3Row>:= ReadRisk(O3);
    try
      var MidRow: TH3Row:= nil;
      for var Q: TH3Row in Rows3 do
        if TH3.Eq(ShortName(TH3.Cell(Q, 'routine')), 'Middling') then
        begin
          MidRow:= Q;
          Break;
        end;
      var H3: TJSONValue;
      var E3: TJSONValue:= EmitterOf(O3, H3);
      try
        FRec.Add('PC-3 no import: CoverageImported=false, WithCoverage=0, Middling scores 20.000', (E3 <> nil) and TH3.IsFalse(TH3.Get(E3, 'CoverageImported'))
          and (TH3.IntOf(TH3.Get(E3, 'WithCoverage'), -1) = 0) and (MidRow <> nil) and (Abs(Num(TH3.Cell(MidRow, 'score')) - MiddlingNoCov) < ScoreTol), if E3 <> nil then E3.ToJSON else '');
      finally
        H3.Free;
      end;
    finally
      Rows3.Free;
    end;

    // PC-4: not a report
    var NotRep: string:= Fx.P('not-a-report.xml');
    TFile.WriteAllBytes(NotRep, TEncoding.UTF8.GetBytes('<?xml version="1.0"?><project><name>x</name></project>'));
    var R4: TDLProcResult:= ImportCov(Fx, Exe, Db3, ['--file', NotRep]);
    FRec.Add('PC-4 a file that is no coverage report is refused (exit 2) and writes no sidecar', (R4.ExitCode = 2) and not TFile.Exists(Db3 + '.coverage.json'),
      'exit=' + IntToStr(R4.ExitCode) + ' ' + R4.Both);

    // the runner's -ExpectRed arm: the base engine knows neither the verb nor the question (SKIP arm without a base engine)
    if not FSkipRed then
    begin
      var Rv: TDLProcResult:= ImportCov(Fx, Base, Db, ['--file', Xml]);
      FRec.Add(RedVerbId, Rv.ExitCode <> 0, 'exit=' + IntToStr(Rv.ExitCode) + ' ' + Rv.Both);
      var Ra: TDLProcResult:= Ask(Fx, Base, Db, Fx.P('red'));
      FRec.Add(RedAskId, (Ra.ExitCode <> 0) and TH3.Rx(Ra.Both, 'unknown question'), 'exit=' + IntToStr(Ra.ExitCode) + ' ' + Ra.Both);
    end;
  finally
    SetEnvironmentVariable('DRAGLINT_DOT', (if OldDot = '' then nil else PChar(OldDot)));
    Fx.Free;
  end;
end;

procedure TDLT4fs18V156G51Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18V156G51Test.T1S18G51Check(const pId: string);
begin
  if FSkipRed and ((pId = RedVerbId) or (pId = RedAskId)) then
  begin
    Assert.Pass('SKIP ' + pId + ' (' + BaseEnv + ' names no base engine: the runner''s -ExpectRed arm)');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18G51Check', [RedVerbId, RedAskId, 'import: the canonical --in spelling works as --file does', 'import exits 0',
    'import counts: 5 records, 3 matched, 2 unmatched records, 1 indexed routine without a record', 'unmatched file is named: Ghost.pas',
    'unmatched records are named (TCalc.Removed, TGhost.Boo)', 'sidecar keeps all 5 records (nothing dropped)', 'text output lists the unmatched file and record',
    'ask risk exits 0', 'risk ranking and scores equal the hand-computed table', 'meta: Scored=4, WithCoverage=3, WithoutCoverage=1, CoverageImported',
    'PC-2 the score comparer rejects the table with one score changed by 1', 'PC-1 Branchy at 100% leaves rank 1, scores its cc (6.000); Middling is rank 1',
    'PC-3 no import: CoverageImported=false, WithCoverage=0, Middling scores 20.000', 'PC-4 a file that is no coverage report is refused (exit 2) and writes no sidecar']);
  TDUnitX.RegisterTestFixture(TDLT4fs18V156G51Test);

end.
