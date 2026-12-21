unit DLT.T4fs8.IndexNeverDowngradesResolver;

/// <summary>Twin of run_index_never_downgrades_resolver.ps1 (docs\INBOX-URGENT-resolver-downgrade-not-refused.md, ENG-2): an engine whose RESOLVER is
/// older than the one that stamped a database refuses to write it. R0: an equal resolver stamp is untouched (exit 0); R1: a NEWER stamp (9.0.0-alpha)
/// is refused with exit 2, both versions named, the file byte-identical and the stamp still the newer one, for the plain run, --rebuild,
/// --force-reparse and --resolve-only; R2: the lexical trap (numerically newer yet lexically older is refused; the mirror, numerically older yet
/// lexically newer, is re-derived); R3: positive control, an OLDER stamp is re-derived and re-stamped; R4: an absent stamp is stale, never newer;
/// N1: the read-side note of lint-project states the DIRECTION; R5: `index --all` refuses the same way.</summary>
/// <remarks>Check for check with the runner. The stamp is planted and checkpointed through the engine's own sqlite3.dll (TS8Sql, the DlSqlite.ps1 twin)
/// in a scratch fixture database; every engine call is spawned. R2 has two arms exactly as the runner (the trap exists for the engine's own digits
/// or else its mirror does), so the registered ids follow the resolver version of the engine under test, read once at registration time with
/// `info --json`. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_never_downgrades_resolver.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8IndexNeverDowngradesResolverTest = class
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
    procedure T1IndexNeverDowngradesResolverCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs8.Common;

const
  Newer = '9.0.0-alpha';
  Older = '0.1.0-alpha';
  Rederive = 'Resolver changed since this DB was resolved';
  TrapMinorSpan = 400;
  TrapPatchMax = 9;
  MirrorPatchTop = 9;
  INFO_MS = 120000;
  VariantNames: array[0..3] of string = ('R1', 'R1 --rebuild', 'R1 --force-reparse', 'R1 --resolve-only');
  VariantSuffix: array[0..7] of string = ('precondition: planted stamp is in the main file', 'REFUSES (exit 2)', 'names the database''s resolver version',
    'names the engine''s resolver version', 'says it refused', 'did NOT announce a re-derive', 'file byte-identical', 'stamp still the NEWER one');
  FixtureSrc = 'unit Fixture;'#10#10'interface'#10#10'type'#10'  TFoo = class'#10'  public'#10'    function Greet: string;'#10'    procedure DoWork;'#10'  end;'#10#10 +
    'implementation'#10#10'function TFoo.Greet: string;'#10'begin'#10'  Result := ''hello'';'#10'end;'#10#10'procedure TFoo.DoWork;'#10'begin'#10'  Greet;'#10'end;'#10#10'end.'#10;

