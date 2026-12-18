unit DLT.T170r.SqlJoin;

/// <summary>Twin of run_v167_L6_SQLJOIN.ps1 (1.67 L6-SQLJOIN): `query --text` finds SQL that is built over several statements or several concatenated
/// literals. Fixture: one unit with a SQL.Add chain, a SQL.Text concatenation, a Clear-reset run, two interleaved receivers, one Add with a literal
/// concatenation, a dynamic operand and a TMemo. Controls (single literals, --kind literal), joined rows (kind sql-joined: text, start line, owner,
/// --substring, --source sql) and over-capture guards (Clear / Open end a run, receivers never mix, nothing glued across a dynamic operand, a memo is no
/// SQL receiver).</summary>
/// <remarks>All 22 checks of the runner, one test case each (the ids are the runner's messages). Only a scratch folder is written; the index is a scratch
/// DB. Category t170r.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v167_L6_SQLJOIN.ps1 twin.</summary>
  [TestFixture]
  [Category('t170r')]
  TDLT170rSqlJoinTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SqlJoinCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;

type
  /// <summary>One `query --text --json` row of the fixture unit.</summary>
  TSqlHit = record
    Kind: string;
    Text: string;
    StartLine: Integer;
    Owner: string;
  end;

function UnitText: string;
begin
  Result:= string.Join(#13#10, ['unit uSqlJoin;', '', 'interface', '', 'uses Data.DB, FireDAC.Comp.Client, Vcl.StdCtrls;', '',
    'procedure AddChain(Q: TFDQuery);', 'procedure TextConcat(Q: TFDQuery);', 'procedure ClearReset(Q: TFDQuery);',
    'procedure Interleaved(QA, QB: TFDQuery);', 'procedure OneAddConcat(Q: TFDQuery);', 'procedure DynSplit(Q: TFDQuery; const sCol: string);',
    'procedure MemoLines(M: TMemo);', '', 'implementation', '', 'procedure AddChain(Q: TFDQuery);', 'begin', '  Q.SQL.Clear;',
    '  Q.SQL.Add(''SELECT ALPHA_COL '');', '  Q.SQL.Add(''FROM ALPHA_TAB'');', '  // a comment between two Adds keeps the run open',
    '  Q.SQL.Add(''WHERE BETA_COL IS NULL'');', '  Q.Open;', 'end;', '', 'procedure TextConcat(Q: TFDQuery);', 'begin',
    '  Q.SQL.Text := ''UPDATE GAMMA_TAB '' +', '    ''SET DELTA_COL = NULL '' +', '    ''WHERE EPS_ID = :ID'';', '  Q.ExecSQL;', 'end;', '',
    'procedure ClearReset(Q: TFDQuery);', 'begin', '  Q.SQL.Add(''SELECT ZETA_COL'');', '  Q.SQL.Add(''FROM ZETA_TAB'');', '  Q.SQL.Clear;',
    '  Q.SQL.Add(''DELETE FROM ETA_TAB'');', '  Q.SQL.Add(''WHERE THETA_COL = 1'');', '  Q.ExecSQL;', 'end;', '',
    'procedure Interleaved(QA, QB: TFDQuery);', 'begin', '  QA.SQL.Clear;', '  QB.SQL.Clear;', '  QA.SQL.Add(''SELECT IOTA_COL'');',
    '  QB.SQL.Add(''SELECT KAPPA_COL'');', '  QA.SQL.Add(''FROM IOTA_TAB'');', '  QB.SQL.Add(''FROM KAPPA_TAB'');', '  QA.Open;', '  QB.Open;', 'end;', '',
    'procedure OneAddConcat(Q: TFDQuery);', 'begin', '  Q.SQL.Add(''SELECT RHO_COL '' + ''FROM RHO_TAB'');', 'end;', '',
    'procedure DynSplit(Q: TFDQuery; const sCol: string);', 'begin', '  Q.SQL.Text := ''UPDATE MU_TAB SET '' + sCol + '' = NULL WHERE NU_ID = 1'' +',
    '    '' AND XI_FLAG = 0'';', 'end;', '', 'procedure MemoLines(M: TMemo);', 'begin', '  M.Lines.Add(''OMICRON one'');', '  M.Lines.Add(''PI two'');',
    'end;', '', 'end.']) + #13#10;
