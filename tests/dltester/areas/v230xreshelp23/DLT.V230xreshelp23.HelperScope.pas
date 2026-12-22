unit DLT.V230xreshelp23.HelperScope;

/// <summary>2.3 row XRESHELP23: which library-oracle helper is IN SCOPE at a site. A helper's unit named by a
/// namespace-less uses entry is the unit the compiler finds for it (`Types` = System.Types under namespace System),
/// never any unit whose name merely ends with it (dxRichEdit.Utils.Types); a helper declared in a unit's
/// IMPLEMENTATION section is visible inside that unit only -- a library one never (a site is a project row), a
/// project COPY's one only at a site in the copy itself.</summary>
/// <remarks>Two fixtures. tests\fixtures\v230xreshelp23-lib is indexed with the platform library DB (read only):
/// K1 `V.Kind` binds Spring.TValueHelper.Kind (only Spring's helper is in scope), U1 `U.ToBytes` on a UInt32 stays
/// unbound (System.Classes.TUInt32Helper is an implementation-section helper). tests\fixtures\v230xreshelp23-copy
/// builds a private library (lib, lib2) and marks lib\XrhHelp.pas a project copy by hand (project_copies row, as
/// t4ds7 TYU1B): P1 `B.Ping` in XrhUse binds the library class's own Ping, N1 `B.Extra` stays unbound. Controls
/// (green before and after): KC1 `S.ToUpper` (a built-in type's library helper, TStringHelper), KC2 `E.Convert`
/// (TEncoding.Convert), KN1 `E.WebName` (implementation helper of a library unit), PC1 / PC2 the copy's own sites
/// binding the copy's helper. Category v230xreshelp23.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Helper scope in the library oracle: namespace-less uses entries, implementation-section helpers of a
  /// library unit and of a project copy (2.3 row XRESHELP23).</summary>
  [TestFixture]
  [Category('v230xreshelp23')]
  TDLV230xreshelp23Test = class
  strict private
    FWork: string;
    FLibDb: string;
    FCopyDb: string;
    FSetupError: string;
    function Site(const pDb, pUnit: string; pLine: Integer; const pName, pKind: string): string;
    procedure SetupLibFixture;
    procedure SetupCopyFixture;
  public
    /// <summary>Indexes both fixtures into scratch DBs (the platform library DB read only).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>K1 `V.Kind` (uses System.Rtti, Types, Spring): Spring.TValueHelper.Kind -- `Types` is System.Types,
    /// so dxRichEdit.Utils.Types.TValueHelper is not a second helper in scope.</summary>
    [Test] procedure K1NamespaceLessUseNamesOneHelper;
    /// <summary>U1 `U.ToBytes` on a UInt32: unbound -- System.Classes.TUInt32Helper is declared in that unit's
    /// implementation section.</summary>
    [Test] procedure U1LibraryImplementationHelperNotInScope;
    /// <summary>KC1 CONTROL `S.ToUpper` on a string: the built-in type's library helper
    /// System.SysUtils.TStringHelper.ToUpper.</summary>
    [Test] procedure KC1BuiltinTypeHelperStillBinds;
    /// <summary>KC2 CONTROL `E.Convert(..)`: System.SysUtils.TEncoding.Convert.</summary>
    [Test] procedure KC2TypeMemberStays;
    /// <summary>KN1 NEGATIVE `E.WebName`: unbound (dxXMLReader.TEncodingHelper is an implementation helper).</summary>
    [Test] procedure KN1ImplementationHelperMemberUnbound;
    /// <summary>P1 `B.Ping` in a project unit using the copy: XrhBox.TXrhBox.Ping -- the copy's implementation-section
    /// helper is not in scope there, so it hides nothing.</summary>
    [Test] procedure P1CopyImplementationHelperHidesNothing;
    /// <summary>N1 NEGATIVE `B.Extra` in that project unit: unbound (only the invisible helper declares it).</summary>
    [Test] procedure N1CopyImplementationHelperMemberUnbound;
    /// <summary>PC1 CONTROL `B.Ping` inside the copy: the copy's own helper XrhHelp.TXrhBoxHelper.Ping, certain.</summary>
    [Test] procedure PC1CopyOwnSiteBindsItsHelper;
    /// <summary>PC2 CONTROL `B.Extra` inside the copy: XrhHelp.TXrhBoxHelper.Extra, certain.</summary>
    [Test] procedure PC2CopyOwnSiteBindsHelperOnlyMember;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T4ds7.Common;

