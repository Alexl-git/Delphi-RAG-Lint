unit DLT.V171factspeed.FirstWrite;

/// <summary>1.71 FACTSPEED: what must not change when ISymbolStore.PutExtFacts writes a file's first
/// rows with a plain INSERT, and what TSymbolFactsScope keeps per file.</summary>
/// <remarks>New test (no PowerShell runner). Category v171factspeed. The alias tables' first write,
/// rewrite and batch borders are in DLT.V169store.AliasStore; this unit adds symbol_extras, the one
/// table whose key the producer can repeat.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite;

type
  /// <summary>First write and rewrite of symbol_extras; the form-file memo of TSymbolFactsScope.</summary>
  [TestFixture]
  [Category('v171factspeed')]
  TDLV171FactSpeedTest = class
  strict private
    FDir  : string;
    FObj  : TSQLiteSymbolStore;
    FStore: ISymbolStore;
    function Scalar(const pSql: string): string;
    function PutFile(const pFile: string; const pNames: TArray<string>; pRefs: Integer; pCommit: Boolean): Int64;
    function Put(const pIdx, pParamIndex: TArray<Integer>): string;
  public
    /// <summary>A fresh migrated store per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Releases the store and drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>E1: a first write lands one row per symbol (positive control).</summary>
    [Test] procedure E1_FirstWrite;
    /// <summary>E2: two rows for one symbol in a first write: the later one wins, nothing raises.</summary>
    [Test] procedure E2_RepeatedSymbolLaterWins;
    /// <summary>E3: a rewrite updates the changed row and drops the one not emitted again.</summary>
    [Test] procedure E3_RewriteUpdatesAndTrims;
    /// <summary>E4: string_exprs: every part lands on a first write, and a repeated (Ordinal, PartIndex)
    /// keeps the later text instead of raising.</summary>
    [Test] procedure E4_StringPartsRepeatLaterWins;
    /// <summary>N1: a walk into an empty index drops symbol_names and fills it at the checkpoint: the distinct
    /// names, and the next file keeps it exact.</summary>
    [Test] procedure N1_NamesFilledAfterFreshWalk;
    /// <summary>N2: a walk that died before the checkpoint: the next writer's Migrate brings the names back.</summary>
    [Test] procedure N2_InterruptedWalkHealed;
    /// <summary>N3: later files keep the table exact, in a walk and outside one: added, removed, re-cased names.</summary>
    [Test] procedure N3_LaterFilesKeepItExact;
    /// <summary>N4: a file killed (rolled back) after its symbols changes neither table.</summary>
    [Test] procedure N4_RolledBackFileChangesNothing;
    /// <summary>N5: the triggers of an unreleased 2.0 index go, and symbols written behind the table's back
    /// (an engine that does not know it) are found by the next Migrate.</summary>
    [Test] procedure N5_MigrateDropsTriggersAndHeals;
    /// <summary>N6: an evicted file and purged locals take their names along; a full clear empties the table.</summary>
    [Test] procedure N6_EvictPurgeAndClear;
    /// <summary>N7: no row trigger on symbols is left in a fresh index.</summary>
    [Test] procedure N7_NoTriggerOnSymbols;
    /// <summary>R1: refs over several batches land in order, a NULL column never inherits a neighbour's value.</summary>
    [Test] procedure R1_RefsCrossBatches;
    /// <summary>R2: a rolled back file leaves no bound refs behind for the next one.</summary>
    [Test] procedure R2_RollbackDropsBoundRefs;
    /// <summary>R3: the include variant lands on the ref just written, bound or not.</summary>
    [Test] procedure R3_VariantTagsLastRef;
    /// <summary>U1 (2.1): a rewrite of a file that has rows: a row whose routine keeps its id is updated in place, a row
    /// that moves to another routine gets that routine's id, a new row is added -- the stored rows are the new ones.</summary>
    [Test] procedure U1_RewriteMovesRowsBetweenRoutines;
    /// <summary>A1 (2.1): GetTransitiveAncestors answers the same inside BeginAncestorBulk / EndAncestorBulk as outside:
    /// a resolved chain, an unresolved leaf, and a class with no ancestor.</summary>
    [Test] procedure A1_AncestorBulkSameAnswer;
    /// <summary>C1 (2.1 FACTSPEED3): the dispatch resolver reads the classes once per run and probes a class-reference
    /// type name once (two symbols queries for six classref arguments), and the arguments still name the right class
    /// at the right position.</summary>
    [Test] procedure C1_ClassRefNamesReadOnce;
    /// <summary>A2 (2.1 FACTSPEED3): the link stages after ancestry (facts-inherited, helpers, prop-types) and the
    /// calls pass walk the ancestors inside an ancestor bulk: an index whose prop-types fills a re-published property
    /// two classes down and whose calls pass binds that property issues no per-hop type_ancestors query (was 8:
    /// 3 prop-types, 5 calls).</summary>
    [Test] procedure A2_LinkStagesWalkInBulk;
    /// <summary>H1 (2.1 FACTSPEED3): the helpers stage reads only the symbols named like a helper's target (one row
    /// here, among a dozen symbols), and still binds the helper to its record.</summary>
    [Test] procedure H1_HelpersReadTargetNamesOnly;
    /// <summary>P1 (2.1 FACTSPEED3): the purity contexts come from one slim read of the params and locals, not from two
    /// whole-row FindSymbolsByKind reads, and a routine that writes only its local and Result is still effect-free.</summary>
    [Test] procedure P1_PurityContextsSlimRead;
    /// <summary>D1: the bindings are read once: they outlive the form file's deletion.</summary>
    [Test] procedure D1_FormFileReadOnce;
    /// <summary>D2: "no form file" is remembered too, and another source file is asked afresh.</summary>
    [Test] procedure D2_MissingFormFileRemembered;
  end;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.SysUtils,
  System.Variants,
  DLT.WorkDir,
  DLT.Engine,
  DRagLint.Index.DispatchResolver,
  DRagLint.Doc.SymbolFacts;

