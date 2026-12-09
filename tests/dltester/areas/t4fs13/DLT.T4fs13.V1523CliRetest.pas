unit DLT.T4fs13.V1523CliRetest;

/// <summary>Twin of run_v1523_cli_retest.ps1 (v1523 TESTS-ENV, CLI-RETEST): the three cards of docs\INBOX-151-cli-retest-fails.md. C2 renames a YADFOT symbol on a rebuilt DB copy (no [receiver-untyped] refusal, undecided: 0, the plan decides edits); C3 reads the Micronite2027 copy (every `Application` ref of the .dpr carries external_target); C10 runs find-deadcode on the t2-library-root-150 fixture (uT2LibUnit is not a candidate, an orphan unit is).</summary>
/// <remarks>Twin of run_v1523_cli_retest.ps1, check for check: 4 + 2 + 2 checks and the three SKIP lines, same arms and conditions. The runner's -YadfDb / -MicDb / -Reindex switches are the environment variables DLT_V1523_YADFDB, DLT_V1523_MICDB and DLT_V1523_REINDEX=1 (the project paths: DLT_V1523_YADFPROJ / DLT_V1523_MICPROJ); with none of them set the default run prints the C2 and C3 SKIP lines and runs C10, exactly as the runner does. A DB given is only ever a caller-rebuilt COPY (TT4fDb.Guard refuses a real index DB); the platform library is one scratch copy of the runner's -LibraryWin32 default. A skip arm that did not run is the test's Assert.Pass SKIP. Category t4fs13.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_cli_retest.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13V1523CliRetestTest = class
  strict private
    FRec: TC4Rec;
    FNotRun: TList<string>;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check / SKIP line of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V1523CliRetestCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs12.H2Common;

const
  LabSkipC2Db = 'C2 -- no YADFOT DB copy (-YadfDb / -Reindex); looked for: ''*''';
  LabSkipC2Lib = 'C2 -- library DB absent: *';
  LabC2Plan = 'C2 positive control: a rename plan was produced';
  LabC2Edits = 'C2 positive control: the plan decides edits';
  LabC2NoRefusal = 'C2 no [receiver-untyped] refusal (hard-cast receivers bound)';
  LabC2Undecided = 'C2 undecided: 0';
  LabSkipC3 = 'C3 -- no Micronite2027 DB copy (-MicDb / -Reindex); looked for: ''*''';
  LabC3Count = 'C3 positive control: >= 8 Application read refs in Micronite2027.dpr (the 686 write-through row is the same site as its bound read) (got *)';
  LabC3Bound = 'C3 no Application ref left with symbol_id AND external_target NULL (got * unbound; min target ''*'')';
  LabC10Unit = 'C10 uT2LibUnit (in T2Lib uses) is not a dead-code candidate';
  LabC10Orphan = 'C10 positive control: the orphan unit IS listed';
  LibraryWin32 = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';  // dl:ok hardcoded-absolute-path@74b8 -- REVIEWED 2026-12-09 DTEST4F: the runner's own -LibraryWin32 default; only copied (TT4fDb.ScratchCopy), never given to an engine
  YadfProj = 'C:\Projects\YADF\YADFOT.dproj';  // dl:ok hardcoded-absolute-path@cf14 -- REVIEWED 2026-12-09 DTEST4F: the runner's own -YadfProj default; only existence-tested and passed to index with a scratch --db
  MicProj = 'C:\Projects\DB\ORM3\CLIENT\Micronite2027.dproj';  // dl:ok hardcoded-absolute-path@f39a -- REVIEWED 2026-12-09 DTEST4F: the runner's own -MicProj default; only existence-tested and passed to index with a scratch --db
  MinFreeGb = 8;
  BytesPerGb = 1024 * 1024 * 1024;
  MinApplicationRefs = 8;
  ApplicationQuery = 'SELECT count(*), sum(CASE WHEN r.external_target IS NULL AND r.symbol_id IS NULL THEN 1 ELSE 0 END), min(r.external_target) FROM refs r JOIN files f ON f.id = r.file_id WHERE r.name_text = ''Application'' AND r.kind = ''read'' AND f.path LIKE ''%Micronite2027.dpr''';
  OrphanText = 'unit uOrphanUnit;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  DetailLen = 300;

function EnvOr(const pName, pDefault: string): string;
begin
  Result:= GetEnvironmentVariable(pName);
  if Result = '' then
    Result:= pDefault;
end;

/// <summary>The runners' -Reindex step for one project: rebuilds a scratch DB with the library (skipped like the runner when the project or the library is absent).</summary>
/// <returns>The scratch DB path, or pCurrent when nothing was rebuilt.</returns>
function Reindex(const pExe: string; pFx: TC4Fx; const pLib, pTag, pProj, pCurrent: string): string;
begin
  Result:= pCurrent;
  if (not TFile.Exists(pProj)) or (pLib = '') then
    Exit;
  var Db: string:= pFx.P(pTag + '.sqlite');
  var Code: Integer;
  TH12.Both(pExe, ['index', '--project', pProj, '--db', TT4fDb.Guard(Db), '--library-db', TT4fDb.Guard(pLib), '--rebuild'], pFx.Work, Code);
  Result:= Db;
end;

