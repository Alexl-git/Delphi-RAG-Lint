unit DLT.T4fs7.DfmProperties151;

/// <summary>Twin of run_dfm_properties_151.ps1 (151 Y2): the dfm_properties fact table is FILLED by ExtractDfmPropertyRows and forms-csv's three .dfm
/// line-range readers (DfmShownOnCreate, ReadCaption, ReadActionRef) answer from it. A: the rows of uP151Main.dfm equal expected-uP151Main.tsv; a
/// BOM-less Windows-1252 and a UTF-8-BOM .dfm decode to the right text with CHARACTER columns; a #nnn above $FFFF is a surrogate pair; every
/// object_ordinal names a dfm_objects row. B: forms-csv (and menu-tree --with-dfm --format paths where a project has .dfm menus) is byte-identical
/// between ON (the table) and OFF (DRAGLINT_NO_FILE_FACTS=1, the text readers) on ten form fixtures; ON1..3: the table is read. C: positive controls,
/// one stored value corrupted through the engine's sqlite3.dll shows in the ON csv and not in the OFF one. D: a .dfm edited after the index is read
/// from the text. E: an index built by a base engine without the table is answered by the text readers, identically.</summary>
/// <remarks>Check for check with the runner (A0-A6, 10 fixtures x 3 or 4 B checks, ON1-ON3, C1-C3, D1-D2). The E arm needs a base engine
/// (the runner's -BaseExe, here the environment variable DLTESTER_BASE_EXE) and its two checks are registered only when it names an existing file,
/// exactly when the runner runs them. Corruption writes go to a scratch copy through TS8Sql (the DlDfmProps151Sqlite twin); the engine runs are spawned
/// with DRAGLINT_DEBUG=1 and, for the OFF path, DRAGLINT_NO_FILE_FACTS=1. C1 / C3 corrupt the Host form (uP151Host.dfm), whose launches reach forms-csv only as text-scan edges
/// (the hook targets are declared in two units, does not resolve (observed, cause not proven), so it leaves the Host -> Late pairs alone; the 2.1 hook resolution covers every Main -> Help pair), the one path where the three table readers still feed the csv (KNOWN24, 2.4). Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_dfm_properties_151.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7DfmProperties151Test = class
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
    procedure T1DfmProperties151Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Math,
  System.IOUtils,
  System.Character,
  System.DateUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs4.Common,
  DLT.T4fs8.Common,
  DLT.T4f.Common,
  DLT.TwinKit;

const
  FIXTURES: array[0..9] of string = ('dfm-props-151', 'formsmap', 'formsmap-scrub', 'formsmap-v4', 'formsmap-v6', 'formsmap-v8', 'formsmap-v9',
    'dispatch-forms', 'menutree', 'dfm-nonascii');
  READERS: array[0..2] of string = ('ReadCaption', 'ReadActionRef', 'DfmShownOnCreate');
  UPDATE_TPL = 'UPDATE dfm_properties SET value_text = ''@VALUE@'' WHERE @TARGET@';
  ALGO_MARK = '"# forms-csv algorithm';
  PROPS_SQL = 'SELECT p.ordinal, p.object_ordinal, p.parent, p.depth, p.name, p.value_text, p.value_kind, p.start_line, p.start_col, p.end_line, p.end_col ' +
    'FROM dfm_properties p JOIN files f ON f.id = p.file_id WHERE f.path LIKE ''%%%s'' ORDER BY p.ordinal';
  EMOJI = 128512;
  MAX_ASCII = 127;
  CH_BACKSLASH = 92;
  CH_TAB = 9;
  CH_LF = 10;
  CH_CR = 13;
  HEX_DIGITS = 4;
  INDEX_TIMEOUT_MS = 600000;
  EXEC_FAILED = -2;
  ANSI_END_COL = 25;
  BOM_END_COL = 24;
  BOM_START_LINE = 2;
  CODEPAGE_1252 = 1252;
  STALE_MINUTES = 5;
  ID_A0 = 'A0 index dfm-props-151 exits 0';
  ID_A1 = 'A1 uP151Main.dfm row count = expected';
  ID_A2 = 'A2 uP151Main.dfm rows equal expected-uP151Main.tsv';
  ID_A3 = 'A3 Windows-1252 caption decoded, character columns (1.52 BK-COLS2: was UTF-8 byte 26)';
  ID_A4 = 'A4 UTF-8-BOM caption decoded, character columns (1.52 BK-COLS2: was UTF-8 byte 26)';
  ID_A5 = 'A5 #nnn above $FFFF is a surrogate pair';
  ID_A6 = 'A6 every object_ordinal names a dfm_objects row; Action belongs to btnAct';
  ID_ON1 = 'ON1 dfm-props-151 forms-csv reads dfm_properties';
  ID_ON2 = 'ON2 the fixture exercises all three readers on the table';
  ID_ON3 = 'ON3 baseline: the text-scan captions of the Host form reach the csv (C1 / C3 can surface)';
  ID_C1 = 'C1 a corrupted Caption row changes forms-csv (ReadCaption reads the table)';
  ID_C2 = 'C2 a corrupted Visible row changes forms-csv (DfmShownOnCreate reads the table)';
  ID_C3 = 'C3 a corrupted Action row changes forms-csv (ReadActionRef reads the table)';
  ID_D1 = 'D1 STALE edited .dfm read from the text';
  ID_D2 = 'D2 STALE output shows the edit and equals the text path';
  ID_E1 = 'E1 ABS base-engine index never reads dfm_properties';
  ID_E2 = 'E2 ABS output identical to the text path';