const
  SYMBOLS_MAX = 2;
  PX_OLD_0 = 7; { param_index values, one per write and symbol }
  PX_OLD_1 = 8;
  PX_LATER = 9;
  PX_NEW = 5;
  DFM_TEXT = 'object frmOne: TfrmOne'#13#10'  OnCreate = FormCreate'#13#10'end'#13#10;

procedure TDLV171FactSpeedTest.Setup;
begin
  FDir  := TDLWorkDir.New('v171factspeed');
  FObj  := TSQLiteSymbolStore.Create(TPath.Combine(FDir, 'facts.sqlite'));
  FStore:= FObj;
  FStore.Migrate;
end;

procedure TDLV171FactSpeedTest.TearDown;
begin
  FObj  := nil;
  FStore:= nil;
  TDLWorkDir.Drop(FDir);
end;

{ One file transaction: two procedures P0 and P1, then one symbol_extras row per pIdx entry with the
  param_index beside it. Returns the stored rows as 'name:param_index|..', by symbol name. }
function TDLV171FactSpeedTest.Put(const pIdx, pParamIndex: TArray<Integer>): string;
var
  Tok: TFileTxToken;
  F  : TExtFileFacts;
  Ids: TDictionary<Integer, Int64>;
begin
  Ids:= TDictionary<Integer, Int64>.Create;
  try
    Tok:= FStore.OpenFileTx('v171extras.pas', 0, 'sha', 'delphi13');
    try
      for var I: Integer:= 0 to SYMBOLS_MAX - 1 do
      begin
        var S: TSymbol:= Default(TSymbol);
        S.Kind         := skProcedure;
        S.Name         := 'P' + IntToStr(I);
        S.QualifiedName:= 'v171extras.' + S.Name;
        S.ParentId     := -1;
        S.StartLine    := I + 1;
        S.EndLine      := I + 1;
        S.StartCol     := 1;
        S.EndCol       := SYMBOLS_MAX;
        Ids.Add(I, FStore.UpsertSymbol(Tok, S));
      end;
      F:= Default(TExtFileFacts);
      Assert.AreEqual(Length(pIdx), Length(pParamIndex), 'one param_index per row');
      for var I: Integer:= 0 to High(pIdx) do  // dl:ok index-possibly-out-of-range@fee2 -- REVIEWED 2026-12-20 FACTSPEED: equal lengths are asserted above
      begin
        var X: TSymbolExtraRow:= Default(TSymbolExtraRow);
        X.SymbolIdx := pIdx[I];
        X.ParamMode := 'var';
        X.ParamIndex:= pParamIndex[I];
        F.SymbolExtras:= F.SymbolExtras + [X];
      end;
      FStore.PutExtFacts(Tok, F, Ids);
      FStore.CommitFileTx(Tok);
    except
      FStore.RollbackFileTx(Tok);
      raise;
    end;
  finally
    Ids.Free;
  end;
  Result:= VarToStrDef(FObj.GetConnection.ExecSQLScalar(
    'SELECT group_concat(n || '':'' || p, ''|'') FROM (SELECT s.name AS n, x.param_index AS p FROM symbol_extras x ' +
    'JOIN symbols s ON s.id = x.symbol_id ORDER BY s.name)'), '');
end;

procedure TDLV171FactSpeedTest.E1_FirstWrite;
begin
  Assert.AreEqual('P0:7|P1:8', Put([0, 1], [PX_OLD_0, PX_OLD_1]));
end;

procedure TDLV171FactSpeedTest.E2_RepeatedSymbolLaterWins;
begin
  Assert.AreEqual('P0:9|P1:8', Put([0, 1, 0], [PX_OLD_0, PX_OLD_1, PX_LATER]));
end;

