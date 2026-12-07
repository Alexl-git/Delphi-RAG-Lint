unit DLT.T4ds7.ExtsSchema;

/// <summary>Twin of run_v156_EXTS_schema.ps1: the store seam of the 1.56 extractor bump: the nine tables, FTS mirror, indexes and columns exist after a fresh index, the seeded store round trip (DRAGLINT_TEST_V156_STORE) reads every fact back, a second seeded run replaces rows, and the REAL emitters keep the facts of both define contexts of an include.</summary>
/// <remarks>34 checks, 1:1 with the runner PASS lines (T8 needs -BaseExe, an older engine, and is not run by the runner either). Fixture tests\fixtures\v156-exts copied twice; the T9 include fixture is written into the scratch folder. Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_EXTS_schema.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7ExtsSchemaTest = class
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
    procedure T1ExtsSchemaCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.Generics.Collections,
  System.RegularExpressions,
  System.Math,
  Winapi.Windows;

const
  CFact: array[0..4] of string = ('symbol_extras', 'ds_field_accesses', 'loop_facts', 'call_literal_args', 'indirect_edges');
  CConcept: array[0..3] of string = ('repo_copy', 'concept_fields', 'concept_texts', 'concept_links');
  CWantIdx: array[0..14] of string = ('idx_symbol_extras_file', 'idx_ds_field_accesses_sym', 'idx_ds_field_accesses_pos', 'idx_loop_facts_sym',
    'idx_call_literal_args_call', 'idx_call_literal_args_sym', 'idx_call_literal_args_name', 'idx_indirect_edges_ref',
    'idx_indirect_edges_caller', 'idx_indirect_edges_target', 'idx_concept_texts_field', 'idx_concept_links_field',
    'idx_concept_links_file', 'idx_concept_links_symbol', 'idx_concept_links_encl');
  CWantCols: array[0..8, 0..1] of string = (
    ('symbol_extras', 'symbol_id,file_id,noreturn,variant_part,variant_tag,param_mode,param_index,variant_path'),
    ('ds_field_accesses', 'file_id,symbol_id,ordinal,mode,line,col,shape,dataset_text,field_text,field_name,name_kind,name_text,accessor,root_kind,root_name,root_index,with_ctx,rhs_start_line,rhs_start_col,rhs_end_line,rhs_end_col,stmt_line,stmt_col'),
    ('loop_facts', 'file_id,symbol_id,ordinal,parent,kind,start_line,start_col,end_line,end_col,cond_start_line,cond_start_col,cond_end_line,cond_end_col'),
    ('call_literal_args', 'file_id,ordinal,symbol_id,call_line,call_col,callee_name,receiver_text,arg_index,arg_count,lit_line,lit_col,lit_kind,value'),
    ('indirect_edges', 'id,ref_id,caller_symbol_id,target_symbol_id,kind,via_text,bind_file_id,bind_line,bind_col,confidence'),
    ('repo_copy', 'id,state,repo_path,repo_sha256,repo_size,repo_mtime_unix,repo_schema_version,copied_at_unix,checked_at_unix,copy_format,derived_format,derived_at_unix,last_error'),
    ('concept_fields', 'id,table_name,field_name,caption,type_text,field_kind,is_calculated,is_lookup,visible'),
    ('concept_texts', 'id,place,text_kind,table_name,field_name,text,uses'),
    ('concept_links', 'id,link_kind,confidence,table_name,field_name,file_id,line,col,form_name,form_class,component_name,dataset_name,symbol_id,enclosing_symbol_id,via,caption'));

type
  /// <summary>The seven counts of one seeded run (the runner's Seed-Counts).</summary>
  TSeedCounts = record
    Dfa, Loops, Cla, Syx, Flows, Must, Edges: Integer;
    function Text: string;
  end;

function TSeedCounts.Text: string;
begin
  Result:= Format('dfa=%d loops=%d cla=%d syx=%d flows=%d must=%d edges=%d', [Dfa, Loops, Cla, Syx, Flows, Must, Edges]);
end;