end;

/// <summary>The rows of the fixture unit for a phrase (stdout only, as the runner's 2>$null; the file_path filter of the runner).</summary>
function Hits(const pExe, pDb, pPhrase: string; const pExtra: array of string): TArray<TSqlHit>;
begin
  var Args: TArray<string>:= ['query', '--text', pPhrase, '--json', '--db', pDb];
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLProcResult:= TDLProcess.Run(pExe, Args, TPath.GetTempPath, CTimeoutMs);  // dl-hyg:ok child cwd only, nothing is written there (the tester gives each run a private TEMP)
  Result:= nil;
  if R.StdOut.Trim = '' then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  if V = nil then
    Exit;
  try
    if V is TJSONArray then
      for var I: TJSONValue in TJSONArray(V) do
        if (I is TJSONObject) and TJSONObject(I).GetValue<string>('file_path', '').EndsWith('uSqlJoin.pas', True) then
        begin
          var H: TSqlHit;
          H.Kind:= TJSONObject(I).GetValue<string>('kind', '');
          H.Text:= TJSONObject(I).GetValue<string>('text', '');
          H.StartLine:= TJSONObject(I).GetValue<Integer>('start_line', 0);
          H.Owner:= TJSONObject(I).GetValue<string>('owner_name', '');
          Result:= Result + [H];
        end;
  finally
    V.Free;
  end;
end;

function Joined(const pExe, pDb, pPhrase: string; const pExtra: array of string): TArray<TSqlHit>;
begin
  Result:= nil;
  for var H: TSqlHit in Hits(pExe, pDb, pPhrase, pExtra) do
    if H.Kind = 'sql-joined' then
      Result:= Result + [H];
end;

