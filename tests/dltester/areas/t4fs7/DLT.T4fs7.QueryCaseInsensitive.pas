unit DLT.T4fs7.QueryCaseInsensitive;

/// <summary>Twin of run_query_case_insensitive.ps1: `query --name` / `--qname` match case-INSENSITIVELY, `--case-sensitive` restores byte-exact matching, an exact-case hit is never widened to its case-variant siblings, the JSON labels the fuzzy fallback (match_kind), and the NOCASE lookups are index-served (EXPLAIN QUERY PLAN, no SCAN) while the exact lookup stays on the BINARY index.</summary>
/// <remarks>Same 32 checks as the runner (1:1; the runner's "returns the SAME row (id N)" check carries no id in its twin name). The runner's DlSqlite probes (python-free, but PowerShell-only) become the engine `sql --json` verb on the scratch fixture DBs; the engine and its spawned CLI calls are the only consumers. A fuzzy-only check the runner skips when no fuzzy row came back passes with a SKIP detail. Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_query_case_insensitive.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7QueryCaseInsensitiveTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1QueryCaseInsensitiveCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  DLT.T4fs1.Common,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  CaseKit = 'unit CaseKit;'#10#10'interface'#10#10'type'#10'  TFDRdbmsDataSet = class(TObject)'#10'  public'#10'    procedure Go;'#10'  end;'#10#10'implementation'#10#10 +
    'procedure TFDRdbmsDataSet.Go;'#10'begin'#10'end;'#10#10'end.'#10;
  SibKit = 'unit SibKit;'#10#10'interface'#10#10'type'#10'  TSibling = class(TObject)'#10'  end;'#10#10'  Tsibling = class(TObject)'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  Variants: array[0..3] of string = ('TFDRDBMSDataSet', 'tfdrdbmsdataset', 'TFDRDBMSDATASET', 'tFdRdBmSdAtAsEt');