function MetaGet(const pDb, pKey: string): string;
begin
  Result:= TS8Sql.Scalar(pDb, Format('SELECT value FROM schema_meta WHERE key = ''%s''', [pKey.Replace('''', '''''')]));
end;

procedure MetaSet(const pDb, pKey, pValue: string);
begin
  var K: string:= pKey.Replace('''', '''''');
  var Sql: string:= (if pValue = '<DELETE>' then Format('DELETE FROM schema_meta WHERE key = ''%s''', [K]) else
    Format('INSERT OR REPLACE INTO schema_meta(key, value) VALUES (''%s'', ''%s'')', [K, pValue.Replace('''', '''''')]));
  TS8Sql.Exec(pDb, Format('%s; PRAGMA wal_checkpoint(TRUNCATE);', [Sql]));
end;

function StampVersion(const pFp: string): string;
begin
  var M: TMatch:= TRegEx.Match(pFp, '^r=([^;]+);');
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

procedure PlantResolver(const pDb, pVersion: string);
begin
  MetaSet(pDb, 'resolver_fingerprint', TRegEx.Replace(MetaGet(pDb, 'resolver_fingerprint'), '^r=[^;]+;', 'r=' + pVersion + ';'));
end;

function SidecarBytes(const pDb: string): Int64;
begin
  Result:= (if TFile.Exists(pDb + '-wal') then TFile.GetSize(pDb + '-wal') else 0);
end;

/// <summary>The runner's R2 search: a stamp numerically above the engine that sorts BELOW it as a string (Trap; a higher minor, else a higher major such as 10.0.0 for 2.0.0), else the mirror: numerically below, sorts above.</summary>
procedure FindTrap(const pEngineVer: string; out pTrap, pMirror: string);
begin
  pTrap:= '';
  pMirror:= '';
  var Mt: TMatch:= TRegEx.Match(pEngineVer, '^(\d+)\.(\d+)\.(\d+)(.*)$');
  if not Mt.Success then
    Exit;
  var Maj: Integer:= StrToInt(Mt.Groups[1].Value);
  var Mn: Integer:= StrToInt(Mt.Groups[2].Value);
  var Suffix: string:= Mt.Groups[4].Value;
  var M: Integer:= Mn + 1;
  while (M <= Mn + TrapMinorSpan) and (pTrap = '') do
  begin
    var P: Integer:= 0;
    while (P <= TrapPatchMax) and (pTrap = '') do
    begin
      var Cand: string:= Format('%d.%d.%d%s', [Maj, M, P, Suffix]);
      if CompareStr(Cand, pEngineVer) < 0 then
        pTrap:= Cand;
      Inc(P);
    end;
    Inc(M);
  end;
  // 2.0.0: no minor of major 2 sorts below '2.0.0' as a string -- step up the major ('10.0.0' sorts below '2.0.0')
  var J: Integer:= Maj + 1;
  while (J <= Maj + TrapMinorSpan) and (pTrap = '') do
  begin
    var CandJ: string:= Format('%d.0.0%s', [J, Suffix]);
    if CompareStr(CandJ, pEngineVer) < 0 then
      pTrap:= CandJ;
    Inc(J);
  end;
  if pTrap <> '' then
    Exit;
  M:= Mn - 1;
  while (M >= 0) and (pMirror = '') do
  begin
    var P: Integer:= MirrorPatchTop;
    while (P >= 0) and (pMirror = '') do
    begin
      var Cand: string:= Format('%d.%d.%d%s', [Maj, M, P, Suffix]);
      if CompareStr(Cand, pEngineVer) > 0 then
        pMirror:= Cand;
      Dec(P);
    end;
    Dec(M);
  end;
end;

/// <summary>The resolver_version of `info --json` of the engine under test ('' when it cannot be read).</summary>
function ResolverVersionOf(const pText: string): string;
begin
  Result:= '';
  for var L: string in pText.Split([#10]) do
    if L.TrimLeft.StartsWith('{') then
    begin
      var J: TJSONValue:= TJSONObject.ParseJSONValue(L.Trim);
      try
        if J is TJSONObject then
          Result:= TJSONObject(J).GetValue<string>('resolver_version', '');
      finally
        J.Free;
      end;
      Exit;
    end;
end;

procedure TDLT4fs8IndexNeverDowngradesResolverTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-nodownres');
  try
    var Src: string:= Fx.P('src');
    var Pristine: string:= TT4fDb.Guard(Fx.P('pristine.sqlite'));
    var Db: string:= TT4fDb.Guard(Fx.P('under-test.sqlite'));
    var LastOut: string:= '';
    var LastExit: Integer:= 0;
    var EngineVer: string:= ResolverVersionOf(TT3.Go(Fx, ['info', '--json']).Both);
    FRec.Add('V0 info --json reports the resolver version', TRegEx.IsMatch(EngineVer, '^\d+\.\d+\.\d+'), 'resolver_version=' + EngineVer);
    if not TRegEx.IsMatch(EngineVer, '^\d+\.\d+\.\d+') then
      raise EArgumentException.Create('FATAL: no resolver version from info --json');
    S8WriteAscii(TPath.Combine(Src, 'Fixture.pas'), FixtureSrc);
    var O0: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Pristine]);
    FRec.Add('V1 fixture index exits 0', O0.ExitCode = 0, S8LastLine(O0.Both));
    FRec.Add('V2 fixture has NO pending -wal', SidecarBytes(Pristine) = 0, 'wal bytes=' + IntToStr(SidecarBytes(Pristine)));
    FRec.Add('V3 fixture resolver stamp carries the engine resolver version', StampVersion(MetaGet(Pristine, 'resolver_fingerprint')) = EngineVer,
      'stamp=' + MetaGet(Pristine, 'resolver_fingerprint'));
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
    FRec.Add('R0 no refusal', not S8Match(LastOut, '(?i)refus'));
    FRec.Add('R0 stamp unchanged', StampVersion(MetaGet(Db, 'resolver_fingerprint')) = EngineVer);
    // R1: NEWER, four variants
    for var V: Integer:= 0 to High(VariantNames) do
    begin
      var Lbl: string:= VariantNames[V];
      var Extra: TArray<string>:= [];
      if V = 1 then Extra:= ['--rebuild'];
      if V = 2 then Extra:= ['--force-reparse'];
      if V = High(VariantNames) then Extra:= ['--resolve-only'];
      Fresh();
      PlantResolver(Db, Newer);
      FRec.Add(Lbl + ' ' + VariantSuffix[0], (StampVersion(MetaGet(Db, 'resolver_fingerprint')) = Newer) and (SidecarBytes(Db) = 0));
      var Md5: string:= S8Md5(Db);
      RunIndex(Extra);
      FRec.Add(Lbl + ' ' + VariantSuffix[1], LastExit = 2, 'exit=' + IntToStr(LastExit));
      FRec.Add(Lbl + ' ' + VariantSuffix[2], LastOut.Contains(Newer));
      FRec.Add(Lbl + ' ' + VariantSuffix[3], LastOut.Contains(EngineVer));
      FRec.Add(Lbl + ' ' + VariantSuffix[4], S8Match(LastOut, '(?i)refus'), S8FirstLineMatching(LastOut, '(?i)refus'));
      FRec.Add(Lbl + ' ' + VariantSuffix[5], not LastOut.Contains(Rederive));
      FRec.Add(Lbl + ' ' + VariantSuffix[6], S8Md5(Db) = Md5, 'before=' + Md5 + ' after=' + S8Md5(Db));
      FRec.Add(Lbl + ' ' + VariantSuffix[7], StampVersion(MetaGet(Db, 'resolver_fingerprint')) = Newer, 'stamp=' + MetaGet(Db, 'resolver_fingerprint'));
    end;
    // R2: the lexical trap, or its mirror
    var Trap, Mirror: string;
    FindTrap(EngineVer, Trap, Mirror);
    FRec.Add('R2 precondition: a lexical trap exists in one direction or the other', (Trap <> '') or (Mirror <> ''), 'engine=' + EngineVer + ' trap=' + Trap + ' mirror=' + Mirror);
    if Trap <> '' then
    begin
      Fresh();
      PlantResolver(Db, Trap);
      var Md5: string:= S8Md5(Db);
      RunIndex(['--resolve-only']);
      FRec.Add('R2 REFUSES (exit 2)', LastExit = 2, 'exit=' + IntToStr(LastExit));
      FRec.Add('R2 file byte-identical', S8Md5(Db) = Md5);
    end
    else if Mirror <> '' then
    begin
      Fresh();
      PlantResolver(Db, Mirror);
      RunIndex(['--resolve-only']);
      FRec.Add('R2-mirror: a numerically OLDER stamp (' + Mirror + ') that sorts lexically NEWER is NOT refused', LastExit = 0, 'exit=' + IntToStr(LastExit));
      FRec.Add('R2-mirror: the stamp is re-derived to the engine''s own resolver version', StampVersion(MetaGet(Db, 'resolver_fingerprint')) = EngineVer,
        'stamp=' + MetaGet(Db, 'resolver_fingerprint'));
    end;
    // R3: positive control
    Fresh();
    PlantResolver(Db, Older);
    RunIndex(['--resolve-only']);
    FRec.Add('R3 exit 0', LastExit = 0, 'exit=' + IntToStr(LastExit));
    FRec.Add('R3 re-derive announced', LastOut.Contains(Rederive));
    FRec.Add('R3 stamp is now the engine version', StampVersion(MetaGet(Db, 'resolver_fingerprint')) = EngineVer, 'stamp=' + MetaGet(Db, 'resolver_fingerprint'));
    FRec.Add('R3 no refusal text', not S8Match(LastOut, '(?i)refus'));
    // R4: absent stamp
    Fresh();
    MetaSet(Db, 'resolver_fingerprint', '<DELETE>');
    RunIndex([]);
    FRec.Add('R4 exit 0', LastExit = 0, 'exit=' + IntToStr(LastExit));
    FRec.Add('R4 no refusal', not S8Match(LastOut, '(?i)refus'));
    FRec.Add('R4 stamp written', StampVersion(MetaGet(Db, 'resolver_fingerprint')) = EngineVer);
    // N1: the read-side note states the direction
    Fresh();
    PlantResolver(Db, Newer);
    var N1Line: string:= S8FirstLineMatching(TT3.Go(Fx, ['lint-project', '--db', Db, '--rule', 'god-class']).Both, 'resolver:');
    FRec.Add('N1 a note about the resolver is printed', N1Line <> '', N1Line);
    FRec.Add('N1 it calls the index NEWER', N1Line.Contains('NEWER'));
    FRec.Add('N1 it does NOT advise re-deriving with --resolve-only', not N1Line.Contains('resolve-only'), 'that advice is exactly the downgrade');
    Fresh();
    PlantResolver(Db, Older);
    var N2Line: string:= S8FirstLineMatching(TT3.Go(Fx, ['lint-project', '--db', Db, '--rule', 'god-class']).Both, 'resolver:');
    FRec.Add('N1 CONTROL: an OLDER stamp still gets the re-derive advice', N2Line.Contains('resolve-only'), N2Line);
    // R5: index --all
    var Manifest: string:= Fx.P('manifest.drag-lint.json');
    S8WriteAscii(Manifest, '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "out", "sections": [ { "name": "SecNDR", "db": "ndr.sqlite", "include": ["src"] } ] }'#10'}');
    var AllDb: string:= TT4fDb.Guard(Fx.P('out\ndr.sqlite'));
    var B0: TDLProcResult:= TT3.Go(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecNDR', '--jobs', '1']);
    FRec.Add('R5 precondition: the manifest section built', TFile.Exists(AllDb) and (B0.ExitCode = 0), 'exit=' + IntToStr(B0.ExitCode));
    if TFile.Exists(AllDb) then
    begin
      PlantResolver(AllDb, Newer);
      var Md5A: string:= S8Md5(AllDb);
      var B1: TDLProcResult:= TT3.Go(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecNDR', '--jobs', '1', '--resolve-only']);
      FRec.Add('R5 exits non-zero', B1.ExitCode <> 0, 'exit=' + IntToStr(B1.ExitCode));
      FRec.Add('R5 names both versions', B1.Both.Contains(Newer) and B1.Both.Contains(EngineVer));
      FRec.Add('R5 file byte-identical', S8Md5(AllDb) = Md5A);
      FRec.Add('R5 stamp still the NEWER one', StampVersion(MetaGet(AllDb, 'resolver_fingerprint')) = Newer, 'stamp=' + MetaGet(AllDb, 'resolver_fingerprint'));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8IndexNeverDowngradesResolverTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs8IndexNeverDowngradesResolverTest.T1IndexNeverDowngradesResolverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function ResolverIds: TArray<string>;
begin
  Result:= ['V0 info --json reports the resolver version', 'V1 fixture index exits 0', 'V2 fixture has NO pending -wal',
    'V3 fixture resolver stamp carries the engine resolver version', 'R0 exit 0', 'R0 no refusal', 'R0 stamp unchanged'];
  for var V: Integer:= 0 to High(VariantNames) do
    for var S: string in VariantSuffix do
      Result:= Result + [VariantNames[V] + ' ' + S];
  var Trap, Mirror: string;
  try
    var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['info', '--json'], '', INFO_MS);
    FindTrap(ResolverVersionOf(R.StdOut + R.StdErr), Trap, Mirror);
  except
    Trap:= 'x';
  end;
  Result:= Result + ['R2 precondition: a lexical trap exists in one direction or the other'];
  if Trap <> '' then
    Result:= Result + ['R2 REFUSES (exit 2)', 'R2 file byte-identical']
  else if Mirror <> '' then
    Result:= Result + ['R2-mirror: a numerically OLDER stamp (' + Mirror + ') that sorts lexically NEWER is NOT refused',
      'R2-mirror: the stamp is re-derived to the engine''s own resolver version'];
  Result:= Result + ['R3 exit 0', 'R3 re-derive announced', 'R3 stamp is now the engine version', 'R3 no refusal text', 'R4 exit 0', 'R4 no refusal',
    'R4 stamp written', 'N1 a note about the resolver is printed', 'N1 it calls the index NEWER', 'N1 it does NOT advise re-deriving with --resolve-only',
    'N1 CONTROL: an OLDER stamp still gets the re-derive advice', 'R5 precondition: the manifest section built', 'R5 exits non-zero', 'R5 names both versions',
    'R5 file byte-identical', 'R5 stamp still the NEWER one'];
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1IndexNeverDowngradesResolverCheck', ResolverIds);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs8IndexNeverDowngradesResolverTest);

end.
