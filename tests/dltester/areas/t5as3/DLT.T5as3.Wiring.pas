unit DLT.T5as3.Wiring;

/// <summary>The Registered as: (DI) and Dataset: (ORM link) fact lines of document --apply (run_doc_p3_wiring.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_wiring.ps1 (12 tests, one per Check). The runner seeded orm_links / fb_relations / fb_columns through DlSqlite; the twin seeds the same rows through FireDAC (the engine's own sqlite driver) into the scratch DB. A failed seed FAILS the three Dataset checks (the runner SKIPped them). Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as3.Common;

type
  /// <summary>Wiring facts on wiring.pas (run_doc_p3_wiring.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3WiringTest = class
  strict private
    FWork: string;
    FRec: TT53Rec;
  public
    /// <summary>Stages wiring.pas and drives the engine once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('index exits 0', 'c01')]
    [TestCase('1. PRECONDITION: the DI extractor produced a di_bindings row for the fixture shape', 'c02')]
    [TestCase('apply exits 0', 'c03')]
    [TestCase('2. de-vacuator: TFolderService got a doc block', 'c04')]
    [TestCase('2. TFolderService renders Registered as: IFolderService (singleton)', 'c05')]
    [TestCase('3. TUnregistered has NO Registered as: line', 'c06')]
    [TestCase('4. a second apply after a reindex is byte-identical', 'c07')]
    [TestCase('5. TFolderService renders a Dataset: line from the seeded orm_links row', 'c08')]
    [TestCase('5. it names the relation and its leading columns, in position order', 'c09')]
    [TestCase('5. the DI half is still rendered alongside it', 'c10')]
    [TestCase('ENCODING: the applied file is strict 7-bit ASCII', 'c11')]
    [TestCase('ENCODING: the applied file has no bare LF (CRLF throughout)', 'c12')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

/// <summary>The text after "label: " on the first fact line of a block, or '' (the runner's Get-FactLine).</summary>
function FactLine(const pBlock, pLabel: string): string;
begin
  Result:= '';
  for var L: string in pBlock.Split([#10]) do
  begin
    var T: string:= TRegEx.Replace(TRegEx.Replace(L, '^\s*///\s?', ''), '</?para>', '').Trim;
    var M: TMatch:= TRegEx.Match(T, '^' + pLabel + ': (.*)$', [roIgnoreCase]);
    if M.Success then Exit(M.Groups[1].Value.Trim);
  end;
end;

/// <summary>Seeds the FOLDERS relation and the orm_links row for TFolderService (the runner seed block); returns 'ok' or the failure.</summary>
function SeedOrm(const pDb: string): string;
begin
  Result:= 'ok';
  var Sid: string:= TT53.DbScalar(pDb, 'SELECT id FROM symbols WHERE name = ''TFolderService'' AND kind = ''class''');
  if Sid = '' then Exit('<no-symbol>');
  const SnapAt: string = '1780000000';
  const SqlSid: string = '999000001';
  const RelSel: string = '(SELECT id FROM fb_relations WHERE name = ''FOLDERS'' AND sql_table_symbol_id = ' + SqlSid + ')';
  try
    TT53.DbExec(pDb, [
      'PRAGMA foreign_keys = OFF',
      'INSERT INTO fb_relations(name, sql_table_symbol_id, owner, system_flag, description, snapshot_at) VALUES (''FOLDERS'', ' + SqlSid + ', NULL, 0, NULL, ' + SnapAt + ')',  // dl:ok sql-injection-concat@5f22 -- REVIEWED 2026-12-07 DTEST5A: scratch fixture DB, every interpolated value is a literal or a fixture id
      'INSERT INTO fb_columns(relation_id, name, position, nullable, snapshot_at) VALUES (' + RelSel + ', ''ID'', 0, 1, ' + SnapAt + ')',  // dl:ok sql-injection-concat@ac45 -- REVIEWED 2026-12-07 DTEST5A: scratch fixture DB, every interpolated value is a literal or a fixture id
      'INSERT INTO fb_columns(relation_id, name, position, nullable, snapshot_at) VALUES (' + RelSel + ', ''NAME'', 1, 1, ' + SnapAt + ')',  // dl:ok sql-injection-concat@7895 -- REVIEWED 2026-12-07 DTEST5A: scratch fixture DB, every interpolated value is a literal or a fixture id
      'INSERT INTO fb_columns(relation_id, name, position, nullable, snapshot_at) VALUES (' + RelSel + ', ''PARENT_ID'', 2, 1, ' + SnapAt + ')',  // dl:ok sql-injection-concat@5400 -- REVIEWED 2026-12-07 DTEST5A: scratch fixture DB, every interpolated value is a literal or a fixture id
      'INSERT INTO orm_links(delphi_symbol_id, delphi_db_index, sql_symbol_id, sql_db_index, confidence, link_kind, evidence, computed_at) VALUES (' + Sid + ', 0, ' + SqlSid + ', 0, 100, ''table'', ''seeded by run_doc_p3_wiring'', ' + SnapAt + ')']);  // dl:ok sql-injection-concat@934a -- REVIEWED 2026-12-07 DTEST5A: scratch fixture DB, every interpolated value is a literal or a fixture id
  except
    on E: Exception do Result:= E.Message;
  end;
end;

procedure TDLT5as3WiringTest.SetupFixture;
begin
  FRec:= TT53Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5wiring', ['tests\autodoc\fixtures\docp3\wiring.pas'], Src);
  var Tgt: string:= Src + '\wiring.pas';
  var Db: string:= FWork + '\w.sqlite';
  const DeclSvc: string = '^\s*TFolderService = class\(TInterfacedObject, IFolderService\)';
  FRec.Note('c01', TD1.Idx(Src, Db, FWork) = 0);
  var DiRow: string:= TT53.DbScalar(Db, 'SELECT interface_name || ''|'' || impl_name || ''|'' || lifetime FROM di_bindings LIMIT 1');
  if DiRow = '' then DiRow:= '<none>';
  FRec.Note('c02', DiRow = 'IFolderService|TFolderService|singleton', 'got=[' + DiRow + ']');
  FRec.Note('c03', TD1.Spawn(['document', '--unit', Tgt, '--db', Db, '--apply'], FWork).ExitCode = 0);
  var Md5Cycle1: string:= TD1.Md5(Tgt);
  TD1.Idx(Src, Db, FWork);
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(Tgt));
  var BlkSvc: string:= TD1.BlockAbove(Lines, DeclSvc);
  var BlkUnr: string:= TD1.BlockAbove(Lines, '^\s*TUnregistered = class$');
  FRec.Note('c04', BlkSvc <> '');
  FRec.Note('c05', FactLine(BlkSvc, 'Registered as') = 'IFolderService (singleton)', BlkSvc);
  FRec.Note('c06', FactLine(BlkUnr, 'Registered as') = '', BlkUnr);
  TD1.Spawn(['document', '--unit', Tgt, '--db', Db, '--apply'], FWork);
  FRec.Note('c07', TD1.Md5(Tgt) = Md5Cycle1);
  var Seeded: string:= SeedOrm(Db);
  var Ds, Reg: string;
  if Seeded = 'ok' then
  begin
    TD1.Spawn(['document', '--unit', Tgt, '--db', Db, '--apply'], FWork);
    var Blk2: string:= TD1.BlockAbove(TD1.Lines(TD1.Get(Tgt)), DeclSvc);
    Ds:= FactLine(Blk2, 'Dataset');
    Reg:= FactLine(Blk2, 'Registered as');
  end;
  var Why: string:= 'seed=' + Seeded + ' ds=[' + Ds + '] reg=[' + Reg + ']';
  FRec.Note('c08', (Seeded = 'ok') and (Ds <> ''), Why);
  FRec.Note('c09', (Seeded = 'ok') and TD1.M(Ds, 'TFolderService -&gt; FOLDERS \(ID, NAME, PARENT_ID\)'), Why);
  FRec.Note('c10', (Seeded = 'ok') and (Reg = 'IFolderService (singleton)'), Why);
  FRec.Note('c11', TT53.IsAscii(Tgt));
  FRec.Note('c12', TT53.IsCrlf(Tgt));
end;

procedure TDLT5as3WiringTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as3WiringTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as3WiringTest);

end.
