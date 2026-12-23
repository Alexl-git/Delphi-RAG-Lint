unit DLT.V240isowrite24.Guard;

/// <summary>2.4 lane ISOWRITE24. An ISOLATED engine copy refuses (exit 2, nothing written) to write a
/// database that a MACHINE manifest names as a section DB -- %APPDATA%\drag-lint\drag-lint.json or the
/// IDE plugin's engine manifest, never the copy's own drag-lint.json -- on purge-locals, fb-snapshot,
/// refresh-findings and reconcile-project, even when the path came from an explicit --db; 2.4 ISOWRITE25 adds
/// uses-recover --apply (refused) and a --library-db (opened read-only, never written). A database
/// named only by the copy's own manifest stays writable.</summary>
/// <remarks>New test (no PowerShell runner). Category v240isowrite24. The machine manifest is a scratch
/// %APPDATA% (APPDATA is pointed at a scratch folder for each child), so the "foreign" DB is a scratch
/// file too: no real DB is ever named or written. Every refusal has a positive control (own-manifest DB:
/// not refused, and the write LANDED, MD5 before/after).</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>Isolated-engine write guard against machine-manifest databases.</summary>
  [TestFixture]
  [Category('v240isowrite24')]
  TDLV240IsoWrite24Test = class
  strict private
    FForeign: TDictionary<string, string>;
    FOwn: TDictionary<string, string>;
    FForeignWrote: TDictionary<string, Boolean>;
    FOwnWrote: TDictionary<string, Boolean>;
    procedure RefuseCase(const pVerb: string);
  public
    /// <summary>Builds the scratch engine, DBs and machine manifest, and runs every child once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the captured outputs.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>purge-locals --db on a machine-manifest DB is refused; the message names the section.</summary>
    [Test] procedure PurgeLocalsRefusesForeignDb;
    /// <summary>fb-snapshot --db on a machine-manifest DB is refused; the message names the section.</summary>
    [Test] procedure FbSnapshotRefusesForeignDb;
    /// <summary>refresh-findings --db on a machine-manifest DB is refused; the message names the section.</summary>
    [Test] procedure RefreshFindingsRefusesForeignDb;
    /// <summary>reconcile-project --db on a machine-manifest DB is refused; the message names the section.</summary>
    [Test] procedure ReconcileProjectRefusesForeignDb;
    /// <summary>index --project --db on a machine-manifest DB is refused; the message names the section.</summary>
    [Test] procedure IndexProjectRefusesForeignDb;
    /// <summary>index of a folder with --db on a machine-manifest DB is refused; the message names the section.</summary>
    [Test] procedure IndexDirRefusesForeignDb;
    /// <summary>uses-recover --apply --db on a machine-manifest DB is refused; the message names the section.</summary>
    [Test] procedure UsesRecoverRefusesForeignDb;
    /// <summary>index --library-db on a machine-manifest DB leaves it byte-identical (opened read-only), yet the library is still used.</summary>
    [Test] procedure LibraryDbOpenedReadOnlyStillUsed;
    /// <summary>A refused run leaves the machine-manifest DB byte-identical, every writing verb.</summary>
    [Test] procedure ForeignDbLeftUntouched;
    /// <summary>Positive control: a DB named only by the isolated engine's own manifest is not refused, any verb.</summary>
    [Test] procedure ControlOwnDbNotRefused;
    /// <summary>Positive control: on that own-manifest DB the write LANDED (MD5 changed), every writing verb.</summary>
    [Test] procedure ControlOwnDbWriteLanded;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  Winapi.Windows,
  DLT.T2c4.Common,
  DLT.T4e4.Common;

const
  NO_USER_DEFAULTS_ENV = 'DRAGLINT_NO_USER_DEFAULTS';
  MANIFEST_ENV = 'DRAGLINT_MANIFEST';
  LAYOUT_ENV = 'DRAGLINT_LAYOUT';
  FOREIGN_TEXT = 'names it as the database of section "Foreign';
  VERBS: array[0..7] of string = ('purge-locals', 'fb-snapshot', 'refresh-findings', 'reconcile-project', 'index', 'index-dir', 'uses-recover', 'libdb');
  { fb-snapshot (no Firebird here) writes nowhere by construction and keeps only the text checks. }
  WRITERS: array[0..6] of string = ('purge-locals', 'refresh-findings', 'reconcile-project', 'index', 'index-dir', 'uses-recover', 'libdb');