type
  /// <summary>One engine run of the runner's Run-Verb / Forms-Csv: exit code, stderr, the [dfm-props] table / text line counts and the csv body.</summary>
  TRun = record
    Code: Integer;
    Err: string;
    Out: string;
    Table: Integer;
    Text: Integer;
    Body: string;
  end;

function BaseExe: string;
begin
  Result:= GetEnvironmentVariable('DLTESTER_BASE_EXE');
  if (Result <> '') and not TFile.Exists(Result) then
    Result:= '';
end;

/// <summary>The runner's Esc: backslash, TAB, LF, CR and every character above 127 as an escape.</summary>
function Esc(const pS: string): string;
begin
  Result:= '';
  for var C: Char in pS do
    case Ord(C) of
      CH_BACKSLASH: Result:= Result + '\\';
      CH_TAB: Result:= Result + '\t';
      CH_LF: Result:= Result + '\n';
      CH_CR: Result:= Result + '\r';
    else
      Result:= Result + (if Ord(C) > MAX_ASCII then '\u' + LowerCase(IntToHex(Ord(C), HEX_DIGITS)) else C);
    end;
end;

procedure SetEnvPair(pDebug, pOff: Boolean);
begin
  TS4.SetEnv('DRAGLINT_DEBUG', (if pDebug then '1' else ''));
  TS4.SetEnv('DRAGLINT_NO_FILE_FACTS', (if pOff then '1' else ''));
end;

/// <summary>The runner's Run-Verb.</summary>
function RunVerb(pFx: TC4Fx; const pArgs: array of string; pOff: Boolean): TRun;
begin
  SetEnvPair(True, pOff);
  try
    var R: TDLProcResult:= TT3.Go(pFx, pArgs);
    Result.Code:= R.ExitCode;
    Result.Err:= R.StdErr;
    Result.Out:= R.StdOut;
    Result.Table:= TRegEx.Matches(R.StdErr, '\[dfm-props\] table ').Count;
    Result.Text:= TRegEx.Matches(R.StdErr, '\[dfm-props\] text ').Count;
    Result.Body:= '';
  finally
    SetEnvPair(False, False);
  end;
end;

function CsvBody(const pPath: string): string;
begin
  if not TFile.Exists(pPath) then
    Exit('<no file>');
  Result:= TFile.ReadAllText(pPath);
  var I: Integer:= Result.LastIndexOf(ALGO_MARK);
  if I >= 0 then
    Result:= Result.Substring(0, I);
end;

