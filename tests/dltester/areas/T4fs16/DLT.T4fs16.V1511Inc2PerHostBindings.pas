unit DLT.T4fs16.V1511Inc2PerHostBindings;

/// <summary>Twin of run_v1511_INC2_per_host_bindings.ps1 (1.51.1 lane INC2, B10 / O13 / OQ18): a ref written INSIDE a code include that SEVERAL units include keeps ONE binding PER HOST in the side table ref_host_bindings(ref_id, host_file_id, symbol_id). Fixture tests\autotest\fixtures\v1511-INC2 (PhU, PhA, PhB, PhShared.inc with two hosts, PhS / PhSingle.inc with one). Checks: B per host (Emit, Clash, Helper, FCount, header qualifier TWork, cLimit, gTotal; refs.symbol_id stays NULL where hosts differ), A hosts agree (UProc keeps refs.symbol_id and has no row), C controls, R readers (find-callers exact / --resolved, usages), M a schema-25 copy (read-only verbs answer without the table and do not migrate; index migrates to 26+ and keeps counts; --resolve-only writes the same rows), I incremental (PhB gains its own Clash).</summary>
/// <remarks>Twin of run_v1511_INC2_per_host_bindings.ps1, check for check: the per-host block (22 checks) runs three times as the runner's Check-PerHost, with the tag prefix fresh / migrated / incremental in every id. The M arm drops the table and stamps 25 on a DB copy with FireDAC (the runner's DlSqlite DROP TABLE). KNOWN-RED on the 1.67 seed run and here: the three "M read-only ... on the v25 copy" checks need the engine to answer a stamp-25 DB read-only, which the current engine (schema 29) refuses with exit 3; the twin asserts the same conditions as the runner and fails the same way. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_INC2_per_host_bindings.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16V1511Inc2PerHostBindingsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id (the runner's label, the per-host ones prefixed with their tag).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V1511Inc2PerHostBindingsS16Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  System.DateUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.TwinKit,
  DLT.T4f.Common,
  DLT.T4fs16.H2Common;