/// <summary>The rows of `query --name pName --json` (stderr dropped: the stdout is the one JSON document); empty when no JSON array came back.</summary>
function QRows(pFx: TC4Fx; const pDb, pFlag, pName: string; pCaseSensitive: Boolean; pKeep: TObjectList<TJSONValue>): TArray<TJSONValue>;  // dl:ok boolean-flag-parameter@5bd9 -- REVIEWED 2026-12-08 DTEST4F: test helper mirroring one runner function switch; splitting it would duplicate the session script
begin
  var Args: TArray<string>:= ['query', pFlag, pName, '--db', TT4fDb.Guard(pDb), '--json'];
  if pCaseSensitive then
    Args:= Args + ['--case-sensitive'];
  var Lines: TArray<string>:= TT3.Go(pFx, Args).StdOut.Replace(#13#10, #10).Split([#10]);
  var Txt: string:= '';
  for var L: string in Lines do
    if not L.Contains('loaded defaults') then
      Txt:= Txt + L + #10;
  Txt:= Txt.Trim;
  Result:= nil;
  if not Txt.StartsWith('[') then
    Exit;
  var Keep: TJSONValue;
  Result:= TT4s1.Rows(Txt, Keep);
  if Keep <> nil then
    pKeep.Add(Keep);
end;

/// <summary>Rows of one SELECT (or EXPLAIN) over a scratch DB, column pCol of every row joined with '|'.</summary>
function SqlJoin(pFx: TC4Fx; const pDb, pQuery, pCol: string): string;
begin
  var T: TTwinRows:= TT3.Sql(pFx, TT4fDb.Guard(pDb), pQuery);
  Result:= '';
  for var I: Integer:= 0 to T.Count - 1 do
    Result:= Result + (if Result = '' then '' else '|') + T.Cell(I, pCol);
end;

procedure TDLT4fs7QueryCaseInsensitiveTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-qci');
  try
    Fx.Put('fixture\CaseKit.pas', CaseKit);
    var Db: string:= Fx.P('case.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', TT4fDb.Guard(Db)]);
    FRec.Add('index exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var Spell: string:= SqlJoin(Fx, Db, 'SELECT DISTINCT name FROM symbols WHERE name LIKE ''TFDRdbmsDataSet''', 'name');
    FRec.Add('exactly one stored spelling of the class name', Spell = 'TFDRdbmsDataSet', 'stored=' + Spell);
    var RowCount: string:= SqlJoin(Fx, Db, 'SELECT COUNT(*) AS n FROM symbols WHERE name=''TFDRdbmsDataSet''', 'n');
    FRec.Add('exactly one symbols row carries it', RowCount = '1', 'rows=' + RowCount);
    var Base: TArray<TJSONValue>:= QRows(Fx, Db, '--name', 'TFDRdbmsDataSet', False, Keep);
    FRec.Add('the exact spelling finds it', Length(Base) = 1, 'rows=' + IntToStr(Length(Base)));
    var BaseId: string:= (if Length(Base) = 1 then TT4s1.Str(Base[0], 'id') else '-1');
    for var V: string in Variants do
    begin
      var Rows: TArray<TJSONValue>:= QRows(Fx, Db, '--name', V, False, Keep);
      FRec.Add(Format('''%s'' finds it', [V]), Length(Rows) = 1, 'rows=' + IntToStr(Length(Rows)));
      FRec.Add(Format('''%s'' returns the SAME row', [V]), (Length(Rows) = 1) and (TT4s1.Str(Rows[0], 'id') = BaseId), 'id expected ' + BaseId);
      FRec.Add(Format('''%s'' is reported as an EXACT match', [V]), (Length(Rows) = 1) and (TT4s1.Str(Rows[0], 'match_kind') = 'exact'),
        'rows=' + IntToStr(Length(Rows)) + (if Length(Rows) = 1 then ' match_kind=' + TT4s1.Str(Rows[0], 'match_kind') else ''));
    end;
    FRec.Add('INBOX 2.10''s exact reported query no longer returns []', Length(QRows(Fx, Db, '--name', 'TFDRDBMSDataSet', False, Keep)) = 1);
    FRec.Add('--qname exact spelling', Length(QRows(Fx, Db, '--qname', 'CaseKit.TFDRdbmsDataSet', False, Keep)) = 1);
    FRec.Add('--qname wrong-case type', Length(QRows(Fx, Db, '--qname', 'CaseKit.TFDRDBMSDATASET', False, Keep)) = 1);
    FRec.Add('--qname wrong-case unit', Length(QRows(Fx, Db, '--qname', 'casekit.TFDRdbmsDataSet', False, Keep)) = 1);
    var CsExact: TArray<TJSONValue>:= QRows(Fx, Db, '--name', 'TFDRdbmsDataSet', True, Keep);
    FRec.Add('--case-sensitive: the exact spelling still matches EXACTLY', (Length(CsExact) = 1) and (TT4s1.Str(CsExact[0], 'match_kind') = 'exact'),
      'rows=' + IntToStr(Length(CsExact)));
    var CsWrong: TArray<TJSONValue>:= QRows(Fx, Db, '--name', 'TFDRDBMSDataSet', True, Keep);
    var WrongIsExact: Boolean:= (Length(CsWrong) > 0) and (TT4s1.Str(CsWrong[0], 'match_kind') = 'exact');
    FRec.Add('--case-sensitive: a wrong-case spelling is NOT an exact match', not WrongIsExact, 'rows=' + IntToStr(Length(CsWrong)));
    // 3b: an exact-case hit is never widened to its siblings
    Fx.Put('sib\SibKit.pas', SibKit);
    var SibDb: string:= Fx.P('sib.sqlite');
    TT3.Go(Fx, ['index', Fx.P('sib'), '--db', TT4fDb.Guard(SibDb)]);
    var Stored: string:= SqlJoin(Fx, SibDb, 'SELECT COUNT(DISTINCT name) AS n FROM symbols WHERE name LIKE ''TSibling''', 'n');
    FRec.Add('precondition: the DB holds BOTH spellings as distinct rows', Stored = '2', 'distinct spellings=' + Stored);
    var Sib: TArray<TJSONValue>:= QRows(Fx, SibDb, '--name', 'TSibling', False, Keep);
    FRec.Add('asking for TSibling returns ONLY TSibling, not its lowercase sibling', (Length(Sib) = 1) and (TT4s1.Str(Sib[0], 'name') = 'TSibling'),
      'rows=' + IntToStr(Length(Sib)));
    // 4: the fuzzy fallback is labelled
    FRec.Add('the fuzzy suggestion is labelled match_kind=fuzzy', (Length(CsWrong) = 0) or (TT4s1.Str(CsWrong[0], 'match_kind') = 'fuzzy'),
      (if Length(CsWrong) = 0 then 'SKIP: no fuzzy suggestion' else 'match_kind=' + TT4s1.Str(CsWrong[0], 'match_kind')));
    FRec.Add('the fuzzy row does NOT carry the requested spelling', (Length(CsWrong) = 0) or (TT4s1.Str(CsWrong[0], 'name') <> 'TFDRDBMSDataSet'),
      (if Length(CsWrong) = 0 then 'SKIP: no fuzzy suggestion' else 'name=' + TT4s1.Str(CsWrong[0], 'name')));
    FRec.Add('a genuinely absent name returns no rows at all', Length(QRows(Fx, Db, '--name', 'ZzqxwvUnrelated', False, Keep)) = 0);
    // 5: index-served lookups
    var Idx: string:= SqlJoin(Fx, Db, 'SELECT name FROM sqlite_master WHERE type=''index'' AND name LIKE ''%nocase%'' ORDER BY name', 'name');
    FRec.Add('idx_symbols_name_nocase exists', Idx.Contains('idx_symbols_name_nocase'), 'found: ' + Idx);
    FRec.Add('idx_symbols_qname_nocase exists', Idx.Contains('idx_symbols_qname_nocase'), 'found: ' + Idx);
    var PlanName: string:= SqlJoin(Fx, Db, 'EXPLAIN QUERY PLAN SELECT * FROM symbols WHERE name = ''x'' COLLATE NOCASE', 'detail');
    FRec.Add('the NOCASE retry uses the NOCASE index (no SCAN)', PlanName.Contains('idx_symbols_name_nocase') and not PlanName.Contains('SCAN symbols'), PlanName);
    var PlanQ: string:= SqlJoin(Fx, Db, 'EXPLAIN QUERY PLAN SELECT * FROM symbols WHERE qualified_name = ''x'' COLLATE NOCASE', 'detail');
    FRec.Add('the NOCASE qname retry uses the NOCASE index (no SCAN)', PlanQ.Contains('idx_symbols_qname_nocase') and not PlanQ.Contains('SCAN symbols'), PlanQ);
    var PlanE: string:= SqlJoin(Fx, Db, 'EXPLAIN QUERY PLAN SELECT * FROM symbols WHERE name = ''x''', 'detail');
    FRec.Add('the EXACT lookup stays on the BINARY index (no SCAN)', PlanE.Contains('idx_symbols_name') and not PlanE.ToLower.Contains('nocase') and not PlanE.Contains('SCAN symbols'), PlanE);
  finally
    Fx.Free;
    Keep.Free;
  end;
end;

procedure TDLT4fs7QueryCaseInsensitiveTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7QueryCaseInsensitiveTest.T1QueryCaseInsensitiveCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1QueryCaseInsensitiveCheck', ['index exits 0',
    'exactly one stored spelling of the class name',
    'exactly one symbols row carries it',
    'the exact spelling finds it',
    'INBOX 2.10''s exact reported query no longer returns []',
    '--qname exact spelling',
    '--qname wrong-case type',
    '--qname wrong-case unit',
    '--case-sensitive: the exact spelling still matches EXACTLY',
    '--case-sensitive: a wrong-case spelling is NOT an exact match',
    'precondition: the DB holds BOTH spellings as distinct rows',
    'asking for TSibling returns ONLY TSibling, not its lowercase sibling',
    'the fuzzy suggestion is labelled match_kind=fuzzy',
    'the fuzzy row does NOT carry the requested spelling',
    'a genuinely absent name returns no rows at all',
    'idx_symbols_name_nocase exists',
    'idx_symbols_qname_nocase exists',
    'the NOCASE retry uses the NOCASE index (no SCAN)',
    'the NOCASE qname retry uses the NOCASE index (no SCAN)',
    'the EXACT lookup stays on the BINARY index (no SCAN)',
    '''TFDRDBMSDataSet'' finds it',
    '''TFDRDBMSDataSet'' returns the SAME row',
    '''TFDRDBMSDataSet'' is reported as an EXACT match',
    '''tfdrdbmsdataset'' finds it',
    '''tfdrdbmsdataset'' returns the SAME row',
    '''tfdrdbmsdataset'' is reported as an EXACT match',
    '''TFDRDBMSDATASET'' finds it',
    '''TFDRDBMSDATASET'' returns the SAME row',
    '''TFDRDBMSDATASET'' is reported as an EXACT match',
    '''tFdRdBmSdAtAsEt'' finds it',
    '''tFdRdBmSdAtAsEt'' returns the SAME row',
    '''tFdRdBmSdAtAsEt'' is reported as an EXACT match']);
  TDUnitX.RegisterTestFixture(TDLT4fs7QueryCaseInsensitiveTest);

end.