const
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 XRESHELP23: the platform library DB lives at this fixed machine path (as v230xres23d); read only
  MSG_LEN = 900;
  UNIT_CASES = 'XrhCases.pas';
  UNIT_USE = 'XrhUse.pas';
  UNIT_HELP = 'XrhHelp.pas';
  LINE_KIND = 23;
  LINE_TOBYTES = 25;
  LINE_WEBNAME = 27;
  LINE_CONVERT = 28;
  LINE_TOUPPER = 29;
  LINE_USE_PING = 16;
  LINE_USE_EXTRA = 17;
  LINE_HELP_PING = 32;
  LINE_HELP_EXTRA = 33;
  KIND_CALL = 'call';
  KIND_MEMBER = 'member-access';
  NO_EDGE = '|-|-';
  UNBOUND = '-' + NO_EDGE;
  COPIES_DDL = 'CREATE TABLE IF NOT EXISTS project_copies (file_id INTEGER PRIMARY KEY REFERENCES files(id) ON DELETE CASCADE, ' +
    'library_db TEXT NOT NULL, library_fp TEXT NOT NULL, symbols TEXT NOT NULL, copied_at_unix INTEGER NOT NULL)';

{ external target|edge confidence|edge target qname -- or '<n refs>' when the site is not unique. }
function TDLV230xreshelp23Test.Site(const pDb, pUnit: string; pLine: Integer; const pName, pKind: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(pDb, FWork,
    'SELECT COALESCE(r.external_target,''-'') AS et, COALESCE(ce.confidence,''-'') AS c, ' +
    'COALESCE(t.qualified_name,''-'') AS tq FROM refs r JOIN files f ON f.id=r.file_id ' +
    'LEFT JOIN call_edges ce ON ce.ref_id=r.id LEFT JOIN symbols t ON t.id=ce.target_symbol_id ' +
    'WHERE f.path LIKE ''%\' + pUnit + ''' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''' + pKind + '''');
  if R.RowCount <> 1 then Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'et') + '|' + R.Cell(0, 'c') + '|' + R.Cell(0, 'tq');
end;

{ The platform library DB, or DLT_LIBRARY_DB when set (a stable copy while the platform one is being rebuilt). }
function LibraryDb: string;
begin
  Result:= GetEnvironmentVariable('DLT_LIBRARY_DB');
  if Result = '' then Result:= LIBRARY_DB;
end;

procedure TDLV230xreshelp23Test.SetupLibFixture;
begin
  FLibDb:= TPath.Combine(FWork, 'xrh-lib.sqlite');
  var Ix: TDLRunResult:= TDLEngine.Run(['index', '--project', TDLPaths.Repo('tests\fixtures\v230xreshelp23-lib\XrhLib.dpr'),
    '--db', FLibDb, '--library-db', LibraryDb], FWork);
  if not TFile.Exists(FLibDb) then
    FSetupError:= FSetupError + 'library-fixture index made no db: ' + Copy(Ix.StdOut + Ix.StdErr, 1, MSG_LEN);
end;

procedure TDLV230xreshelp23Test.SetupCopyFixture;
begin
  var Fx: string:= TDLPaths.Repo('tests\fixtures\v230xreshelp23-copy');
  var PrivLib: string:= TPath.Combine(FWork, 'xrh-privlib.sqlite');
  FCopyDb:= TPath.Combine(FWork, 'xrh-copy.sqlite');
  { the project index holds lib\XrhHelp.pas (search path) as a plain unit; the test marks it a copy itself.
    Its own folder: the setting must not reach the platform-library fixture. }
  var Cwd: string:= TPath.Combine(FWork, 'copy');
  TDirectory.CreateDirectory(Cwd);
  TFile.WriteAllText(TPath.Combine(Cwd, '.drag-lint.json'), '{ "settings": { "conditionalCopies": "off" } }', TEncoding.ASCII);
  var R1: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(Fx, 'lib'), '--db', PrivLib], Cwd);
  var R2: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(Fx, 'lib2'), '--db', PrivLib], Cwd);
  var Rp: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(Fx, 'XrhCopy.dproj'), '--db', FCopyDb,
    '--library-db', PrivLib], Cwd);
  if (R1.ExitCode <> 0) or (R2.ExitCode <> 0) or not TFile.Exists(FCopyDb) then
  begin
    FSetupError:= FSetupError + 'copy-fixture index failed: ' + Copy(R1.StdErr + R2.StdErr + Rp.StdOut + Rp.StdErr, 1, MSG_LEN);
    Exit;
  end;
  var Rc: Integer:= TT47.SqliteExec(TPath.Combine(ExtractFilePath(TDLEngine.EngineHome), 'sqlite3.dll'), FCopyDb, COPIES_DDL +
    '; DELETE FROM project_copies; INSERT INTO project_copies (file_id, library_db, library_fp, symbols, copied_at_unix) ' +
    'SELECT id, ''' + PrivLib.Replace('''', '''''') + ''', '''', ''xrh'', 0 FROM files WHERE lower(path) LIKE ''%\' +
    LowerCase(UNIT_HELP) + '''');
  var Rx: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(Fx, 'XrhCopy.dproj'), '--db', FCopyDb,
    '--library-db', PrivLib, '--resolve-only'], Cwd);
  if (Rc <> 0) or (Rx.ExitCode <> 0) then
    FSetupError:= FSetupError + Format('copy row rc=%d, resolve exit=%d: ', [Rc, Rx.ExitCode]) + Copy(Rx.StdOut + Rx.StdErr, 1, MSG_LEN);
