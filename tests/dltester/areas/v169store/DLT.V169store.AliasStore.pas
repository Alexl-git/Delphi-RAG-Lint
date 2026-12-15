unit DLT.V169store.AliasStore;

/// <summary>1.69 EXT169-STORE: store-level round trip of the alias tables (alias_slots,
/// alias_events, alias_summaries) written by ISymbolStore.PutExtFacts from TExtFileFacts.Alias*.</summary>
/// <remarks>Contract: C:\TEMP\claude\lanes\v168\EXT169-PREP\CONTRACT.txt row ALIAS item X1 (tables)
/// and the writer half of X12 (a re-write keeps exactly the new set); shape:
/// C:\TEMP\claude\lanes\v169\EXT169-ALIAS\ALIAS-DESIGN.md D1 + the DDL remarks of
/// SCHEMA_DDL_V169_ALIAS. Parser-independent: hand-built rows on a fresh store in a work folder, read
/// back through the raw connection. P1 is the positive control (a write lands rows at all), so the
/// trim / skip checks cannot pass on a writer that writes nothing. Category v169store.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite;

type
  /// <summary>PutExtFacts on the three alias tables.</summary>
  [TestFixture]
  [Category('v169store')]
  TDLV169StoreAliasTest = class
  strict private
    FDir  : string;
    FObj  : TSQLiteSymbolStore;
    FStore: ISymbolStore;
    function Scalar(const pSql: string): string;
    function Put(pSlots, pEvents, pSums: Integer): Int64;
  public
    /// <summary>A fresh migrated store per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Releases the store and drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>X1: Migrate creates alias_slots, alias_events, alias_summaries.</summary>
    [Test] procedure X1_TablesExist;
    /// <summary>P1: a first write lands every row as given (slot_sym 0 -> NULL, cond as 0/1, ordinals 0..n-1).</summary>
    [Test] procedure P1_FirstWriteRows;
    /// <summary>S1: rows with SymbolId 0, and summary rows of depth &gt; 0, are skipped and leave no ordinal gap.</summary>
    [Test] procedure S1_SkipsUnownedRows;
    /// <summary>X12w: a second write with fewer rows leaves exactly the new set; an empty write clears the file.</summary>
    [Test] procedure X12_RewriteTrims;
    /// <summary>S2: a depth &gt; 0 stage row (ordinal NULL) survives the per-file trim.</summary>
    [Test] procedure S2_StageRowSurvivesTrim;
    /// <summary>B1 (PERF-INDEX3): a write longer than one array-DML batch lands every row in order, and a later
    /// batch does not inherit a NULL or a value from the row that used its cell before.</summary>
    [Test] procedure B1_ManyRowsCrossBatches;
  end;

implementation

uses
  System.SysUtils,
  System.Variants,
  System.IOUtils,
  DLT.WorkDir;

const
  FILE_NAME = 'v169alias.pas';
  L_ROUTINE = 10;
  L_SLOT = 12;
  L_EVENT = 14;
  COL_ANY = 3;
  SET_ONE = 1;
  SLOTS_FULL = 3;
  EVENTS_FULL = 2;
  SUMS_FULL = 2;

{ The routine symbol every row belongs to; the same identity key on every write, so the store's
  symbol-id reuse keeps its id and no cascade removes the alias rows between writes. }
function Routine: TSymbol;
begin
  Result:= Default(TSymbol);
  Result.Kind         := skProcedure;
  Result.Name         := 'Run';
  Result.QualifiedName:= 'v169alias.Run';
  Result.ParentId     := -1;
  Result.StartLine    := L_ROUTINE;
  Result.StartCol     := 1;
  Result.EndLine      := L_ROUTINE + L_ROUTINE;
  Result.EndCol       := COL_ANY;
end;

procedure TDLV169StoreAliasTest.Setup;
begin
  FDir  := TDLWorkDir.New('v169store-alias');
  FObj  := TSQLiteSymbolStore.Create(TPath.Combine(FDir, 'alias.sqlite'));
  FStore:= FObj;
  FStore.Migrate;