procedure TDLT4fs13V1523CliRetestTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FNotRun:= TList<string>.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-v1523');
  try
    var Exe: string:= TH12.NewEngine(TT3.Exe, Fx.P('eng'), '');
    var YadfDb: string:= EnvOr('DLT_V1523_YADFDB', '');
    var MicDb: string:= EnvOr('DLT_V1523_MICDB', '');
    var Lib: string:= '';
    TDirectory.CreateDirectory(Fx.P('libcopy'));
    if EnvOr('DLT_V1523_REINDEX', '') = '1' then
    begin
      var Mem: TMemoryStatusEx;
      Mem.dwLength:= SizeOf(Mem);
      GlobalMemoryStatusEx(Mem);
      if Mem.ullAvailPhys < Int64(MinFreeGb) * BytesPerGb then
        raise EOutOfMemory.Create('free RAM < ' + MinFreeGb.ToString + ' GB: wait and retry (heavy rebuild)');
      Lib:= TT4fDb.ScratchCopy(LibraryWin32, Fx.P('libcopy'));
      YadfDb:= Reindex(Exe, Fx, Lib, 'yadf', EnvOr('DLT_V1523_YADFPROJ', YadfProj), YadfDb);
      MicDb:= Reindex(Exe, Fx, Lib, 'mic', EnvOr('DLT_V1523_MICPROJ', MicProj), MicDb);
    end;

    // C2
    if (YadfDb = '') or (not TFile.Exists(YadfDb)) then
    begin
      FRec.Add(LabSkipC2Db, True, 'looked for: ''' + YadfDb + '''');
      FNotRun.AddRange([LabSkipC2Lib, LabC2Plan, LabC2Edits, LabC2NoRefusal, LabC2Undecided]);
    end
    else
    begin
      FNotRun.Add(LabSkipC2Db);
      if Lib = '' then
        Lib:= TT4fDb.ScratchCopy(LibraryWin32, Fx.P('libcopy'));
      if Lib = '' then
      begin
        FRec.Add(LabSkipC2Lib, True, 'library DB absent: ' + LibraryWin32);
        FNotRun.AddRange([LabC2Plan, LabC2Edits, LabC2NoRefusal, LabC2Undecided]);
      end
      else
      begin
        FNotRun.Add(LabSkipC2Lib);
        var Code: Integer;
        var O: string:= string.Join(#10, TH12.Lines(TH12.Both(Exe, ['rename', '--plan', '--kind', 'symbol', '--name', 'YADF.Tokens.TToken.Text', '--to', 'X', '--db', TT4fDb.Guard(YadfDb), '--library-db', TT4fDb.Guard(Lib)], Fx.Work, Code)));
        FRec.Add(LabC2Plan, TH12.Match(O, '(?m)^rename plan: YADF\.Tokens\.TToken\.Text'), Copy(O, 1, DetailLen));
        FRec.Add(LabC2Edits, TH12.Match(O, 'decided: (?!0 edit)\d+ edit'), '');
        FRec.Add(LabC2NoRefusal, not TH12.Match(O, 'receiver-untyped'), '');
        FRec.Add(LabC2Undecided, TH12.Match(O, 'undecided: 0'), '');
      end;
    end;

    // C3
    if (MicDb = '') or (not TFile.Exists(MicDb)) then
    begin
      FRec.Add(LabSkipC3, True, 'looked for: ''' + MicDb + '''');
      FNotRun.AddRange([LabC3Count, LabC3Bound]);
    end
    else
    begin
      FNotRun.Add(LabSkipC3);
      var Rows: TArray<TArray<string>>:= TH12.Rows(Exe, TT4fDb.Guard(MicDb), ApplicationQuery, Fx.Work);
      var Row: TArray<string>:= (if Length(Rows) > 0 then Rows[0] else nil);
      while Length(Row) < 3 do  // dl:ok magic-literal@0988 -- REVIEWED 2026-12-09 DTEST4F: literal copied from the runner check or fixture
        Row:= Row + [''];
      var N: Integer:= StrToIntDef(Row[0], 0);
      FRec.Add(LabC3Count, N >= MinApplicationRefs, 'got ' + Row[0]);
      FRec.Add(LabC3Bound, (N >= MinApplicationRefs) and (Row[1] = '0'), 'got ' + Row[1] + ' unbound; min target ''' + Row[2] + '''');
    end;

    // C10
    var Fix: string:= TDLPaths.Repo('tests\fixtures\t2-library-root-150');
    var LibDir: string:= Fx.P('lib');
    TDirectory.CreateDirectory(LibDir);
    for var F: string in TDirectory.GetFiles(Fix) do
      TFile.Copy(F, TPath.Combine(LibDir, ExtractFileName(F)), True);
    TH12.Ascii(TPath.Combine(LibDir, 'uOrphanUnit.pas'), OrphanText);
    var DbL: string:= Fx.P('lib.sqlite');
    var Code2: Integer;
    TH12.Both(Exe, ['index', LibDir, '--db', DbL], Fx.Work, Code2);
    var D: string:= string.Join(#10, TH12.Lines(TH12.Both(Exe, ['find-deadcode', '--db', DbL], Fx.Work, Code2)));
    FRec.Add(LabC10Unit, not TH12.Match(D, '(?m)^uT2LibUnit\s+\[unit\]'), D);
    FRec.Add(LabC10Orphan, TH12.Match(D, '(?m)^uOrphanUnit\s+\[unit\]'), D);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs13V1523CliRetestTest.TearDownFixture;
begin
  FNotRun.Free;
  FRec.Free;
end;

procedure TDLT4fs13V1523CliRetestTest.T1V1523CliRetestCheck(const pId: string);
begin
  if FNotRun.Contains(pId) then
    Assert.Pass('SKIP arm not taken: ' + pId);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V1523CliRetestCheck', [LabSkipC2Db, LabSkipC2Lib, LabC2Plan, LabC2Edits, LabC2NoRefusal, LabC2Undecided,
    LabSkipC3, LabC3Count, LabC3Bound, LabC10Unit, LabC10Orphan]);
  TDUnitX.RegisterTestFixture(TDLT4fs13V1523CliRetestTest);

end.
