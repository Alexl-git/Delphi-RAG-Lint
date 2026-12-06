unit DLT.T4bs1.FileFactsV25ReadCompat;

/// <summary>Twin of run_file_facts_v25_read_compat.ps1 (wave 151 lane ST): an engine that writes dfm_properties + comment_facts reads a schema-24 and a schema-23 index (built without those tables) with the tables ABSENT -- query answers, `schema` reports it readable without the dropped tables (the read did not migrate), forms-csv and lint-tree fall back to the text, none with an access violation -- and `index` into the v24 copy ends exit 0 with both tables present (the writer upgrade); a fresh index lists both tables.</summary>
/// <remarks>Same 12 checks as the runner (2 VACUITY, FRESH, 4 per old copy x 2, W). The old copies are made as the runner does: a copy of the fresh index with schema_meta.schema_version stamped min(engine, 24 | 23) and the newer tables dropped -- here through FireDAC SQLite instead of the runner's SqliteHelper.ps1 over the engine's sqlite3.dll (the file format is the same). Fixture tests\fixtures\file-facts-149\facts is copied into the scratch folder. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_file_facts_v25_read_compat.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1FileFactsV25ReadCompatTest = class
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
    procedure T1FileFactsV25ReadCompatCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs1.Common;

type
  /// <summary>What `schema --db --format json` says: parsed, engine version, readable flag, table names.</summary>
  TSchemaInfo = record
    Parsed: Boolean;
    Engine: Integer;
    Readable: Boolean;
    Names: TArray<string>;
    function Has(const pName: string): Boolean;
  end;

function TSchemaInfo.Has(const pName: string): Boolean;
begin
  Result:= False;
  for var N: string in Names do
    if SameText(N, pName) then
      Exit(True);
end;

/// <summary>Reads the schema of an index through the spawned engine.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The index DB.</param>
/// <returns>The parsed schema facts; Parsed False when the output holds no JSON object.</returns>
function SchemaOf(pFx: TC4Fx; const pDb: string): TSchemaInfo;
begin
  Result:= Default(TSchemaInfo);
  Result.Readable:= True;
  var Txt: string:= TT3.Go(pFx, ['schema', '--db', pDb, '--format', 'json']).Both;
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J is not TJSONObject then
      Exit;
    Result.Parsed:= True;
    var O: TJSONObject:= TJSONObject(J);
    var V: TJSONValue:= O.GetValue('engine_schema_version');
    if V = nil then
      V:= O.GetValue('schema_version');
    if V <> nil then
      Result.Engine:= StrToIntDef(V.Value, 0);
    var Rd: TJSONValue:= O.GetValue('schema_readable');
    if (Rd is TJSONBool) and not TJSONBool(Rd).AsBoolean then
      Result.Readable:= False;
    var T: TJSONValue:= O.GetValue('tables');
    if T is TJSONArray then
      for var E: TJSONValue in TJSONArray(T) do
        Result.Names:= Result.Names + [(if E is TJSONObject then TJSONObject(E).GetValue<string>('name', '') else E.Value)];
  finally
    J.Free;
  end;
end;

