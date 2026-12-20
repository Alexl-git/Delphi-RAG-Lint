unit DLT.T4fS10.CondSelect;

/// <summary>Twin of run_cond_select.ps1: the 1.67 COND-SEL project-copy decision of `index --project` / `index --all` (SPEC-COND-INDEX 2.1-2.6). A library unit is copied into the PROJECT index only when the project's active defines select DIFFERENT code in it than the library index used; environment conditionals never cause a copy; a library unit that only USES a copied unit is not copied; the copy is indexed with the project defines, evicted when the define goes and back when it returns, `conditionalCopies` off / auto / on and the libraryResolve rule (OD-4), lint-all / document / find-deadcode treat a copy as library code, library-stale NOTEs, `index --all` sections, and the real platform libraries stay untouched.</summary>
/// <remarks>32 checks as the runner (1:1), run once in SetupFixture; P3 is the runner's SKIP arm (no pre-1.67 engine in DRAGLINT_COND_OLD_EXE): Assert.Pass. The fixture tests\fixtures\cond_index is copied into a scratch folder, lib\ is made a library root through a DRAGLINT_TEST_BDS_REGISTRY registry fixture (set for the spawned engines and restored), and a private library index is built over lib\. The spawned engine has no drag-lint.json, so the runner's manifest refusal cannot fire. Category t4fS10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cond_select.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10CondSelectTest = class
  strict private
    FRec: TC4Rec;
    FSkipP3: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CondSelectCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

const
  IncludeEditWaitMs = 2000;
  ShiftHigh = 32;
  MinFileBuildRows = 3;
  OwnCount = 6;
  P3Id = 'P3 a library indexed before 1.67: copies=n/a (no conditional header), no copy';
  RegEnv = 'DRAGLINT_TEST_BDS_REGISTRY';
  OldEnv = 'DRAGLINT_COND_OLD_EXE';
  RealLibDir = 'C:\Projects\.drag-lint';  // dl:ok hardcoded-absolute-path@3b40 -- REVIEWED 2026-12-09 DTEST4F: the real platform libraries are only stat-ed (size + mtime) to prove they stay untouched; never opened for content

type
  TRun = record
    Code: Integer;
    Out: string;
  end;

  TScript = class
  strict private
    FWork: string;
    FWorkDir: string;
    FLibDb: string;
    FManifest: string;
  public
    constructor Create(const pWorkDir: string);
    function Run(const pArgs: array of string; const pExe: string = ''): TRun;
    function Copies(const pDb: string): TArray<TArray<string>>;
    function HasFile(const pDb, pLeaf: string): Boolean;
    class function Leafs(const pRows: TArray<TArray<string>>): string;
    function IndexProject(const pProj, pDb: string; const pExtra: array of string): TRun;
    procedure SetCopies(const pValue: string);
    procedure SetCopiesWithLibrary(const pValue: string);
    property Work: string read FWork;
    property WorkDir: string read FWorkDir;
    property LibDb: string read FLibDb write FLibDb;
    property Manifest: string read FManifest;
  end;

constructor TScript.Create(const pWorkDir: string);
begin
  inherited Create;
  FWorkDir:= pWorkDir;
  FWork:= TPath.Combine(pWorkDir, 'fx');
  FManifest:= TPath.Combine(FWork, '.drag-lint.json');
end;

