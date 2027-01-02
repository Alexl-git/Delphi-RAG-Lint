unit DLT.V320index.StopResume;

/// <summary>2.20 FACTS320: an index run that is stopped at any point and continued holds the same as one that ran through.</summary>
/// <remarks>Category v320index. Sources: tests\fixtures\resume320\src. Every scenario stops a real engine process (the job is
/// terminated, or `stop-now` asks it), runs the same command again and compares the content of EVERY table with a fresh index of the
/// same sources (TIndexText: ids replaced by what they stand for) and the full-text indexes with their tables. The stop points are the
/// test seams of the engine: DRAGLINT_TEST_INDEX_FILE_DELAY_MS in the walk, DRAGLINT_TEST_GATE_&lt;name&gt; at a stage.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The stop points, one check each.</summary>
  [TestFixture]
  [Category('v320index')]
  TDLTV320indexStopResumeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V320indexStopResumeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Math,
  System.DateUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Sqlite,
  DLT.T4cs2.Common;

const
  STOP_MS    = 90000;
  POLL_MS    = 20;
  GROUP_MS   = 1800;  { three or four files to a group of 5 s }
  ALONE_MS   = 5200;  { every file its own group }
  SETTLE_MS  = 2500;  { into the delay of the next file: the group before it is committed }
  OLD_FILE_S = 600;
  SHOWN      = 1500;
  RX_PARSED  = ' -> \d+ symbols';
  RX_IDLE    = 'skipped \d+ up-to-date';
  MARKS_SQL  = 'SELECT COUNT(*) FROM schema_meta WHERE key LIKE ''facts_pending:%''';
  STAMPS_SQL = 'SELECT COUNT(*) FROM schema_meta WHERE key = ''indexer_fingerprint'' AND value <> ''''';
  STAGES: array[0..8] of string = ('stage-uses-targets', 'stage-ancestry', 'stage-facts-inherited', 'facts-marks', 'stage-helpers',
    'stage-prop-types', 'stage-calls', 'dispatch', 'stage-search');

type
  /// <summary>Raised when a scenario cannot be set up: nothing is proved then, and the fixture fails.</summary>
  EStopSetup = class(Exception);

  /// <summary>The content of an index as one text that two indexes of the same sources share.</summary>
  TIndexText = record
    /// <summary>Every table but the full-text shadow tables, one line per row, sorted.</summary>
    /// <param name="pDb">The index, closed by every engine.</param>
    /// <returns>Text; ids, run times and variant numbers are replaced or left out.</returns>
    class function Of_(const pDb: string): string; static;
    /// <summary>The first lines that only one of the two texts has.</summary>
    /// <param name="pA">One text.</param>
    /// <param name="pB">The other.</param>
    /// <returns>'' for equal texts.</returns>
    class function Diff(const pA, pB: string): string; static;
    /// <summary>Asks FTS5 whether each text index holds what its table holds.</summary>
    /// <param name="pDb">The index; nothing is changed.</param>
    /// <returns>'' or the error of SQLite.</returns>
    class function TextIndexFault(const pDb: string): string; static;
  end;

  /// <summary>One scenario: its copy of the sources and its index.</summary>
  TStopCase = record
    Fx     : TC4Fx;
    Name   : string;
    Src    : string;
    Db     : string;
    Project: Boolean;
    /// <summary>Copies the sources, their write times well in the past.</summary>
    /// <param name="pFx">Work folder.</param>
    /// <param name="pName">Scenario.</param>
    /// <param name="pProject">`index --project`, else `index &lt;folder&gt;`.</param>
    /// <returns>The scenario.</returns>
    class function New(pFx: TC4Fx; const pName: string; pProject: Boolean): TStopCase; static;
    /// <summary>The command line for one database.</summary>
    /// <param name="pDb">The database.</param>
    /// <returns>Arguments.</returns>
    function Args(const pDb: string): TArray<string>;
    /// <summary>Writes one source file with a write time that no later read can take for "just now".</summary>
    /// <param name="pFile">File name.</param>
    /// <param name="pText">New text.</param>
    procedure Write(const pFile, pText: string);
    /// <summary>Replaces text in a source file.</summary>
    /// <param name="pFile">File name.</param>
    /// <param name="pOld">Must be there.</param>
    /// <param name="pNew">Instead of it.</param>
    procedure Edit(const pFile, pOld, pNew: string);
    /// <summary>Appends an empty line to every unit, include and script.</summary>
    procedure TouchAll;
    /// <summary>Gives the project a define that ZControls.pas reads, so that a run without the project reads it differently.</summary>
    procedure DefineInProject;
    /// <summary>Indexes one file alone, as the IDE does after a save: no project is named.</summary>
    /// <param name="pFile">File name.</param>
    procedure RunOneFile(const pFile: string);
    /// <summary>One run to its end.</summary>
    /// <param name="pDb">The database.</param>
    /// <returns>Its output.</returns>
    function Run(const pDb: string): string;
    /// <summary>Kills a run in the walk, a moment after the given number of files was reported.</summary>
    /// <param name="pFiles">Files.</param>
    /// <param name="pDelayMs">Delay of each file.</param>
    /// <param name="pAsk">True: `stop-now` instead of a kill.</param>
    procedure StopInWalk(pFiles, pDelayMs: Integer; pAsk: Boolean = False);
    /// <summary>Kills a run that has reached a gate.</summary>
    /// <param name="pGate">Name of the gate.</param>
    procedure StopAt(const pGate: string);
    /// <summary>Goes on, and compares with a fresh index.</summary>
    /// <returns>'' when both hold the same, no mark is left and the next run finds nothing to do; else what differs.</returns>
    function Verdict: string;
  end;

class function TIndexText.Of_(const pDb: string): string;
const
  TABLES  = 'SELECT group_concat(name, '','') FROM (SELECT name FROM sqlite_master WHERE type = ''table'' AND name NOT LIKE ''sqlite_%'' ' +
            'AND name NOT LIKE ''%fts%'' ORDER BY name)';
  COLUMNS = 'SELECT group_concat(name, '','') FROM (SELECT name FROM pragma_table_info(''%s'') ORDER BY name)';
  FILE_OF = '(SELECT lower(path) FROM files WHERE id = x."%s")';
  SYM_OF  = '(SELECT lower(f.path) || s.kind || s.qualified_name || s.start_line || ''.'' || s.start_col FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.id = x."%s")';
  REF_OF  = '(SELECT lower(f.path) || r.kind || r.name_text || r.start_line || ''.'' || r.start_col FROM refs r JOIN files f ON f.id = r.file_id WHERE r.id = x."%s")';
  { ids, times and the numbers of include variants say nothing about the content }
  LEFT_OUT: array[0..9] of string = ('id', 'parsed_at', 'indexed_at_fingerprint', 'variant_id', 'inc_variant', 'snapshot_at', 'computed_at',
    'checked_at_unix', 'derived_at_unix', 'copied_at_unix');
  META_OUT = 'WHERE x.key NOT IN (''indexed_at_unix'', ''concept_derived_stamp_unix'', ''prop_types_filled'', ''symbol_names_upto'')';
begin
  Result:= '';
  for var T: string in TT4fSqlite.Scalar(pDb, TABLES).Split([',']) do
  begin
    var Row: string:= '';
    for var C: string in TT4fSqlite.Scalar(pDb, Format(COLUMNS, [T])).Split([',']) do
    begin
      if MatchText(C, LEFT_OUT) then
        Continue;
      var Value: string:= 'x."' + C + '"'; { a column may bear the name of an SQL word }
      if MatchText(C, ['ref_id', 'receiver_ref_id']) then
        Value:= Format(REF_OF, [C])
      else if C.EndsWith('file_id') then
        Value:= Format(FILE_OF, [C])
      else if C.EndsWith('symbol_id') or MatchText(C, ['parent_id', 'owner_id', 'slot_sym']) then
        Value:= Format(SYM_OF, [C]);
      Row:= Row + IfThen(Row = '', '', ' || ''|'' || ') + 'coalesce(' + Value + ', ''-'')';
    end;
    if Row = '' then
      Continue;
    Result:= Result + TT4fSqlite.Scalar(pDb, Format('SELECT group_concat(v, char(10)) FROM (SELECT ''%0:s: '' || replace(%1:s, char(10), '' '') AS v FROM %0:s x %2:s ORDER BY 1)',
      [T, Row, IfThen(T = 'schema_meta', META_OUT, '')])) + #10;
  end;
end;

class function TIndexText.Diff(const pA, pB: string): string;

  function Only(const pMark: string; const pThese, pThose: TArray<string>): string;
  begin
    Result:= '';
    for var S: string in pThese do
      if not MatchStr(S, pThose) and (Result.Length < SHOWN) then
        Result:= Result + pMark + S + sLineBreak;
  end;

begin
  if pA = pB then
    Exit('');
  var A: TArray<string>:= pA.Split([#10]);
  var B: TArray<string>:= pB.Split([#10]);
  Result:= Only('only fresh: ', A, B) + Only('only continued: ', B, A);
  if Result = '' then
    Result:= Format('the same rows in another number: %d / %d', [Length(A), Length(B)]);
end;

class function TIndexText.TextIndexFault(const pDb: string): string;
begin
  Result:= '';
  for var T: string in ['string_fts', 'string_fts_tri', 'symbol_search_fts'] do
    try
      TT4fSqlite.Exec(pDb, Format('INSERT INTO %s(%0:s, rank) VALUES (''integrity-check'', 1)', [T]));
    except
      on E: Exception do
        Result:= Result + T + ': ' + E.Message + sLineBreak;
    end;
end;

class function TStopCase.New(pFx: TC4Fx; const pName: string; pProject: Boolean): TStopCase;
begin
  Result.Fx     := pFx;
  Result.Name   := pName;
  Result.Project:= pProject;
  Result.Src    := pFx.P(pName);
  Result.Db     := TT4fDb.Guard(pFx.P(pName + '.sqlite'));
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\resume320\src'), Result.Src);
  for var F: string in TDirectory.GetFiles(Result.Src) do
    TFile.SetLastWriteTime(F, IncSecond(Now, -2 * OLD_FILE_S));
end;

function TStopCase.Args(const pDb: string): TArray<string>;
begin
  Result:= ['index'];
  if Project then
    Result:= Result + ['--project', TPath.Combine(Src, 'App.dproj')]
  else
    Result:= Result + [Src];
  Result:= Result + ['--db', pDb, '--library-db', 'none', '--rule-cache-warm', 'off'];
end;

procedure TStopCase.Write(const pFile, pText: string);
begin
  var P: string:= TPath.Combine(Src, pFile);
  TFile.WriteAllText(P, pText, TEncoding.ASCII);
  TFile.SetLastWriteTime(P, IncSecond(Now, -OLD_FILE_S));
end;

procedure TStopCase.Edit(const pFile, pOld, pNew: string);
begin
  var Text: string:= TFile.ReadAllText(TPath.Combine(Src, pFile));
  if not Text.Contains(pOld) then
    raise EStopSetup.CreateFmt('%s: no "%s" in %s', [Name, pOld, pFile]);
  Write(pFile, Text.Replace(pOld, pNew));
end;

procedure TStopCase.TouchAll;
begin
  for var F: string in TDirectory.GetFiles(Src) do
    if MatchText(ExtractFileExt(F), ['.pas', '.inc', '.sql']) then
      Write(ExtractFileName(F), TFile.ReadAllText(F) + #13#10);
end;

function TStopCase.Run(const pDb: string): string;
begin
  var R: TDLProcResult:= TT3.Go(Fx, Args(pDb));
  if R.ExitCode <> 0 then
    raise EStopSetup.CreateFmt('%s: index ended with %d: %s', [Name, R.ExitCode, R.Both]);
  Result:= R.Both;
end;

procedure TStopCase.RunOneFile(const pFile: string);
begin
  var R: TDLProcResult:= TT3.Go(Fx, ['index', TPath.Combine(Src, pFile), '--db', Db, '--library-db', 'none', '--rule-cache-warm', 'off']);
  if R.ExitCode <> 0 then
    raise EStopSetup.CreateFmt('%s: index of one file ended with %d: %s', [Name, R.ExitCode, R.Both]);
end;

procedure TStopCase.DefineInProject;
begin
  Edit('App.dproj', '<Base>True</Base>', '<Base>True</Base><DCC_Define>IN_PROJECT</DCC_Define>');
  Edit('ZControls.pas', 'implementation', '{$IFDEF IN_PROJECT}'#13#10'procedure OnlyInProject;'#13#10#13#10'{$ENDIF}'#13#10'implementation'#13#10#13#10 +
    '{$IFDEF IN_PROJECT}'#13#10'procedure OnlyInProject;'#13#10'begin'#13#10'end;'#13#10'{$ENDIF}');
end;

procedure TStopCase.StopInWalk(pFiles, pDelayMs: Integer; pAsk: Boolean);
begin
  var Log: string:= Fx.P(Name + '-stop.log');
  var P: TT4Proc:= TT4Proc.Create(TT3.Exe, Args(Db), Fx.Work, Log, Log + '.err', ['DRAGLINT_TEST_INDEX_FILE_DELAY_MS=' + IntToStr(pDelayMs)]);
  try
    var Waited: Integer:= 0;
    while not P.HasExited and (Waited < STOP_MS) and (TRegEx.Matches(TEncoding.UTF8.GetString(T4ReadShared(Log)), RX_PARSED).Count < pFiles) do
    begin
      Sleep(POLL_MS);
      Inc(Waited, POLL_MS);
    end;
    if pDelayMs >= ALONE_MS then
      Sleep(SETTLE_MS);
    if P.HasExited or (Waited >= STOP_MS) then
      raise EStopSetup.CreateFmt('%s: the run was not alive after %d files', [Name, pFiles]);
    if not pAsk then
      P.Kill
    else
    begin
      TT3.Go(Fx, ['stop-now', '--db', Db, '--wait', '30']);
      if not P.WaitMs(STOP_MS) then
        raise EStopSetup.Create(Name + ': stop-now did not end the run');
    end;
  finally
    P.Free;
  end;
  if StrToIntDef(TT4fSqlite.Scalar(Db, 'SELECT COUNT(*) FROM files'), 0) = 0 then
    raise EStopSetup.Create(Name + ': nothing was committed before the stop, so the scenario proves nothing');
end;

procedure TStopCase.StopAt(const pGate: string);
begin
  var Dir: string:= Fx.P(Name + '-gate');
  TDirectory.CreateDirectory(Dir);
  var Reached: string:= TPath.Combine(Dir, pGate + '.reached');
  if TFile.Exists(Reached) then
    TFile.Delete(Reached);
  var P: TT4Proc:= TT4Proc.Create(TT3.Exe, Args(Db), Fx.Work, Fx.P(Name + '-gate.log'), Fx.P(Name + '-gate.err'), ['DRAGLINT_TEST_GATE_' + pGate + '=' + Dir]);
  try
    var Waited: Integer:= 0;
    while not P.HasExited and (Waited < STOP_MS) and not TFile.Exists(Reached) do
    begin
      Sleep(POLL_MS);
      Inc(Waited, POLL_MS);
    end;
    if P.HasExited or not TFile.Exists(Reached) then
      raise EStopSetup.CreateFmt('%s: the run did not stop at %s', [Name, pGate]);
    P.Kill;
  finally
    P.Free;
  end;
end;

function TStopCase.Verdict: string;
begin
  Run(Db);
  var Fresh: string:= TT4fDb.Guard(Fx.P(Name + '-fresh.sqlite'));
  Run(Fresh);
  Result:= TIndexText.Diff(TIndexText.Of_(Fresh), TIndexText.Of_(Db)) + TIndexText.TextIndexFault(Db);
  var Marks: string:= TT4fSqlite.Scalar(Db, MARKS_SQL);
  if Marks <> '0' then
    Result:= Result + Marks + ' marks left' + sLineBreak;
  var Next: string:= Run(Db);
  if TRegEx.IsMatch(Next, RX_PARSED) or not TRegEx.IsMatch(Next, RX_IDLE) then
    Result:= Result + 'the next run was not idle: ' + Copy(Next, 1, SHOWN);
end;

procedure TDLTV320indexStopResumeTest.SetupFixture;

  { A set-up fault is the detail of its own check: the other scenarios still answer. }
  procedure Check(const pId: string; const pScenario: TFunc<string>);
  begin
    var Found: string;
    try
      Found:= pScenario();
    except
      on E: Exception do
        Found:= E.ClassName + ': ' + E.Message;
    end;
    FRec.Add(pId, Found = '', Found);
  end;

begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v320stop');
  try
    Check('control-a-changed-fact-is-seen',
      function: string
      begin
        var C: TStopCase:= TStopCase.New(Fx, 'control', True);
        C.Run(C.Db);
        var Before: string:= TIndexText.Of_(C.Db);
        TT4fSqlite.Exec(C.Db, 'UPDATE symbol_facts SET reads_fields = ''X'' WHERE symbol_id = (SELECT MIN(symbol_id) FROM symbol_facts)');
        Result:= IfThen(TIndexText.Diff(Before, TIndexText.Of_(C.Db)).Contains('symbol_facts'), '', 'the comparison is blind');
      end);
    Check('control-the-sources-hold-facts-of-other-files',
      function: string
      begin
        var Db: string:= Fx.P('control-facts.sqlite');
        var C: TStopCase:= TStopCase.New(Fx, 'control2', True);
        C.Run(Db);
        var Reads: string:= TT4fSqlite.Scalar(Db, 'SELECT x.reads_fields FROM symbol_facts x JOIN symbols s ON s.id = x.symbol_id WHERE s.qualified_name LIKE ''%TAChild.Total''');
        var Lists: string:= TT4fSqlite.Scalar(Db, 'SELECT COUNT(*) FROM schema_meta WHERE key LIKE ''file_ancestors:%''');
        var Ui   : string:= TT4fSqlite.Scalar(Db, 'SELECT COUNT(*) FROM symbol_facts WHERE ui_affinity IS NOT NULL');
        Result:= IfThen(Reads.Contains('FCount') and (Lists = '3') and (Ui <> '0'), '', Format('reads %s, lists %s, ui %s', [Reads, Lists, Ui]));
      end);
    Check('killed-in-the-walk-project',
      function: string
      begin
        var C: TStopCase:= TStopCase.New(Fx, 'walkp', True);
        C.StopInWalk(9, GROUP_MS);
        Result:= C.Verdict;
      end);
    Check('killed-in-the-walk-folder-then-in-the-facts-pass-then-in-the-calls-pass',
      function: string
      begin
        var C: TStopCase:= TStopCase.New(Fx, 'walkf', False);
        C.StopInWalk(5, GROUP_MS);
        C.StopAt('facts-marks');
        C.StopAt('stage-calls');
        Result:= C.Verdict;
      end);
    Check('asked-to-stop-in-the-walk',
      function: string
      begin
        var C: TStopCase:= TStopCase.New(Fx, 'asked', True);
        C.StopInWalk(5, GROUP_MS, True);
        Result:= C.Verdict;
      end);
    for var Stage: string in STAGES do
    begin
      var Gate: string:= Stage;
      Check('edited-files-killed-at-' + Gate,
        function: string
        begin
          var C: TStopCase:= TStopCase.New(Fx, 'at-' + Gate, True);
          C.Run(C.Db);
          C.TouchAll;
          C.StopAt(Gate);
          Result:= C.Verdict;
        end);
    end;
    Check('deleted-unit-killed-before-the-links',
      function: string
      const
        LOG_UNIT = 'unit %s;'#13#10#13#10'interface'#13#10#13#10'procedure LogIt;'#13#10#13#10'implementation'#13#10#13#10'procedure LogIt;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
      begin
        var C: TStopCase:= TStopCase.New(Fx, 'gone', False);
        C.Write('P1.pas', Format(LOG_UNIT, ['P1']));
        C.Write('P2.pas', Format(LOG_UNIT, ['P2']));
        C.Write('PUser.pas', 'unit PUser;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  P1, P2;'#13#10#13#10'procedure Go;'#13#10#13#10'implementation'#13#10#13#10 +
          'procedure Go;'#13#10'begin'#13#10'  LogIt;'#13#10'end;'#13#10#13#10'end.'#13#10);
        C.Run(C.Db);
        TFile.Delete(TPath.Combine(C.Src, 'P2.pas')); { LogIt is P1.LogIt now }
        C.StopAt('stage-uses-targets');
        Result:= C.Verdict;
      end);
    Check('include-in-a-new-context-killed-before-its-parse',
      function: string
      begin
        var C: TStopCase:= TStopCase.New(Fx, 'incl', True);
        C.Run(C.Db);
        C.Edit('BHost.pas', '{$DEFINE WITH_EXTRA}', '{$DEFINE WITH_LESS}');
        C.Edit('ZBase.pas', 'Value: Integer;', 'Value: Integer; More: Integer;');
        C.StopInWalk(2, ALONE_MS);
        Result:= C.Verdict;
      end);
    Check('sources-changed-and-deleted-after-the-stop',
      function: string
      begin
        var C: TStopCase:= TStopCase.New(Fx, 'between', False);
        C.StopInWalk(9, GROUP_MS);
        C.Edit('NGrand.pas', 'FCount:= 0;', 'FCount:= 0; FCaption:= FText;');
        for var F: string in ['AChild.pas', 'AForm.pas', 'AForm.dfm', 'MUser.pas'] do
          TFile.Delete(TPath.Combine(C.Src, F));
        Result:= C.Verdict;
      end);
    Check('stopped-under-an-older-engine',
      function: string
      begin
        var C: TStopCase:= TStopCase.New(Fx, 'older', True);
        C.StopInWalk(9, GROUP_MS);
        { as 2.19.0 left it: its own stamp on each file, and nothing that says what is missing }
        TT4fSqlite.Exec(C.Db, 'DELETE FROM schema_meta WHERE key LIKE ''facts_pending:%''; ' +
          'UPDATE files SET indexed_at_fingerprint = ''v=2.19.0'' || substr(indexed_at_fingerprint, instr(indexed_at_fingerprint, '';'')); ' +
          'INSERT OR REPLACE INTO schema_meta(key, value) SELECT ''indexer_fingerprint'', MAX(indexed_at_fingerprint) FROM files');
        Result:= C.Verdict;
      end);
    Check('very-first-run-stopped-under-an-older-engine',
      function: string
      begin
        var C: TStopCase:= TStopCase.New(Fx, 'olderfirst', True);
        C.StopInWalk(9, GROUP_MS);
        { a first run that was stopped leaves no stamp of the index, only those of its files }
        TT4fSqlite.Exec(C.Db, 'DELETE FROM schema_meta WHERE key LIKE ''facts_pending:%''; ' +
          'UPDATE files SET indexed_at_fingerprint = ''v=2.19.0'' || substr(indexed_at_fingerprint, instr(indexed_at_fingerprint, '';''))');
        Result:= IfThen(TT4fSqlite.Scalar(C.Db, STAMPS_SQL) = '0', '', 'the stopped first run left an index stamp; ') + C.Verdict;
      end);
    Check('very-first-run-stopped-then-one-file-alone',
      function: string
      begin
        var C: TStopCase:= TStopCase.New(Fx, 'onefile', True);
        C.DefineInProject;
        C.StopInWalk(5, GROUP_MS);
        var Before: string:= TT4fSqlite.Scalar(C.Db, 'SELECT COUNT(*) FROM files WHERE path LIKE ''%ZControls.pas''');
        C.RunOneFile('ZControls.pas');
        var Reading: string:= TT4fSqlite.Scalar(C.Db, 'SELECT COUNT(*) FROM symbols WHERE name = ''OnlyInProject''');
        Result:= (if (Before = '0') and (Reading = '0') then '' else Format('set-up: reached %s, define seen %s; ', [Before, Reading])) + C.Verdict;
      end);
    Check('very-first-run-stopped-keeps-the-files-of-the-same-engine',
      function: string
      begin
        var C: TStopCase:= TStopCase.New(Fx, 'keeps', True);
        C.StopInWalk(9, GROUP_MS);
        var Kept: Integer:= StrToIntDef(TT4fSqlite.Scalar(C.Db, 'SELECT COUNT(*) FROM files f WHERE NOT EXISTS (SELECT 1 FROM schema_meta m WHERE m.key = ''facts_pending:'' || LOWER(f.path))'), 0);
        var Next: string:= C.Run(C.Db);
        var M: TMatch:= TRegEx.Match(Next, 'skipped (\d+) up-to-date');
        Result:= (if (Kept > 0) and M.Success and (StrToInt(M.Groups[1].Value) >= Kept) then '' else Format('%d files needed nothing; %s', [Kept, Copy(Next, 1, SHOWN)]));
      end);
    Check('one-file-alone-in-a-complete-index-forces-nothing',
      function: string
      begin
        var C: TStopCase:= TStopCase.New(Fx, 'complete', True);
        C.DefineInProject;
        C.Run(C.Db);
        C.Edit('ZControls.pas', 'TWinControl = class(TControl)', 'TWinControl = class(TControl) { edited }');
        C.RunOneFile('ZControls.pas');
        var Next: string:= C.Run(C.Db);
        Result:= IfThen(TRegEx.IsMatch(Next, RX_PARSED), 'parsed again: ' + Copy(Next, 1, SHOWN), '') + C.Verdict;
      end);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV320indexStopResumeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV320indexStopResumeTest.V320indexStopResumeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V320indexStopResumeCheck', ['control-a-changed-fact-is-seen', 'control-the-sources-hold-facts-of-other-files',
    'killed-in-the-walk-project', 'killed-in-the-walk-folder-then-in-the-facts-pass-then-in-the-calls-pass', 'asked-to-stop-in-the-walk',
    'edited-files-killed-at-stage-uses-targets', 'edited-files-killed-at-stage-ancestry', 'edited-files-killed-at-stage-facts-inherited',
    'edited-files-killed-at-facts-marks', 'edited-files-killed-at-stage-helpers', 'edited-files-killed-at-stage-prop-types',
    'edited-files-killed-at-stage-calls', 'edited-files-killed-at-dispatch', 'edited-files-killed-at-stage-search',
    'deleted-unit-killed-before-the-links', 'include-in-a-new-context-killed-before-its-parse', 'sources-changed-and-deleted-after-the-stop',
    'stopped-under-an-older-engine', 'very-first-run-stopped-under-an-older-engine', 'very-first-run-stopped-then-one-file-alone',
    'very-first-run-stopped-keeps-the-files-of-the-same-engine', 'one-file-alone-in-a-complete-index-forces-nothing']);
  TDUnitX.RegisterTestFixture(TDLTV320indexStopResumeTest);

end.