const
  QHost = 'SELECT r.name_text AS name, r.kind AS kind, r.start_line AS line, hf.path AS host, COALESCE(tf.path, '''') AS target, COALESCE(s.start_line, 0) AS tline, ' +
    '(SELECT COUNT(*) FROM symbols d WHERE d.id = hb.symbol_id) AS live ' +
    'FROM ref_host_bindings hb JOIN refs r ON r.id = hb.ref_id JOIN files f ON f.id = r.file_id ' +
    'JOIN files hf ON hf.id = hb.host_file_id LEFT JOIN symbols s ON s.id = hb.symbol_id ' +
    'LEFT JOIN files tf ON tf.id = s.file_id';
  IdIndex = 'index exit 0';
  IdSTable = 'S the index has ref_host_bindings';
  IdSSchema = 'S schema_version is 26 or newer';
  IdRSite = 'R find-callers --name Emit lists the include site once';
  IdRExact = 'R ... as exact (bound per host), not name-only';
  IdRResolved = 'R find-callers --resolved lists the include site for BOTH Emit declarations';
  IdRSingle = 'R control: usages --name PhS.SOnly lists its single-host site once';
  IdRUProc = 'R control: usages --name PhU.UProc lists the agreeing site ONCE (no double count)';
  IdMMade = 'M the copy was made (no table, stamp <= 25)';
  IdMFind = 'M read-only find-callers on the v25 copy answers (no AV, no refusal)';
  IdMResolved = 'M read-only find-callers --resolved on the v25 copy answers';
  IdMUsages = 'M read-only usages on the v25 copy answers';
  IdMNoMigrate = 'M the read-only verbs did not migrate the copy';
  IdMIndex = 'M index into the v25 copy: exit 0';
  IdMTable = 'M ... the table is present, schema_version 26 or newer';
  IdMKept = 'M ... the migration kept refs / call_edges / symbols';
  IdMResolve = 'M re-resolve of the migrated copy: exit 0';
  IdIIndex = 'I incremental index exit 0';
  Tags: array[0..2] of string = ('fresh', 'migrated', 'incremental');
  UsageTargets: array[0..3] of string = ('PhA.Emit', 'PhB.Emit', 'PhA.Clash', 'PhU.Clash');
  UsageLines: array[0..3] of Integer = (3, 3, 5, 5);
  HostLeaves: array[0..1] of string = ('PhA.pas', 'PhB.pas');
  SchemaMin = 26;
  Schema25 = 25;
  ExitRefused = 1;
  BumpSeconds = 5;
  PerHostSuffix: array[0..21] of string = (
    'B Emit, host PhA -> PhA.Emit', 'B Emit, host PhB -> PhB.Emit', 'B Emit keeps refs.symbol_id NULL (hosts differ)', 'B Clash, host PhA -> PhA.Clash', '',
    'B Helper (Self call in the include method body), host PhA -> PhA TWork.Helper', 'B Helper, host PhB -> PhB TWork.Helper', 'B FCount write, host PhA -> PhA TWork.FCount',
    'B FCount write, host PhB -> PhB TWork.FCount', 'B header qualifier TWork, host PhA -> PhA.TWork', 'B header qualifier TWork, host PhB -> PhB.TWork',
    'B cLimit read (unit const), host PhA.pas -> its own const', 'B cLimit read (unit const), host PhB.pas -> its own const', 'B gTotal write (unit var), host PhA.pas -> its own var',
    'B gTotal write (unit var), host PhB.pas -> its own var', 'A UProc keeps refs.symbol_id (hosts agree)', 'A UProc has NO row (the ref carries the one binding)',
    'A every row belongs to a ref that is unbound on the ref', 'C the single-host include writes no row', 'C SOnly (single host) is bound on the ref', 'C no row names a dead symbol',
    'C every row''s host is PhA or PhB');
  ClashBFresh = 'PhU.pas:6';
  ClashBIncr = 'PhB.pas:18';

function Leaf(const pPath: string): string;
begin
  var I: Integer:= pPath.LastIndexOfAny(['\', '/']);
  Result:= pPath.Substring(I + 1);
end;

function IdOf(const pTag, pSuffix: string): string;
begin
  Result:= pTag + ' ' + pSuffix;
end;

function ClashLabel(const pTag, pClashB: string): string;
begin
  Result:= pTag + ' B Clash, host PhB -> ' + pClashB;
end;

procedure CheckPerHost(pRec: TC4Rec; const pWork, pTag, pDb, pClashB: string);
begin
  var Rows: TTwinRows:= TH2.Rows(pWork, pDb, QHost);
  // The runner's HostTarget: '<n rows>' unless exactly one row; '' = unbound for that host; else target leaf:line.
  var HostTarget: TFunc<string, string, Integer, string, string>:= function(pName, pKind: string; pLine: Integer; pHostLeaf: string): string
    begin
      var Hit: TArray<Integer>:= nil;
      for var I: Integer:= 0 to Rows.Count - 1 do
        if SameText(Rows.Cell(I, 'name'), pName) and SameText(Rows.Cell(I, 'kind'), pKind) and (StrToIntDef(Rows.Cell(I, 'line'), -1) = pLine) and
          SameText(Leaf(Rows.Cell(I, 'host')), pHostLeaf) then Hit:= Hit + [I];
      if Length(Hit) <> 1 then Exit('<' + IntToStr(Length(Hit)) + ' rows>');
      var Tgt: string:= Rows.Cell(Hit[0], 'target');
      Result:= (if Tgt = '' then '' else Leaf(Tgt) + ':' + Rows.Cell(Hit[0], 'tline'));
    end;
  var RefSymbol: TFunc<string, Integer, string>:= function(pName: string; pLine: Integer): string
    begin
      var R: TTwinRows:= TH2.Rows(pWork, pDb, 'SELECT COALESCE(tf.path, '''') AS target, COALESCE(s.start_line, 0) AS tline FROM refs r JOIN files f ON f.id = r.file_id ' +
        'LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN files tf ON tf.id = s.file_id ' +
        'WHERE f.path LIKE ''%PhShared.inc'' AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(pLine));
      if R.Count <> 1 then Exit('<' + IntToStr(R.Count) + ' refs>');
      Result:= (if R.Cell(0, 'target') = '' then '' else Leaf(R.Cell(0, 'target')) + ':' + R.Cell(0, 'tline'));
    end;
  var CountNamed: TFunc<string, Integer>:= function(pName: string): Integer
    begin
      Result:= 0;
      for var I: Integer:= 0 to Rows.Count - 1 do
        if SameText(Rows.Cell(I, 'name'), pName) then Inc(Result);
    end;

  pRec.Add(IdOf(pTag, PerHostSuffix[0]), SameText(HostTarget('Emit', 'call', 3, 'PhA.pas'), 'PhA.pas:17'), HostTarget('Emit', 'call', 3, 'PhA.pas'));
  pRec.Add(IdOf(pTag, PerHostSuffix[1]), SameText(HostTarget('Emit', 'call', 3, 'PhB.pas'), 'PhB.pas:17'), HostTarget('Emit', 'call', 3, 'PhB.pas'));
  pRec.Add(IdOf(pTag, PerHostSuffix[2]), RefSymbol('Emit', 3) = '', RefSymbol('Emit', 3));
  pRec.Add(IdOf(pTag, PerHostSuffix[3]), SameText(HostTarget('Clash', 'call', 5, 'PhA.pas'), 'PhA.pas:18'), HostTarget('Clash', 'call', 5, 'PhA.pas'));
  pRec.Add(ClashLabel(pTag, pClashB), SameText(HostTarget('Clash', 'call', 5, 'PhB.pas'), pClashB), HostTarget('Clash', 'call', 5, 'PhB.pas'));
  pRec.Add(IdOf(pTag, PerHostSuffix[5]), SameText(HostTarget('Helper', 'call', 10, 'PhA.pas'), 'PhA.pas:14'), HostTarget('Helper', 'call', 10, 'PhA.pas'));
  pRec.Add(IdOf(pTag, PerHostSuffix[6]), SameText(HostTarget('Helper', 'call', 10, 'PhB.pas'), 'PhB.pas:14'), HostTarget('Helper', 'call', 10, 'PhB.pas'));
  pRec.Add(IdOf(pTag, PerHostSuffix[7]), SameText(HostTarget('FCount', 'write', 11, 'PhA.pas'), 'PhA.pas:11'), HostTarget('FCount', 'write', 11, 'PhA.pas'));
  pRec.Add(IdOf(pTag, PerHostSuffix[8]), SameText(HostTarget('FCount', 'write', 11, 'PhB.pas'), 'PhB.pas:11'), HostTarget('FCount', 'write', 11, 'PhB.pas'));
  pRec.Add(IdOf(pTag, PerHostSuffix[9]), SameText(HostTarget('TWork', 'type_use', 8, 'PhA.pas'), 'PhA.pas:9'), HostTarget('TWork', 'type_use', 8, 'PhA.pas'));
  pRec.Add(IdOf(pTag, PerHostSuffix[10]), SameText(HostTarget('TWork', 'type_use', 8, 'PhB.pas'), 'PhB.pas:9'), HostTarget('TWork', 'type_use', 8, 'PhB.pas'));
  for var K: Integer:= 0 to High(HostLeaves) do
  begin
    pRec.Add(IdOf(pTag, PerHostSuffix[11 + K]), StartsText(HostLeaves[K] + ':', HostTarget('cLimit', 'read', 16, HostLeaves[K])), HostTarget('cLimit', 'read', 16, HostLeaves[K]));
    pRec.Add(IdOf(pTag, PerHostSuffix[13 + K]), StartsText(HostLeaves[K] + ':', HostTarget('gTotal', 'write', 16, HostLeaves[K])), HostTarget('gTotal', 'write', 16, HostLeaves[K]));
  end;
  pRec.Add(IdOf(pTag, PerHostSuffix[15]), RefSymbol('UProc', 4) = 'PhU.pas:5', RefSymbol('UProc', 4));
  pRec.Add(IdOf(pTag, PerHostSuffix[16]), CountNamed('UProc') = 0);
  pRec.Add(IdOf(pTag, PerHostSuffix[17]), TH2.Rows(pWork, pDb, 'SELECT hb.ref_id FROM ref_host_bindings hb JOIN refs r ON r.id = hb.ref_id WHERE r.symbol_id IS NOT NULL').Count = 0);
  pRec.Add(IdOf(pTag, PerHostSuffix[18]), CountNamed('SOnly') = 0);
  pRec.Add(IdOf(pTag, PerHostSuffix[19]), TH2.Rows(pWork, pDb, 'SELECT r.id FROM refs r WHERE r.name_text = ''SOnly'' AND r.kind = ''call'' AND r.symbol_id IS NOT NULL').Count = 1);
  var Dead: Integer:= 0;
  var OffHost: Integer:= 0;
  for var I: Integer:= 0 to Rows.Count - 1 do
  begin
    if (Rows.Cell(I, 'target') <> '') and (StrToIntDef(Rows.Cell(I, 'live'), -1) <> 1) then Inc(Dead);
    if not (SameText(Leaf(Rows.Cell(I, 'host')), 'PhA.pas') or SameText(Leaf(Rows.Cell(I, 'host')), 'PhB.pas')) then Inc(OffHost);
  end;
  pRec.Add(IdOf(pTag, PerHostSuffix[20]), Dead = 0);
  pRec.Add(IdOf(pTag, PerHostSuffix[21]), (Rows.Count > 0) and (OffHost = 0), IntToStr(Rows.Count) + ' rows');
