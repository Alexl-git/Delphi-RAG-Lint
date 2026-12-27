unit DLT.T4e10.V166OrmT2A;

/// <summary>Twin of run_v166_ORMT2_A.ps1: 1.66 lane ORMT2-A (ORM redo T2), `repo gen-orm` writes BinWrite / BinRead per table (the ORM3 Binary object format) in the region pair DB-RAD 18 (declarations) / 19 (implementation) and `repo update-orm` inserts that pair into a unit that predates it. Fixture: BINALL (one column of every streamed type), EN (key + enumeration), DT (TDate / TTime), NOCOL (one calculated column). G1-G8 text checks (golden files, one-byte enumeration, mirrored order, no locals), U1-U6 update-orm (insert, idempotence, hand prototype, stale bodies, enumeration table, uses-clause comment / directive), R1 / R2 compile the generated units with the stub units of tests\fieldrepo\ormgen and run OrmBinRun.</summary>
/// <remarks>The repository is made through the product's own text format (DLT.T3s10.Common TT10.MakeRepo), every engine call is a spawned engine, unit text is Windows-1252. The dcc64 call of R1 goes through TT4e10.GatedBat (machine-wide gate). The runner's -SkipCompile switch is off in the battery and not twinned. 22 checks -> 22 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_ORMT2_A.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V166OrmT2ATest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10OrmT2ACheck(const pId: string);
  end;