function CountOf(pFx: TC4Fx; const pDb, pFrom: string): Integer;
begin
  var T: TTwinRows:= TT3.Sql(pFx, pDb, 'SELECT COUNT(*) AS n FROM ' + pFrom);  // dl:ok sql-injection-concat@1c8d -- REVIEWED 2026-12-06 DTEST4D: test query built from constant table and column names of the runner against a scratch DB
  Result:= (if T.Count = 1 then StrToIntDef(T.Cell(0, 'n'), -1) else -1);
end;

function ColsOf(pFx: TC4Fx; const pDb, pTable: string): string;
begin
  Result:= '';
  var R: TDLProcResult:= TT3.Go(pFx, ['sql', '--query', 'SELECT * FROM ' + pTable + ' LIMIT 0', '--db', pDb, '--json']);  // dl:ok sql-injection-concat@b169 -- REVIEWED 2026-12-06 DTEST4D: test query built from constant table and column names of the runner against a scratch DB
  if R.ExitCode <> 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Substring(Max(0, R.StdOut.IndexOf('{'))));
  try
    var Cs: TJSONValue:= (if J = nil then nil else J.FindValue('columns'));
    if Cs is TJSONArray then
      for var V: TJSONValue in TJSONArray(Cs) do
        Result:= Result + (if Result = '' then '' else ',') + (if V is TJSONObject then V.GetValue<string>('name') else V.Value);
  finally
    J.Free;
  end;
end;

function SeedCounts(pFx: TC4Fx; const pDb: string): TSeedCounts;
begin
  Result.Dfa:= CountOf(pFx, pDb, 'ds_field_accesses');
  Result.Loops:= CountOf(pFx, pDb, 'loop_facts');
  Result.Cla:= CountOf(pFx, pDb, 'call_literal_args WHERE callee_name = ''SelfCheckCall''');
  Result.Syx:= CountOf(pFx, pDb, 'symbol_extras WHERE noreturn = 1 AND param_mode = ''out''');
  Result.Flows:= CountOf(pFx, pDb, 'data_flows WHERE dst_kind = ''dsfield'' AND src_kind = ''except'' AND val_class = ''int''');
  Result.Must:= CountOf(pFx, pDb, 'symbol_facts f JOIN symbols s ON s.id = f.symbol_id WHERE f.must_writes = CASE s.name WHEN ''Fill'' THEN ''FTotal'' ELSE ''Result'' END');
  Result.Edges:= CountOf(pFx, pDb, 'indirect_edges WHERE kind = ''method-pointer'' AND caller_symbol_id = target_symbol_id');
end;

function SeededIndex(pFx: TC4Fx; const pDir, pDb: string; out pCode: Integer): string;
begin
  SetEnvironmentVariable('DRAGLINT_TEST_V156_STORE', '1');
  try
    var R: TDLProcResult:= TT3.Go(pFx, ['index', pDir, '--db', pDb]);
    pCode:= R.ExitCode;
    Result:= R.Both;
  finally
    SetEnvironmentVariable('DRAGLINT_TEST_V156_STORE', nil);
  end;
end;

function SortedJoin(pList: TStringList; const pSep: string): string;
begin
  pList.Sort;
  Result:= '';
  for var S: string in pList do
    Result:= Result + (if Result = '' then '' else pSep) + S;
end;

function Quoted(const pNames: array of string): string;
begin
  Result:= '';
  for var N: string in pNames do
    Result:= Result + (if Result = '' then '' else ', ') + '''' + N + '''';
end;