end;

procedure TDLV169StoreAliasTest.TearDown;
begin
  FObj  := nil;
  FStore:= nil;
  TDLWorkDir.Drop(FDir);
end;

function TDLV169StoreAliasTest.Scalar(const pSql: string): string;
begin
  Result:= VarToStrDef(FObj.GetConnection.ExecSQLScalar(pSql), '<null>');
end;

{ One file transaction: the routine symbol, then pSlots slots, pEvents events and pSums depth-0
  summaries of it (each count 0..its *_FULL constant). Returns the routine's symbols.id. }
function TDLV169StoreAliasTest.Put(pSlots, pEvents, pSums: Integer): Int64;
const
  KINDS: array[0..2] of string = ('local', 'param', 'alloc');
  REFS: array[0..2] of string = ('obj', 'intf', 'obj');
  EVS: array[0..1] of string = ('to_intf', 'free');
  EFFS: array[0..1] of string = ('frees', 'stores_intf');
var
  Tok: TFileTxToken;
  F  : TExtFileFacts;
begin
  Tok:= FStore.OpenFileTx(FILE_NAME, 0, 'sha', 'delphi13');
  try
    Result:= FStore.UpsertSymbol(Tok, Routine);
    F:= Default(TExtFileFacts);
    for var I: Integer:= 0 to pSlots - 1 do
    begin
      var S: TAliasSlotRow:= Default(TAliasSlotRow);
      S.SymbolId := Result;
      S.SetNo    := SET_ONE;
      S.SlotKind := KINDS[I];
      S.SlotName := 'v' + IntToStr(I);
      S.SlotIndex:= if KINDS[I] = 'param' then 0 else -1;
      S.SlotSym  := if KINDS[I] = 'local' then Result else 0;
      S.RefKind  := REFS[I];
      S.TypeText := 'TWork';
      S.Line     := L_SLOT + I;
      S.Col      := COL_ANY;
      F.AliasSlots:= F.AliasSlots + [S];
    end;
    for var I: Integer:= 0 to pEvents - 1 do
    begin
      var E: TAliasEventRow:= Default(TAliasEventRow);
      E.SymbolId:= Result;
      E.SetNo   := SET_ONE;
      E.EvKind  := EVS[I];
      E.ViaKind := 'obj';
      E.Line    := L_EVENT + I;
      E.Col     := COL_ANY;
      E.Callee  := if EVS[I] = 'free' then 'Free' else '';
      E.ArgIndex:= -1;
      E.Cond    := I = 1;
      F.AliasEvents:= F.AliasEvents + [E];
    end;
    for var I: Integer:= 0 to pSums - 1 do
    begin
      var M: TAliasSummaryRow:= Default(TAliasSummaryRow);
      M.SymbolId := Result;
      M.SlotKind := 'param';
      M.SlotIndex:= 0;
      M.Effect   := EFFS[I];
      M.Target   := if EFFS[I] = 'frees' then '' else 'field:FIntf';
      F.AliasSummaries:= F.AliasSummaries + [M];
    end;
    FStore.PutExtFacts(Tok, F, nil);
    FStore.CommitFileTx(Tok);
  except
    FStore.RollbackFileTx(Tok);
    raise;
  end;
end;

procedure TDLV169StoreAliasTest.X1_TablesExist;
begin
  Assert.AreEqual('3', Scalar('SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name IN ' +
    '(''alias_slots'', ''alias_events'', ''alias_summaries'')'));
end;

procedure TDLV169StoreAliasTest.P1_FirstWriteRows;
var
  Sid: Int64;
begin
  Sid:= Put(SLOTS_FULL, EVENTS_FULL, SUMS_FULL);
  Assert.AreEqual(Format('0:local:v0:-1:%d:obj|1:param:v1:0:<n>:intf|2:alloc:v2:-1:<n>:obj', [Sid]),
    Scalar('SELECT group_concat(ordinal || '':'' || slot_kind || '':'' || slot_name || '':'' || slot_index || '':'' || ' +
           'COALESCE(slot_sym, ''<n>'') || '':'' || ref_kind, ''|'') FROM (SELECT * FROM alias_slots ORDER BY ordinal)'));
  Assert.AreEqual('1', Scalar(Format('SELECT COUNT(*) = 3 FROM alias_slots WHERE symbol_id = %d AND set_no = 1 ' +
    'AND type_text = ''TWork''', [Sid])), 'symbol_id / set_no / type_text');
  Assert.AreEqual('0:to_intf:obj:14::-1:0|1:free:obj:15:Free:-1:1',
    Scalar('SELECT group_concat(ordinal || '':'' || ev_kind || '':'' || via_kind || '':'' || line || '':'' || ' +
           'COALESCE(callee, '''') || '':'' || arg_index || '':'' || cond, ''|'') FROM (SELECT * FROM alias_events ORDER BY ordinal)'));
  Assert.AreEqual('0:param:0:frees::0:<n>|1:param:0:stores_intf:field:FIntf:0:<n>',
    Scalar('SELECT group_concat(ordinal || '':'' || slot_kind || '':'' || slot_index || '':'' || effect || '':'' || ' +
           'COALESCE(target, '''') || '':'' || depth || '':'' || COALESCE(via_symbol_id, ''<n>''), ''|'') ' +
           'FROM (SELECT * FROM alias_summaries ORDER BY ordinal)'));
end;

procedure TDLV169StoreAliasTest.S1_SkipsUnownedRows;
var
  Tok: TFileTxToken;
  F  : TExtFileFacts;
  Sid: Int64;
  S  : TAliasSlotRow;
  M  : TAliasSummaryRow;
begin
  Tok:= FStore.OpenFileTx(FILE_NAME, 0, 'sha', 'delphi13');
  try
    Sid:= FStore.UpsertSymbol(Tok, Routine);
    F:= Default(TExtFileFacts);
    S:= Default(TAliasSlotRow);
    S.SlotKind:= 'local';
    S.RefKind := 'obj';
    F.AliasSlots:= [S];                     { SymbolId 0: skipped }
    S.SymbolId:= Sid;
    S.SlotName:= 'kept';
    F.AliasSlots:= F.AliasSlots + [S];
    M:= Default(TAliasSummaryRow);
    M.SymbolId:= Sid;
    M.SlotKind:= 'param';
    M.Effect  := 'frees';
    M.Depth   := 1;                          { depth > 0: the stage's row, skipped }
    F.AliasSummaries:= [M];
    M.Depth   := 0;
    M.Effect  := 'returns';
    F.AliasSummaries:= F.AliasSummaries + [M];
    FStore.PutExtFacts(Tok, F, nil);
    FStore.CommitFileTx(Tok);
  except
    FStore.RollbackFileTx(Tok);
    raise;
  end;
  Assert.AreEqual('0:kept', Scalar('SELECT group_concat(ordinal || '':'' || slot_name, ''|'') FROM alias_slots'));
  Assert.AreEqual('0:returns:0', Scalar('SELECT group_concat(ordinal || '':'' || effect || '':'' || depth, ''|'') FROM alias_summaries'));
end;

procedure TDLV169StoreAliasTest.X12_RewriteTrims;
begin
  Put(SLOTS_FULL, EVENTS_FULL, SUMS_FULL);
  Assert.AreEqual('3/2/2', Scalar('SELECT (SELECT COUNT(*) FROM alias_slots) || ''/'' || (SELECT COUNT(*) FROM alias_events) ' +
    '|| ''/'' || (SELECT COUNT(*) FROM alias_summaries)'), 'first write');
  Put(1, 1, 1);
  Assert.AreEqual('1/1/1', Scalar('SELECT (SELECT COUNT(*) FROM alias_slots) || ''/'' || (SELECT COUNT(*) FROM alias_events) ' +
    '|| ''/'' || (SELECT COUNT(*) FROM alias_summaries)'), 'second write trims');
  Assert.AreEqual('local/to_intf/frees', Scalar('SELECT (SELECT slot_kind FROM alias_slots) || ''/'' || ' +
    '(SELECT ev_kind FROM alias_events) || ''/'' || (SELECT effect FROM alias_summaries)'), 'the kept rows');
  Put(0, 0, 0);
  Assert.AreEqual('0', Scalar('SELECT (SELECT COUNT(*) FROM alias_slots) + (SELECT COUNT(*) FROM alias_events) + ' +
    '(SELECT COUNT(*) FROM alias_summaries)'), 'empty write clears the file');
end;

procedure TDLV169StoreAliasTest.B1_ManyRowsCrossBatches;
const
  ROWS_FIRST  = 1100; { two full batches of 512 and a part }
  ROWS_SECOND = 600;

  { pRows slots; slot_sym is set on the rows whose ordinal has parity pParity, NULL on the others. }
  procedure Write(pRows, pParity: Integer);
  var
    Tok: TFileTxToken;
    F  : TExtFileFacts;
    Sid: Int64;
  begin
    Tok:= FStore.OpenFileTx(FILE_NAME, 0, 'sha', 'delphi13');
    try
      Sid:= FStore.UpsertSymbol(Tok, Routine);
      F:= Default(TExtFileFacts);
      SetLength(F.AliasSlots, pRows);
      for var I: Integer:= 0 to pRows - 1 do
      begin
        F.AliasSlots[I].SymbolId := Sid;
        F.AliasSlots[I].SetNo    := SET_ONE;
        F.AliasSlots[I].SlotKind := 'local';
        F.AliasSlots[I].SlotName := 'v' + IntToStr(I);
        F.AliasSlots[I].SlotIndex:= -1;
        F.AliasSlots[I].SlotSym  := if Ord(Odd(I)) = pParity then Sid else 0;
        F.AliasSlots[I].RefKind  := 'obj';
        F.AliasSlots[I].Line     := I;
        F.AliasSlots[I].Col      := COL_ANY;
      end;
      FStore.PutExtFacts(Tok, F, nil);
      FStore.CommitFileTx(Tok);
    except
      FStore.RollbackFileTx(Tok);
      raise;
    end;
  end;

  { rows / rows whose name and line match the ordinal / rows whose slot_sym follows pParity }
  function Seen(pParity: Integer): string;
  begin
    Result:= Scalar(Format('SELECT COUNT(*) || ''/'' || SUM(slot_name = ''v'' || ordinal AND line = ordinal) || ''/'' || ' +
      'SUM((slot_sym IS NOT NULL) = (ordinal %% 2 = %d)) FROM alias_slots', [pParity]));
  end;

begin
  Write(ROWS_FIRST, 0);
  Assert.AreEqual('1100/1100/1100', Seen(0), 'first write');
  Write(ROWS_SECOND, 1);
  Assert.AreEqual('600/600/600', Seen(1), 'shorter write, NULL pattern flipped');
end;

procedure TDLV169StoreAliasTest.S2_StageRowSurvivesTrim;
var
  Sid: Int64;
begin
  Sid:= Put(0, 0, SUMS_FULL);
  FObj.GetConnection.ExecSQL(Format('INSERT INTO alias_summaries(file_id, ordinal, symbol_id, slot_kind, slot_index, ' +
    'effect, target, depth, cond, via_symbol_id) SELECT file_id, NULL, symbol_id, ''param'', 0, ''frees'', '''', 2, 0, %d ' +
    'FROM alias_summaries WHERE ordinal = 0', [Sid]));
  Put(0, 0, 0);
  Assert.AreEqual('2', Scalar('SELECT group_concat(depth) FROM alias_summaries'), 'only the stage row is left');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169StoreAliasTest);

end.