/// <summary>Stamps schema_meta.schema_version and drops tables, the way an older engine would have left an index.</summary>
/// <param name="pDb">The index copy.</param>
/// <param name="pVer">The version text to stamp.</param>
/// <param name="pDrop">Tables to drop.</param>
procedure StampDb(const pDb, pVer: string; const pDrop: array of string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL('UPDATE schema_meta SET value = :V WHERE key = ''schema_version''', [pVer]);
    for var T: string in pDrop do
      C.ExecSQL('DROP TABLE IF EXISTS "' + T + '"');  // dl:ok query-in-loop@06d9 -- REVIEWED 2026-12-06 DTEST4B: two fixture index copies, one DDL statement per dropped table; a set statement does not exist for DROP TABLE
    C.Close;
  finally
    C.Free;
  end;
end;

/// <summary>Whether a text is free of an access-violation report.</summary>
/// <param name="pText">Engine output.</param>
/// <returns>True when no AV is reported.</returns>
function NoAv(const pText: string): Boolean;
begin
  Result:= not TT4.Rx(pText, 'AccessViolation|Access violation');
end;

procedure TDLT4bs1FileFactsV25ReadCompatTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs1filefacts');
  try
    Fx.CopyFixture('tests\fixtures\file-facts-149\facts', 'facts');
    var Dir: string:= Fx.P('facts');
    var Fresh: string:= Fx.P('fresh.sqlite');
    var R: TDLProcResult:= TT3.Go(Fx, ['index', Dir, '--db', Fresh]);
    FRec.Add('VACUITY the fixture was indexed', R.ExitCode = 0, '(exit ' + IntToStr(R.ExitCode) + ')');
    var Sch: TSchemaInfo:= SchemaOf(Fx, Fresh);
    FRec.Add('VACUITY schema --format json lists tables', Length(Sch.Names) > 10, '(' + IntToStr(Length(Sch.Names)) + ' tables)');  // dl:ok magic-literal@52e7 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('FRESH the engine creates dfm_properties and comment_facts', Sch.Has('dfm_properties') and Sch.Has('comment_facts'));
    var Drop24: TArray<string>:= ['dfm_properties', 'comment_facts'];
    var Drop23: TArray<string>:= Drop24 + ['file_includes', 'dfm_objects', 'pp_regions', 'pp_directives', 'dfm_nav_nodes', 'dfm_nav_props', 'project_settings'];
    var Tags: TArray<string>:= ['v24', 'v23'];
    var Vers: TArray<Integer>:= [Min(Sch.Engine, 24), Min(Sch.Engine, 23)];  // dl:ok large-magic-number@9236, magic-literal@9236 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    var Drops: TArray<TArray<string>>:= [Drop24, Drop23];
    var V24Db: string:= '';
    for var I: Integer:= 0 to 1 do
    begin
      var Db: string:= Fx.P(Tags[I] + '.sqlite');
      TFile.Copy(Fresh, Db, True);
      StampDb(Db, IntToStr(Vers[I]), Drops[I]);
      if I = 0 then
        V24Db:= Db;
      var Q: TDLProcResult:= TT3.Go(Fx, ['query', '--name', 'TFfForm', '--db', Db]);
      FRec.Add(Tags[I] + ' Q query answers', (Q.ExitCode = 0) and TT4.Rx(Q.Both, 'TFfForm') and not TT4.Rx(Q.Both, 'index schema v\d+ <') and NoAv(Q.Both),
        '(exit ' + IntToStr(Q.ExitCode) + ')');
      var S: TSchemaInfo:= SchemaOf(Fx, Db);
      var Still: string:= '';
      for var T: string in Drops[I] do
        if S.Has(T) then
          Still:= Still + (if Still = '' then '' else ',') + T;
      FRec.Add(Tags[I] + ' S schema reads it and the dropped tables stay absent', S.Parsed and S.Readable and (Still = '') and (Length(S.Names) > 10),  // dl:ok magic-literal@128c -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
        '(still listed: ' + Still + ')');
      var F: TDLProcResult:= TT3.Go(Fx, ['forms-csv', Dir, '--db', Db]);
      FRec.Add(Tags[I] + ' F forms-csv falls back to the text, no AV', (F.ExitCode <> 2) and NoAv(F.Both), '(exit ' + IntToStr(F.ExitCode) + ')');
      var L: TDLProcResult:= TT3.Go(Fx, ['lint-tree', '--unit', TPath.Combine(Dir, 'FfIncA.pas'), '--db', Db]);
      FRec.Add(Tags[I] + ' L lint-tree reads it, no AV', (L.ExitCode <> 2) and not TT4.Rx(L.Both, 'older than this engine reads') and NoAv(L.Both),
        '(exit ' + IntToStr(L.ExitCode) + ')');
    end;
    var W: TDLProcResult:= TT3.Go(Fx, ['index', Dir, '--db', V24Db]);
    var Wn: TSchemaInfo:= SchemaOf(Fx, V24Db);
    FRec.Add('W index into the v24 copy: exit 0, both tables created', (W.ExitCode = 0) and Wn.Has('dfm_properties') and Wn.Has('comment_facts') and NoAv(W.Both),
      '(exit ' + IntToStr(W.ExitCode) + ')');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs1FileFactsV25ReadCompatTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1FileFactsV25ReadCompatTest.T1FileFactsV25ReadCompatCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FileFactsV25ReadCompatCheck', ['VACUITY the fixture was indexed', 'VACUITY schema --format json lists tables',
    'FRESH the engine creates dfm_properties and comment_facts', 'v24 Q query answers', 'v24 S schema reads it and the dropped tables stay absent',
    'v24 F forms-csv falls back to the text, no AV', 'v24 L lint-tree reads it, no AV', 'v23 Q query answers',
    'v23 S schema reads it and the dropped tables stay absent', 'v23 F forms-csv falls back to the text, no AV', 'v23 L lint-tree reads it, no AV',
    'W index into the v24 copy: exit 0, both tables created']);
  TDUnitX.RegisterTestFixture(TDLT4bs1FileFactsV25ReadCompatTest);

end.