procedure TDLV171FactSpeedTest.E3_RewriteUpdatesAndTrims;
begin
  Put([0, 1], [PX_OLD_0, PX_OLD_1]);
  Assert.AreEqual('P1:5', Put([1], [PX_NEW]));
end;

procedure TDLV171FactSpeedTest.E4_StringPartsRepeatLaterWins;

  { Writes one file whose only expression has the given part texts at the given part indexes. }
  function PutParts(const pFile: string; const pTexts: TArray<string>; const pParts: TArray<Integer>): string;
  var
    Tok: TFileTxToken;
    F  : TExtFileFacts;
  begin
    Assert.AreEqual(Length(pTexts), Length(pParts), 'one index per text');
    Tok:= FStore.OpenFileTx(pFile, 0, 'sha', 'delphi13');
    try
      F:= Default(TExtFileFacts);
      for var I: Integer:= 0 to High(pTexts) do  // dl:ok index-possibly-out-of-range@0205 -- REVIEWED 2026-12-20 FACTSPEED: equal lengths are asserted above
      begin
        var S: TStringExprPartRow:= Default(TStringExprPartRow);
        S.PartIndex:= pParts[I];
        S.PartText := pTexts[I];
        S.PartKind := 'lit';
        S.Shape    := 'concat';
        F.StringExprs:= F.StringExprs + [S];
      end;
      FStore.PutExtFacts(Tok, F, nil);
      FStore.CommitFileTx(Tok);
    except
      FStore.RollbackFileTx(Tok);
      raise;
    end;
    Result:= VarToStrDef(FObj.GetConnection.ExecSQLScalar('SELECT group_concat(part_index || '':'' || part_text, ''|'') FROM ' +
      '(SELECT e.* FROM string_exprs e JOIN files f ON f.id = e.file_id WHERE f.path LIKE ''%' + pFile + ''' ORDER BY part_index)'), '');
  end;

begin
  Assert.AreEqual('0:a|1:b', PutParts('v171parts.pas', ['a', 'b'], [0, 1]), 'distinct parts');
  Assert.AreEqual('0:c|1:b', PutParts('v171repeat.pas', ['a', 'b', 'c'], [0, 1, 0]), 'the later part 0 wins');
end;

function TDLV171FactSpeedTest.Scalar(const pSql: string): string;
begin
  Result:= VarToStrDef(FObj.GetConnection.ExecSQLScalar(pSql), '<null>');
end;

{ One file: a procedure per name, then pRefs refs named r0, r1, .. (an odd one has a receiver text, an even
  one an enclosing symbol). Committed or rolled back. Returns the first symbol's id. }
function TDLV171FactSpeedTest.PutFile(const pFile: string; const pNames: TArray<string>; pRefs: Integer; pCommit: Boolean): Int64;
var
  Tok: TFileTxToken;
begin
  Result:= 0;
  Tok:= FStore.OpenFileTx(pFile, 0, 'sha', 'delphi13');
  try
    for var I: Integer:= 0 to High(pNames) do
    begin
      var S: TSymbol:= Default(TSymbol);
      S.Kind         := skProcedure;
      S.Name         := pNames[I];
      S.QualifiedName:= ExtractFileName(pFile) + '.' + pNames[I];
      S.ParentId     := -1;
      S.StartLine    := I + 1;
      S.EndLine      := I + 1;
      S.StartCol     := 1;
      var Id: Int64:= FStore.UpsertSymbol(Tok, S);
      if Result = 0 then Result:= Id;
    end;
    for var I: Integer:= 0 to pRefs - 1 do
    begin
      var R: TReference:= Default(TReference);
      R.Kind     := 'call';
      R.NameText := 'r' + IntToStr(I);
      R.StartLine:= I + 1;
      if Odd(I) then R.ReceiverText:= 'Recv' else R.EnclosingSymbolId:= Result;
      FStore.UpsertReference(Tok, R);
    end;
    if pCommit then FStore.CommitFileTx(Tok) else FStore.RollbackFileTx(Tok);
  except
    FStore.RollbackFileTx(Tok);
    raise;
  end;
end;

const
  SQL_NAMES    = 'SELECT group_concat(name, ''|'') FROM (SELECT name FROM symbol_names ORDER BY name)';
  SQL_TABLE    = 'SELECT COUNT(*) FROM sqlite_master WHERE name = ''symbol_names''';
  SQL_TRIGGERS = 'SELECT COUNT(*) FROM sqlite_master WHERE type = ''trigger'' AND tbl_name = ''symbols''';
  { 0 = symbol_names is exactly the distinct names of symbols }
  SQL_OFF      = 'SELECT (SELECT COUNT(*) FROM (SELECT DISTINCT name FROM symbols EXCEPT SELECT name FROM symbol_names)) + ' +
                 '(SELECT COUNT(*) FROM (SELECT name FROM symbol_names EXCEPT SELECT name FROM symbols))';

procedure TDLV171FactSpeedTest.N1_NamesFilledAfterFreshWalk;
begin
  FStore.BeginFileBatch;
  PutFile('v171n1.pas', ['Beta', 'Alpha', 'Beta'], 0, True);
  Assert.AreEqual('0', Scalar(SQL_TABLE), 'no table while the walk runs');
  FStore.Checkpoint;
  Assert.AreEqual('Alpha|Beta', Scalar(SQL_NAMES));
  PutFile('v171n1b.pas', ['Gamma'], 0, True);
  Assert.AreEqual('Alpha|Beta|Gamma', Scalar(SQL_NAMES), 'settled with the next file');
end;

procedure TDLV171FactSpeedTest.N2_InterruptedWalkHealed;
begin
  FStore.BeginFileBatch;
  PutFile('v171n2.pas', ['Beta', 'Alpha'], 0, True);
  FStore.EndFileBatch; { the files are stored, the fill is not }
  Assert.AreEqual('0', Scalar(SQL_TABLE), 'still owed');
  FStore.Migrate;
  Assert.AreEqual('Alpha|Beta', Scalar(SQL_NAMES));
end;

procedure TDLV171FactSpeedTest.N3_LaterFilesKeepItExact;
begin
  PutFile('v171n3.pas', ['Alpha', 'Shared'], 0, True);
  Assert.AreEqual('Alpha|Shared', Scalar(SQL_NAMES), 'one file outside a walk');
  FStore.BeginFileBatch;
  PutFile('v171n3b.pas', ['Beta', 'Shared'], 0, True);
  FStore.Checkpoint;
  Assert.AreEqual('Alpha|Beta|Shared', Scalar(SQL_NAMES), 'a walk');
  PutFile('v171n3.pas', ['ALPHA', 'New'], 0, True);
  Assert.AreEqual('ALPHA|Beta|New|Shared', Scalar(SQL_NAMES), 're-cased, added; Shared stays through the other file');
  PutFile('v171n3b.pas', ['Beta'], 0, True);
  Assert.AreEqual('ALPHA|Beta|New', Scalar(SQL_NAMES), 'Shared left with its last symbol');
  Assert.AreEqual('0', Scalar(SQL_OFF));
end;

procedure TDLV171FactSpeedTest.N4_RolledBackFileChangesNothing;
begin
  PutFile('v171n4.pas', ['Alpha', 'Beta'], 0, True);
  PutFile('v171n4.pas', ['Alpha', 'Gamma'], 0, False);
  Assert.AreEqual('Alpha|Beta', Scalar(SQL_NAMES));
  Assert.AreEqual('0', Scalar(SQL_OFF));
  PutFile('v171n4b.pas', ['Delta'], 0, True);
  Assert.AreEqual('Alpha|Beta|Delta', Scalar(SQL_NAMES), 'nothing of the rolled back file leaks into the next one');
end;

procedure TDLV171FactSpeedTest.N5_MigrateDropsTriggersAndHeals;
begin
  PutFile('v171n5.pas', ['Alpha'], 0, True);
  FObj.GetConnection.ExecSQL('CREATE TRIGGER symbol_names_ai AFTER INSERT ON symbols BEGIN ' +
    'INSERT OR IGNORE INTO symbol_names(name) VALUES (new.name); END');
  FStore.Migrate;
  Assert.AreEqual('0', Scalar(SQL_TRIGGERS), 'the trigger is gone');
  FObj.GetConnection.ExecSQL('INSERT INTO symbols(file_id, kind, name, qualified_name, start_line, start_col, end_line, end_col) ' +
    'SELECT file_id, kind, ''Behind'', ''v171n5.Behind'', 1, 1, 1, 1 FROM symbols LIMIT 1');
  Assert.AreEqual('Alpha', Scalar(SQL_NAMES), 'positive control: the foreign row is not in the table');
  FStore.Migrate;
  Assert.AreEqual('Alpha|Behind', Scalar(SQL_NAMES));
end;

procedure TDLV171FactSpeedTest.N6_EvictPurgeAndClear;
var
  Gone: string;
begin
  Gone:= TPath.Combine(FDir, 'gone');
  TDirectory.CreateDirectory(Gone); { a root that is not there is not pruned }
  PutFile(TPath.Combine(Gone, 'n6a.pas'), ['Alpha', 'Shared'], 0, True);
  PutFile(TPath.Combine(Gone, 'n6b.pas'), ['Beta'], 0, True);
  PutFile('v171n6.pas', ['Shared', 'Local'], 0, True);
  Assert.AreEqual(2, Integer(Length(FStore.PruneMissingFiles([Gone]))), 'positive control: both files go');
  Assert.AreEqual('Local|Shared', Scalar(SQL_NAMES), 'evicted');
  FObj.GetConnection.ExecSQL('UPDATE symbols SET kind = ''local_var'' WHERE name = ''Local''');
  FObj.PurgeLocals;
  Assert.AreEqual('Shared', Scalar(SQL_NAMES), 'purged');
  FStore.ClearAllFiles;
  Assert.AreEqual('<null>', Scalar(SQL_NAMES), 'cleared');
end;

procedure TDLV171FactSpeedTest.N7_NoTriggerOnSymbols;
begin
  Assert.AreEqual('0', Scalar(SQL_TRIGGERS));
end;

procedure TDLV171FactSpeedTest.R1_RefsCrossBatches;
const
  REFS_MANY = 1100; { two full batches of 512 and a part }
begin
  PutFile('v171r1.pas', ['P'], REFS_MANY, True);
  Assert.AreEqual(IntToStr(REFS_MANY), Scalar('SELECT COUNT(*) FROM refs'));
  Assert.AreEqual('0', Scalar('SELECT COUNT(*) FROM refs a JOIN refs b ON b.id = a.id + 1 WHERE b.start_line <> a.start_line + 1'), 'ids in order');
  Assert.AreEqual('0', Scalar('SELECT COUNT(*) FROM refs WHERE (start_line % 2 = 0) <> (receiver_text IS NOT NULL)'), 'receiver_text');
  Assert.AreEqual('0', Scalar('SELECT COUNT(*) FROM refs WHERE (start_line % 2 = 1) <> (enclosing_symbol_id IS NOT NULL)'), 'enclosing_symbol_id');
  Assert.AreEqual('0', Scalar('SELECT COUNT(*) FROM refs WHERE symbol_id IS NOT NULL OR access_mode IS NOT NULL'), 'never set');
end;

procedure TDLV171FactSpeedTest.R2_RollbackDropsBoundRefs;
const
  REFS_FEW = 3;
begin
  PutFile('v171r2.pas', ['P'], REFS_FEW, False);
  PutFile('v171r2b.pas', ['Q'], 1, True);
  Assert.AreEqual('1', Scalar('SELECT COUNT(*) FROM refs'));
end;

procedure TDLV171FactSpeedTest.R3_VariantTagsLastRef;
const
  VARIANT_NO = 2;
var
  Tok: TFileTxToken;
  R  : TReference;
begin
  Tok:= FStore.OpenFileTx('v171r3.pas', 0, 'sha', 'delphi13');
  try
    R:= Default(TReference);
    R.Kind:= 'call';
    for var N: string in ['a', 'b', 'c'] do
    begin
      R.NameText:= N;
      FStore.UpsertReference(Tok, R);
      if N = 'b' then FStore.TagLastRefIncVariant(Tok, VARIANT_NO);
    end;
    FStore.CommitFileTx(Tok);
  except
    FStore.RollbackFileTx(Tok);
    raise;
  end;
  Assert.AreEqual('a0|b2|c0', Scalar('SELECT group_concat(name_text || inc_variant, ''|'') FROM (SELECT * FROM refs ORDER BY id)'));
end;

procedure TDLV171FactSpeedTest.U1_RewriteMovesRowsBetweenRoutines;
const
  LINE_A = 10;
  LINE_B = 20;

  { One file with routines P0 and P1; one loop_facts row and one alias_events row per entry of pOwners (0 = P0,
    1 = P1), with the line beside it. }
  procedure Write(const pOwners, pLines: TArray<Integer>);
  var
    Tok: TFileTxToken;
    F  : TExtFileFacts;
    Ids: array[0..1] of Int64;
  begin
    Assert.AreEqual(Length(pOwners), Length(pLines), 'one line per row');
    Tok:= FStore.OpenFileTx('v171u1.pas', 0, 'sha', 'delphi13');
    try
      for var I: Integer:= 0 to 1 do
      begin
        var S: TSymbol:= Default(TSymbol);
        S.Kind         := skProcedure;
        S.Name         := 'P' + IntToStr(I);
        S.QualifiedName:= 'v171u1.P' + IntToStr(I);
        S.ParentId     := -1;
        S.StartLine    := I + 1;
        S.EndLine      := I + 1;
        S.StartCol     := 1;
        Ids[I]:= FStore.UpsertSymbol(Tok, S);
      end;
      F:= Default(TExtFileFacts);
      for var I: Integer:= 0 to High(pOwners) do  // dl:ok index-possibly-out-of-range@8b38 -- REVIEWED 2026-12-20 FACTSPEED2: equal lengths are asserted above the loop
      begin
        var Lp: TLoopFactRow:= Default(TLoopFactRow);
        Lp.SymbolId := Ids[pOwners[I]];
        Lp.Kind     := 'for';
        Lp.StartLine:= pLines[I];
        F.LoopFacts:= F.LoopFacts + [Lp];
        var E: TAliasEventRow:= Default(TAliasEventRow);
        E.SymbolId:= Ids[pOwners[I]];
        E.EvKind  := 'free';
        E.ViaKind := 'obj';
        E.Line    := pLines[I];
        F.AliasEvents:= F.AliasEvents + [E];
      end;
      FStore.PutExtFacts(Tok, F, nil);
      FStore.CommitFileTx(Tok);
    except
      FStore.RollbackFileTx(Tok);
      raise;
    end;
  end;

  function Rows(const pTable, pLineCol: string): string;
  begin
    Result:= Scalar('SELECT group_concat(t.ordinal || '':'' || s.name || '':'' || t.' + pLineCol + ', ''|'') FROM ' +
      '(SELECT * FROM ' + pTable + ' ORDER BY ordinal) t JOIN symbols s ON s.id = t.symbol_id');
  end;

begin
  Write([0, 0], [LINE_A, LINE_A]);
  Assert.AreEqual('0:P0:10|1:P0:10', Rows('loop_facts', 'start_line'), 'positive control: the first write');
  Write([0, 1, 1], [LINE_B, LINE_A, LINE_B]);
  Assert.AreEqual('0:P0:20|1:P1:10|2:P1:20', Rows('loop_facts', 'start_line'), 'loop_facts after the rewrite');
  Assert.AreEqual('0:P0:20|1:P1:10|2:P1:20', Rows('alias_events', 'line'), 'alias_events after the rewrite');
end;

procedure TDLV171FactSpeedTest.A1_AncestorBulkSameAnswer;

  function Text(const pAncs: TArray<TTypeAncestor>): string;
  begin
    Result:= '';
    for var A: TTypeAncestor in pAncs do
      Result:= Result + Format('%s/%s/%s/%d|', [A.Name, A.Kind, BoolToStr(A.Resolved, True), Ord(A.SymbolId > 0)]);  // dl:ok concat-in-loop -- REVIEWED 2026-12-20 FACTSPEED2: three ancestors at most
  end;

var
  Ids: array[0..2] of Int64;
  Tok: TFileTxToken;
begin
  Tok:= FStore.OpenFileTx('v171a1.pas', 0, 'sha', 'delphi13');
  try
    for var I: Integer:= 0 to 2 do
    begin
      var S: TSymbol:= Default(TSymbol);
      S.Kind         := skClass;
      S.Name         := 'TA' + IntToStr(I);
      S.QualifiedName:= 'v171a1.TA' + IntToStr(I);
      S.ParentId     := -1;
      S.StartLine    := I + 1;
      S.EndLine      := I + 1;
      S.StartCol     := 1;
      Ids[I]:= FStore.UpsertSymbol(Tok, S);
    end;
    FStore.CommitFileTx(Tok);
  except
    FStore.RollbackFileTx(Tok);
    raise;
  end;
  { TA2 -> TA1 -> TA0 resolved, TA0 -> TObjectGone unresolved }
  FObj.GetConnection.ExecSQL('INSERT INTO type_ancestors(symbol_id, ordinal, ancestor_name, ancestor_kind, ancestor_symbol_id, ancestor_file_id) ' +
    'SELECT ?, 0, ''TA1'', ''class'', ?, file_id FROM symbols WHERE id = ?', [Ids[2], Ids[1], Ids[1]]);
  FObj.GetConnection.ExecSQL('INSERT INTO type_ancestors(symbol_id, ordinal, ancestor_name, ancestor_kind, ancestor_symbol_id, ancestor_file_id) ' +
    'SELECT ?, 0, ''TA0'', ''class'', ?, file_id FROM symbols WHERE id = ?', [Ids[1], Ids[0], Ids[0]]);
  FObj.GetConnection.ExecSQL('INSERT INTO type_ancestors(symbol_id, ordinal, ancestor_name, ancestor_kind) VALUES (?, 0, ''TObjectGone'', ''class'')', [Ids[0]]);
  var Outside: string:= Text(FStore.GetTransitiveAncestors(Ids[2])) + '#' + Text(FStore.GetTransitiveAncestors(Ids[0]));
  Assert.AreEqual('TA1/class/True/1|TA0/class/True/1|TObjectGone/class/False/0|#TObjectGone/class/False/0|', Outside,
    'positive control: the walk itself');
  FStore.BeginAncestorBulk;
  try
    Assert.AreEqual(Outside, Text(FStore.GetTransitiveAncestors(Ids[2])) + '#' + Text(FStore.GetTransitiveAncestors(Ids[0])), 'inside the bulk');
    Assert.AreEqual('', Text(FStore.GetTransitiveAncestors(High(Int64))), 'a symbol without rows');
  finally
    FStore.EndAncestorBulk;
  end;
end;

procedure TDLV171FactSpeedTest.C1_ClassRefNamesReadOnce;
const
  CR_UNIT = 'unit uCr;'#13#10'interface'#13#10'type'#13#10'  TBase = class end;'#13#10'  TA = class(TBase) end;'#13#10 +
    '  TB = class(TBase) end;'#13#10'  TC = class(TBase) end;'#13#10'  TBaseClass = class of TBase;'#13#10 +
    'procedure Make(AFirst: TBaseClass; ASecond: TBaseClass);'#13#10'procedure Use;'#13#10'implementation'#13#10 +
    'procedure Make(AFirst: TBaseClass; ASecond: TBaseClass);'#13#10'begin'#13#10'end;'#13#10 +
    'procedure Use;'#13#10'begin'#13#10'  Make(TA, TB);'#13#10'  Make(TC, TA);'#13#10'  Make(TB, TC);'#13#10'end;'#13#10'end.'#13#10;
var
  Src, Db: string;
begin
  Src:= TPath.Combine(FDir, 'cr');
  TDirectory.CreateDirectory(Src);
  TFile.WriteAllText(TPath.Combine(Src, 'uCr.pas'), CR_UNIT, TEncoding.ANSI);
  Db:= TPath.Combine(FDir, 'cr.sqlite');
  Assert.AreEqual(0, TDLEngine.Run(['index', Src, '--db', Db, '--library-db', 'none'], FDir).ExitCode, 'index exits 0');
  var Obj: TSQLiteSymbolStore:= TSQLiteSymbolStore.Create(Db);
  var Store: ISymbolStore:= Obj;
  var Res: TDispatchResolver:= TDispatchResolver.Create(Store, Obj.GetConnection, []);
  try
    Res.Run;
    var Got: string:= '';
    for var A: TClassRefArg in Res.Args do
      Got:= Got + IntToStr(A.ArgIndex) + ':' + VarToStrDef(Obj.GetConnection.ExecSQLScalar(  // dl:ok concat-in-loop -- REVIEWED 2026-12-20 FACTSPEED3: six arguments
        'SELECT name FROM symbols WHERE id = ?', [A.ClassId]), '?') + '|';
    Assert.AreEqual('0:TA|1:TB|0:TC|1:TA|0:TB|1:TC|', Got, 'positive control: every argument, in call order');
    Assert.AreEqual(2, Res.NameQueries, 'class names and class-reference names are read once each');
  finally
    Res.Free;
  end;
end;

procedure TDLV171FactSpeedTest.A2_LinkStagesWalkInBulk;
const
  PT_UNIT = 'unit uPt;'#13#10'interface'#13#10'type'#13#10'  TPt0 = class'#13#10'  private'#13#10'    FCaption: string;'#13#10 +
    '  published'#13#10'    property Caption: string read FCaption write FCaption;'#13#10'  end;'#13#10 +
    '  TPt1 = class(TPt0) end;'#13#10'  TPt2 = class(TPt1)'#13#10'  published'#13#10'    property Caption;'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.'#13#10;
var
  Src: string;
begin
  Src:= TPath.Combine(FDir, 'pt');
  TDirectory.CreateDirectory(Src);
  TFile.WriteAllText(TPath.Combine(Src, 'uPt.pas'), PT_UNIT, TEncoding.ANSI);
  var Before: Int64:= TSQLiteSymbolStore.AncestorHopQueries;
  var Res: TDLRunResult:= TDLEngine.RunInProc(['index', Src, '--db', TPath.Combine(FDir, 'pt.sqlite'), '--library-db', 'none'], FDir);
  Assert.AreEqual(0, Res.ExitCode, 'index exits 0');
  Assert.Contains(Res.StdOut, '1 bare re-publication(s), 1 filled', 'positive control: prop-types climbed to TPt0');
  Assert.AreEqual(Int64(0), TSQLiteSymbolStore.AncestorHopQueries - Before, 'per-hop type_ancestors queries during the index');
end;

{ A2, H1 and P1 read counters of the store in this process, so their index run must stay in it: in exe mode a child counted, H1 read 0 and A2 / P1 could not fail. }
procedure TDLV171FactSpeedTest.H1_HelpersReadTargetNamesOnly;
const
  HL_UNIT = 'unit uHl;'#13#10'interface'#13#10'type'#13#10'  TPt3 = record X, Y, Z: Integer; end;'#13#10 +
    '  TOther = class'#13#10'    FA, FB: Integer;'#13#10'    procedure Run;'#13#10'  end;'#13#10 +
    '  TPt3Helper = record helper for TPt3'#13#10'    function Sum: Integer;'#13#10'  end;'#13#10 +
    'implementation'#13#10'procedure TOther.Run;'#13#10'begin'#13#10'end;'#13#10 +
    'function TPt3Helper.Sum: Integer;'#13#10'begin'#13#10'  Result:= X + Y + Z;'#13#10'end;'#13#10'end.'#13#10;
var
  Src, Db: string;
begin
  Src:= TPath.Combine(FDir, 'hl');
  TDirectory.CreateDirectory(Src);
  TFile.WriteAllText(TPath.Combine(Src, 'uHl.pas'), HL_UNIT, TEncoding.ANSI);
  Db:= TPath.Combine(FDir, 'hl.sqlite');
  var Before: Int64:= TSQLiteSymbolStore.HelperCandidateRows;
  Assert.AreEqual(0, TDLEngine.RunInProc(['index', Src, '--db', Db, '--library-db', 'none'], FDir).ExitCode, 'index exits 0');
  var Read: Int64:= TSQLiteSymbolStore.HelperCandidateRows - Before;
  var Obj: TSQLiteSymbolStore:= TSQLiteSymbolStore.Create(Db);
  var Store: ISymbolStore:= Obj;
  Assert.AreEqual('TPt3', VarToStrDef(Obj.GetConnection.ExecSQLScalar(
    'SELECT s.name FROM type_helpers h JOIN symbols s ON s.id = h.target_symbol_id'), ''), 'positive control: the helper is bound');
  Assert.AreEqual(Int64(1), Read, 'candidate rows read by the helpers stage');
end;

procedure TDLV171FactSpeedTest.P1_PurityContextsSlimRead;
const
  PU_UNIT = 'unit uPu;'#13#10'interface'#13#10'var'#13#10'  GCount: Integer;'#13#10 +
    'function Add(A, B: Integer): Integer;'#13#10'procedure Bump;'#13#10'implementation'#13#10 +
    'function Add(A, B: Integer): Integer;'#13#10'var'#13#10'  T: Integer;'#13#10'begin'#13#10'  T:= A + B;'#13#10 +
    '  Result:= T;'#13#10'end;'#13#10'procedure Bump;'#13#10'begin'#13#10'  GCount:= GCount + 1;'#13#10'end;'#13#10'end.'#13#10;
var
  Src: string;
begin
  Src:= TPath.Combine(FDir, 'pu');
  TDirectory.CreateDirectory(Src);
  TFile.WriteAllText(TPath.Combine(Src, 'uPu.pas'), PU_UNIT, TEncoding.ANSI);
  var Before: Int64:= TSQLiteSymbolStore.ParamLocalByKindReads;
  var Res: TDLRunResult:= TDLEngine.RunInProc(['index', Src, '--db', TPath.Combine(FDir, 'pu.sqlite'), '--library-db', 'none'], FDir);
  Assert.AreEqual(0, Res.ExitCode, 'index exits 0');
  Assert.Contains(Res.StdOut, '2 routine(s), 1 effect-free', 'positive control: Add writes only its local and Result');
  Assert.AreEqual(Int64(0), TSQLiteSymbolStore.ParamLocalByKindReads - Before, 'whole-row param / local_var reads during the index');
end;

procedure TDLV171FactSpeedTest.D1_FormFileReadOnce;
var
  Scope : TSymbolFactsScope;
  Ids   : TDictionary<Integer, Int64>;
  Source: string;
  Root  : string;
begin
  Source:= TPath.Combine(FDir, 'uOne.pas');
  TFile.WriteAllText(TPath.ChangeExtension(Source, '.dfm'), DFM_TEXT, TEncoding.ASCII);
  Ids:= TDictionary<Integer, Int64>.Create;
  Scope:= TSymbolFactsScope.Create(nil, Ids);
  try
    Assert.IsNotNull(Scope.DfmEvents(Source, Root), 'form file found');
    Assert.AreEqual('frmOne.OnCreate', Scope.DfmEvents(Source, Root)['formcreate']);
    TFile.Delete(TPath.ChangeExtension(Source, '.dfm'));
    Assert.AreEqual('frmOne.OnCreate', Scope.DfmEvents(Source, Root)['formcreate'], 'answered from memory');
    Assert.AreEqual('tfrmone', LowerCase(Root));
  finally
    Scope.Free;
    Ids.Free;
  end;
end;

procedure TDLV171FactSpeedTest.D2_MissingFormFileRemembered;
var
  Scope: TSymbolFactsScope;
  Ids  : TDictionary<Integer, Int64>;
  Plain: string;
  Form : string;
  Root : string;
begin
  Plain:= TPath.Combine(FDir, 'uPlain.pas');
  Form := TPath.Combine(FDir, 'uForm.pas');
  Ids:= TDictionary<Integer, Int64>.Create;
  Scope:= TSymbolFactsScope.Create(nil, Ids);
  try
    Assert.IsNull(Scope.DfmEvents(Plain, Root), 'no form file');
    TFile.WriteAllText(TPath.ChangeExtension(Plain, '.dfm'), DFM_TEXT, TEncoding.ASCII);
    TFile.WriteAllText(TPath.ChangeExtension(Form, '.fmx'), DFM_TEXT, TEncoding.ASCII);
    Assert.IsNull(Scope.DfmEvents(Plain, Root), 'remembered');
    Assert.IsNotNull(Scope.DfmEvents(Form, Root), 'another file is asked, .fmx included');
  finally
    Scope.Free;
    Ids.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171FactSpeedTest);

end.