/// <summary>pText with pLine + CRLF inserted after its first `uses` line (U6a / U6b fixtures); pText itself when it has none.</summary>
/// <param name="pText">Unit text; never modified.</param>
/// <param name="pLine">Line to insert, without its line break.</param>
/// <returns>A new string; the caller's pText keeps its buffer and length.</returns>
function InsertAfterUses(const pText, pLine: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T3s10.Common,
  DLT.T4e10.Common;

const
  C_WROTE = 'gen-orm wrote the units';
  C_G1 = 'G1 region 18 sits in the protected section and declares both overrides';
  C_G2A = 'G2a region 18 of BINALL = golden';
  C_G2B = 'G2b region 19 of BINALL = golden';
  C_G3 = 'G3 the enumeration is one byte: ToByte / ReadEnumByte<T>(''X''), no FromByte, no WriteEnum / Int32 ReadEnum';
  C_G4 = 'G4 BinRead mirrors BinWrite: the same 16 columns in the same order';
  C_G5 = 'G5 region 19: no locals, no RTTI, no MStreams, no logging';
  C_G6 = 'G6 uses uMicBinaryStream; EN gets the pair as well';
  C_G7 = 'G7 TDate / TTime travel as a Double (the cast keeps clear of the WriteB / Write overloads of TDateTime)';
  C_G8 = 'G8 a table without a stored column: both bodies say so (no empty stub for empty-procedure-body)';
  C_U1A = 'U1a update-orm inserts regions 18 / 19 with the gen-orm bodies, exit 0';
  C_U1B = 'U1b ... and names uMicBinaryStream in the interface uses clause';
  C_U1C = 'U1c removing the inserted lines gives the old unit back';
  C_U2 = 'U2 a second update-orm writes nothing';
  C_U3 = 'U3 a class with its own BinWrite / BinRead gets no region 18 / 19; the note says why';
  C_U6A = 'U6a a comment in the interface uses clause does not stop the insertion';
  C_U6B = 'U6b a directive in that clause: no region 18 / 19, the note says why';
  C_U4 = 'U4 stale regions 18 / 19 are regenerated';
  C_U5 = 'U5 an enumeration unit without 16 / 17 / 18 / 19 gets all four';
  C_R1A = 'R1a the generated units compile with the stubs';
  C_R1B = 'R1b no compiler hint or warning in uBINALL / uEN';
  C_R2 = 'R2 OrmBinRun: round trip, whole stream, in place, empty, truncated, one-byte enumeration, byte above High raises';
  STAMP = '2026-12-04T00:00:00Z';
  COL_COUNT = 16;
  FIELD_ROWS = 22;
  USES_RX = '(?is)\binterface\b.*?\buses\b[^;]*\buMicBinaryStream\b[^;]*;.*?\bimplementation\b';
  MIC_USES_TAIL = ',' + #13#10 + '  uMicBinaryStream;';

function Ids: TArray<string>;
begin
  Result:= [C_WROTE, C_G1, C_G2A, C_G2B, C_G3, C_G4, C_G5, C_G6, C_G7, C_G8, C_U1A, C_U1B, C_U1C, C_U2, C_U3, C_U6A, C_U6B, C_U4, C_U5,
    C_R1A, C_R1B, C_R2];
end;

function Without(const pText, pId: string): string;
begin
  var E: string:= TRegEx.Escape(pId);
  Result:= TRegEx.Replace(pText, '(?s)\{\$REGION ''DB-RAD ' + E + '(?: hash=[0-9a-f]{16})?''\}\r\n.*?\{\$ENDREGION ''DB-RAD ' + E + '''\}\r\n', '',
    [roIgnoreCase]);
end;

function Rg(const pText, pId: string): string;
begin
  Result:= TT10.Region(pText, pId, 'DB-RAD');
end;

function CellRows: string;
begin
  var Cols: TArray<TArray<string>>:= [['AMOUNT', 'TBcd', 'AsFMTBCD'], ['BIG', 'Int64', 'AsLargeInt'], ['BLOB', 'TBytes', 'AsBytes'],
    ['FLAG', 'Boolean', 'AsBoolean'], ['IMAGE', 'TABZMemoryStream', 'AsBlob'], ['LINES', 'TStringList', 'AsString'],
    ['MOMENT', 'TDateTime', 'AsDateTime'], ['PIC', 'TPicture', 'AsBlob'], ['RATE', 'Double', 'AsFloat'], ['SMALL', 'SmallInt', 'AsSmallInt'],
    ['STAMP', 'TSQLTimeStamp', 'AsSQLTimeStamp'], ['STAMPZ', 'TSQLTimeStampOffset', 'AsSQLTimeStampOffset'], ['TINY', 'Byte', 'AsByte'],
    ['TITLE', 'string', 'AsString']];
  Result:= TT10.FieldA('BINALL', 'ID', 'Integer', 'AsInteger', 'true', 'false', '', '', '') +
    TT10.FieldA('BINALL', 'STATUS', 'TOrderStatus', 'AsByte', 'false', 'true', 'TOrderStatus', '', '');
  for var C: TArray<string> in Cols do
    Result:= Result + TT10.FieldA('BINALL', C[0], C[1], C[2], 'false', 'false', '', '', '');  // dl:ok concat-in-loop@8a22 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
  Result:= Result + TT10.FieldA('EN', 'ID', 'Integer', 'AsInteger', 'true', 'false', '', '', '') +
    TT10.FieldA('EN', 'STATUS', 'TOrderStatus', 'AsByte', 'false', 'true', 'TOrderStatus', '', '') +
    TT10.FieldA('DT', 'ID', 'Integer', 'AsInteger', 'true', 'false', '', '', '') + TT10.FieldA('DT', 'CLOCK', 'TTime', 'AsTime', 'false', 'false', '', '', '') +
    TT10.FieldA('DT', 'DAY', 'TDate', 'AsDate', 'false', 'false', '', '', '') +
    TT10.FieldA('NOCOL', 'ONLYCALC', 'string', 'AsString', 'false', 'false', '', '', '').Replace('ISCALCULATED=false', 'ISCALCULATED=true');
end;

function Cols(const pRegion19: string; pWrite: Boolean): string;  // dl:ok boolean-flag-parameter@bf2e -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  var Body: TMatch:= TRegEx.Match(pRegion19, (if pWrite then '(?s)BinWrite\(AWriter: TMicBinaryWriter\);\r\nbegin\r\n(.*?)\r\nend;'
    else '(?s)BinRead\(AReader: TMicBinaryReader\);\r\nbegin\r\n(.*?)\r\nend;'));
  var Txt: string:= (if Body.Success then Body.Groups[1].Value else '');
  Result:= '';
  if pWrite then
    for var M: TMatch in TRegEx.Matches(Txt, '(?m)^  AWriter\.\w+\((?:Double\()?f(\w+)') do
      Result:= Result + (if Result = '' then '' else ',') + M.Groups[1].Value
  else
    for var M: TMatch in TRegEx.Matches(Txt, '(?m)^  (?:f(\w+)\s*:=|AReader\.\w+\(f(\w+),)') do
      Result:= Result + (if Result = '' then '' else ',') + M.Groups[1].Value + (if M.Groups.Count > 2 then M.Groups[2].Value else '');
end;

function StaleBody(const pText, pId: string): string;
begin
  var E: string:= TRegEx.Escape(pId);
  Result:= TT10.ReplaceEach(pText, '(?s)(\{\$REGION ''DB-RAD ' + E + ')(?: hash=[0-9a-f]{16})?(''\}\r\n)(.*?)([^\r\n]+\r\n)([ \t]*\{\$ENDREGION ''DB-RAD ' + E + '''\})',
    function(pM: TMatch): string
    begin
      Result:= pM.Groups[1].Value + pM.Groups[2].Value + pM.Groups[3].Value + pM.Groups[5].Value;
    end, [roIgnoreCase]);
