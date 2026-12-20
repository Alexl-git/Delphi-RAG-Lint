unit DLT.T4fs8.IndexNeverDowngrades;

/// <summary>Twin of run_index_never_downgrades.ps1: an engine OLDER than the extractor (or schema) version stamped in a database REFUSES to write it (exit 2, both versions named, file byte-identical), including the lexical-trap pair, --rebuild, --force-reparse and the `index --all` manifest path; a stamp OLDER than the engine's is the positive control (re-parse announced, stamp becomes the engine's).</summary>
/// <remarks>All checks of the runner (52 label occurrences, the per-variant loop expanded). The stamps are planted with the engine's own sqlite3.dll (TS8Sql, the DlSqlite.ps1 twin) into a scratch fixture DB and checkpointed; every engine call is a spawned process on that scratch DB. The twin never touches a real database. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_index_never_downgrades.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8IndexNeverDowngradesTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1IndexNeverDowngradesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  FixtureSrc = 'unit Fixture;'#10#10'interface'#10#10'type'#10'  TFoo = class'#10'  public'#10'    function Greet: string;'#10'    procedure DoWork;'#10'  end;'#10#10 +
    'implementation'#10#10'function TFoo.Greet: string;'#10'begin'#10'  Result := ''hello world from fixture'';'#10'end;'#10#10 +
    'procedure TFoo.DoWork;'#10'begin'#10'  Greet;'#10'end;'#10#10'end.'#10;
  ReparseLine = 'Indexer changed since this DB was built';
  Newer = '9.0.0-alpha';
  Older = '0.1.0-alpha';
  SchemaBump = 1000;
  TrapMinorSpan = 400;
  TrapPatchMax = 9;
  VariantNames: array[0..2] of string = ('R1', 'R1 --rebuild', 'R1 --force-reparse');
  VariantSuffix: array[0..7] of string = ('precondition: planted stamp is in the main file', 'REFUSES (exit 2)', 'names the database''s version',
    'names the engine''s version', 'says it refused', 'did NOT announce a re-parse', 'file byte-identical',
    'stamp still the NEWER one (refused, not ''nothing happened'')');