end;

procedure TDLV230xreshelp23Test.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230xreshelp23');
  FSetupError:= '';
  SetupLibFixture;
  SetupCopyFixture;
end;

procedure TDLV230xreshelp23Test.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV230xreshelp23Test.K1NamespaceLessUseNamesOneHelper;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('Spring.TValueHelper.Kind' + NO_EDGE, Site(FLibDb, UNIT_CASES, LINE_KIND, 'Kind', KIND_MEMBER), 'V.Kind');
end;

procedure TDLV230xreshelp23Test.U1LibraryImplementationHelperNotInScope;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(FLibDb, UNIT_CASES, LINE_TOBYTES, 'ToBytes', KIND_CALL), 'U.ToBytes');
end;

procedure TDLV230xreshelp23Test.KC1BuiltinTypeHelperStillBinds;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('System.SysUtils.TStringHelper.ToUpper' + NO_EDGE, Site(FLibDb, UNIT_CASES, LINE_TOUPPER, 'ToUpper', KIND_CALL),
    'S.ToUpper');
end;

procedure TDLV230xreshelp23Test.KC2TypeMemberStays;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('System.SysUtils.TEncoding.Convert' + NO_EDGE, Site(FLibDb, UNIT_CASES, LINE_CONVERT, 'Convert', KIND_CALL),
    'E.Convert');
end;

procedure TDLV230xreshelp23Test.KN1ImplementationHelperMemberUnbound;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(FLibDb, UNIT_CASES, LINE_WEBNAME, 'WebName', KIND_CALL), 'E.WebName');
end;

procedure TDLV230xreshelp23Test.P1CopyImplementationHelperHidesNothing;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('XrhBox.TXrhBox.Ping' + NO_EDGE, Site(FCopyDb, UNIT_USE, LINE_USE_PING, 'Ping', KIND_CALL), 'B.Ping in XrhUse');
end;

procedure TDLV230xreshelp23Test.N1CopyImplementationHelperMemberUnbound;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(UNBOUND, Site(FCopyDb, UNIT_USE, LINE_USE_EXTRA, 'Extra', KIND_CALL), 'B.Extra in XrhUse');
end;

procedure TDLV230xreshelp23Test.PC1CopyOwnSiteBindsItsHelper;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('-|certain|XrhHelp.TXrhBoxHelper.Ping', Site(FCopyDb, UNIT_HELP, LINE_HELP_PING, 'Ping', KIND_CALL),
    'B.Ping in XrhHelp');
end;

procedure TDLV230xreshelp23Test.PC2CopyOwnSiteBindsHelperOnlyMember;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('-|certain|XrhHelp.TXrhBoxHelper.Extra', Site(FCopyDb, UNIT_HELP, LINE_HELP_EXTRA, 'Extra', KIND_CALL),
    'B.Extra in XrhHelp');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230xreshelp23Test);
end.