{ Runs pExe with DRAGLINT_* cleared and APPDATA = pRoaming. }
function RunWith(const pExe, pCwd, pRoaming: string; const pArgs: array of string): string;
const
  Cleared: array[0..2] of string = (NO_USER_DEFAULTS_ENV, MANIFEST_ENV, LAYOUT_ENV);
var
  Saved: array[0..3] of string;
begin
  for var I: Integer:= 0 to High(Cleared) do
  begin
    Saved[I]:= GetEnvironmentVariable(Cleared[I]);
    SetEnvironmentVariable(PChar(Cleared[I]), nil);
  end;
  Saved[3]:= GetEnvironmentVariable('APPDATA');
  SetEnvironmentVariable('APPDATA', PChar(pRoaming));
  try
    Result:= TT4.OutOf(pExe, pCwd, pArgs);
  finally
    for var I: Integer:= 0 to High(Cleared) do
      if Saved[I] <> '' then SetEnvironmentVariable(PChar(Cleared[I]), PChar(Saved[I]));
    SetEnvironmentVariable('APPDATA', PChar(Saved[3]));
  end;
end;

{ MD5 of the db file ('' when missing): any change means a verb wrote it. }
function DbDigest(const pDb: string): string;
begin
  Result:= if TFile.Exists(pDb) then THashMD5.GetHashStringFromFile(pDb) else ''; // dl:ok weak-hash@3f64 -- REVIEWED 2026-12-22 ISOWRITE24: change detector on a scratch file, not a security check
end;

{ The captured output for pKey; '' (so the assertion fails with the verb named) when that run never happened. }
function Got(pDict: TDictionary<string, string>; const pKey: string): string;
begin
  if not pDict.TryGetValue(pKey, Result) then Result:= '';
end;

{ The captured flag for pKey; pMissing when that run never happened (so the assertion fails). }
function Flag(pDict: TDictionary<string, Boolean>; const pKey: string; pMissing: Boolean): Boolean;
begin
  if not pDict.TryGetValue(pKey, Result) then Result:= pMissing;
end;

{ The arguments of verb pVerb against the project at pProj and database pDb. 2.4 ISOWRITE25: 'libdb' = an index run into
  the scratch DB pScratch that names pDb as its --library-db; 'uses-recover' applies into pDb with the headers of pHpp. }
function VerbArgs(const pVerb, pProj, pDb, pDir, pScratch, pHpp: string): TArray<string>;
begin
  if pVerb = 'libdb' then
  begin
    Result:= ['index', '--project', pProj, '--db', pScratch, '--library-db', pDb, '--rebuild'];
    Exit;
  end;
  if pVerb = 'uses-recover' then
  begin
    Result:= [pVerb, '--db', pDb, '--hpp-dir', pHpp, '--apply'];
    Exit;
  end;
  if pVerb = 'index' then
  begin
    Result:= ['index', '--project', pProj, '--db', pDb, '--rebuild'];
    Exit;
  end;
  if pVerb = 'index-dir' then
  begin
    Result:= ['index', pDir, '--db', pDb, '--rebuild'];
    Exit;
  end;
  if pVerb = 'fb-snapshot' then Result:= [pVerb, '--connection', 'Database=x;DriverID=FB']
  else if pVerb = 'refresh-findings' then Result:= [pVerb, '--project', pProj]
  else if pVerb = 'reconcile-project' then Result:= [pVerb, pProj]
  else Result:= [pVerb];
  Result:= Result + ['--db', pDb];
end;

