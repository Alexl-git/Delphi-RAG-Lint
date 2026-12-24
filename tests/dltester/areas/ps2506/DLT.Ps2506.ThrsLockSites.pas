unit DLT.Ps2506.ThrsLockSites;

/// <summary>Twin of run_v156_THRS_lock_sites.ps1 (1.56 lane THR-S, S6): the lock sites of a project (DRagLint.Query.LockSites, read by lock-order-inversion and lock-held-when). Builds tests\fixtures\lock-sites\driver\LockSitesDriver.dpr with the gated dcc64, indexes a private copy of ls-basic with the engine and asserts, per SITE-<NAME> marker, routine, op, kind, identity, exact, lock and mate line.</summary>
/// <remarks>Check for check with the runner: index exit, driver exit, one test per site case, the site count, NoLocks / NotLocks, exact keys, the shared side of a read-write lock, by-argument TMonitor keys, regions, HeldAt at three positions, the --file / --routine selectors, byte-identical reruns and the comparator control. One extra id (the driver build), which the runner only reports as a fatal. The driver is built from the repository src (never DL_PS2506_ROOT); the engine is the process route (DLTESTER_ENGINE_EXE) as in the runner's -Exe. Category ps2506.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_THRS_lock_sites.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2506')]
  TDLPs2506ThrsLockSitesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the driver, indexes the fixture and records every check once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2506ThrsLockSitesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4e7.Common;

type
  /// <summary>One lock site of the driver document, flattened as the runner's Get-Sites does.</summary>
  TSite = record
    Routine, Op, Kind, Identity, Exact, Lock, Key, Shared: string;
    Line, MateLine: Integer;
  end;