end;

function HasTable(const pWork, pDb: string): Boolean;
begin
  Result:= TH2.Rows(pWork, pDb, 'SELECT name FROM sqlite_master WHERE type = ''table'' AND name = ''ref_host_bindings''').Count = 1;
end;

function SchemaVersion(const pWork, pDb: string): Integer;
begin
  var R: TTwinRows:= TH2.Rows(pWork, pDb, 'SELECT value FROM schema_meta WHERE key = ''schema_version''');
  Result:= (if R.Count <> 1 then 0 else StrToIntDef(R.Cell(0, 'value'), 0));
end;

{ The runner's SiteIn: how many elements of a JSON array are an include site at pLine of the named file. }
function SiteIn(pArr: TJSONValue; const pLeaf, pFileKey, pLineKey: string; pLine: Integer): Integer;
begin
  Result:= 0;
  if pArr is TJSONArray then
    for var E: TJSONValue in TJSONArray(pArr) do
      if (E is TJSONObject) and (TJSONObject(E).GetValue(pFileKey) <> nil) and (TJSONObject(E).GetValue(pLineKey) <> nil) and
        SameText(Leaf(TJSONObject(E).GetValue(pFileKey).Value), pLeaf) and (StrToIntDef(TJSONObject(E).GetValue(pLineKey).Value, -1) = pLine) then Inc(Result);
end;

function UsageCalls(pU: TJSONValue): TJSONValue;
begin
  Result:= (if pU is TJSONObject then TJSONObject(pU).GetValue('calls') else nil);
end;

procedure TDLT4fs16V1511Inc2PerHostBindingsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-inc2');
  try
    var Work: string:= Fx.Work;
    Fx.CopyFixture('tests\autotest\fixtures\v1511-INC2', 'fx');
    var FxDir: string:= Fx.P('fx');
    var Db: string:= TT4fDb.Guard(Fx.P('ph.sqlite'));
    var Ix: TDLProcResult:= TH2.Eng(Work, ['index', FxDir, '--db', Db]);
    FRec.Add(IdIndex, Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));
    FRec.Add(IdSTable, HasTable(Work, Db));
    FRec.Add(IdSSchema, SchemaVersion(Work, Db) >= SchemaMin, IntToStr(SchemaVersion(Work, Db)));
    CheckPerHost(FRec, Work, Tags[0], Db, ClashBFresh);

    // R: the readers
    var Fc: TJSONValue:= TH2.JsonOf(TH2.Eng(Work, ['query', 'find-callers', '--name', 'Emit', '--db', Db, '--json']).StdOut);
    try
      var SiteCount: Integer:= SiteIn(Fc, 'PhShared.inc', 'file_path', 'start_line', 3);
      FRec.Add(IdRSite, SiteCount = 1, IntToStr(SiteCount));
      var Exact: Boolean:= False;
      if (SiteCount = 1) and (Fc is TJSONArray) then
        for var E: TJSONValue in TJSONArray(Fc) do
          if (E is TJSONObject) and (TJSONObject(E).GetValue('file_path') <> nil) and SameText(Leaf(TJSONObject(E).GetValue('file_path').Value), 'PhShared.inc') and
            (StrToIntDef(TJSONObject(E).GetValue('start_line').Value, -1) = 3) then  // dl:ok magic-literal@14ba -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
            Exact:= (TJSONObject(E).GetValue('resolution') <> nil) and SameText(TJSONObject(E).GetValue('resolution').Value, 'exact');
      FRec.Add(IdRExact, (SiteCount = 1) and Exact);
    finally
      Fc.Free;
    end;
    var RawRes: string:= TH2.Eng(Work, ['query', 'find-callers', '--name', 'Emit', '--db', Db, '--resolved']).StdOut;
    var ResSites: Integer:= TRegEx.Matches(RawRes, 'PhShared\.inc:3\b').Count;
    FRec.Add(IdRResolved, ResSites = 2, IntToStr(ResSites) + ' site line(s)');
    for var K: Integer:= 0 to High(UsageTargets) do
    begin
      var U: TJSONValue:= TH2.JsonOf(TH2.Eng(Work, ['usages', '--name', UsageTargets[K], '--db', Db, '--json']).StdOut);
      try
        var N: Integer:= (if U = nil then -1 else SiteIn(UsageCalls(U), 'PhShared.inc', 'file', 'line', UsageLines[K]));
        FRec.Add('R usages --name ' + UsageTargets[K] + ' lists the include call site', N = 1, IntToStr(N));
      finally
        U.Free;
      end;
    end;
    var US: TJSONValue:= TH2.JsonOf(TH2.Eng(Work, ['usages', '--name', 'PhS.SOnly', '--db', Db, '--json']).StdOut);
    try
      var Single: Integer:= 0;
      if UsageCalls(US) is TJSONArray then
        for var E: TJSONValue in TJSONArray(UsageCalls(US)) do
          if (E is TJSONObject) and (TJSONObject(E).GetValue('file') <> nil) and SameText(Leaf(TJSONObject(E).GetValue('file').Value), 'PhSingle.inc') then Inc(Single);
      FRec.Add(IdRSingle, (US <> nil) and (Single = 1));
    finally
      US.Free;
    end;
    var UU: TJSONValue:= TH2.JsonOf(TH2.Eng(Work, ['usages', '--name', 'PhU.UProc', '--db', Db, '--json']).StdOut);
    try
      FRec.Add(IdRUProc, (UU <> nil) and (SiteIn(UsageCalls(UU), 'PhShared.inc', 'file', 'line', 4) = 1));
    finally
      UU.Free;
    end;

    // M: a schema 25 copy (read-only verbs first, then the writer upgrade)
    var V25: string:= TT4fDb.Guard(Fx.P('v25.sqlite'));
    TH2.CopyDb(Db, V25);
    TH2.Exec(V25, 'DROP TABLE IF EXISTS ref_host_bindings; UPDATE schema_meta SET value = ''25'' WHERE key = ''schema_version'' AND CAST(value AS INTEGER) > 25');
    FRec.Add(IdMMade, (not HasTable(Work, V25)) and (SchemaVersion(Work, V25) <= Schema25), 'v' + IntToStr(SchemaVersion(Work, V25)));
    var O: TDLProcResult:= TH2.Eng(Work, ['query', 'find-callers', '--name', 'Emit', '--db', V25, '--json']);
    FRec.Add(IdMFind, (O.ExitCode = 0) and not TRegEx.IsMatch(O.Both, 'Access violation|no such table|index schema v', [roIgnoreCase]), 'exit ' + IntToStr(O.ExitCode));
    O:= TH2.Eng(Work, ['query', 'find-callers', '--name', 'Emit', '--db', V25, '--resolved']);
    FRec.Add(IdMResolved, ((O.ExitCode = 0) or (O.ExitCode = ExitRefused)) and TRegEx.IsMatch(O.Both, 'caller\(s\)', [roIgnoreCase]) and
      not TRegEx.IsMatch(O.Both, 'Access violation|no such table', [roIgnoreCase]), 'exit ' + IntToStr(O.ExitCode));
    O:= TH2.Eng(Work, ['usages', '--name', 'PhA.Emit', '--db', V25, '--json']);
    FRec.Add(IdMUsages, (O.ExitCode = 0) and not TRegEx.IsMatch(O.Both, 'Access violation|no such table', [roIgnoreCase]), 'exit ' + IntToStr(O.ExitCode));
    FRec.Add(IdMNoMigrate, not HasTable(Work, V25));
    O:= TH2.Eng(Work, ['index', FxDir, '--db', V25]);
    FRec.Add(IdMIndex, O.ExitCode = 0, 'exit ' + IntToStr(O.ExitCode));
    FRec.Add(IdMTable, HasTable(Work, V25) and (SchemaVersion(Work, V25) >= SchemaMin), 'v' + IntToStr(SchemaVersion(Work, V25)));
    const CountQuery = 'SELECT (SELECT COUNT(*) FROM refs) AS refs, (SELECT COUNT(*) FROM call_edges) AS edges, (SELECT COUNT(*) FROM symbols) AS syms';
    var Kept: TTwinRows:= TH2.Rows(Work, V25, CountQuery);
    var Orig: TTwinRows:= TH2.Rows(Work, Db, CountQuery);
    FRec.Add(IdMKept, (Kept.Count = 1) and (Orig.Count = 1) and (Kept.Cell(0, 'refs') = Orig.Cell(0, 'refs')) and (Kept.Cell(0, 'edges') = Orig.Cell(0, 'edges')) and
      (Kept.Cell(0, 'syms') = Orig.Cell(0, 'syms')));
    O:= TH2.Eng(Work, ['index', FxDir, '--db', V25, '--resolve-only']);
    FRec.Add(IdMResolve, O.ExitCode = 0, 'exit ' + IntToStr(O.ExitCode));
    CheckPerHost(FRec, Work, Tags[1], V25, ClashBFresh);

    // I: incremental -- PhB gains its own Clash
    var BPath: string:= TPath.Combine(FxDir, 'PhB.pas');
    var B: string:= TFile.ReadAllText(BPath);
    B:= B.Replace('procedure Emit;'#13#10#13#10'implementation', 'procedure Emit;'#13#10'procedure Clash;'#13#10#13#10'implementation');
    B:= B.Replace('{$I PhShared.inc}', 'procedure Clash;'#13#10'begin'#13#10'end;'#13#10#13#10'{$I PhShared.inc}');
    TFile.WriteAllText(BPath, B, TEncoding.ASCII);
    TFile.SetLastWriteTime(BPath, IncSecond(Now, BumpSeconds));
    O:= TH2.Eng(Work, ['index', FxDir, '--db', Db]);
    FRec.Add(IdIIndex, O.ExitCode = 0, 'exit ' + IntToStr(O.ExitCode));
    CheckPerHost(FRec, Work, Tags[2], Db, ClashBIncr);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16V1511Inc2PerHostBindingsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16V1511Inc2PerHostBindingsTest.T1V1511Inc2PerHostBindingsS16Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  var Acc: TArray<string>:= [IdIndex, IdSTable, IdSSchema];
  var PerHost: TProc<string, string>:= procedure(pTag, pClashB: string)
    begin
      for var S: string in PerHostSuffix do
        Acc:= Acc + [(if S = '' then ClashLabel(pTag, pClashB) else IdOf(pTag, S))];
    end;
  PerHost(Tags[0], ClashBFresh);
  Acc:= Acc + [IdRSite, IdRExact, IdRResolved];
  for var T: string in UsageTargets do Acc:= Acc + ['R usages --name ' + T + ' lists the include call site'];
  Acc:= Acc + [IdRSingle, IdRUProc, IdMMade, IdMFind, IdMResolved, IdMUsages, IdMNoMigrate, IdMIndex, IdMTable, IdMKept, IdMResolve];
  PerHost(Tags[1], ClashBFresh);
  Acc:= Acc + [IdIIndex];
  PerHost(Tags[2], ClashBIncr);
  Result:= Acc;
end;

initialization
  TC4Registry.Add('T1V1511Inc2PerHostBindingsS16Check', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs16V1511Inc2PerHostBindingsTest);

end.