end;

function InsertAfterUses(const pText, pLine: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '(?m)^uses\r\n');
  { NOT pText.Insert: TStringHelper.Insert runs System.Insert on Self, i.e. it reallocates the CALLER's buffer through
    this const parameter and leaves the caller a dangling pointer -- the t4e10 heap corruption / LockMediumBlocks hang.
    Result holds its own reference, so System.Insert copies before it writes. }
  Result:= pText;
  if M.Success then
    System.Insert(pLine + #13#10, Result, M.Index + M.Length);
end;

procedure GenerateChecks(pRec: TC4Rec; pFx: TC4Fx; const pRp, pO, pStubs: string; out pU, pUe, pR18, pR19: string);  // dl:ok data-clump@306b, too-many-parameters@483a -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: the same argument group is the runner command line, repeated per scenario; REVIEWED 2026-12-08 DTEST4E-LINT: test twin: helper signature mirrors the runner fixture arguments
begin
  var R: TOrmRun:= TT10.Run(pFx, ['repo', 'gen-orm', '--stream-form', 'both', '--repo', pRp, '--code-dir', pO, '--table', 'BINALL,EN,DT,NOCOL', '--apply', '--no-backup']);
  pRec.Add(C_WROTE, (R.Code = 0) and TFile.Exists(TPath.Combine(pO, 'uBINALL.PAS')) and TFile.Exists(TPath.Combine(pO, 'uEN.PAS')), R.Out);
  pU:= TT10.ReadText(TPath.Combine(pO, 'uBINALL.PAS'));
  pUe:= TT10.ReadText(TPath.Combine(pO, 'uEN.PAS'));
  pR18:= Rg(pU, '18');
  pR19:= Rg(pU, '19');
  var I18: Integer:= pU.IndexOf('{$REGION ''DB-RAD 18');
  pRec.Add(C_G1, (I18 > pU.IndexOf('  protected')) and (I18 < pU.IndexOf('  public')) and
    pR18.Contains('procedure BinWrite(AWriter: TMicBinaryWriter); override;') and pR18.Contains('procedure BinRead(AReader: TMicBinaryReader); override;'), pR18);
  var G18: string:= TT10.ReadText(TPath.Combine(pStubs, 'golden\uBINALL.region18.golden.txt'));
  var G19: string:= TT10.ReadText(TPath.Combine(pStubs, 'golden\uBINALL.region19.golden.txt'));
  pRec.Add(C_G2A, pR18 = G18, pR18);
  pRec.Add(C_G2B, pR19 = G19, pR19);
  pRec.Add(C_G3, pR19.Contains('AWriter.Write(fSTATUS.ToByte);') and
    C4Rx(pR19, '(?m)^  fSTATUS\s*:= AReader\.ReadEnumByte<TOrderStatus>\(''STATUS''\);\r$') and (not C4Rx(pR19, 'FromByte|WriteEnum|ReadEnum\(')), pR19);
  var W: string:= Cols(pR19, True);
  var Rd: string:= Cols(pR19, False);
  pRec.Add(C_G4, (TRegEx.Matches(W, ',').Count = COL_COUNT - 1) and (W = Rd) and (W <> ''), 'w=' + W + ' r=' + Rd);
  pRec.Add(C_G5, (pR19 <> '') and (not C4Rx(pR19, '(?im)^\s*var\b|\bvar\s+\w+\s*:')) and (not C4Rx(pR19, 'TypInfo|Rtti|GetPropInfo|AStream|TABZMemoryStream\.|Log\(')), pR19);
  pRec.Add(C_G6, C4Rx(pU, USES_RX) and (Rg(pUe, '18') <> '') and C4Rx(Rg(pUe, '19'), 'fSTATUS\s*:= AReader\.ReadEnumByte<TOrderStatus>\(''STATUS''\);'));
  var R19d: string:= Rg(TT10.ReadText(TPath.Combine(pO, 'uDT.PAS')), '19');
  pRec.Add(C_G7, R19d.Contains('AWriter.Write(Double(fCLOCK));') and R19d.Contains('AWriter.Write(Double(fDAY));') and
    C4Rx(R19d, '(?m)^  fCLOCK\s*:= AReader\.ReadDouble;\r$') and C4Rx(R19d, '(?m)^  fDAY\s*:= AReader\.ReadDouble;\r$'), R19d);
  var R19n: string:= Rg(TT10.ReadText(TPath.Combine(pO, 'uNOCOL.PAS')), '19');
  pRec.Add(C_G8, R19n.Contains('begin'#13#10'  { no stored column: nothing to write }'#13#10'end;') and
    R19n.Contains('begin'#13#10'  { no stored column: nothing to read }'#13#10'end;'), R19n);
end;

procedure UpdateChecks(pRec: TC4Rec; pFx: TC4Fx; const pRp, pO, pU, pUe, pR18, pR19: string);  // dl:ok too-many-parameters@a9d9 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: helper signature mirrors the runner fixture arguments
begin
  var Uo: string:= pFx.P('upd');
  TDirectory.CreateDirectory(Uo);
  TFile.Copy(TPath.Combine(pO, 'iBINALL.PAS'), TPath.Combine(Uo, 'iBINALL.PAS'));
  var Old: string:= TRegEx.Replace(Without(Without(pU, '18'), '19'), MIC_USES_TAIL, ';', [roIgnoreCase]);
  TT10.WriteText(TPath.Combine(Uo, 'uBINALL.PAS'), Old);
  var R: TOrmRun:= TT10.Run(pFx, ['repo', 'update-orm', '--repo', pRp, '--code-dir', Uo, '--table', 'BINALL', '--no-backup', '--apply']);
  var Un: string:= TT10.ReadText(TPath.Combine(Uo, 'uBINALL.PAS'));
  pRec.Add(C_U1A, (R.Code = 0) and (pR18 <> '') and (pR19 <> '') and (not C4Rx(Old, 'DB-RAD 1[89]')) and (not C4Rx(Old, 'uMicBinaryStream')) and  // dl:ok boolean-expression-complexity@1670 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    (Rg(Un, '18') = pR18) and (Rg(Un, '19') = pR19), R.Out);
  pRec.Add(C_U1B, C4Rx(Un, USES_RX));
  var Back: string:= Without(Without(Un, '18'), '19').Replace(', uMicBinaryStream;', ';');
  pRec.Add(C_U1C, C4Rx(Un, 'DB-RAD 19') and (Back = Old));
  TT10.SecondUpdateCheck(pFx, pRec, C_U2, pRp, Uo, 'BINALL');
  // U3: the ORM3 hand prototype
  var Up: string:= pFx.P('proto');
  TDirectory.CreateDirectory(Up);
  TFile.Copy(TPath.Combine(pO, 'iBINALL.PAS'), TPath.Combine(Up, 'iBINALL.PAS'));
  var Proto: string:= TT10.ReplaceEach(Old, '(?m)^(\s*procedure AssignTo\(\w+: TPersistent\); override;\r\n)',
    function(pM: TMatch): string
    begin
      Result:= pM.Groups[1].Value + '{$REGION ''MicStream prototype -- hand-written, not DB-RAD''}'#13#10 +
        '     procedure BinWrite(AWriter: TMicBinaryWriter); override;'#13#10'     procedure BinRead(AReader: TMicBinaryReader); override;'#13#10 +
        '{$ENDREGION ''MicStream prototype -- hand-written, not DB-RAD''}'#13#10;
    end);
  TT10.WriteText(TPath.Combine(Up, 'uBINALL.PAS'), Proto);
  R:= TT10.Run(pFx, ['repo', 'update-orm', '--repo', pRp, '--code-dir', Up, '--table', 'BINALL', '--no-backup', '--apply']);
  var Pn: string:= TT10.ReadText(TPath.Combine(Up, 'uBINALL.PAS'));
  pRec.Add(C_U3, (R.Code = 0) and C4Rx(Proto, 'MicStream prototype') and (not C4Rx(Pn, 'DB-RAD 1[89]')) and (Pn = Proto) and
    C4Rx(R.Out, 'regions 18 / 19 not inserted: the class declares its own BinWrite / BinRead'), R.Out);
  // U6a / U6b: a comment, then a directive in the uses clause
  var Uc: string:= pFx.P('comment');
  TDirectory.CreateDirectory(Uc);
  TFile.Copy(TPath.Combine(pO, 'iBINALL.PAS'), TPath.Combine(Uc, 'iBINALL.PAS'));
  var OldC: string:= InsertAfterUses(Old, '  //MscTypes,');  // dl:ok duplicate-code@5734 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  TT10.WriteText(TPath.Combine(Uc, 'uBINALL.PAS'), OldC);
  R:= TT10.Run(pFx, ['repo', 'update-orm', '--repo', pRp, '--code-dir', Uc, '--table', 'BINALL', '--no-backup', '--apply']);
  var Nc: string:= TT10.ReadText(TPath.Combine(Uc, 'uBINALL.PAS'));
  pRec.Add(C_U6A, (R.Code = 0) and C4Rx(OldC, '//MscTypes') and (Rg(Nc, '19') = pR19) and
    (Without(Without(Nc, '18'), '19').Replace(', uMicBinaryStream;', ';') = OldC), R.Out);
  var Ud: string:= pFx.P('ifdef');
  TDirectory.CreateDirectory(Ud);
  TFile.Copy(TPath.Combine(pO, 'iBINALL.PAS'), TPath.Combine(Ud, 'iBINALL.PAS'));
  var OldD: string:= InsertAfterUses(Old, '  {$IFDEF DEBUG}FastMM4,{$ENDIF}');  // dl:ok duplicate-code@32d4 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  TT10.WriteText(TPath.Combine(Ud, 'uBINALL.PAS'), OldD);
  R:= TT10.Run(pFx, ['repo', 'update-orm', '--repo', pRp, '--code-dir', Ud, '--table', 'BINALL', '--no-backup', '--apply']);
  var Nd: string:= TT10.ReadText(TPath.Combine(Ud, 'uBINALL.PAS'));
  pRec.Add(C_U6B, (R.Code = 0) and C4Rx(OldD, 'IFDEF DEBUG') and (Nd = OldD) and
    C4Rx(R.Out, 'regions 18 / 19 not inserted: no uses clause without a directive or a path'),
    'code=' + R.Code.ToString + ' ifdef=' + C4Rx(OldD, 'IFDEF DEBUG').ToString + ' eq=' + (Nd = OldD).ToString + ' lens=' + Length(Nd).ToString + '/' + Length(OldD).ToString);
  // U4: stale bodies (the generated body with its last line missing)
  var Us: string:= pFx.P('stale');
  TDirectory.CreateDirectory(Us);
  TFile.Copy(TPath.Combine(pO, 'iBINALL.PAS'), TPath.Combine(Us, 'iBINALL.PAS'));
  var Stale: string:= StaleBody(StaleBody(pU, '18'), '19');
  TT10.WriteText(TPath.Combine(Us, 'uBINALL.PAS'), Stale);
  R:= TT10.Run(pFx, ['repo', 'update-orm', '--repo', pRp, '--code-dir', Us, '--table', 'BINALL', '--no-backup', '--apply']);
  var Sn: string:= TT10.ReadText(TPath.Combine(Us, 'uBINALL.PAS'));
  pRec.Add(C_U4, (R.Code = 0) and (Rg(Stale, '18') <> pR18) and (Rg(Stale, '19') <> pR19) and (Rg(Sn, '18') = pR18) and (Rg(Sn, '19') = pR19), R.Out);
  // U5: an enumeration table from before 1.65
  var U5: string:= pFx.P('pre165');
  TDirectory.CreateDirectory(U5);
  TFile.Copy(TPath.Combine(pO, 'iEN.PAS'), TPath.Combine(U5, 'iEN.PAS'));
  var Old5: string:= TRegEx.Replace(Without(Without(Without(Without(pUe, '16'), '17'), '18'), '19'), MIC_USES_TAIL, ';', [roIgnoreCase]);  // dl:ok duplicate-code@1f30 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  TT10.WriteText(TPath.Combine(U5, 'uEN.PAS'), Old5);
  R:= TT10.Run(pFx, ['repo', 'update-orm', '--repo', pRp, '--code-dir', U5, '--table', 'EN', '--no-backup', '--apply']);
  var N5: string:= TT10.ReadText(TPath.Combine(U5, 'uEN.PAS'));
  pRec.Add(C_U5, (R.Code = 0) and (Rg(N5, '19') <> '') and (not C4Rx(Old5, 'DB-RAD 1[6-9]')) and (Rg(N5, '16') = Rg(pUe, '16')) and  // dl:ok boolean-expression-complexity@3357 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    (Rg(N5, '17') = Rg(pUe, '17')) and (Rg(N5, '18') = Rg(pUe, '18')) and (Rg(N5, '19') = Rg(pUe, '19')), R.Out);
end;

procedure CompileChecks(pRec: TC4Rec; pFx: TC4Fx; const pO, pStubs: string);  // dl:ok data-clump@ea5d -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: the same argument group is the runner command line, repeated per scenario
begin
  var Bin: string:= pFx.P('bin');
  TDirectory.CreateDirectory(Bin);
  var B: TDLProcResult:= TT4e10.GatedBat(pFx.Work, 'compile.bat', ['dcc64 -B -Q -NU"' + Bin + '" -E"' + Bin + '" -U"' + pStubs + ';' + pO +
    '" -NSSystem;Winapi;System.Win;Data;Vcl "' + TPath.Combine(pStubs, 'OrmBinRun.dpr') + '"']);
  var Built: Boolean:= C4Rx(B.StdOut, 'BUILD_EXITCODE=0');
  var Errs: string:= '';
  var Gmsg: Integer:= 0;
  for var L: string in TT4e10.Lines(B.StdOut) do
  begin
    if C4Rx(L, 'Error|Fatal') and (Length(Errs) < 600) then  // dl:ok magic-literal@6bb4, large-magic-number@6bb4 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      Errs:= Errs + L + ' | ';
    if C4Rx(L, 'u(BINALL|EN)\.pas\(\d+\).*(Hint|Warning)') then
      Inc(Gmsg);
  end;
  pRec.Add(C_R1A, Built, Errs);
  pRec.Add(C_R1B, Built and (Gmsg = 0), Gmsg.ToString + ' hint/warning lines');
  var Exe: string:= TPath.Combine(Bin, 'OrmBinRun.exe');
  if TFile.Exists(Exe) then
  begin
    var Rn: TDLProcResult:= TDLProcess.Run(Exe, [], Bin);
    var Sum: Integer:= 0;
    for var L: string in TT4e10.Lines(Rn.Both) do
      if L.Trim = 'SUMMARY pass=9 fail=0' then
        Inc(Sum);
    pRec.Add(C_R2, Sum = 1, TT4e10.Tail(Rn.Both, 4));  // dl:ok magic-literal@c50f -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  end
  else
    pRec.Add(C_R2, False, 'OrmBinRun built: ' + Exe);
end;

procedure TDLT4e10V166OrmT2ATest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e10ormt2a');
  var Mine: TArray<string>:= Ids;
  try
    try
      var Stubs: string:= TDLPaths.Repo('tests\fieldrepo\ormgen');
      var Rp: string:= TT10.MakeRepo(Fx, CellRows, FIELD_ROWS, STAMP);
      var O: string:= Fx.P('orm');
      TDirectory.CreateDirectory(O);
      var U, Ue, R18, R19: string;
      GenerateChecks(FRec, Fx, Rp, O, Stubs, U, Ue, R18, R19);
      UpdateChecks(FRec, Fx, Rp, O, U, Ue, R18, R19);
      CompileChecks(FRec, Fx, O, Stubs);
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Mine, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e10V166OrmT2ATest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V166OrmT2ATest.TT4e10OrmT2ACheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10OrmT2ACheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V166OrmT2ATest);

end.