const
  ID_BUILD = 'driver builds (dcc64 -B)';
  ID_INDEX = 'index ls-basic (exit 0)';
  ID_DRV = 'driver exit 0 (project)';
  ID_BEYOND = 'no site beyond the cases';
  ID_NOLOCKS = 'NoLocks / NotLocks have no entry';
  ID_KEY_A = 'FLockA: one key in AThenB and BThenA';
  ID_KEY_B = 'FLockB: another key than FLockA';
  ID_KEY_O = 'pOther.FLockA: another key than FLockA';
  ID_RW_SHARED = 'read-write: BeginRead / EndRead shared, BeginWrite / EndWrite not';
  ID_RW_KEY = 'read-write: one key for both sides';
  ID_MON_KEY = 'TMonitor.Enter(FGuard): one key in MonitorSite and MonitorTimeout';
  ID_MON_SELF = 'TMonitor.Enter(Self): a self key';
  ID_MON_OTHER = 'TMonitor.Enter(pOther.FGuard): another key than FGuard';
  ID_REG_N = 'AThenB: 2 regions';
  ID_REG_OUT = 'AThenB: outer region enter..leave';
  ID_REG_IN = 'AThenB: inner region enter..leave';
  ID_REG_UNB = 'Unbalanced: 1 open region to the end of the routine';
  ID_HELD_AB = 'HeldAt inside both: FLockA then FLockB';
  ID_HELD_NONE = 'HeldAt before the first enter: none';
  ID_HELD_UNB = 'HeldAt in an open region: FLockA';
  ID_FILE = '--file equals the project answer (one file)';
  ID_ROUT_AB = '--routine AThenB: 4 sites';
  ID_ROUT_NO = '--routine NoLocks: 0 sites';
  ID_AGAIN = 'two runs byte-identical';
  ID_CONTROL = 'control: a changed expectation is reported';
  U = 'lsLocks.TBank';
  SRC_DIRS: array[0..22] of string = ('preprocess', 'core', 'context', 'diagnostics', 'doc', 'forms', 'index', 'lint', 'lsp', 'mcp',
    'output', 'parser', 'project', 'query', 'refactor', 'report', 'resolver', 'sql', 'storage', 'workspace', 'analysis', 'cli', 'charts');
  NAMESPACES = 'System;Xml;Data;Datasnap;Web;Soap;Winapi;System.Win;Data.Win;Datasnap.Win;Web.Win;Soap.Win;Xml.Win';
  TAIL_LINES = 10;
  CASE_COUNT = 45;
  // Case table: (marker, 'routine|op|kind|identity|exact|lock|mate marker'); '-' = no partner.
  CASES: array[0..CASE_COUNT - 1, 0..1] of string = (
    ('A1-ENTER', 'lsLocks.TBank.AThenB|enter|critical-section|self-field|True|lsLocks.TBank.FLockA|A1-LEAVE'),
      ('A1-B-ENTER', 'lsLocks.TBank.AThenB|enter|critical-section|self-field|True|lsLocks.TBank.FLockB|A1-B-LEAVE'),
      ('A1-B-LEAVE', 'lsLocks.TBank.AThenB|leave|critical-section|self-field|True|lsLocks.TBank.FLockB|A1-B-ENTER'),
      ('A1-LEAVE', 'lsLocks.TBank.AThenB|leave|critical-section|self-field|True|lsLocks.TBank.FLockA|A1-ENTER'),
      ('B1-ACQUIRE', 'lsLocks.TBank.BThenA|enter|critical-section|self-field|True|lsLocks.TBank.FLockB|B1-RELEASE'),
      ('B1-A-ACQUIRE', 'lsLocks.TBank.BThenA|enter|critical-section|self-field|True|lsLocks.TBank.FLockA|B1-A-RELEASE'),
      ('B1-A-RELEASE', 'lsLocks.TBank.BThenA|leave|critical-section|self-field|True|lsLocks.TBank.FLockA|B1-A-ACQUIRE'),
      ('B1-RELEASE', 'lsLocks.TBank.BThenA|leave|critical-section|self-field|True|lsLocks.TBank.FLockB|B1-ACQUIRE'),
      ('UNBAL-ENTER', 'lsLocks.TBank.Unbalanced|enter|critical-section|self-field|True|lsLocks.TBank.FLockA|-'),
      ('LOCAL-ENTER', 'lsLocks.TBank.LocalLock|enter|critical-section|local|False|lsLocks.TBank.LocalLock.L|LOCAL-LEAVE'),
      ('LOCAL-LEAVE', 'lsLocks.TBank.LocalLock|leave|critical-section|local|False|lsLocks.TBank.LocalLock.L|LOCAL-ENTER'),
      ('PARAM-ENTER', 'lsLocks.TBank.ParamLock|enter|critical-section|param|False|lsLocks.TBank.ParamLock.pLock|PARAM-LEAVE'),
      ('PARAM-LEAVE', 'lsLocks.TBank.ParamLock|leave|critical-section|param|False|lsLocks.TBank.ParamLock.pLock|PARAM-ENTER'),
      ('GLOBAL-ENTER', 'lsLocks.TBank.GlobalLock|enter|critical-section|global|True|lsLocks.GLock|GLOBAL-LEAVE'),
      ('GLOBAL-LEAVE', 'lsLocks.TBank.GlobalLock|leave|critical-section|global|True|lsLocks.GLock|GLOBAL-ENTER'),
      ('SELF-ENTER', 'lsLocks.TBank.ViaSelf|enter|critical-section|self-field|True|lsLocks.TBank.FLockA|SELF-LEAVE'),
      ('SELF-LEAVE', 'lsLocks.TBank.ViaSelf|leave|critical-section|self-field|True|lsLocks.TBank.FLockA|SELF-ENTER'),
      ('OTHER-ENTER', 'lsLocks.TBank.OtherObject|enter|critical-section|other-field|False|lsLocks.TBank.FLockA|OTHER-LEAVE'),
      ('OTHER-LEAVE', 'lsLocks.TBank.OtherObject|leave|critical-section|other-field|False|lsLocks.TBank.FLockA|OTHER-ENTER'),
      ('TRY-ENTER', 'lsLocks.TBank.TrySite|try-enter|critical-section|self-field|True|lsLocks.TBank.FLockA|TRY-LEAVE'),
      ('TRY-LEAVE', 'lsLocks.TBank.TrySite|leave|critical-section|self-field|True|lsLocks.TBank.FLockA|TRY-ENTER'),
      ('MON-ENTER', 'lsLocks.TBank.MonitorSite|enter|monitor|self-field|True|lsLocks.TBank.FGuard|MON-EXIT'),
      ('MON-EXIT', 'lsLocks.TBank.MonitorSite|leave|monitor|self-field|True|lsLocks.TBank.FGuard|MON-ENTER'),
      ('WIN-ENTER', 'lsLocks.TBank.WinapiSite|enter|winapi-cs|self-field|True|lsLocks.TBank.FRtl|WIN-LEAVE'),
      ('WIN-LEAVE', 'lsLocks.TBank.WinapiSite|leave|winapi-cs|self-field|True|lsLocks.TBank.FRtl|WIN-ENTER'),
      ('RW-BEGINREAD', 'lsLocks.TBank.RwSite|enter|read-write|self-field|True|lsLocks.TBank.FRw|RW-ENDREAD'),
      ('RW-ENDREAD', 'lsLocks.TBank.RwSite|leave|read-write|self-field|True|lsLocks.TBank.FRw|RW-BEGINREAD'),
      ('RW-BEGINWRITE', 'lsLocks.TBank.RwSite|enter|read-write|self-field|True|lsLocks.TBank.FRw|RW-ENDWRITE'),
      ('RW-ENDWRITE', 'lsLocks.TBank.RwSite|leave|read-write|self-field|True|lsLocks.TBank.FRw|RW-BEGINWRITE'),
      ('MUTEX-ACQUIRE', 'lsLocks.TBank.MutexSite|enter|mutex|self-field|True|lsLocks.TBank.FMutex|MUTEX-RELEASE'),
      ('MUTEX-RELEASE', 'lsLocks.TBank.MutexSite|leave|mutex|self-field|True|lsLocks.TBank.FMutex|MUTEX-ACQUIRE'),
      ('LIST-LOCK', 'lsLocks.TBank.ListSite|enter|thread-list|self-field|True|lsLocks.TBank.FItems|LIST-UNLOCK'),
      ('LIST-UNLOCK', 'lsLocks.TBank.ListSite|leave|thread-list|self-field|True|lsLocks.TBank.FItems|LIST-LOCK'),
      ('DESC-ENTER', 'lsLocks.TBank.DescendantSite|enter|critical-section|self-field|True|lsLocks.TBank.FMine|DESC-LEAVE'),
      ('DESC-LEAVE', 'lsLocks.TBank.DescendantSite|leave|critical-section|self-field|True|lsLocks.TBank.FMine|DESC-ENTER'),
      ('MONSELF-ENTER', 'lsLocks.TBank.MonitorSelf|enter|monitor|self|True|Self|MONSELF-EXIT'),
      ('MONSELF-EXIT', 'lsLocks.TBank.MonitorSelf|leave|monitor|self|True|Self|MONSELF-ENTER'),
      ('MONTIME-ENTER', 'lsLocks.TBank.MonitorTimeout|try-enter|monitor|self-field|True|lsLocks.TBank.FGuard|MONTIME-EXIT'),
      ('MONTIME-EXIT', 'lsLocks.TBank.MonitorTimeout|leave|monitor|self-field|True|lsLocks.TBank.FGuard|MONTIME-ENTER'),
      ('MONIDX-ENTER', 'lsLocks.TBank.MonitorIndexed|enter|monitor|expression|False|FGuards[0]|MONIDX-EXIT'),
      ('MONIDX-EXIT', 'lsLocks.TBank.MonitorIndexed|leave|monitor|expression|False|FGuards[0]|MONIDX-ENTER'),
      ('MONOTHER-ENTER', 'lsLocks.TBank.MonitorOther|enter|monitor|other-field|False|lsLocks.TBank.FGuard|MONOTHER-EXIT'),
      ('MONOTHER-EXIT', 'lsLocks.TBank.MonitorOther|leave|monitor|other-field|False|lsLocks.TBank.FGuard|MONOTHER-ENTER'),
      ('SPIN-ENTER', 'lsLocks.TBank.SpinSite|enter|spin-lock|self-field|True|lsLocks.TBank.FSpin|SPIN-EXIT'),
      ('SPIN-EXIT', 'lsLocks.TBank.SpinSite|leave|spin-lock|self-field|True|lsLocks.TBank.FSpin|SPIN-ENTER')
  );