procedure TDLT170rSqlJoinTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1SqlJoinCheck');
  var Work: string:= TDLWorkDir.New('sqljoin');
  try
    var Exe: string:= TT3.Exe;
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Work, 'uSqlJoin.pas'), UnitText);
    var Db: string:= TPath.Combine(Work, 'sqljoin.sqlite');
    var Idx: TDLProcResult:= TDLProcess.Run(Exe, ['index', Work, '--db', Db], TPath.GetTempPath, CTimeoutMs);  // dl-hyg:ok child cwd only, nothing is written there (the tester gives each run a private TEMP)
    FRec.Add('index exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode));
    var C1: Integer:= Length(Hits(Exe, Db, 'BETA_COL IS NULL', ['--kind', 'literal']));
    FRec.Add('single literal still matches (--kind literal)', C1 = 1, 'n=' + IntToStr(C1));
    var C2: Integer:= Length(Hits(Exe, Db, 'DELTA_COL = NULL', ['--kind', 'literal']));
    FRec.Add('single concat operand still matches (--kind literal)', C2 = 1, 'n=' + IntToStr(C2));
    var C3: Integer:= Length(Hits(Exe, Db, 'ALPHA_TAB WHERE', ['--kind', 'literal']));
    FRec.Add('--kind literal never returns a joined row', C3 = 0, 'n=' + IntToStr(C3));

    var H: TArray<TSqlHit>:= Joined(Exe, Db, 'ALPHA_TAB WHERE BETA_COL', []);
    FRec.Add('SQL.Add chain: phrase across Adds', Length(H) = 1, 'n=' + IntToStr(Length(H)));
    var One: Boolean:= Length(H) = 1;
    FRec.Add('SQL.Add chain: text is the whole statement, one space', One and (H[0].Text = 'SELECT ALPHA_COL FROM ALPHA_TAB WHERE BETA_COL IS NULL'),
      'text=' + (if One then H[0].Text else '(no row)'));
    FRec.Add('SQL.Add chain: row starts at the first Add', One and (H[0].StartLine = 20), 'line=' + (if One then IntToStr(H[0].StartLine) else '(no row)'));  // dl:ok magic-literal@fa5b -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
    FRec.Add('SQL.Add chain: owner is the routine', One and (H[0].Owner = 'uSqlJoin.AddChain'), 'owner=' + (if One then H[0].Owner else '(no row)'));
    H:= Joined(Exe, Db, 'FROM ALPHA_TAB WHERE BETA_COL IS NULL', ['--substring']);
    FRec.Add('SQL.Add chain: --substring across Adds', Length(H) = 1, 'n=' + IntToStr(Length(H)));
    H:= Joined(Exe, Db, 'ALPHA_TAB WHERE BETA_COL', ['--source', 'sql']);
    FRec.Add('--source sql returns the joined row', Length(H) = 1, 'n=' + IntToStr(Length(H)));
    H:= Joined(Exe, Db, 'GAMMA_TAB SET DELTA_COL', []);
    FRec.Add('SQL.Text concatenation joined', Length(H) = 1, 'n=' + IntToStr(Length(H)));
    H:= Joined(Exe, Db, 'ETA_TAB WHERE THETA_COL', []);
    FRec.Add('run after Clear joined', Length(H) = 1, 'n=' + IntToStr(Length(H)));
    H:= Joined(Exe, Db, 'IOTA_COL FROM IOTA_TAB', []);
    FRec.Add('interleaved receiver A joined', Length(H) = 1, 'n=' + IntToStr(Length(H)));
    H:= Joined(Exe, Db, 'KAPPA_COL FROM KAPPA_TAB', []);
    FRec.Add('interleaved receiver B joined', Length(H) = 1, 'n=' + IntToStr(Length(H)));
    H:= Joined(Exe, Db, 'RHO_COL FROM RHO_TAB', []);
    FRec.Add('one Add with a literal concatenation joined', Length(H) = 1, 'n=' + IntToStr(Length(H)));
    H:= Joined(Exe, Db, 'NU_ID = 1 AND XI_FLAG', []);
    FRec.Add('static segment after a dynamic operand joined', Length(H) = 1, 'n=' + IntToStr(Length(H)));

    var G: TArray<TSqlHit>:= Hits(Exe, Db, 'ZETA_TAB DELETE', []);
    FRec.Add('Clear ends the run (no text across it)', Length(G) = 0, 'n=' + IntToStr(Length(G)));
    G:= Hits(Exe, Db, 'KAPPA_COL FROM IOTA_TAB', []);
    FRec.Add('interleaved receivers never mix (B into A)', Length(G) = 0, 'n=' + IntToStr(Length(G)));
    G:= Hits(Exe, Db, 'IOTA_COL SELECT KAPPA_COL', []);
    FRec.Add('interleaved receivers never mix (A then B)', Length(G) = 0, 'n=' + IntToStr(Length(G)));
    G:= Hits(Exe, Db, 'MU_TAB SET NULL WHERE', []);
    FRec.Add('nothing glued across a dynamic operand', Length(G) = 0, 'n=' + IntToStr(Length(G)));
    G:= Hits(Exe, Db, 'OMICRON one PI two', []);
    FRec.Add('Memo.Lines.Add is not a SQL receiver', Length(G) = 0, 'n=' + IntToStr(Length(G)));
    G:= Hits(Exe, Db, 'ALPHA_COL FROM ALPHA_TAB WHERE BETA_COL IS NULL SELECT', []);
    FRec.Add('Open ends the run (next routine not appended)', Length(G) = 0, 'n=' + IntToStr(Length(G)));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170rSqlJoinTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170rSqlJoinTest.T1SqlJoinCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SqlJoinCheck', ['index exits 0', 'single literal still matches (--kind literal)', 'single concat operand still matches (--kind literal)',
    '--kind literal never returns a joined row', 'SQL.Add chain: phrase across Adds', 'SQL.Add chain: text is the whole statement, one space',
    'SQL.Add chain: row starts at the first Add', 'SQL.Add chain: owner is the routine', 'SQL.Add chain: --substring across Adds',
    '--source sql returns the joined row', 'SQL.Text concatenation joined', 'run after Clear joined', 'interleaved receiver A joined',
    'interleaved receiver B joined', 'one Add with a literal concatenation joined', 'static segment after a dynamic operand joined',
    'Clear ends the run (no text across it)', 'interleaved receivers never mix (B into A)', 'interleaved receivers never mix (A then B)',
    'nothing glued across a dynamic operand', 'Memo.Lines.Add is not a SQL receiver', 'Open ends the run (next routine not appended)']);
  TDUnitX.RegisterTestFixture(TDLT170rSqlJoinTest);

end.