/// <summary>The runner's Forms-Csv.</summary>
function FormsCsv(pFx: TC4Fx; const pDb, pProj: string; pOff: Boolean; const pTag: string): TRun;
begin
  var Csv: string:= pFx.P(pTag + '.csv');
  Result:= (if pProj <> '' then RunVerb(pFx, ['forms-csv', '--project', pProj, '--db', pDb, '--output', Csv], pOff) else RunVerb(pFx, ['forms-csv', '--db', pDb, '--output', Csv], pOff));
  Result.Body:= CsvBody(Csv);
end;

/// <summary>The runner's Index-Dir: marks the folder as its own root and indexes it (the engine pExe, default the engine under test).</summary>
function IndexDir(pFx: TC4Fx; const pDir, pDb, pExe: string): Integer;
begin
  TDirectory.CreateDirectory(TPath.Combine(pDir, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(pDir, '_D-RAG\drag-lint-project.json'), '{ "ownRoots": ["."] }', TEncoding.ASCII);
  Result:= (if pExe = '' then TT3.Go(pFx, ['index', pDir, '--db', pDb]).ExitCode else TDLProcess.Run(pExe, ['index', pDir, '--db', pDb], pFx.Work, INDEX_TIMEOUT_MS).ExitCode);
end;

function PropRows(pFx: TC4Fx; const pDb, pFileLike: string): TTwinRows;
begin
  Result:= TT3.Sql(pFx, pDb, Format(PROPS_SQL, [pFileLike]));
end;

function RowText(const pR: TTwinRows; pI: Integer): string;
begin
  Result:= '';
  for var C: string in ['ordinal', 'object_ordinal', 'parent', 'depth'] do
    Result:= Result + pR.Cell(pI, C) + #9;
  Result:= Result + Esc(pR.Cell(pI, 'name')) + #9 + Esc(pR.Cell(pI, 'value_text')) + #9 + pR.Cell(pI, 'value_kind');
  for var C: string in ['start_line', 'start_col', 'end_line', 'end_col'] do
    Result:= Result + #9 + pR.Cell(pI, C);
end;

function HasMenus(const pDir: string): Boolean;
begin
  Result:= False;
  for var F: string in TDirectory.GetFiles(pDir, '*.dfm') do
    if TRegEx.IsMatch(TFile.ReadAllText(F), 'TMainMenu|TdxBarManager|TPopupMenu') then
      Exit(True);
end;

function FirstProj(const pDir: string): string;
begin
  Result:= '';
  var L: TArray<string>:= TDirectory.GetFiles(pDir, '*.dproj');
  TArray.Sort<string>(L);
  if Length(L) > 0 then
    Result:= L[0];
end;

procedure CopyFixture(const pName, pTo: string);
begin
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\' + pName), pTo);
end;

function Corrupt(pFx: TC4Fx; const pPdb, pProj, pTag, pFile, pCond, pNewValue: string; out pChanged: Integer): TRun;
begin
  var Cdb: string:= TT4fDb.Guard(pFx.P(pTag + '.sqlite'));
  TFile.Copy(pPdb, Cdb, True);
  var Target: string:= Format('file_id = (SELECT id FROM files WHERE path LIKE ''%%%s'') AND %s', [pFile, pCond]);
  pChanged:= StrToIntDef(TS8Sql.Scalar(Cdb, Format('SELECT COUNT(*) FROM dfm_properties WHERE %s', [Target])), -1);
  if TS8Sql.Exec(Cdb, UPDATE_TPL.Replace('@VALUE@', pNewValue).Replace('@TARGET@', Target)) <> 0 then
    pChanged:= EXEC_FAILED;
  Result:= FormsCsv(pFx, Cdb, pProj, False, pTag + '-on');
end;

procedure TDLT4fs7DfmProperties151Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7dfm');
  try
    // ---- A: producer
    var Px: string:= Fx.P('fx-dfm-props-151');
    CopyFixture('dfm-props-151', Px);
    var UUml: string:= #$00DC;
    var OUml: string:= #$00D6;
    var De: string:= #$0414;
    TFile.WriteAllText(TPath.Combine(Px, 'uGenAnsi.dfm'), 'object frmGenAnsi: TfrmGenAnsi'#13#10'  Caption = ''' + UUml + 'bernehmen'''#13#10'  Tag = 1'#13#10'end'#13#10,
      TEncoding.GetEncoding(CODEPAGE_1252));
    TFile.WriteAllText(TPath.Combine(Px, 'uGenBom.dfm'), 'object frmGenBom: TfrmGenBom'#13#10'  Caption = ''' + OUml + 'ffnen ' + De + 'a'''#13#10 +
      '  Hint = ''x''#128512'#13#10'end'#13#10, TEncoding.UTF8);
    var Pdb: string:= TT4fDb.Guard(Fx.P('props.sqlite'));
    FRec.Add(ID_A0, IndexDir(Fx, Px, Pdb, '') = 0);
    var Expected: TArray<string>:= nil;
    for var L: string in TFile.ReadAllLines(TPath.Combine(Px, 'expected-uP151Main.tsv')) do
      if (L <> '') and not L.StartsWith('#') then
        Expected:= Expected + [L];
    var Got: TTwinRows:= PropRows(Fx, Pdb, 'uP151Main.dfm');
    FRec.Add(ID_A1, Got.Count = Length(Expected), Format('got=%d expected=%d', [Got.Count, Length(Expected)]));
    var FirstDiff: string:= '';
    for var I: Integer:= 0 to Max(Got.Count, Length(Expected)) - 1 do
    begin
      var G: string:= (if I < Got.Count then RowText(Got, I) else '<none>');
      var X: string:= (if I < Length(Expected) then Expected[I] else '<none>');
      if not SameStr(G, X) then
      begin
        FirstDiff:= Format('row %d got [%s] expected [%s]', [I, G, X]);
        Break;
      end;
    end;
    FRec.Add(ID_A2, (Got.Count > 0) and (FirstDiff = ''), FirstDiff);
    var Ansi: TTwinRows:= PropRows(Fx, Pdb, 'uGenAnsi.dfm');
    var Bom: TTwinRows:= PropRows(Fx, Pdb, 'uGenBom.dfm');
    FRec.Add(ID_A3, (Ansi.Count = 2) and SameStr(Ansi.Cell(0, 'value_text'), UUml + 'bernehmen') and (StrToIntDef(Ansi.Cell(0, 'end_col'), -1) = ANSI_END_COL),
      'rows=' + IntToStr(Ansi.Count));
    FRec.Add(ID_A4, (Bom.Count = 2) and SameStr(Bom.Cell(0, 'value_text'), OUml + 'ffnen ' + De + 'a') and (StrToIntDef(Bom.Cell(0, 'end_col'), -1) = BOM_END_COL) and
      (StrToIntDef(Bom.Cell(0, 'start_line'), -1) = BOM_START_LINE), 'rows=' + IntToStr(Bom.Count));
    FRec.Add(ID_A5, (Bom.Count = 2) and SameStr(Bom.Cell(1, 'value_text'), 'x' + TCharacter.ConvertFromUtf32(EMOJI)), 'rows=' + IntToStr(Bom.Count));
    var Orph: TTwinRows:= TT3.Sql(Fx, Pdb, 'SELECT COUNT(*) AS n FROM dfm_properties p WHERE p.object_ordinal >= 0 AND NOT EXISTS ' +
      '(SELECT 1 FROM dfm_objects o WHERE o.file_id = p.file_id AND o.ordinal = p.object_ordinal)');
    var Own: TTwinRows:= TT3.Sql(Fx, Pdb, 'SELECT o.name FROM dfm_properties p JOIN files f ON f.id = p.file_id JOIN dfm_objects o ON o.file_id = p.file_id ' +
      'AND o.ordinal = p.object_ordinal WHERE f.path LIKE ''%uP151Main.dfm'' AND p.name = ''Action'' AND p.value_text = ''actDlg''');
    FRec.Add(ID_A6, (Orph.Count = 1) and (Orph.Cell(0, 'n') = '0') and (Own.Count = 1) and SameStr(Own.Cell(0, 'name'), 'btnAct'),
      'orphans=' + Orph.Cell(0, 'n') + ' owner=' + Own.Cell(0, 'name'));
    // ---- B: identity ON vs OFF on every form fixture
    var PropsOn, PropsOff: TRun;
    for var F: string in FIXTURES do
    begin
      var Dir, Db: string;
      if F = 'dfm-props-151' then
      begin
        Dir:= Px;
        Db:= Pdb;
      end
      else
      begin
        Dir:= Fx.P('fx-' + F);
        CopyFixture(F, Dir);
        Db:= TT4fDb.Guard(Fx.P(F + '.sqlite'));
        FRec.Add(F + ' index exits 0', IndexDir(Fx, Dir, Db, '') = 0);
      end;
      var Proj: string:= FirstProj(Dir);
      var On: TRun:= FormsCsv(Fx, Db, Proj, False, F + '-on');
      var Off: TRun:= FormsCsv(Fx, Db, Proj, True, F + '-off');
      FRec.Add(F + ' forms-csv exits 0 on both paths', (On.Code = 0) and (Off.Code = 0), Format('on=%d off=%d', [On.Code, Off.Code]));
      FRec.Add(F + ' ID forms-csv byte-identical ON vs OFF', SameStr(On.Body, Off.Body), 'diff: ' + F + '-on.csv vs ' + F + '-off.csv');
      FRec.Add(F + ' OFF1 the OFF run never reads dfm_properties', Off.Table = 0, 'table=' + IntToStr(Off.Table));
      if F = 'dfm-props-151' then
      begin
        PropsOn:= On;
        PropsOff:= Off;
      end;
      if (Proj <> '') and HasMenus(Dir) then
      begin
        var MOn: TRun:= RunVerb(Fx, ['menu-tree', '--project', Proj, '--db', Db, '--with-dfm', '--format', 'paths'], False);
        var MOff: TRun:= RunVerb(Fx, ['menu-tree', '--project', Proj, '--db', Db, '--with-dfm', '--format', 'paths'], True);
        FRec.Add(F + ' ID menu-tree --with-dfm --format paths byte-identical ON vs OFF', (MOn.Code = MOff.Code) and SameStr(MOn.Out, MOff.Out) and (Length(MOn.Out) > 0),
          Format('code %d/%d len %d/%d', [MOn.Code, MOff.Code, Length(MOn.Out), Length(MOff.Out)]));
      end;
    end;
    FRec.Add(ID_ON1, PropsOn.Table > 0, Format('table=%d text=%d', [PropsOn.Table, PropsOn.Text]));
    var Missing: Boolean:= False;
    for var Rd: string in READERS do
      Missing:= Missing or not TRegEx.IsMatch(PropsOn.Err, '\[dfm-props\] table ' + Rd + ' ');
    FRec.Add(ID_ON2, not Missing, PropsOn.Err);
    FRec.Add(ID_ON3, PropsOn.Body.Contains('frmP151Host: Late route') and PropsOn.Body.Contains('frmP151Host: Action Late two') and PropsOn.Body.Contains('found by: text scan'), PropsOn.Body);
    // ---- C: positive controls
    var Proj151: string:= TPath.Combine(Px, 'P151.dproj');
    var Ch: Integer;
    var C1: TRun:= Corrupt(Fx, Pdb, Proj151, 'c1', 'uP151Host.dfm', 'name = ''Caption'' AND value_text = ''Late &route''', 'Late &xxxxx', Ch);
    var C1Off: TRun:= FormsCsv(Fx, Fx.P('c1.sqlite'), Proj151, True, 'c1-off');
    FRec.Add(ID_C1, (Ch = 1) and not SameStr(C1.Body, C1Off.Body) and SameStr(C1Off.Body, PropsOff.Body), 'changed=' + IntToStr(Ch));
    var C2: TRun:= Corrupt(Fx, Pdb, Proj151, 'c2', 'uP151Child.dfm', 'name = ''Visible'' AND depth = 0 AND object_ordinal = 0', 'Xrue', Ch);
    var C2Off: TRun:= FormsCsv(Fx, Fx.P('c2.sqlite'), Proj151, True, 'c2-off');
    FRec.Add(ID_C2, (Ch = 1) and not SameStr(C2.Body, C2Off.Body) and SameStr(C2Off.Body, PropsOff.Body), 'changed=' + IntToStr(Ch));
    var C3: TRun:= Corrupt(Fx, Pdb, Proj151, 'c3', 'uP151Host.dfm', 'name = ''Action'' AND value_text = ''actLate2''', 'actLate3', Ch);
    var C3Off: TRun:= FormsCsv(Fx, Fx.P('c3.sqlite'), Proj151, True, 'c3-off');
    FRec.Add(ID_C3, (Ch = 1) and not SameStr(C3.Body, C3Off.Body) and SameStr(C3Off.Body, PropsOff.Body), 'changed=' + IntToStr(Ch));
    // ---- D: STALE
    var MainDfm: string:= TPath.Combine(Px, 'uP151Main.dfm');
    TFile.WriteAllText(MainDfm, TFile.ReadAllText(MainDfm).Replace('Open &dialog via action', 'Open &dialog via act2on'), TEncoding.ASCII);
    TFile.SetLastWriteTimeUtc(MainDfm, IncMinute(TTimeZone.Local.ToUniversalTime(Now), STALE_MINUTES));
    var SOn: TRun:= FormsCsv(Fx, Pdb, Proj151, False, 'stale-on');
    var SOff: TRun:= FormsCsv(Fx, Pdb, Proj151, True, 'stale-off');
    FRec.Add(ID_D1, TRegEx.Matches(SOn.Err, '\[dfm-props\] text \w+ [^\r\n]*uP151Main\.dfm').Count > 0, SOn.Err);
    FRec.Add(ID_D2, SOn.Body.Contains('act2on') and SameStr(SOn.Body, SOff.Body));
    // ---- E: ABS
    if BaseExe <> '' then
    begin
      var AbsDir: string:= Fx.P('abs');
      CopyFixture('dfm-props-151', AbsDir);
      var AbsDb: string:= TT4fDb.Guard(Fx.P('abs.sqlite'));
      IndexDir(Fx, AbsDir, AbsDb, BaseExe);
      var AOn: TRun:= FormsCsv(Fx, AbsDb, TPath.Combine(AbsDir, 'P151.dproj'), False, 'abs-on');
      var AOff: TRun:= FormsCsv(Fx, AbsDb, TPath.Combine(AbsDir, 'P151.dproj'), True, 'abs-off');
      FRec.Add(ID_E1, (AOn.Table = 0) and (AOn.Text > 0), Format('table=%d text=%d', [AOn.Table, AOn.Text]));
      FRec.Add(ID_E2, (AOn.Code = 0) and SameStr(AOn.Body, AOff.Body));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs7DfmProperties151Test.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs7DfmProperties151Test.T1DfmProperties151Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function DfmIds: TArray<string>;
begin
  Result:= [ID_A0, ID_A1, ID_A2, ID_A3, ID_A4, ID_A5, ID_A6];
  for var F: string in FIXTURES do
  begin
    if F <> 'dfm-props-151' then
      Result:= Result + [F + ' index exits 0'];
    Result:= Result + [F + ' forms-csv exits 0 on both paths', F + ' ID forms-csv byte-identical ON vs OFF', F + ' OFF1 the OFF run never reads dfm_properties'];
    if (F = 'formsmap-v6') or (F = 'formsmap-v8') or (F = 'formsmap-v9') or (F = 'menutree') then
      Result:= Result + [F + ' ID menu-tree --with-dfm --format paths byte-identical ON vs OFF'];
  end;
  Result:= Result + [ID_ON1, ID_ON2, ID_ON3, ID_C1, ID_C2, ID_C3, ID_D1, ID_D2];
  if BaseExe <> '' then
    Result:= Result + [ID_E1, ID_E2];
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1DfmProperties151Check', DfmIds);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs7DfmProperties151Test);

end.