procedure TDLT4ds7ExtsSchemaTest.SetupFixture;  // dl:ok cyclomatic-complexity@a9a0 -- REVIEWED 2026-12-06 DTEST4D: straight transcription of the runner script body, one check per branch, kept 1:1 for review against the runner
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7exts');
  try
    Fx.CopyFixture('tests\fixtures\v156-exts', 'plain');
    var Db1: string:= Fx.P('plain.sqlite');
    var Rc1: Integer:= TT3.Go(Fx, ['index', Fx.P('plain'), '--db', Db1]).ExitCode;
    var NFiles: Integer:= CountOf(Fx, Db1, 'files');
    FRec.Add('VACUITY the fixture was indexed', (Rc1 = 0) and (NFiles >= 2), Format('(rc %d, files %d)', [Rc1, NFiles]));
    // T1
    var AllT: TArray<string>:= nil;
    for var T: string in CFact do
      AllT:= AllT + [T];
    for var T: string in CConcept do
      AllT:= AllT + [T];
    var Tabs: TTwinRows:= TT3.Sql(Fx, Db1, 'SELECT name FROM sqlite_master WHERE type = ''table'' AND name IN (' + Quoted(AllT) + ') ORDER BY name');
    var Got: TStringList:= TStringList.Create;
    var Want: TStringList:= TStringList.Create;
    try
      for var R: Integer:= 0 to Tabs.Count - 1 do
        Got.Add(Tabs.Cell(R, 'name'));
      for var T: string in AllT do
        Want.Add(T);
      var GotS: string:= SortedJoin(Got, ',');
      FRec.Add('T1 the nine 1.56 tables exist', GotS = SortedJoin(Want, ','), '(' + GotS + ')');
    finally
      Want.Free;
      Got.Free;
    end;
    FRec.Add('T1 concept_texts_fts exists (FTS5)', TT3.Sql(Fx, Db1, 'SELECT name FROM sqlite_master WHERE name = ''concept_texts_fts''').Count = 1);
    // T2
    for var I: Integer:= 0 to High(CWantCols) do
    begin
      var Cols: string:= ColsOf(Fx, Db1, CWantCols[I, 0]);
      FRec.Add('T2 columns of ' + CWantCols[I, 0], Cols = CWantCols[I, 1], '(got: ' + Cols + ')');
    end;
    // T3
    var Idx: TTwinRows:= TT3.Sql(Fx, Db1, 'SELECT name FROM sqlite_master WHERE type = ''index'' AND name IN (' + Quoted(CWantIdx) + ')');
    var Miss: string:= '';
    for var N: string in CWantIdx do
      if not Idx.Has(['name', N]) then
        Miss:= Miss + (if Miss = '' then '' else ', ') + N;
    FRec.Add('T3 the 15 indexes exist', Miss = '', '(missing: ' + Miss + ')');
    var RIdx: TTwinRows:= TT3.Sql(Fx, Db1, 'SELECT sql FROM sqlite_master WHERE type = ''index'' AND name = ''idx_refs_file_line''');
    var RSql: string:= (if RIdx.Count = 1 then TRegEx.Replace(RIdx.Cell(0, 'sql'), '\s+', '') else '');
    FRec.Add('T3 idx_refs_file_line is on refs(file_id, start_line)', TRegEx.IsMatch(RSql, 'ONrefs\(file_id,start_line\)$'), '(' + RSql + ')');
    // T4
    FRec.Add('T4 data_flows.val_class exists', TRegEx.IsMatch(ColsOf(Fx, Db1, 'data_flows'), '(^|,)val_class$'));
    FRec.Add('T4 symbol_facts.must_writes exists', TRegEx.IsMatch(ColsOf(Fx, Db1, 'symbol_facts'), '(^|,)must_writes(,|$)'));
    // T5
    var Unreadable: Integer:= 0;
    var PlainText: string:= '';
    for var T: string in CFact do
    begin
      var N: Integer:= CountOf(Fx, Db1, T);
      if N < 0 then
        Inc(Unreadable);
      PlainText:= PlainText + (if PlainText = '' then '' else ' ') + T + '=' + IntToStr(N);
    end;
    FRec.Add('T5 the fact tables are readable after a plain run', Unreadable = 0, '(' + PlainText + ')');
    // T6
    Fx.CopyFixture('tests\fixtures\v156-exts', 'seed');
    var Db2: string:= Fx.P('seed.sqlite');
    var Rc2: Integer;
    var Log2: string:= SeededIndex(Fx, Fx.P('seed'), Db2, Rc2);
    var PerFile: TDictionary<string, string>:= TDictionary<string, string>.Create;
    var PerSyx: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
    try
      for var M: TMatch in TRegEx.Matches(Log2, 'v156-store-selfcheck: ok file=(\S+) dfa=(\d+) loops=(\d+) cla=(\d+) syx=(\d+)') do
      begin
        PerFile.AddOrSetValue(M.Groups[1].Value, M.Groups[2].Value + ',' + M.Groups[3].Value + ',' + M.Groups[4].Value);
        PerSyx.AddOrSetValue(M.Groups[1].Value, StrToInt(M.Groups[5].Value));
      end;
      var SeededOk: TFunc<string, Integer, Integer, Boolean>:= function(pFile: string; pN, pLoops: Integer): Boolean
        begin
          var S: string;
          var Y: Integer;
          Result:= PerFile.TryGetValue(pFile, S) and (S = Format('%d,%d,%d', [pN, pLoops, pN])) and PerSyx.TryGetValue(pFile, Y) and (Y >= pN);
        end;
      var ShowFile: TFunc<string, string>:= function(pFile: string): string
        begin
          var S: string;
          var Y: Integer;
          PerFile.TryGetValue(pFile, S);
          PerSyx.TryGetValue(pFile, Y);
          Result:= Format('(%s,%d)', [S, Y]);
        end;
      FRec.Add('T6 seeded run ends with exit 0', Rc2 = 0, Format('(rc %d)', [Rc2]));
      FRec.Add('T6 uExtsA.pas read back 3 rows of each fact (syx >= 3)', SeededOk('uExtsA.pas', 3, 3), ShowFile('uExtsA.pas'));
      FRec.Add('T6 uExtsB.pas read back 1 row of each fact + the real loop of SumTo (syx >= 1)', SeededOk('uExtsB.pas', 1, 2), ShowFile('uExtsB.pas'));
    finally
      PerSyx.Free;
      PerFile.Free;
    end;
    FRec.Add('T6 no read-back difference reported', not TRegEx.IsMatch(Log2, 'reads back differently'));
    var Must: TStringList:= TStringList.Create;
    try
      for var M: TMatch in TRegEx.Matches(Log2, 'v156-store-selfcheck: must file=(\S+) routine=(\S+) must_writes=\[([^\]]*)\]') do
        Must.Add(M.Groups[2].Value + '=' + M.Groups[3].Value);
      var MustGot: string:= SortedJoin(Must, ' ');
      FRec.Add('T6 must_writes read back as the real analysis wrote it', MustGot = 'Fill=FTotal SumTo=Result Total=Result Twice=Result', '(' + MustGot + ')');
    finally
      Must.Free;
    end;
    var C2: TSeedCounts:= SeedCounts(Fx, Db2);
    FRec.Add('T6 four rows of every per-file fact (loops: 4 seeded + 1 real), one indirect edge', (C2.Dfa = 4) and (C2.Loops = 5) and (C2.Cla = 4) and (C2.Syx = 4) and (C2.Flows = 4) and (C2.Must = 4) and (C2.Edges = 1), '(' + C2.Text + ')');  // dl:ok boolean-expression-complexity@f3b5, magic-literal@f3b5 -- REVIEWED 2026-12-06 DTEST4D: conjunction copied 1:1 from the runner check expression; REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
    var FillMust: TTwinRows:= TT3.Sql(Fx, Db2, 'SELECT f.must_writes AS m FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id WHERE s.name = ''Fill''');
    FRec.Add('T6 control: must_writes is not seeded (Fill stores FTotal, not Result)', (FillMust.Count = 1) and (FillMust.Cell(0, 'm') = 'FTotal'), '(' + FillMust.Cell(0, 'm') + ')');
    var Names: TTwinRows:= TT3.Sql(Fx, Db2, 'SELECT a.field_name AS f, s.name AS n FROM ds_field_accesses a JOIN symbols s ON s.id = a.symbol_id ORDER BY a.file_id, a.ordinal');
    var Differ: Integer:= 0;
    for var R: Integer:= 0 to Names.Count - 1 do
      if Names.Cell(R, 'f') <> Names.Cell(R, 'n') then
        Inc(Differ);
    FRec.Add('T6 ds_field_accesses.symbol_id joins the routine that was seeded', (Names.Count = 4) and (Differ = 0), '(rows ' + IntToStr(Names.Count) + ')');  // dl:ok magic-literal@f84d -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
    var Ords: TTwinRows:= TT3.Sql(Fx, Db2, 'SELECT ordinal FROM ds_field_accesses a JOIN files f ON f.id = a.file_id WHERE f.path LIKE ''%uExtsA.pas'' ORDER BY ordinal');
    var OrdText: string:= '';
    for var R: Integer:= 0 to Ords.Count - 1 do
      OrdText:= OrdText + (if OrdText = '' then '' else ',') + Ords.Cell(R, 'ordinal');
    FRec.Add('T6 ordinals are 0..n-1 within the file', OrdText = '0,1,2', '(' + OrdText + ')');
    // T7
    TFile.AppendAllText(Fx.P('seed\uExtsA.pas'), '// touched'#13#10, TEncoding.ASCII);
    var Rc3: Integer;
    var Log3: string:= SeededIndex(Fx, Fx.P('seed'), Db2, Rc3);
    var C3: TSeedCounts:= SeedCounts(Fx, Db2);
    FRec.Add('T7 second seeded run ends with exit 0', Rc3 = 0, Format('(rc %d)', [Rc3]));
    FRec.Add('T7 the touched unit was re-emitted', TRegEx.IsMatch(Log3, 'v156-store-selfcheck: ok file=uExtsA\.pas dfa=3'));
    FRec.Add('T7 rows are replaced, not added', (C3.Text = C2.Text) and (C3.Dfa = 4), '(' + C3.Text + ')');  // dl:ok magic-literal@3e4b -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
    FRec.Add('T7 GetIndirectEdges reads the edge of run 1', TRegEx.IsMatch(Log3, 'v156-store-selfcheck: indirect-read=1'));
    // T9
    for var U: string in ['XsA', 'XsB'] do
      Fx.Put('inc\' + U + '.pas', 'unit ' + U + ';'#10 + (if U = 'XsA' then '{$DEFINE COMPILE1}' else '') + #10'interface'#10'function Tag(const pS: string): string;'#10'implementation'#10'function Tag(const pS: string): string;'#10'begin'#10'  Result := pS;'#10'end;'#10'{$I XsBody.inc}'#10'end.'#10);
    Fx.Put('inc\XsBody.inc', '{$IFDEF COMPILE1}'#10'procedure OnlyOne(out pA: Integer);'#10'begin'#10'  pA := Length(Tag(''one''));'#10'end;'#10'{$ELSE}'#10'procedure OnlyTwo(out pB: Integer);'#10'begin'#10'  pB := Length(Tag(''two''));'#10'end;'#10'{$ENDIF}'#10'procedure Both(var pC: Integer);'#10'begin'#10'  pC := Length(Tag(''both''));'#10'end;'#10);
    Fx.Put('inc\XsProj.dpr', 'program XsProj;'#10'uses'#10'  XsA in ''XsA.pas'','#10'  XsB in ''XsB.pas'';'#10'begin'#10'end.'#10);
    var Db9: string:= Fx.P('inc.sqlite');
    var Rc9: Integer:= TT3.Go(Fx, ['index', '--project', Fx.P('inc\XsProj.dpr'), '--db', Db9, '--library-db', 'none']).ExitCode;
    const CIncWhere = 'JOIN files f ON f.id = s.file_id WHERE f.path LIKE ''%XsBody.inc''';
    var Rt: TTwinRows:= TT3.Sql(Fx, Db9, 'SELECT s.name AS n FROM symbols s ' + CIncWhere + ' AND s.name IN (''OnlyOne'', ''OnlyTwo'', ''Both'') ORDER BY s.name');  // dl:ok sql-injection-concat@f535 -- REVIEWED 2026-12-06 DTEST4D: test query built from constant table and column names of the runner against a scratch DB
    var Routines: string:= '';
    for var R: Integer:= 0 to Rt.Count - 1 do
      Routines:= Routines + (if Routines = '' then '' else ',') + Rt.Cell(R, 'n');
    FRec.Add('T9 VACUITY the include was parsed in both define contexts', (Rc9 = 0) and (Routines = 'Both,OnlyOne,OnlyTwo'), Format('(rc %d, %s)', [Rc9, Routines]));
    var Modes: TTwinRows:= TT3.Sql(Fx, Db9, 'SELECT s.name AS n, x.param_mode AS m FROM symbol_extras x JOIN symbols s ON s.id = x.symbol_id ' + CIncWhere + ' AND s.name IN (''pA'', ''pB'', ''pC'')');  // dl:ok sql-injection-concat@24b6 -- REVIEWED 2026-12-06 DTEST4D: test query built from constant table and column names of the runner against a scratch DB
    var ModeText: string:= '';
    for var R: Integer:= 0 to Modes.Count - 1 do
      ModeText:= ModeText + Modes.Cell(R, 'n') + '=' + Modes.Cell(R, 'm') + ' ';
    FRec.Add('T9 control: the parser emitter is in this engine (pC of Both is var)', Modes.Has(['n', 'pC', 'm', 'var']), '(' + ModeText + ')');
    FRec.Add('T9 symbol_extras of the context-only routines: pA and pB are both out', Modes.Has(['n', 'pA', 'm', 'out']) and Modes.Has(['n', 'pB', 'm', 'out']), '(' + ModeText + ')');
    var Lt: TTwinRows:= TT3.Sql(Fx, Db9, 'SELECT c.value AS v FROM call_literal_args c JOIN files f ON f.id = c.file_id WHERE f.path LIKE ''%XsBody.inc'' AND c.callee_name = ''Tag'' ORDER BY c.value');
    var Lits: string:= '';
    for var R: Integer:= 0 to Lt.Count - 1 do
      Lits:= Lits + (if Lits = '' then '' else ',') + Lt.Cell(R, 'v');
    FRec.Add('T9 call_literal_args of both contexts, each literal once', Lits = 'both,one,two', '(' + Lits + ')');
  finally
    Fx.Free;
  end;
end;


procedure TDLT4ds7ExtsSchemaTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7ExtsSchemaTest.T1ExtsSchemaCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExtsSchemaCheck', [
    'VACUITY the fixture was indexed',
    'T1 the nine 1.56 tables exist',
    'T1 concept_texts_fts exists (FTS5)',
    'T3 the 15 indexes exist',
    'T3 idx_refs_file_line is on refs(file_id, start_line)',
    'T4 data_flows.val_class exists',
    'T4 symbol_facts.must_writes exists',
    'T5 the fact tables are readable after a plain run',
    'T6 seeded run ends with exit 0',
    'T6 uExtsA.pas read back 3 rows of each fact (syx >= 3)',
    'T6 uExtsB.pas read back 1 row of each fact + the real loop of SumTo (syx >= 1)',
    'T6 no read-back difference reported',
    'T6 must_writes read back as the real analysis wrote it',
    'T6 four rows of every per-file fact (loops: 4 seeded + 1 real), one indirect edge',
    'T6 control: must_writes is not seeded (Fill stores FTotal, not Result)',
    'T6 ds_field_accesses.symbol_id joins the routine that was seeded',
    'T6 ordinals are 0..n-1 within the file',
    'T7 second seeded run ends with exit 0',
    'T7 the touched unit was re-emitted',
    'T7 rows are replaced, not added',
    'T7 GetIndirectEdges reads the edge of run 1',
    'T9 VACUITY the include was parsed in both define contexts',
    'T9 control: the parser emitter is in this engine (pC of Both is var)',
    'T9 symbol_extras of the context-only routines: pA and pB are both out',
    'T9 call_literal_args of both contexts, each literal once',
    'T2 columns of symbol_extras',
    'T2 columns of ds_field_accesses',
    'T2 columns of loop_facts',
    'T2 columns of call_literal_args',
    'T2 columns of indirect_edges',
    'T2 columns of repo_copy',
    'T2 columns of concept_fields',
    'T2 columns of concept_texts',
    'T2 columns of concept_links']);
  TDUnitX.RegisterTestFixture(TDLT4ds7ExtsSchemaTest);

end.