{ One manifest section entry named pName whose db is pDb. }
function SectionJson(const pName, pDb: string): string;
begin
  Result:= '{ "name": "' + pName + '", "db": "' + pDb.Replace('\', '/') + '", "include": [] }';
end;

{ A manifest JSON with four sections (pName / pName + '2' / pName + 'Lib' / pName + 'Ur' on pDb / pDb2 / pLib / pUr);
  pIsolated adds "isolated": true. }
function OneSection(const pName, pDb, pDb2, pLib, pUr: string; pIsolated: Boolean): string;
begin
  Result:= '{ ' + (if pIsolated then '"isolated": true, ' else '') + '"settings": { "maxJobs": 1 }, ' +
    '"indexes": { "sections": [ ' + SectionJson(pName, pDb) + ', ' + SectionJson(pName + '2', pDb2) + ', ' +
    SectionJson(pName + 'Lib', pLib) + ', ' + SectionJson(pName + 'Ur', pUr) + ' ] } }';
end;

{ Copies pFrom to pTo with the journal-mode bytes of the SQLite header (18, 19) set to rollback (1): a writable open then
  converts the file to WAL, so any writer shows up as a changed MD5 even on a DB that was built and left in WAL. }
procedure CopyAsRollbackJournal(const pFrom, pTo: string);
begin
  TFile.Copy(pFrom, pTo, True);
  var Stream: TFileStream:= TFileStream.Create(pTo, fmOpenReadWrite);
  try
    Stream.Position:= 18;
    var One: Byte:= 1;
    Stream.WriteBuffer(One, 1);
    Stream.WriteBuffer(One, 1);
  finally
    Stream.Free;
  end;
end;

procedure TDLV240IsoWrite24Test.SetupFixture;
var
  Fx: TC4Fx;
begin
  Fx:= TC4Fx.Create('v240isowrite24');
  try
    Fx.Put('w\src\uIso.pas', 'unit uIso;'#10'interface'#10'function Twice(pN: Integer): Integer;'#10 +
      'implementation'#10'function Twice(pN: Integer): Integer;'#10'begin'#10'  Result:= pN * 2;'#10'end;'#10'end.'#10);
    Fx.Put('w\P.dpr', 'program P;'#10'uses uIso in ''src\uIso.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('w\P.dproj', TT4.Dproj('P.dpr', '', '<DCCReference Include="src\uIso.pas"/>'));
    var Proj: string:= Fx.P('w\P.dproj');
    var Cwd: string:= Fx.P('w');
    var ForeignDb: string:= Fx.P('w\foreign.sqlite');
    var OwnDb: string:= Fx.P('w\own.sqlite');
    var ForeignDb2: string:= Fx.P('w\foreign2.sqlite');
    var OwnDb2: string:= Fx.P('w\own2.sqlite');
    var ForeignLib: string:= Fx.P('w\foreignlib.sqlite');
    var OwnLib: string:= Fx.P('w\ownlib.sqlite');
    var ForeignUr: string:= Fx.P('w\foreignur.sqlite');
    var OwnUr: string:= Fx.P('w\ownur.sqlite');
    var HppDir: string:= Fx.P('w\hpp');
    var SrcDir: string:= Fx.P('w\src');

    { the isolated engine: its own manifest names OwnDb; the machine manifest (scratch %APPDATA%) names ForeignDb }
    var Iso: string:= TT4.PrivateEngine(Fx, 'iso');
    Fx.Put('iso\drag-lint.json', OneSection('Own', OwnDb, OwnDb2, OwnLib, OwnUr, True));
    Fx.Put('w\hpp\Uiso.hpp', '// header for the uses-recover run'#10);
    var Roaming: string:= Fx.P('roaming');

    { the DBs are built BEFORE the machine manifest exists (index is guarded now), then one copy each so the runs start equal }
    RunWith(Iso, Cwd, Roaming, ['index', '--project', Proj, '--db', ForeignDb]); // dl:ok function-result-ignored@f9c7 -- REVIEWED 2026-12-22 ISOWRITE24: setup run; the DB file it leaves is what the fixture needs
    RunWith(Iso, Cwd, Roaming, ['index', SrcDir, '--db', ForeignDb2]); // dl:ok function-result-ignored@e789 -- REVIEWED 2026-12-22 ISOWRITEIDX24: setup run; the DB file it leaves is what the fixture needs
    TFile.Copy(ForeignDb, OwnDb, True);
    TFile.Copy(ForeignDb2, OwnDb2, True);
    CopyAsRollbackJournal(ForeignDb2, ForeignLib);
    CopyAsRollbackJournal(ForeignDb2, OwnLib);
    CopyAsRollbackJournal(ForeignDb2, ForeignUr);
    CopyAsRollbackJournal(ForeignDb2, OwnUr);
    Fx.Put('roaming\drag-lint\drag-lint.json', OneSection('Foreign', ForeignDb, ForeignDb2, ForeignLib, ForeignUr, False));

    FForeign:= TDictionary<string, string>.Create;
    FOwn:= TDictionary<string, string>.Create;
    FForeignWrote:= TDictionary<string, Boolean>.Create;
    FOwnWrote:= TDictionary<string, Boolean>.Create;
    for var V: string in VERBS do
    begin
      var FDb: string:= ForeignDb;
      var ODb: string:= OwnDb;
      if V = 'index-dir' then
      begin
        FDb:= ForeignDb2;
        ODb:= OwnDb2;
      end
      else if V = 'libdb' then
      begin
        FDb:= ForeignLib;
        ODb:= OwnLib;
      end
      else if V = 'uses-recover' then
      begin
        FDb:= ForeignUr;
        ODb:= OwnUr;
      end;
      var Before: string:= DbDigest(FDb);
      FForeign.Add(V, RunWith(Iso, Cwd, Roaming, VerbArgs(V, Proj, FDb, SrcDir, Fx.P('w\scr_f.sqlite'), HppDir)));
      FForeignWrote.Add(V, (Before = '') or (DbDigest(FDb) <> Before));
      Before:= DbDigest(ODb);
      FOwn.Add(V, RunWith(Iso, Cwd, Roaming, VerbArgs(V, Proj, ODb, SrcDir, Fx.P('w\scr_o.sqlite'), HppDir)));
      FOwnWrote.Add(V, (Before <> '') and (DbDigest(ODb) <> Before));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLV240IsoWrite24Test.TearDownFixture;
begin
  FForeign.Free;
  FOwn.Free;
  FForeignWrote.Free;
  FOwnWrote.Free;
end;

procedure TDLV240IsoWrite24Test.RefuseCase(const pVerb: string);
begin
  var Output: string:= Got(FForeign, pVerb);
  Assert.IsTrue(Output.Contains('refusing to write') and Output.Contains(FOREIGN_TEXT) and Output.Contains('isolated copy'),
    pVerb + ': ' + Output);
end;

procedure TDLV240IsoWrite24Test.PurgeLocalsRefusesForeignDb;
begin
  RefuseCase('purge-locals');
end;

procedure TDLV240IsoWrite24Test.FbSnapshotRefusesForeignDb;
begin
  RefuseCase('fb-snapshot');
end;

procedure TDLV240IsoWrite24Test.RefreshFindingsRefusesForeignDb;
begin
  RefuseCase('refresh-findings');
end;

procedure TDLV240IsoWrite24Test.ReconcileProjectRefusesForeignDb;
begin
  RefuseCase('reconcile-project');
end;

procedure TDLV240IsoWrite24Test.IndexProjectRefusesForeignDb;
begin
  RefuseCase('index');
end;

procedure TDLV240IsoWrite24Test.IndexDirRefusesForeignDb;
begin
  RefuseCase('index-dir');
end;

procedure TDLV240IsoWrite24Test.UsesRecoverRefusesForeignDb;
begin
  RefuseCase('uses-recover');
end;

procedure TDLV240IsoWrite24Test.LibraryDbOpenedReadOnlyStillUsed;
begin
  var Output: string:= Got(FForeign, 'libdb');
  Assert.IsTrue(Output.Contains('+ library-db '), 'the foreign library was not used: ' + Output);
  Assert.IsFalse(Flag(FForeignWrote, 'libdb', True), 'the foreign library was written: ' + Output);
end;

procedure TDLV240IsoWrite24Test.ForeignDbLeftUntouched;
begin
  for var V: string in VERBS do
    Assert.IsFalse(Flag(FForeignWrote, V, True), V + ': the isolated run changed the machine-manifest db: ' + Got(FForeign, V));
end;

procedure TDLV240IsoWrite24Test.ControlOwnDbNotRefused;
begin
  for var V: string in VERBS do
    Assert.IsFalse(Got(FOwn, V).Contains('isolated copy'), V + ' refused the own-manifest db: ' + Got(FOwn, V));
end;

procedure TDLV240IsoWrite24Test.ControlOwnDbWriteLanded;
begin
  for var V: string in WRITERS do
    Assert.IsTrue(Flag(FOwnWrote, V, False), V + ': the run did not change the own-manifest db: ' + Got(FOwn, V));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240IsoWrite24Test);

end.