{ The ids of the twin in the runner's order. }
function Ids: TArray<string>;
begin
  Result:= [ID_BUILD, ID_INDEX, ID_DRV];
  for var I: Integer:= 0 to CASE_COUNT - 1 do
    Result:= Result + ['site ' + CASES[I, 0]];
  Result:= Result + [ID_BEYOND, ID_NOLOCKS, ID_KEY_A, ID_KEY_B, ID_KEY_O, ID_RW_SHARED, ID_RW_KEY, ID_MON_KEY, ID_MON_SELF, ID_MON_OTHER,
    ID_REG_N, ID_REG_OUT, ID_REG_IN, ID_REG_UNB, ID_HELD_AB, ID_HELD_NONE, ID_HELD_UNB, ID_FILE, ID_ROUT_AB, ID_ROUT_NO, ID_AGAIN, ID_CONTROL];
end;

{ Marker -> line of the fixture (the later of two equal markers wins, as the runner's hashtable). }
function Markers(const pPath: string): TDictionary<string, Integer>;
begin
  Result:= TDictionary<string, Integer>.Create;
  var N: Integer:= 0;
  for var L: string in TFile.ReadAllLines(pPath) do
  begin
    Inc(N);
    var M: TMatch:= TRegEx.Match(L, '//\s*((SITE|HELD|END)-[A-Z0-9-]+)\s*$', [roIgnoreCase]);
    if M.Success then
      Result.AddOrSetValue(M.Groups[1].Value, N);
  end;
end;

{ The line of a marker, 0 when the fixture has none (the runner's $null in an -eq). }
function MkAt(pMarkers: TDictionary<string, Integer>; const pName: string): Integer;
begin
  if not pMarkers.TryGetValue(pName, Result) then
    Result:= 0;
end;

{ A JSON member as the runner's [string] cast shows it: True / False for booleans, '' when missing. }
function Txt(pObj: TJSONObject; const pName: string): string;
begin
  var V: TJSONValue:= pObj.GetValue(pName);
  if V = nil then
    Result:= ''
  else if V is TJSONTrue then
    Result:= 'True'
  else if V is TJSONFalse then
    Result:= 'False'
  else if V is TJSONNull then
    Result:= ''
  else
    Result:= V.Value;
end;

{ An integer member, pDefault when missing or not a number. }
function Num(pObj: TJSONObject; const pName: string; pDefault: Integer): Integer;
begin
  var V: TJSONValue:= pObj.GetValue(pName);
  Result:= (if V is TJSONNumber then TJSONNumber(V).AsInt else pDefault);
end;

{ The sites of the document, one record per site (the runner's Get-Sites). }
function Flatten(pDoc: TJSONObject): TArray<TSite>;
begin
  Result:= [];
  var Routines: TJSONArray:= pDoc.GetValue('routines') as TJSONArray;
  if Routines = nil then
    Exit;
  for var R: TJSONValue in Routines do
  begin
    var Sites: TJSONArray:= (R as TJSONObject).GetValue('sites') as TJSONArray;
    if Sites = nil then
      Continue;
    for var S: TJSONValue in Sites do
    begin
      var O: TJSONObject:= S as TJSONObject;
      var Site: TSite;
      Site.Routine:= Txt(R as TJSONObject, 'routine');
      Site.Line:= Num(O, 'line', 0);
      Site.Op:= Txt(O, 'op');
      Site.Kind:= Txt(O, 'kind');
      Site.Identity:= Txt(O, 'identity');
      Site.Exact:= Txt(O, 'exact');
      Site.Lock:= (if Txt(O, 'lockSymbol') <> '' then Txt(O, 'lockSymbol') else Txt(O, 'lock'));
      var Mate: Integer:= Num(O, 'mate', -1);
      Site.MateLine:= (if (Mate >= 0) and (Mate < Sites.Count) then Num(Sites.Items[Mate] as TJSONObject, 'line', 0) else 0);
      Site.Key:= Txt(O, 'key');
      Site.Shared:= Txt(O, 'shared');
      Result:= Result + [Site];
    end;
  end;
end;

{ Index of the one site at pLine, -1 when there is none or more than one; pCount = the number of sites at the line. }
function SiteAt(const pSites: TArray<TSite>; pLine: Integer; out pCount: Integer): Integer;
begin
  Result:= -1;
  pCount:= 0;
  for var I: Integer:= 0 to High(pSites) do
    if pSites[I].Line = pLine then
    begin
      Inc(pCount);
      Result:= I;
    end;
  if pCount <> 1 then
    Result:= -1;
end;

{ '' when the site at the marker matches the expectation, else what differs (the runner's Compare-Site, case-sensitive). }
function CompareSite(const pSites: TArray<TSite>; pMarkers: TDictionary<string, Integer>; const pMarker, pExpected: string): string;
begin
  var E: TArray<string>:= pExpected.Split(['|']);
  var Line: Integer:= 0;
  pMarkers.TryGetValue('SITE-' + pMarker, Line);
  var Count: Integer;
  var Idx: Integer:= SiteAt(pSites, Line, Count);
  if Idx < 0 then
    Exit('sites at line ' + IntToStr(Line) + ': ' + IntToStr(Count));
  var Mate: Integer:= 0;
  if E[6] <> '-' then
    pMarkers.TryGetValue('SITE-' + E[6], Mate);
  var S: TSite:= pSites[Idx];
  var Got: string:= S.Routine + '|' + S.Op + '|' + S.Kind + '|' + S.Identity + '|' + S.Exact + '|' + S.Lock + '|' + IntToStr(S.MateLine);
  var Want: string:= E[0] + '|' + E[1] + '|' + E[2] + '|' + E[3] + '|' + E[4] + '|' + E[5] + '|' + IntToStr(Mate);
  Result:= (if Got = Want then '' else 'got ' + Got + ' want ' + Want);
end;

{ The key of the one site at the marker, '' when there is none. }
function KeyOf(const pSites: TArray<TSite>; pMarkers: TDictionary<string, Integer>; const pMarker: string): string;
begin
  var Line: Integer:= 0;
  pMarkers.TryGetValue('SITE-' + pMarker, Line);
  var Count: Integer;
  var Idx: Integer:= SiteAt(pSites, Line, Count);
  Result:= (if Idx >= 0 then pSites[Idx].Key else '');
end;

{ The one site at the marker; Found tells whether there was exactly one. }
function OneAt(const pSites: TArray<TSite>; pMarkers: TDictionary<string, Integer>; const pMarker: string; out pFound: Boolean): TSite;
begin
  var Line: Integer:= 0;
  pMarkers.TryGetValue('SITE-' + pMarker, Line);
  var Count: Integer;
  var Idx: Integer:= SiteAt(pSites, Line, Count);
  pFound:= (Idx >= 0) and (Idx <= High(pSites));
  if pFound then
    Result:= pSites[Idx]
  else
    Result:= Default(TSite);
end;

{ The routine object of the document by qualified name, nil when absent. }
function RoutineOf(pDoc: TJSONObject; const pName: string): TJSONObject;
begin
  Result:= nil;
  var Routines: TJSONArray:= pDoc.GetValue('routines') as TJSONArray;
  if Routines <> nil then
    for var R: TJSONValue in Routines do
      if SameText(Txt(R as TJSONObject, 'routine'), pName) then
        Exit(R as TJSONObject);
end;

{ The regions array of a routine, nil when absent. }
function RegionsOf(pDoc: TJSONObject; const pName: string): TJSONArray;
begin
  var R: TJSONObject:= RoutineOf(pDoc, pName);
  Result:= (if R = nil then nil else R.GetValue('regions') as TJSONArray);
end;

{ The sites array of the first routine of a --routine answer, nil when absent. }
function FirstSites(pDoc: TJSONObject; out pRoutines: Integer): TJSONArray;
begin
  var Routines: TJSONArray:= pDoc.GetValue('routines') as TJSONArray;
  pRoutines:= (if Routines = nil then 0 else Routines.Count);
  Result:= (if pRoutines > 0 then (Routines.Items[0] as TJSONObject).GetValue('sites') as TJSONArray else nil);
end;

{ The driver's stdout of one run, parsed; the caller frees pDoc. }
function Driver(const pExe, pDb: string; const pExtra: array of string; out pDoc: TJSONObject; out pRaw: string; out pCode: Integer): Boolean;
begin
  var Args: TArray<string>:= ['--db', pDb];
  for var A: string in pExtra do
    Args:= Args + [A];
  var R: TDLProcResult:= TDLProcess.Run(pExe, Args, TPath.GetDirectoryName(pExe));
  pRaw:= R.StdOut;
  pCode:= R.ExitCode;
  pDoc:= TJSONObject.ParseJSONValue(R.StdOut) as TJSONObject;
  Result:= pDoc <> nil;
end;

{ The held lock keys of a --held run, joined with ','. }
function Held(const pExe, pDb, pRoutine: string; pLine, pCol: Integer): string;
begin
  var Doc: TJSONObject;
  var Raw: string;
  var Code: Integer;
  Driver(pExe, pDb, ['--routine', pRoutine, '--held', IntToStr(pLine) + ':' + IntToStr(pCol)], Doc, Raw, Code);
  try
    Result:= '';
    var Arr: TJSONArray:= (if Doc = nil then nil else Doc.GetValue('held') as TJSONArray);
    if Arr <> nil then
      for var I: Integer:= 0 to Arr.Count - 1 do
        Result:= Result + (if I > 0 then ',' else '') + Arr.Items[I].Value;
  finally
    Doc.Free;
  end;
end;

{ Builds the driver into pOutDir; the runner's dcc64 line, held in the dcc gate. }
function BuildDriver(const pWork, pOutDir: string; out pDetail: string): Boolean;
begin
  var Paths: string:= '';
  for var D: string in SRC_DIRS do
    Paths:= Paths + TDLPaths.Repo('src\' + D) + ';';
  Paths:= Paths + TDLPaths.Repo('third_party\delphi-tree-sitter');
  var Dcu: string:= TPath.Combine(pWork, 'dcu');
  TDirectory.CreateDirectory(Dcu);
  TDirectory.CreateDirectory(pOutDir);
  var B: TDLProcResult:= TT4e7.GatedBat(pWork, 'build_lsdriver.bat', ['cd /D "' + pWork + '"',
    'dcc64 -B -Q -NU"' + Dcu + '" -E"' + pOutDir + '" -U"' + Paths + '" -I"' + Paths + '" -NS' + NAMESPACES + ' "' +
    TDLPaths.Repo('tests\fixtures\lock-sites\driver\LockSitesDriver.dpr') + '"']);
  Result:= TT4e7.BuildOk(B) and TFile.Exists(TPath.Combine(pOutDir, 'LockSitesDriver.exe'));
  pDetail:= TT4e7.Tail(B.StdOut, TAIL_LINES);
end;

procedure TDLPs2506ThrsLockSitesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('ps2506thrs');
  try
    var OutDir: string:= Fx.P('out');
    var Detail: string;
    var Built: Boolean:= BuildDriver(Fx.Work, OutDir, Detail);
    FRec.Add(ID_BUILD, Built, Detail);
    if not Built then
    begin
      TT4e7.NotReached(FRec, Ids, 1, 'FATAL: the driver did not build (the runner exits 1)');
      Exit;
    end;
    var DriverExe: string:= TPath.Combine(OutDir, 'LockSitesDriver.exe');
    TT4e7.CopyTreeSitterDlls(OutDir);
    var Sqlite: string:= TPath.Combine(TPath.GetDirectoryName(TDLPaths.EngineExe), 'sqlite3.dll');
    if TFile.Exists(Sqlite) then
      TFile.Copy(Sqlite, TPath.Combine(OutDir, 'sqlite3.dll'), True);

    // Index a private copy of the fixture (never a real project DB).
    var FxDir: string:= Fx.P('fx\ls-basic');
    TDirectory.CreateDirectory(FxDir);
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\lock-sites\ls-basic')) do
      TFile.Copy(F, TPath.Combine(FxDir, TPath.GetFileName(F)), True);
    var Db: string:= Fx.P('ls-basic.sqlite');
    var Ix: TC4Res:= Fx.Run(['index', FxDir, '--db', Db]);
    FRec.Add(ID_INDEX, Ix.Code = 0, 'exit=' + IntToStr(Ix.Code));
    var Mk: TDictionary<string, Integer>:= Markers(TPath.Combine(FxDir, 'lsLocks.pas'));
    var Doc, Again, OneDoc, NoneDoc: TJSONObject;
    Doc:= nil;
    Again:= nil;
    OneDoc:= nil;
    NoneDoc:= nil;
    try
      var RawAll, RawAgain, RawFile, RawOne, RawNone: string;
      var Code, Dummy: Integer;
      Driver(DriverExe, Db, [], Doc, RawAll, Code);
      FRec.Add(ID_DRV, Code = 0, 'exit=' + IntToStr(Code));
      var Sites: TArray<TSite>:= [];
      if Doc <> nil then
        Sites:= Flatten(Doc);

      for var I: Integer:= 0 to CASE_COUNT - 1 do
      begin
        var Diff: string:= CompareSite(Sites, Mk, CASES[I, 0], CASES[I, 1]);
        FRec.Add('site ' + CASES[I, 0], Diff = '', Diff);
      end;
      FRec.Add(ID_BEYOND, Length(Sites) = CASE_COUNT, 'sites=' + IntToStr(Length(Sites)) + ' cases=' + IntToStr(CASE_COUNT));
      var NoLockRoutines: Integer:= 0;
      var Routines: TJSONArray:= (if Doc = nil then nil else Doc.GetValue('routines') as TJSONArray);
      if Routines <> nil then
        for var R: TJSONValue in Routines do
          if TRegEx.IsMatch(Txt(R as TJSONObject, 'routine'), 'NoLocks|NotLocks', [roIgnoreCase]) then
            Inc(NoLockRoutines);
      FRec.Add(ID_NOLOCKS, (Routines <> nil) and (Routines.Count > 0) and (NoLockRoutines = 0));

      // Exact keys: the same field gives the same key in two routines; another object's field does not.
      var KeyA: string:= KeyOf(Sites, Mk, 'A1-ENTER');
      var KeyB: string:= KeyOf(Sites, Mk, 'A1-B-ENTER');
      var KeyBA: string:= KeyOf(Sites, Mk, 'B1-A-ACQUIRE');
      var KeyO: string:= KeyOf(Sites, Mk, 'OTHER-ENTER');
      FRec.Add(ID_KEY_A, (KeyA <> '') and (KeyA = KeyBA), KeyA + ' / ' + KeyBA);
      FRec.Add(ID_KEY_B, (KeyB <> '') and (KeyB <> KeyA), KeyB);
      FRec.Add(ID_KEY_O, (KeyO <> '') and (KeyO <> KeyA), KeyO);

      // Read-write lock: the reader side is shared, the writer side is not; one key for both.
      var F1, F2, F3, F4: Boolean;
      var RBegin: TSite:= OneAt(Sites, Mk, 'RW-BEGINREAD', F1);
      var REnd: TSite:= OneAt(Sites, Mk, 'RW-ENDREAD', F2);
      var WBegin: TSite:= OneAt(Sites, Mk, 'RW-BEGINWRITE', F3);
      var WEnd: TSite:= OneAt(Sites, Mk, 'RW-ENDWRITE', F4);
      var RwOk: Boolean:= F1 and F2 and F3 and F4;
      FRec.Add(ID_RW_SHARED, RwOk and (RBegin.Shared = 'True') and (REnd.Shared = 'True') and (WBegin.Shared = 'False') and (WEnd.Shared = 'False'));
      FRec.Add(ID_RW_KEY, RwOk and (RBegin.Key = WBegin.Key));

      // By-argument locks: the same field through TMonitor in two routines is one key; Self is the class.
      var KeyMon: string:= KeyOf(Sites, Mk, 'MON-ENTER');
      FRec.Add(ID_MON_KEY, (KeyMon <> '') and (KeyMon = KeyOf(Sites, Mk, 'MONTIME-ENTER')), KeyMon);
      FRec.Add(ID_MON_SELF, KeyOf(Sites, Mk, 'MONSELF-ENTER').StartsWith('self:', True), KeyOf(Sites, Mk, 'MONSELF-ENTER'));
      FRec.Add(ID_MON_OTHER, (KeyOf(Sites, Mk, 'MONOTHER-ENTER') <> '') and (KeyOf(Sites, Mk, 'MONOTHER-ENTER') <> KeyMon), KeyOf(Sites, Mk, 'MONOTHER-ENTER'));

      // Regions.
      var RegA: TJSONArray:= (if Doc = nil then nil else RegionsOf(Doc, U + '.AThenB'));
      var RegCount: Integer:= (if RegA = nil then 0 else RegA.Count);
      FRec.Add(ID_REG_N, RegCount = 2, 'regions=' + IntToStr(RegCount));
      if RegCount = 2 then
      begin
        var Outer: TJSONObject:= RegA.Items[0] as TJSONObject;
        var Inner: TJSONObject:= RegA.Items[1] as TJSONObject;
        FRec.Add(ID_REG_OUT, (Num(Outer, 'startLine', -9) = MkAt(Mk, 'SITE-A1-ENTER')) and (Num(Outer, 'endLine', -9) = MkAt(Mk, 'SITE-A1-LEAVE')) and
          (Txt(Outer, 'open') <> 'True') and (Txt(Outer, 'exact') = 'True'), Outer.ToJSON);
        FRec.Add(ID_REG_IN, (Num(Inner, 'startLine', -9) = MkAt(Mk, 'SITE-A1-B-ENTER')) and (Num(Inner, 'endLine', -9) = MkAt(Mk, 'SITE-A1-B-LEAVE')) and
          (Txt(Inner, 'open') <> 'True'), Inner.ToJSON);
      end;
      var RegU: TJSONArray:= (if Doc = nil then nil else RegionsOf(Doc, U + '.Unbalanced'));
      var UnbOk: Boolean:= (RegU <> nil) and (RegU.Count = 1);
      if UnbOk then
      begin
        var Reg: TJSONObject:= RegU.Items[0] as TJSONObject;
        UnbOk:= (Txt(Reg, 'open') = 'True') and (Num(Reg, 'leave', -9) = -1) and (Num(Reg, 'endLine', -9) = MkAt(Mk, 'END-UNBAL'));
      end;
      FRec.Add(ID_REG_UNB, UnbOk);

      // HeldAt.
      var H: string:= Held(DriverExe, Db, U + '.AThenB', MkAt(Mk, 'HELD-AB'), 7);
      FRec.Add(ID_HELD_AB, (KeyA <> '') and (H = KeyA + ',' + KeyB), H);
      H:= Held(DriverExe, Db, U + '.AThenB', MkAt(Mk, 'HELD-NONE'), 3);
      FRec.Add(ID_HELD_NONE, H = '', H);
      H:= Held(DriverExe, Db, U + '.Unbalanced', MkAt(Mk, 'HELD-UNBAL'), 3);
      FRec.Add(ID_HELD_UNB, (KeyA <> '') and (H = KeyA), H);

      // Selectors.
      Driver(DriverExe, Db, ['--file', 'lsLocks.pas'], OneDoc, RawFile, Dummy);
      FRec.Add(ID_FILE, RawFile = RawAll);
      FreeAndNil(OneDoc);
      Driver(DriverExe, Db, ['--routine', U + '.AThenB'], OneDoc, RawOne, Dummy);
      var RoutineN, SiteN: Integer;
      var OneSites: TJSONArray:= (if OneDoc = nil then nil else FirstSites(OneDoc, RoutineN));
      SiteN:= (if OneSites = nil then 0 else OneSites.Count);
      FRec.Add(ID_ROUT_AB, (RoutineN = 1) and (SiteN = 4), 'sites=' + IntToStr(SiteN));
      Driver(DriverExe, Db, ['--routine', U + '.NoLocks'], NoneDoc, RawNone, Dummy);
      var NoneSites: TJSONArray:= (if NoneDoc = nil then nil else FirstSites(NoneDoc, RoutineN));
      FRec.Add(ID_ROUT_NO, (RoutineN = 1) and (NoneSites <> nil) and (NoneSites.Count = 0));

      // Determinism and comparator control.
      Driver(DriverExe, Db, [], Again, RawAgain, Dummy);
      FRec.Add(ID_AGAIN, (RawAgain = RawAll) and (Length(Sites) > 0), 'sites=' + IntToStr(Length(Sites)));
      var Changed: string:= CASES[0, 1].Replace('|enter|', '|leave|');
      FRec.Add(ID_CONTROL, CompareSite(Sites, Mk, CASES[0, 0], Changed) <> '');
    finally
      Doc.Free;
      Again.Free;
      OneDoc.Free;
      NoneDoc.Free;
      Mk.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2506ThrsLockSitesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2506ThrsLockSitesTest.TPs2506ThrsLockSitesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2506ThrsLockSitesCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLPs2506ThrsLockSitesTest);

end.