function MetaGet(const pDb, pKey: string): string;
begin
  Result:= TS8Sql.Scalar(pDb, 'SELECT value FROM schema_meta WHERE key = ''' + pKey.Replace('''', '''''') + '''');
end;

procedure MetaSet(const pDb, pKey, pValue: string);
begin
  TS8Sql.Exec(pDb, 'INSERT OR REPLACE INTO schema_meta(key, value) VALUES (''' + pKey.Replace('''', '''''') + ''', ''' + pValue.Replace('''', '''''') +
    '''); PRAGMA wal_checkpoint(TRUNCATE);');
end;

function StampVersion(const pFp: string): string;
begin
  var M: TMatch:= TRegEx.Match(pFp, '^v=([^;]+);');
  Result:= if M.Success then M.Groups[1].Value else '';
end;

procedure PlantExtractor(const pDb, pVersion: string);
begin
  var Fp: string:= MetaGet(pDb, 'indexer_fingerprint');
  MetaSet(pDb, 'indexer_fingerprint', TRegEx.Replace(Fp, '^v=[^;]+;', 'v=' + pVersion + ';'));
end;

function SidecarBytes(const pDb: string): Int64;
begin
  Result:= if TFile.Exists(pDb + '-wal') then TFile.GetSize(pDb + '-wal') else 0;
end;

function RegexEsc(const pText: string): string;
begin
  Result:= TRegEx.Escape(pText);
end;

procedure TDLT4fs8IndexNeverDowngradesTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1IndexNeverDowngradesCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-nodown');
  try
    var Src: string:= Fx.P('src');
    var Pristine: string:= TT4fDb.Guard(Fx.P('pristine.sqlite'));
    var Db: string:= TT4fDb.Guard(Fx.P('under-test.sqlite'));
    var LastOut: string:= '';
    var LastExit: Integer:= 0;

    // the engine's own extractor version, from the BUILT exe
    var Info: TDLProcResult:= TT3.Go(Fx, ['info', '--json']);
    var EngineVer: string:= '';
    for var L: string in Info.Both.Split([#10]) do
      if L.TrimLeft.StartsWith('{') then
      begin
        var J: TJSONValue:= TJSONObject.ParseJSONValue(L.Trim);
        try
          if J is TJSONObject then EngineVer:= TJSONObject(J).GetValue<string>('extractor_version', '');
        finally
          J.Free;
        end;
        Break;
      end;
    FRec.Add('V0 info --json reports the extractor version', TRegEx.IsMatch(EngineVer, '^\d+\.\d+\.\d+'), 'extractor_version=' + EngineVer);
    if not TRegEx.IsMatch(EngineVer, '^\d+\.\d+\.\d+') then
      raise EArgumentException.Create('FATAL: no extractor version from info --json');

    // fixture
    S8WriteAscii(TPath.Combine(Src, 'Fixture.pas'), FixtureSrc);
    var O0: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Pristine]);
    FRec.Add('V1 fixture index exits 0', O0.ExitCode = 0, S8LastLine(O0.Both));
    FRec.Add('V2 fixture has NO pending -wal (checkpointed by the run)', SidecarBytes(Pristine) = 0, 'wal bytes=' + IntToStr(SidecarBytes(Pristine)));
    var Fp0: string:= MetaGet(Pristine, 'indexer_fingerprint');
    FRec.Add('V3 fixture stamp carries the engine extractor version', StampVersion(Fp0) = EngineVer, 'stamp=' + Fp0);
    var Schema0: string:= MetaGet(Pristine, 'schema_version');
    FRec.Add('V4 fixture carries a numeric schema_version', TRegEx.IsMatch(Schema0, '^\d+$'), 'schema_version=' + Schema0);
    var Files0: string:= TS8Sql.Scalar(Pristine, 'SELECT COUNT(*) FROM files');
    FRec.Add('V5 fixture is POPULATED (files rows > 0), not merely present', StrToIntDef(Files0, 0) > 0, 'files=' + Files0);

    var Fresh: TProc:= procedure
      begin
        for var S: string in ['', '-wal', '-shm'] do
          System.SysUtils.DeleteFile(Db + S);
        TFile.Copy(Pristine, Db);
      end;
    var RunIndex: TProc<TArray<string>>:= procedure(pExtra: TArray<string>)
      begin
        var A: TArray<string>:= ['index', Src, '--db', Db];
        A:= A + pExtra;
        var R: TDLProcResult:= TT3.Go(Fx, A);
        LastOut:= R.Both;
        LastExit:= R.ExitCode;
      end;

    // R0: equal stamp
    Fresh();
    RunIndex([]);
    FRec.Add('R0 exit 0', LastExit = 0, 'exit=' + IntToStr(LastExit));
    FRec.Add('R0 no re-parse announced', not LastOut.Contains(ReparseLine));
    FRec.Add('R0 stamp unchanged', StampVersion(MetaGet(Db, 'indexer_fingerprint')) = EngineVer);

    // R1: stamp NEWER, plain / --rebuild / --force-reparse
    for var V: Integer:= 0 to High(VariantNames) do
    begin
      var Lbl: string:= VariantNames[V];
      var Extra: TArray<string>:= [];
      if V = 1 then Extra:= ['--rebuild'];
      if V = 2 then Extra:= ['--force-reparse'];
      Fresh();
      PlantExtractor(Db, Newer);
      FRec.Add(Lbl + ' ' + VariantSuffix[0], (StampVersion(MetaGet(Db, 'indexer_fingerprint')) = Newer) and (SidecarBytes(Db) = 0));
      var Md5: string:= S8Md5(Db);
      RunIndex(Extra);
      FRec.Add(Lbl + ' ' + VariantSuffix[1], LastExit = 2, 'exit=' + IntToStr(LastExit));
      FRec.Add(Lbl + ' ' + VariantSuffix[2], LastOut.Contains(Newer));
      FRec.Add(Lbl + ' ' + VariantSuffix[3], LastOut.Contains(EngineVer));
      FRec.Add(Lbl + ' ' + VariantSuffix[4], S8Match(LastOut, 'refus'), S8FirstLineMatching(LastOut, 'refus'));
      FRec.Add(Lbl + ' ' + VariantSuffix[5], not LastOut.Contains(ReparseLine));
      FRec.Add(Lbl + ' ' + VariantSuffix[6], S8Md5(Db) = Md5, 'before=' + Md5 + ' after=' + S8Md5(Db));
      FRec.Add(Lbl + ' ' + VariantSuffix[7], StampVersion(MetaGet(Db, 'indexer_fingerprint')) = Newer, 'stamp=' + MetaGet(Db, 'indexer_fingerprint'));
    end;

    // R2: the lexical trap -- numerically ABOVE the engine, sorts BELOW it as a string
    var Mt: TMatch:= TRegEx.Match(EngineVer, '^(\d+)\.(\d+)\.(\d+)(.*)$');
    var Maj: Integer:= StrToInt(Mt.Groups[1].Value);
    var Mn: Integer:= StrToInt(Mt.Groups[2].Value);
    var Suffix: string:= Mt.Groups[4].Value;
    var Trap: string:= '';
    var M: Integer:= Mn + 1;
    while (M <= Mn + TrapMinorSpan) and (Trap = '') do
    begin
      var P: Integer:= 0;
      while (P <= TrapPatchMax) and (Trap = '') do
      begin
        var Cand: string:= Format('%d.%d.%d%s', [Maj, M, P, Suffix]);
        if CompareStr(Cand, EngineVer) < 0 then Trap:= Cand;
        Inc(P);
      end;
      Inc(M);
    end;
    // 2.0.0: no minor of major 2 sorts below '2.0.0' as a string -- step up the major ('10.0.0' sorts below '2.0.0')
    var J: Integer:= Maj + 1;
    while (J <= Maj + TrapMinorSpan) and (Trap = '') do
    begin
      var CandJ: string:= Format('%d.0.0%s', [J, Suffix]);
      if CompareStr(CandJ, EngineVer) < 0 then Trap:= CandJ;
      Inc(J);
    end;
    FRec.Add('R2 precondition: found a version that sorts BELOW the engine as a string yet is numerically ABOVE it', Trap <> '', 'engine=' + EngineVer + ' trap=' + Trap);
    if Trap <> '' then
    begin
      Fresh();
      PlantExtractor(Db, Trap);
      var Md5: string:= S8Md5(Db);
      RunIndex([]);
      FRec.Add('R2 REFUSES (exit 2) -- a string comparison would have let this through', LastExit = 2, 'exit=' + IntToStr(LastExit));
      FRec.Add('R2 file byte-identical', S8Md5(Db) = Md5);
      FRec.Add('R2 stamp still the trap version', StampVersion(MetaGet(Db, 'indexer_fingerprint')) = Trap, 'stamp=' + MetaGet(Db, 'indexer_fingerprint'));
    end;

    // R3: POSITIVE CONTROL -- stamp OLDER, the engine writes normally
    Fresh();
    PlantExtractor(Db, Older);
    RunIndex([]);
    FRec.Add('R3 exit 0', LastExit = 0, 'exit=' + IntToStr(LastExit));
    FRec.Add('R3 re-parse announced', LastOut.Contains(ReparseLine));
    FRec.Add('R3 stamp is now the engine version (the write happened)', StampVersion(MetaGet(Db, 'indexer_fingerprint')) = EngineVer, 'stamp=' + MetaGet(Db, 'indexer_fingerprint'));
    FRec.Add('R3 no refusal text', not S8Match(LastOut, 'refus'));

    // R4: schema NEWER
    Fresh();
    var SchemaNewer: string:= IntToStr(StrToIntDef(Schema0, 0) + SchemaBump);
    MetaSet(Db, 'schema_version', SchemaNewer);
    var Md5S: string:= S8Md5(Db);
    RunIndex([]);
    FRec.Add('R4 REFUSES (exit 2)', LastExit = 2, 'exit=' + IntToStr(LastExit));
    FRec.Add('R4 names both schema versions', S8Match(LastOut, 'v' + SchemaNewer + '\b') and S8Match(LastOut, 'v' + Schema0 + '\b'), S8FirstLineMatching(LastOut, 'schema'));
    FRec.Add('R4 file byte-identical', S8Md5(Db) = Md5S);
    FRec.Add('R4 schema_version still the newer one', MetaGet(Db, 'schema_version') = SchemaNewer, 'schema_version=' + MetaGet(Db, 'schema_version'));

    // R5: the manifest path (index --all)
    var Manifest: string:= Fx.P('manifest.drag-lint.json');
    S8WriteAscii(Manifest, '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "out", "sections": [ { "name": "SecND", "db": "nd.sqlite", "include": ["src"] } ] }'#10'}');
    var AllDb: string:= TT4fDb.Guard(Fx.P('out\nd.sqlite'));
    var B0: TDLProcResult:= TT3.Go(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecND', '--jobs', '1']);
    FRec.Add('R5 precondition: the manifest section built', TFile.Exists(AllDb) and (B0.ExitCode = 0), 'exit=' + IntToStr(B0.ExitCode));
    if TFile.Exists(AllDb) then
    begin
      PlantExtractor(AllDb, Newer);
      var Md5A: string:= S8Md5(AllDb);
      var B1: TDLProcResult:= TT3.Go(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecND', '--jobs', '1']);
      FRec.Add('R5 exits non-zero', B1.ExitCode <> 0, 'exit=' + IntToStr(B1.ExitCode));
      FRec.Add('R5 names both versions', B1.Both.Contains(Newer) and B1.Both.Contains(EngineVer));
      FRec.Add('R5 did NOT announce a re-parse', not B1.Both.Contains(ReparseLine));
      FRec.Add('R5 file byte-identical', S8Md5(AllDb) = Md5A);
      FRec.Add('R5 stamp still the NEWER one', StampVersion(MetaGet(AllDb, 'indexer_fingerprint')) = Newer, 'stamp=' + MetaGet(AllDb, 'indexer_fingerprint'));
    end;
    FRec.Finish('run_index_never_downgrades');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8IndexNeverDowngradesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8IndexNeverDowngradesTest.T1IndexNeverDowngradesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function Ids: TArray<string>;
begin
  Result:= ['V0 info --json reports the extractor version', 'V1 fixture index exits 0', 'V2 fixture has NO pending -wal (checkpointed by the run)',
    'V3 fixture stamp carries the engine extractor version', 'V4 fixture carries a numeric schema_version',
    'V5 fixture is POPULATED (files rows > 0), not merely present', 'R0 exit 0', 'R0 no re-parse announced', 'R0 stamp unchanged'];
  for var V: Integer:= 0 to High(VariantNames) do
    for var S: string in VariantSuffix do
      Result:= Result + [VariantNames[V] + ' ' + S];
  Result:= Result + ['R2 precondition: found a version that sorts BELOW the engine as a string yet is numerically ABOVE it',
    'R2 REFUSES (exit 2) -- a string comparison would have let this through', 'R2 file byte-identical', 'R2 stamp still the trap version',
    'R3 exit 0', 'R3 re-parse announced', 'R3 stamp is now the engine version (the write happened)', 'R3 no refusal text',
    'R4 REFUSES (exit 2)', 'R4 names both schema versions', 'R4 file byte-identical', 'R4 schema_version still the newer one',
    'R5 precondition: the manifest section built', 'R5 exits non-zero', 'R5 names both versions', 'R5 did NOT announce a re-parse',
    'R5 file byte-identical', 'R5 stamp still the NEWER one', 'run_index_never_downgrades'];
end;

initialization
  TC4Registry.Add('T1IndexNeverDowngradesCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4fs8IndexNeverDowngradesTest);

end.