function TScript.Run(const pArgs: array of string; const pExe: string): TRun;
begin
  var R: TDLProcResult:= (if pExe = '' then TT4S10.Eng(pArgs, FWork) else TDLProcess.Run(pExe, pArgs, FWork));
  Result.Code:= R.ExitCode;
  Result.Out:= R.Both.Replace(#13#10, #10).TrimRight([#10]);
end;

function TScript.Copies(const pDb: string): TArray<TArray<string>>;
begin
  Result:= TT4S10.SqlRows(pDb, 'SELECT f.path AS path, c.symbols AS sym, c.library_db AS lib FROM project_copies c JOIN files f ON f.id = c.file_id ORDER BY f.path', FWork);
end;

function TScript.HasFile(const pDb, pLeaf: string): Boolean;
begin
  Result:= False;
  for var R: TArray<string> in TT4S10.SqlRows(pDb, 'SELECT path FROM files', FWork) do
    if R[0].ToLower.EndsWith('\' + pLeaf.ToLower) then Result:= True;
end;

class function TScript.Leafs(const pRows: TArray<TArray<string>>): string;
begin
  Result:= '';
  for var R: TArray<string> in pRows do Result:= Result + (if Result = '' then '' else ',') + ExtractFileName(R[0]) + '=' + R[1];
end;

function TScript.IndexProject(const pProj, pDb: string; const pExtra: array of string): TRun;
begin
  var A: TArray<string>:= ['index', '--project', TPath.Combine(FWork, pProj), '--db', TT4fDb.Guard(pDb), '--library-db', FLibDb];
  for var E: string in pExtra do A:= A + [E];
  Result:= Run(A);
end;

procedure TScript.SetCopies(const pValue: string);
begin
  TFile.WriteAllText(FManifest, '{ "settings": { "conditionalCopies": "' + pValue + '" } }', TEncoding.ASCII);
end;

procedure TScript.SetCopiesWithLibrary(const pValue: string);
begin
  TFile.WriteAllText(FManifest, '{ "settings": { "conditionalCopies": "' + pValue + '" }, "indexes": { "sections": [ ' +
    '{ "name": "Library", "db": "' + FLibDb.Replace('\', '\\') + '", "source": "registry-libraries", "platforms": ["Win32"], "include": ["lib"] } ] } }', TEncoding.ASCII);
end;

{ The runner's size|mtime fingerprint of the real platform libraries (handle opened with no access: nothing is read). }
function RealLibs: string;
begin
  Result:= '';
  if TDirectory.Exists(RealLibDir) then
    for var F: string in TDirectory.GetFiles(RealLibDir, 'library-*.sqlite') do
    begin
      var H: THandle:= CreateFile(PChar(F), 0, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, 0, 0);
      if H <> INVALID_HANDLE_VALUE then
      begin
        var Info: TByHandleFileInformation;
        if GetFileInformationByHandle(H, Info) then
          Result:= Result + (if Result = '' then '' else ';') + F + '|' + IntToStr((Int64(Info.nFileSizeHigh) shl ShiftHigh) or Info.nFileSizeLow) + '|' +
            IntToStr((Int64(Info.ftLastWriteTime.dwHighDateTime) shl ShiftHigh) or Info.ftLastWriteTime.dwLowDateTime);
        CloseHandle(H);
      end;
    end;
end;

function Ml(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roMultiLine, roIgnoreCase]);
end;

procedure TDLT4fS10CondSelectTest.SetupFixture;  // dl:ok cyclomatic-complexity@3c94 -- REVIEWED 2026-12-09 DTEST4F: one script transcribed check for check from run_cond_select.ps1; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  FRec:= TC4Rec.Create;
  var SavedReg: string:= GetEnvironmentVariable(RegEnv);
  var Fx0: TC4Fx:= TC4Fx.Create('t4fS10-condsel');
  try
    var S: TScript:= TScript.Create(Fx0.Work);
    try
      Fx0.CopyFixture('tests\fixtures\cond_index', 'fx');
      var Lib: string:= TPath.Combine(S.Work, 'lib');
      var RealBefore: string:= RealLibs;
      var LibPath: string:= '{"Search Path":"' + Lib.Replace('\', '\\') + '","Browsing Path":""}';
      var RegFix: string:= TPath.Combine(S.WorkDir, 'bds-registry.json');
      TFile.WriteAllText(RegFix, '{"37.0":{"RootDir":"C:\\NoStudio","Library":{"Win32":' + LibPath + ',"Win64":' + LibPath + '},"Environment Variables":{}}}', TEncoding.ASCII);
      SetEnvironmentVariable(PChar(RegEnv), PChar(RegFix));
      try
        S.SetCopies('auto');
        var OldExe: string:= GetEnvironmentVariable(OldEnv);
        FSkipP3:= (OldExe = '') or not TFile.Exists(OldExe);

        // I: the private library
        S.LibDb:= TPath.Combine(S.WorkDir, 'library.sqlite');
        var RL: TRun:= S.Run(['index', Lib, '--db', TT4fDb.Guard(S.LibDb)]);
        var Fb: TArray<TArray<string>>:= TT4S10.SqlRows(S.LibDb, 'SELECT COUNT(*) AS n FROM file_build', S.Work);
        FRec.Add('I1 private library index over lib\ built, with file_build rows', (RL.Code = 0) and (Length(Fb) = 1) and (StrToIntDef(Fb[0][0], 0) >= MinFileBuildRows), RL.Out);

        // S: ProjA
        var DbA: string:= TPath.Combine(S.WorkDir, 'projA.sqlite');
        var RA: TRun:= S.IndexProject('ProjA.dproj', DbA, []);
        var CA: TArray<TArray<string>>:= S.Copies(DbA);
        FRec.Add('S1 ProjA: exactly one copy, LibUnit, attributed to proj_x (PROJ_Q is undefined by the unit before its test)',
          (RA.Code = 0) and (Length(CA) = 1) and SameText(S.Leafs(CA), 'LibUnit.pas=proj_x'), 'copies=''' + S.Leafs(CA) + '''' + #10 + RA.Out);
        FRec.Add('S2 ProjA: the stage line and the Done line both say copies=1',
          Ml(RA.Out, '^cond-select: copies=1 ') and Ml(RA.Out, '^Done\. Files: \d+,.*parse-errors=\d+, copies=1\s*$'), RA.Out);
        FRec.Add('S3 ProjA: LibUser (only uses LibUnit) and LibPlain (no user conditional) are not copied',
          S.HasFile(DbA, 'LibUnit.pas') and not S.HasFile(DbA, 'LibUser.pas') and not S.HasFile(DbA, 'LibPlain.pas'));
        var Xo: TArray<TArray<string>>:= TT4S10.SqlRows(DbA, 'SELECT s.name AS name FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path LIKE ''%LibUnit.pas'' AND s.name IN (''XOnly'',''QOnly'')', S.Work);
        var Bd: TArray<TArray<string>>:= TT4S10.SqlRows(DbA, 'SELECT b.profile_digest AS pd FROM file_build b JOIN files f ON f.id = b.file_id WHERE f.path LIKE ''%LibUnit.pas''', S.Work);
        var NX: Integer:= 0;
        var NQ: Integer:= 0;
        for var R: TArray<string> in Xo do
        begin
          if SameText(R[0], 'XOnly') then Inc(NX);
          if SameText(R[0], 'QOnly') then Inc(NQ);
        end;
        FRec.Add('S4 the copy is indexed with the project defines (XOnly present, QOnly absent, a project profile digest)',
          (NX >= 1) and (NQ = 0) and (Length(Bd) = 1) and TRegEx.IsMatch(Bd[0][0], '^[0-9a-f]{8}$'));
        FRec.Add('S5 the copy row names the library it was compared with', (Length(CA) = 1) and (Length(CA[0]) > 2) and SameText(CA[0][2], S.LibDb), 'lib=''' + (if (Length(CA) > 0) and (Length(CA[0]) > 2) then CA[0][2] else '') + '''');

        var RA2: TRun:= S.IndexProject('ProjA.dproj', DbA, []);
        FRec.Add('S6 a second run with nothing changed reuses the selection (stamp) and keeps the copy',
          (RA2.Code = 0) and TT4S10.Rx(RA2.Out, 'cond-select: copies=1 \(unchanged since the last run') and (Length(S.Copies(DbA)) = 1), RA2.Out);

        // S: ProjB / ProjC
        var DbB: string:= TPath.Combine(S.WorkDir, 'projB.sqlite');
        var RB: TRun:= S.IndexProject('ProjB.dproj', DbB, []);
        FRec.Add('S7 ProjB (no project define): copies=0, LibUnit not in the project index',
          (RB.Code = 0) and (Length(S.Copies(DbB)) = 0) and not S.HasFile(DbB, 'LibUnit.pas') and TT4S10.Rx(RB.Out, 'copies=0'), RB.Out);
        var DbC: string:= TPath.Combine(S.WorkDir, 'projC.sqlite');
        var RC: TRun:= S.IndexProject('ProjC.dproj', DbC, []);
        var CC: TArray<TArray<string>>:= S.Copies(DbC);
        FRec.Add('S8 ProjC (PROJ_Y, tested only inside libcfg.inc): one copy, LibUnit, attributed to proj_y',
          (RC.Code = 0) and SameText(S.Leafs(CC), 'LibUnit.pas=proj_y'), 'copies=''' + S.Leafs(CC) + '''' + #10 + RC.Out);
        var DbB64: string:= TPath.Combine(S.WorkDir, 'projB64.sqlite');
        var RB64: TRun:= S.IndexProject('ProjB.dproj', DbB64, ['--platform', 'Win64']);
        FRec.Add('S9 ProjB on Win64 (environment symbols only): no copy', (RB64.Code = 0) and (Length(S.Copies(DbB64)) = 0) and not S.HasFile(DbB64, 'LibUnit.pas'), RB64.Out);

        // S: eviction and back
        var Pa: string:= TPath.Combine(S.Work, 'ProjA.dproj');
        var PaText: string:= TFile.ReadAllText(Pa);
        var FilesBeforeRows: TArray<TArray<string>>:= TT4S10.SqlRows(DbA, 'SELECT COUNT(*) AS n FROM files', S.Work);
        var FilesBefore: Integer:= if (Length(FilesBeforeRows) > 0) and (Length(FilesBeforeRows[0]) > 0) then StrToIntDef(FilesBeforeRows[0][0], -1) else -1;  // no row (sql failed): -1 fails the count check
        TFile.WriteAllText(Pa, PaText.Replace('PROJ_X;PROJ_Q;', 'PROJ_Q;'), TEncoding.ASCII);
        var RE: TRun:= S.IndexProject('ProjA.dproj', DbA, []);
        var FilesAfterRows: TArray<TArray<string>>:= TT4S10.SqlRows(DbA, 'SELECT COUNT(*) AS n FROM files', S.Work);
        var FilesAfter: Integer:= if (Length(FilesAfterRows) > 0) and (Length(FilesAfterRows[0]) > 0) then StrToIntDef(FilesAfterRows[0][0], -1) else -1;  // no row (sql failed): -1 fails the count check
        FRec.Add('S10 PROJ_X removed from ProjA: the copy is evicted (row gone, LibUnit gone, files= one less)',
          (RE.Code = 0) and (Length(S.Copies(DbA)) = 0) and not S.HasFile(DbA, 'LibUnit.pas') and (FilesAfter = FilesBefore - 1) and TT4S10.Rx(RE.Out, 'cond-select: evicted 1 copy'),
          'files ' + IntToStr(FilesBefore) + ' -> ' + IntToStr(FilesAfter) + #10 + RE.Out);
        TFile.WriteAllText(Pa, PaText, TEncoding.ASCII);
        var RE2: TRun:= S.IndexProject('ProjA.dproj', DbA, []);
        FRec.Add('S11 PROJ_X restored: the copy is back', SameText(S.Leafs(S.Copies(DbA)), 'LibUnit.pas=proj_x') and S.HasFile(DbA, 'LibUnit.pas'), RE2.Out);

        // P: the setting off
        S.SetCopies('off');
        var ROff: TRun:= S.IndexProject('ProjA.dproj', DbA, []);
        FRec.Add('P1 conditionalCopies=off: copies=off, the existing copy evicted, LibUnit gone',
          (ROff.Code = 0) and TT4S10.Rx(ROff.Out, 'cond-select: copies=off') and (Length(S.Copies(DbA)) = 0) and not S.HasFile(DbA, 'LibUnit.pas'), ROff.Out);
        var DbOff: string:= TPath.Combine(S.WorkDir, 'projA-off.sqlite');
        var ROff2: TRun:= S.IndexProject('ProjA.dproj', DbOff, []);
        FRec.Add('P2 conditionalCopies=off on a fresh index: no copy at all', (Length(S.Copies(DbOff)) = 0) and not S.HasFile(DbOff, 'LibUnit.pas'), ROff2.Out);
        S.SetCopies('auto');
        var ROn: TRun:= S.IndexProject('ProjA.dproj', DbA, []);
        FRec.Add('S23 the copy set changed (setting back to auto, the copy added): the resolve pass re-derives the WHOLE project index',
          (Length(S.Copies(DbA)) = 1) and TT4S10.Rx(ROn.Out, 'resolve: calls\s+starting WHOLE-DB pass'), ROn.Out);

        // S24
        var Own: TArray<string>:= [];
        for var K: Integer:= 1 to OwnCount do Own:= Own + ['Own' + IntToStr(K)];
        for var U: string in Own do
          TFile.WriteAllText(TPath.Combine(S.Work, U + '.pas'), 'unit ' + U + ';'#13#10#13#10'interface'#13#10#13#10'procedure P' + U + ';'#13#10#13#10'implementation'#13#10#13#10'procedure P' + U + ';'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10, TEncoding.ASCII);
        TFile.WriteAllText(TPath.Combine(S.Work, 'ProjS.dpr'), 'program ProjS;'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'uses'#13#10'  LibUnit,'#13#10'  ' + string.Join(','#13#10'  ', Own) +
          ';'#13#10#13#10'var'#13#10'  T: TLibThing;'#13#10'begin'#13#10'  T:= TLibThing.Create;'#13#10'  T.Free;'#13#10'  POwn1;'#13#10'end.'#13#10, TEncoding.ASCII);
        TFile.WriteAllText(TPath.Combine(S.Work, 'ProjS.dproj'), TFile.ReadAllText(Pa).Replace('ProjA', 'ProjS'), TEncoding.ASCII);
        var DbSo: string:= TPath.Combine(S.WorkDir, 'projS.sqlite');
        var ProjS: string:= TPath.Combine(S.Work, 'ProjS.dproj');
        S.SetCopiesWithLibrary('off');
        S.Run(['index', '--project', ProjS, '--db', TT4fDb.Guard(DbSo)]);
        var RSo: TRun:= S.Run(['index', '--project', ProjS, '--db', TT4fDb.Guard(DbSo)]);
        S.SetCopiesWithLibrary('on');
        var RSa: TRun:= S.Run(['index', '--project', ProjS, '--db', TT4fDb.Guard(DbSo)]);
        FRec.Add('S24 ProjS: the copy appears with no project file changed, and the resolve pass runs WHOLE-DB (not scoped to the one new file)',
          TT4S10.Rx(RSo.Out, 'copies=off') and SameText(S.Leafs(S.Copies(DbSo)), 'LibUnit.pas=proj_x') and TT4S10.Rx(RSa.Out, 'resolve: calls\s+starting WHOLE-DB pass'), RSa.Out);

        // A: OD-4
        var DbSn: string:= TPath.Combine(S.WorkDir, 'projS-auto-nolib.sqlite');
        S.SetCopiesWithLibrary('auto');
        var RSn: TRun:= S.Run(['index', '--project', ProjS, '--db', TT4fDb.Guard(DbSn)]);
        FRec.Add('A1 auto, no libraryResolve, no --library-db (manifest library only): copies=off naming libraryResolve, no copy, LibUnit not indexed',
          (RSn.Code = 0) and Ml(RSn.Out, '^cond-select: copies=off \(.*libraryResolve') and (Length(S.Copies(DbSn)) = 0) and not S.HasFile(DbSn, 'LibUnit.pas'), RSn.Out);
        var RSn2: TRun:= S.Run(['index', '--project', ProjS, '--db', TT4fDb.Guard(DbSo)]);
        FRec.Add('A2 auto on an index that held a copy (made by on), no libraryResolve: the copy is evicted',
          (RSn2.Code = 0) and (Length(S.Copies(DbSo)) = 0) and not S.HasFile(DbSo, 'LibUnit.pas') and TT4S10.Rx(RSn2.Out, 'cond-select: evicted 1 copy'), RSn2.Out);
        var RSl: TRun:= S.Run(['index', '--project', ProjS, '--db', TT4fDb.Guard(DbSn), '--library-db', S.LibDb]);
        FRec.Add('A3 auto with an explicit --library-db (the CLI form of libraryResolve): the copy is made',
          (RSl.Code = 0) and SameText(S.Leafs(S.Copies(DbSn)), 'LibUnit.pas=proj_x'), RSl.Out);
        S.SetCopies('auto');

        // S: lint-all and document
        var La: TRun:= S.Run(['lint-all', '--db', TT4fDb.Guard(DbA), '--library-db', S.LibDb, '--enable', 'magic-literal,multiple-statements-per-line,commented-out-code']);
        FRec.Add('S12 lint-all on ProjA reports no finding in the copy and says it skipped it as library code',
          not TT4S10.Rx(La.Out, '\\lib\\LibUnit\.pas:\d') and TT4S10.Rx(La.Out, 'conditional copy of a library unit'), La.Out);  // dl:ok hardcoded-absolute-path@2e0f -- REVIEWED 2026-12-09 DTEST4F: a regex (escaped backslashes of lib\LibUnit.pas), not a filesystem path
        var Dp: TRun:= S.Run(['document', '--project', Pa, '--db', TT4fDb.Guard(DbA)]);
        FRec.Add('S13 document --project (preview) would write no file under lib\', not TT4S10.Rx(Dp.Out, 'File: .*\\lib\\Lib'), Dp.Out);
        var Da: TRun:= S.Run(['document-all', '--db', TT4fDb.Guard(DbA)]);
        FRec.Add('S14 document-all (preview) skips the copy, says so, and would write no file under lib\',
          not TT4S10.Rx(Da.Out, 'File: .*\\lib\\Lib') and TT4S10.Rx(Da.Out, 'doc: skipped 1 conditional copy'), Da.Out);

        var DcLib: TRun:= S.Run(['find-deadcode', '--db', TT4fDb.Guard(S.LibDb)]);
        var DcA: TRun:= S.Run(['find-deadcode', '--db', TT4fDb.Guard(DbA)]);
        FRec.Add('S22 find-deadcode: LibUnit members are dead code in the library index (control), never in ProjA (the copy is library code)',
          TT4S10.Rx(DcLib.Out, 'TLibThing\.WinOnly') and not TT4S10.Rx(DcA.Out, 'TLibThing\.'), 'library:' + #10 + DcLib.Out + #10 + 'ProjA:' + #10 + DcA.Out);

        // S: library-stale
        var Lu: string:= TPath.Combine(Lib, 'LibUnit.pas');
        var LuText: string:= TFile.ReadAllText(Lu);
        TFile.WriteAllText(Lu, LuText + #13#10'{ edited after the library index }'#13#10, TEncoding.ASCII);
        TFile.SetLastWriteTime(Lu, IncMinute(Now, 1));
        var DbS: string:= TPath.Combine(S.WorkDir, 'projA-stale.sqlite');
        var RS: TRun:= S.IndexProject('ProjA.dproj', DbS, []);
        FRec.Add('S15 LibUnit edited after the library index: library-stale NOTE, no copy',
          TT4S10.Rx(RS.Out, 'library-stale') and TT4S10.Rx(RS.Out, 'LibUnit\.pas') and (Length(S.Copies(DbS)) = 0), RS.Out);
        S.Run(['index', Lib, '--db', TT4fDb.Guard(S.LibDb)]);
        var RS2: TRun:= S.IndexProject('ProjA.dproj', DbS, []);
        FRec.Add('S16 after the library reindex the copy is made again, and the copy set change re-derives the WHOLE index (no project file changed)',
          SameText(S.Leafs(S.Copies(DbS)), 'LibUnit.pas=proj_x') and not TT4S10.Rx(RS2.Out, 'library-stale') and TT4S10.Rx(RS2.Out, 'resolve: calls\s+starting WHOLE-DB pass'), RS2.Out);
        var Inc1: string:= TPath.Combine(Lib, 'libcfg.inc');
        Sleep(IncludeEditWaitMs);  // the runner's Start-Sleep 2: the include edit must be newer than the library's parse (whole seconds), never in the future
        TFile.AppendAllText(Inc1, '{ edited after the library index }'#13#10, TEncoding.ASCII);
        var DbCs: string:= TPath.Combine(S.WorkDir, 'projC-stale.sqlite');
        var RCs: TRun:= S.IndexProject('ProjC.dproj', DbCs, []);
        FRec.Add('S17 libcfg.inc (an include of LibUnit) edited after the library index: library-stale, no copy', TT4S10.Rx(RCs.Out, 'library-stale') and (Length(S.Copies(DbCs)) = 0), RCs.Out);
        var RL3: TRun:= S.Run(['index', Lib, '--db', TT4fDb.Guard(S.LibDb)]);
        FRec.Add('S18 the library reindex re-parses the HOST of the edited include (LibUnit), not only the include', TT4S10.Rx(RL3.Out, 'LibUnit\.pas -> \d+ symbols'), RL3.Out);
        var RCs2: TRun:= S.IndexProject('ProjC.dproj', DbCs, []);
        FRec.Add('S19 ... and ProjC copies LibUnit again', SameText(S.Leafs(S.Copies(DbCs)), 'LibUnit.pas=proj_y'), RCs2.Out);

        // P3
        if not FSkipP3 then
        begin
          var OldLib: string:= TPath.Combine(S.WorkDir, 'old-library.sqlite');
          S.Run(['index', Lib, '--db', TT4fDb.Guard(OldLib)], OldExe);
          var DbO: string:= TPath.Combine(S.WorkDir, 'projA-oldlib.sqlite');
          var RO: TRun:= S.Run(['index', '--project', Pa, '--db', TT4fDb.Guard(DbO), '--library-db', OldLib]);
          FRec.Add(P3Id, TT4S10.Rx(RO.Out, 'copies=n/a \(library .*no conditional header') and (Length(S.Copies(DbO)) = 0), RO.Out);
        end;

        // S20: index --all
        var AllMan: string:= '{ "settings": { "conditionalCopies": "auto" },'#13#10 + '  "indexes": { "outDir": "' + S.WorkDir.Replace('\', '\\') + '\\all", "sections": [' + #13#10 +
          '    { "name": "Library", "source": "registry-libraries", "platforms": ["Win32"], "include": ["lib"] },' + #13#10 + '    { "name": "ProjA", "include": ["ProjA.dproj"] } ] } }';
        TFile.WriteAllText(S.Manifest, AllMan, TEncoding.ASCII);
        var RAll0: TRun:= S.Run(['index', '--all', '--jobs', '1']);
        var AllDb0: TArray<string>:= (if TDirectory.Exists(TPath.Combine(S.Work, '_D-RAG')) then TDirectory.GetFiles(TPath.Combine(S.Work, '_D-RAG'), 'ProjA.sqlite') else nil);
        var AllCopies0: string:= (if Length(AllDb0) = 1 then S.Leafs(S.Copies(AllDb0[0])) else '<' + IntToStr(Length(AllDb0)) + ' project DBs>');
        FRec.Add('A4 index --all, ProjA section without libraryResolve, auto: cond-select copies=off, no copy',
          Ml(RAll0.Out, '^\s+cond-select: copies=off \(.*libraryResolve') and (AllCopies0 = ''), 'copies=''' + AllCopies0 + '''' + #10 + RAll0.Out);
        TFile.WriteAllText(S.Manifest, AllMan.Replace('"include": ["ProjA.dproj"] }', '"include": ["ProjA.dproj"], "libraryResolve": true }'), TEncoding.ASCII);  // dl:ok duplicate-code@d717 -- REVIEWED 2026-12-09 DTEST4F: the runner repeats the manifest rewrite for its two include-edit scenarios; kept 1:1 with the runner
        var RAll: TRun:= S.Run(['index', '--all', '--jobs', '1']);
        var AllDb: TArray<string>:= (if TDirectory.Exists(TPath.Combine(S.Work, '_D-RAG')) then TDirectory.GetFiles(TPath.Combine(S.Work, '_D-RAG'), 'ProjA.sqlite') else nil);
        var AllCopies: string:= (if Length(AllDb) = 1 then S.Leafs(S.Copies(AllDb[0])) else '<' + IntToStr(Length(AllDb)) + ' project DBs>');
        FRec.Add('S20 index --all: the ProjA section (libraryResolve) prints cond-select and copies LibUnit',
          Ml(RAll.Out, '^\s+cond-select: copies=1') and (AllCopies = 'LibUnit.pas=proj_x'), 'copies=''' + AllCopies + '''' + #10 + RAll.Out);
        S.SetCopies('auto');

        var RealAfter: string:= RealLibs;
        FRec.Add('S21 real-DB guard: the real platform libraries are untouched (size + mtime)', RealBefore = RealAfter, RealBefore + ' -> ' + RealAfter);
      finally
        SetEnvironmentVariable(PChar(RegEnv), (if SavedReg = '' then nil else PChar(SavedReg)));
      end;
    finally
      S.Free;
    end;
  finally
    Fx0.Free;
  end;
end;

procedure TDLT4fS10CondSelectTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10CondSelectTest.T1CondSelectCheck(const pId: string);
begin
  if FSkipP3 and (pId = P3Id) then
    Assert.Pass('SKIP P3 (no DRAGLINT_COND_OLD_EXE: needs a pre-1.67 engine)')
  else
    FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CondSelectCheck', ['I1 private library index over lib\ built, with file_build rows',
    'S1 ProjA: exactly one copy, LibUnit, attributed to proj_x (PROJ_Q is undefined by the unit before its test)', 'S2 ProjA: the stage line and the Done line both say copies=1',
    'S3 ProjA: LibUser (only uses LibUnit) and LibPlain (no user conditional) are not copied', 'S4 the copy is indexed with the project defines (XOnly present, QOnly absent, a project profile digest)',
    'S5 the copy row names the library it was compared with', 'S6 a second run with nothing changed reuses the selection (stamp) and keeps the copy',
    'S7 ProjB (no project define): copies=0, LibUnit not in the project index', 'S8 ProjC (PROJ_Y, tested only inside libcfg.inc): one copy, LibUnit, attributed to proj_y',
    'S9 ProjB on Win64 (environment symbols only): no copy', 'S10 PROJ_X removed from ProjA: the copy is evicted (row gone, LibUnit gone, files= one less)',
    'S11 PROJ_X restored: the copy is back', 'P1 conditionalCopies=off: copies=off, the existing copy evicted, LibUnit gone', 'P2 conditionalCopies=off on a fresh index: no copy at all',
    'S23 the copy set changed (setting back to auto, the copy added): the resolve pass re-derives the WHOLE project index',
    'S24 ProjS: the copy appears with no project file changed, and the resolve pass runs WHOLE-DB (not scoped to the one new file)',
    'A1 auto, no libraryResolve, no --library-db (manifest library only): copies=off naming libraryResolve, no copy, LibUnit not indexed',
    'A2 auto on an index that held a copy (made by on), no libraryResolve: the copy is evicted', 'A3 auto with an explicit --library-db (the CLI form of libraryResolve): the copy is made',
    'S12 lint-all on ProjA reports no finding in the copy and says it skipped it as library code', 'S13 document --project (preview) would write no file under lib\',
    'S14 document-all (preview) skips the copy, says so, and would write no file under lib\',
    'S22 find-deadcode: LibUnit members are dead code in the library index (control), never in ProjA (the copy is library code)',
    'S15 LibUnit edited after the library index: library-stale NOTE, no copy',
    'S16 after the library reindex the copy is made again, and the copy set change re-derives the WHOLE index (no project file changed)',
    'S17 libcfg.inc (an include of LibUnit) edited after the library index: library-stale, no copy',
    'S18 the library reindex re-parses the HOST of the edited include (LibUnit), not only the include', 'S19 ... and ProjC copies LibUnit again', P3Id,
    'A4 index --all, ProjA section without libraryResolve, auto: cond-select copies=off, no copy', 'S20 index --all: the ProjA section (libraryResolve) prints cond-select and copies LibUnit',
    'S21 real-DB guard: the real platform libraries are untouched (size + mtime)']);
  TDUnitX.RegisterTestFixture(TDLT4fS10CondSelectTest);

end.
