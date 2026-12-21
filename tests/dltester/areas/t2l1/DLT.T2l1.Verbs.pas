unit DLT.T2l1.Verbs;

/// <summary>Twins of the 1.56 verb runners run_v156_IDXU, G51 and GLYPH: outline / usages / find-callers / sql output shapes, import-coverage with ask risk (hand-computed scores plus positive controls), and the documented --glyph-stitch switch.</summary>
/// <remarks>Same expectations as the runners; stdout only where the runners discard stderr. Partial: the G51 -ExpectRed base-engine mode and the G9 behaviour control of GLYPH (run_convert_glyph_strip.ps1 is a separate runner) have no twin. Category t2l1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_IDXU.ps1 twin: outline lists REGION pairs, usages --width wide prints site rows, find-callers marks read/write, sql keeps the ampersand.</summary>
  [TestFixture]
  [Category('t2l1')]
  TDLT2l1IdxuTest = class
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
    procedure L1IdxuCheck(const pId: string);
  end;

  /// <summary>run_v156_G51.ps1 twin (GREEN mode): import-coverage counts and sidecar, ask risk scores against the hand table, four positive controls.</summary>
  [TestFixture]
  [Category('t2l1')]
  TDLT2l1G51Test = class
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
    procedure L1G51Check(const pId: string);
  end;

  /// <summary>run_v156_GLYPH.ps1 twin (without the G9 behaviour control): --glyph-stitch is advertised by info, described by --help, README, AI-USAGE, and carried by a registry entry with its wiki page.</summary>
  [TestFixture]
  [Category('t2l1')]
  TDLT2l1GlyphTest = class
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
    procedure L1GlyphCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.TwinKit;

type
  /// <summary>One routine row of risk.csv.</summary>
  TRiskRow = record
    Rank: Integer;
    Routine: string;
    Score: Double;
  end;

  /// <summary>One expected row of the hand-computed risk table.</summary>
  TRiskWant = record
    Name: string;
    Score: Double;
  end;

const
  IdxuRegionOneFrom = 16;
  IdxuRegionOneTo = 22;
  IdxuRegionTwoFrom = 24;
  IdxuRegionTwoTo = 29;
  IdxuMinSites = 4;
  IdxuWriteSites = 2;
  IdxuReadSites = 2;
  G51Records = 5;
  G51Matched = 3;
  G51UnmatchedRecords = 2;
  G51ScoreEps = 0.001;
  G51BranchyScore = 42.0;
  G51MiddlingScore = 12.192;
  G51UntrackedScore = 6.0;
  G51SimpleScore = 1.0;
  G51MiddlingNoCov = 20.0;
  G51NotAReportExit = 2;
  GlyphDescription = '--glyph-stitch\s*\(OFF by default[^)]*G\[I/N\]';

/// <summary>Parses the first JSON value (object or array) found in a text that may start with other lines; nil when there is none.</summary>
/// <param name="pText">Engine output.</param>
/// <returns>The parsed value; the caller frees it.</returns>
function ParseAny(const pText: string): TJSONValue;
begin
  var A: Integer:= pText.IndexOf('{');
  var B: Integer:= pText.IndexOf('[');
  if (A < 0) or ((B >= 0) and (B < A)) then
    A:= B;
  Result:= (if A < 0 then nil else TJSONObject.ParseJSONValue(pText.Substring(A)));
end;

/// <summary>The rows of one kind of an outline answer, which is either a bare array or an object with an items array.</summary>
function KindRows(pJ: TJSONValue; const pKind: string): TArray<TJSONObject>;
begin
  Result:= nil;
  var Arr: TJSONValue:= pJ;
  if pJ is TJSONObject then
    Arr:= pJ.FindValue('items');
  if Arr is TJSONArray then
    for var V: TJSONValue in TJSONArray(Arr) do
      if (V is TJSONObject) and (C4Str(V, 'kind') = pKind) then
        Result:= Result + [TJSONObject(V)];
end;

/// <summary>One expected row of the risk table.</summary>
function Wnt(const pName: string; pScore: Double): TRiskWant;
begin
  Result.Name:= pName;
  Result.Score:= pScore;
end;

/// <summary>The text of a JSON value at a dotted path; empty when it is missing.</summary>
function JVal(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if V <> nil then
    Result:= V.Value;
end;

/// <summary>Number of lines of a text that match a regular expression.</summary>
function LinesMatching(const pText, pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, pPattern) then
      Inc(Result);
end;

procedure TDLT2l1IdxuTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2lidxu');
  try
    Fx.Put('fx\uIdxu.pas',
      'unit uIdxu;'#10#10'interface'#10#10'type'#10'  TFoo = class'#10'  private'#10'    fData: Integer;'#10'  public'#10 +
      '    procedure Run;'#10'    function Get: Integer;'#10'  end;'#10#10'implementation'#10#10 +
      '{$REGION ''DB-RAD 1 hash=aa11''}'#10'procedure TFoo.Run;'#10'begin'#10'  fData := 1;'#10'  fData := fData + 1;'#10'end;'#10'{$ENDREGION}'#10#10 +
      '{$REGION ''DB-RAD 2 hash=bb22''}'#10'function TFoo.Get: Integer;'#10'begin'#10'  Result := fData;'#10'end;'#10'{$ENDREGION}'#10#10'end.'#10);
    var Pas: string:= Fx.P('fx\uIdxu.pas');
    FRec.Add('indexed', TTwinKit.Eng(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]).ExitCode = 0, 'the fixture did not index');

    // 1 outline regions
    var Regions: TArray<TJSONObject>;
    var O: TJSONValue:= ParseAny(TTwinKit.Eng(Fx, ['outline', '--in', Pas, '--db', Fx.Db, '--json']).StdOut);
    try
      Regions:= KindRows(O, 'region');
      FRec.Add('regions', Length(Regions) = 2, 'outline region rows: ' + IntToStr(Length(Regions)));
      FRec.Add('region1', (Length(Regions) = 2) and (C4Int(Regions[0], 'line') = IdxuRegionOneFrom) and (C4Int(Regions[0], 'end_line') = IdxuRegionOneTo) and (C4Str(Regions[0], 'name') = 'DB-RAD 1 hash=aa11'), 'region 1 id or span');
      FRec.Add('region2', (Length(Regions) = 2) and (C4Int(Regions[1], 'line') = IdxuRegionTwoFrom) and (C4Int(Regions[1], 'end_line') = IdxuRegionTwoTo), 'region 2 span');
    finally
      O.Free;
    end;
    var Txt: string:= TTwinKit.Eng(Fx, ['outline', '--in', Pas, '--db', Fx.Db]).StdOut;
    FRec.Add('outline text', C4Rx(Txt, 'region\s+DB-RAD 1 hash=aa11\s+16-22'), 'the text outline has no region row');

    // 2 usages wide
    var Want: Integer:= -1;
    var U: TJSONValue:= ParseAny(TTwinKit.Eng(Fx, ['usages', '--name', 'fData', '--width', 'wide', '--db', Fx.Db, '--json']).StdOut);
    try
      if U <> nil then
        Want:= C4Len(U, 'reads') + C4Len(U, 'writes');
    finally
      U.Free;
    end;
    var SiteRx: string:= '^\s+(reads|writes|calls)\s+\S+:\d+:\d+';
    var Sites: Integer:= LinesMatching(TTwinKit.Eng(Fx, ['usages', '--name', 'fData', '--width', 'wide', '--db', Fx.Db]).StdOut, SiteRx);
    FRec.Add('usages wide', (Want >= IdxuMinSites) and (Sites = Want), 'site rows ' + IntToStr(Sites) + ' json count ' + IntToStr(Want));
    var Narrow: Integer:= LinesMatching(TTwinKit.Eng(Fx, ['usages', '--name', 'fData', '--width', 'narrow', '--db', Fx.Db]).StdOut, SiteRx);
    FRec.Add('control narrow', Narrow = 0, 'narrow prints site rows: ' + IntToStr(Narrow));

    // 3 find-callers read/write
    var Fc: string:= TTwinKit.Eng(Fx, ['query', 'find-callers', '--name', 'fData', '--db', Fx.Db]).StdOut;
    var Wr: Integer:= LinesMatching(Fc, ':\d+:\d+\s+fData.*\[write\]');
    var Rd: Integer:= LinesMatching(Fc, ':\d+:\d+\s+fData.*\[read\]');
    FRec.Add('find-callers write', Wr = IdxuWriteSites, 'write sites: ' + IntToStr(Wr));
    FRec.Add('find-callers read', Rd = IdxuReadSites, 'read sites: ' + IntToStr(Rd));

    // 4 sql ampersand
    FRec.Add('sql ampersand', TTwinKit.Eng(Fx, ['sql', '--db', Fx.Db, '--query', 'select ''&a'' as x']).StdOut.Contains('&a'), 'sql --query lost the ampersand');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2l1IdxuTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2l1IdxuTest.L1IdxuCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>Splits one CSV line on commas, honouring double quotes.</summary>
function SplitCsv(const pLine: string): TArray<string>;
begin
  Result:= nil;
  var Cur: TStringBuilder:= TStringBuilder.Create;
  try
    var InQ: Boolean:= False;
    for var C: Char in pLine do
      if C = '"' then
        InQ:= not InQ
      else if (C = ',') and not InQ then
      begin
        Result:= Result + [Cur.ToString];
        Cur.Clear;
      end
      else
        Cur.Append(C);
    Result:= Result + [Cur.ToString];
  finally
    Cur.Free;
  end;
end;

/// <summary>The newest file of that name below a folder; empty when there is none.</summary>
function Newest(const pDir, pName: string): string;
begin
  Result:= '';
  if not TDirectory.Exists(pDir) then
    Exit;
  var T: TDateTime:= 0;
  for var F: string in TDirectory.GetFiles(pDir, pName, TSearchOption.soAllDirectories) do
    if (Result = '') or (TFile.GetLastWriteTime(F) >= T) then
    begin
      Result:= F;
      T:= TFile.GetLastWriteTime(F);
    end;
end;

/// <summary>Rows of the newest risk.csv below a folder.</summary>
function ReadRisk(const pOut: string): TArray<TRiskRow>;
begin
  Result:= nil;
  var Csv: string:= Newest(pOut, 'risk.csv');
  if Csv = '' then
    Exit;
  var Lines: TArray<string>:= TFile.ReadAllLines(Csv);
  if Length(Lines) < 2 then
    Exit;
  var Head: TArray<string>:= SplitCsv(Lines[0]);
  var IRank: Integer:= -1;
  var IRout: Integer:= -1;
  var IScore: Integer:= -1;
  for var K: Integer:= 0 to High(Head) do
    if SameText(Head[K], 'rank') then
      IRank:= K
    else if SameText(Head[K], 'routine') then
      IRout:= K
    else if SameText(Head[K], 'score') then
      IScore:= K;
  if (IRout < 0) or (IScore < 0) then
    Exit;
  for var N: Integer:= 1 to High(Lines) do
    if Lines[N].Trim <> '' then
    begin
      var Cells: TArray<string>:= SplitCsv(Lines[N]);
      var R: TRiskRow;
      R.Rank:= (if InRange(IRank, 0, High(Cells)) then StrToIntDef(Cells[IRank], 0) else N);
      R.Routine:= Cells[IRout];
      R.Score:= StrToFloatDef(Cells[IScore], -1, TFormatSettings.Invariant);
      Result:= Result + [R];
    end;
end;

/// <summary>The part of a routine name after the last dot.</summary>
function ShortName(const pName: string): string;
begin
  Result:= pName.Substring(pName.LastIndexOf('.') + 1);
end;

/// <summary>The rows equal the wanted names, in order, with scores to 0.001 (the runner's Scores-Match).</summary>
function ScoresMatch(const pRows: TArray<TRiskRow>; const pWant: TArray<TRiskWant>): Boolean;
begin
  Result:= Length(pRows) = Length(pWant);
  if not Result then
    Exit;
  for var I: Integer:= 0 to High(pWant) do
    if (ShortName(pRows[I].Routine) <> pWant[I].Name) or (Abs(pRows[I].Score - pWant[I].Score) > G51ScoreEps) then
      Exit(False);
end;

/// <summary>The rows as "rank:routine=score" text for a failure detail.</summary>
function RowsText(const pRows: TArray<TRiskRow>): string;
begin
  var Parts: TArray<string>:= nil;
  for var R: TRiskRow in pRows do
    Parts:= Parts + [Format(' %d:%s=%s', [R.Rank, R.Routine, FloatToStr(R.Score, TFormatSettings.Invariant)])];
  Result:= string.Join('', Parts);
end;

/// <summary>The row of a routine short name; Rank 0 when it is missing.</summary>
function RowOf(const pRows: TArray<TRiskRow>; const pName: string): TRiskRow;
begin
  Result.Rank:= 0;
  Result.Routine:= '';
  Result.Score:= 0;
  for var R: TRiskRow in pRows do
    if ShortName(R.Routine) = pName then
      Exit(R);
end;

procedure TDLT2l1G51Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2lg51');
  try
    Fx.CopyFixture('tests\fixtures\g51', 'g51');
    var Xml: string:= Fx.P('g51\coverage.xml');
    var Db: string:= Fx.P('g51.sqlite');
    TTwinKit.Eng(Fx, ['index', Fx.P('g51'), '--db', Db]);

    // import
    FRec.Add('import --in', TTwinKit.Eng(Fx, ['import-coverage', '--in', Xml, '--db', Db, '--json']).ExitCode = 0, 'the canonical --in spelling failed');
    var R: TDLRunResult:= TTwinKit.Eng(Fx, ['import-coverage', '--file', Xml, '--db', Db, '--json']);
    FRec.Add('import exit', R.ExitCode = 0, R.Both);
    var J: TJSONValue:= ParseAny(R.StdOut);
    try
      FRec.Add('import counts', (JVal(J, 'records') = IntToStr(G51Records)) and (JVal(J, 'matched') = IntToStr(G51Matched)) and (JVal(J, 'unmatched_records') = IntToStr(G51UnmatchedRecords)) and (JVal(J, 'indexed_routines_without_record') = '1'), R.StdOut);
      FRec.Add('unmatched file', TTwinKit.Has(C4Strs(J, 'unmatched_files'), 'Ghost.pas'), R.StdOut);
      var Rt: string:= TTwinKit.Join(C4Strs(J, 'unmatched_routines'));
      FRec.Add('unmatched records', C4Rx(Rt, 'TCalc\.Removed') and C4Rx(Rt, 'TGhost\.Boo'), Rt);
    finally
      J.Free;
    end;
    var Sc: string:= Db + '.coverage.json';
    var S: TJSONValue:= (if TFile.Exists(Sc) then ParseAny(TFile.ReadAllText(Sc)) else nil);
    try
      { v210: the sidecar is coverage/2 since N23 (359af57a5, line hits); coverage/1 is only still READ (as T4fs18, TAILS21B) }
    FRec.Add('sidecar', (S <> nil) and (JVal(S, 'schema') = 'coverage/2') and (C4Len(S, 'routines') = G51Records), 'the sidecar does not hold all records');
    finally
      S.Free;
    end;
    var T: string:= TTwinKit.Eng(Fx, ['import-coverage', '--file', Xml, '--db', Db]).Both;
    FRec.Add('text unmatched', C4Rx(T, 'file Ghost\.pas') and C4Rx(T, 'record Calc\.pas: TCalc\.Removed'), T);

    // risk
    var Want: TArray<TRiskWant>:= [
      Wnt('Branchy', G51BranchyScore), Wnt('Middling', G51MiddlingScore),
      Wnt('Untracked', G51UntrackedScore), Wnt('Simple', G51SimpleScore)];
    var A: TDLRunResult:= TTwinKit.Eng(Fx, ['ask', 'risk', '--target', 'project', '--db', Db, '--plain', '--out-root', Fx.P('r1')]);
    FRec.Add('risk exit', A.ExitCode = 0, A.Both);
    var Rows: TArray<TRiskRow>:= ReadRisk(Fx.P('r1'));
    FRec.Add('risk table', ScoresMatch(Rows, Want), RowsText(Rows));
    var M: TJSONValue:= (if Newest(Fx.P('r1'), 'meta.json') = '' then nil else ParseAny(TFile.ReadAllText(Newest(Fx.P('r1'), 'meta.json'))));
    try
      FRec.Add('risk meta', (JVal(M, 'emitter.Scored') = '4') and (JVal(M, 'emitter.WithCoverage') = '3') and (JVal(M, 'emitter.WithoutCoverage') = '1') and (JVal(M, 'emitter.CoverageImported') = 'true'), 'meta emitter');
    finally
      M.Free;
    end;
    var Bad: TArray<TRiskWant>:= Copy(Want);
    Bad[0].Score:= Bad[0].Score + 1;
    FRec.Add('PC-2 comparer', not ScoresMatch(Rows, Bad), 'the comparer accepts a table with one score changed by 1');

    // PC-1: cover the riskiest routine fully
    var Full: string:= Fx.P('cov-branchy-full.xml');
    TFile.WriteAllText(Full, TFile.ReadAllText(Xml).Replace('0% (0/8)', '100% (8/8)'), TUTF8Encoding.Create(False));
    var R2: TDLRunResult:= TTwinKit.Eng(Fx, ['import-coverage', '--file', Full, '--db', Db]);
    TTwinKit.Eng(Fx, ['ask', 'risk', '--target', 'project', '--db', Db, '--plain', '--out-root', Fx.P('r2')]);
    var Rows2: TArray<TRiskRow>:= ReadRisk(Fx.P('r2'));
    var B: TRiskRow:= RowOf(Rows2, 'Branchy');
    FRec.Add('PC-1 raised', (R2.ExitCode = 0) and (B.Rank > 1) and (Abs(B.Score - G51UntrackedScore) < G51ScoreEps) and (Length(Rows2) > 0) and (ShortName(Rows2[0].Routine) = 'Middling'), RowsText(Rows2));

    // PC-3: no sidecar
    var Db3: string:= Fx.P('g51-nocov.sqlite');
    TTwinKit.Eng(Fx, ['index', Fx.P('g51'), '--db', Db3]);
    TTwinKit.Eng(Fx, ['ask', 'risk', '--target', 'project', '--db', Db3, '--plain', '--out-root', Fx.P('r3')]);
    var Rows3: TArray<TRiskRow>:= ReadRisk(Fx.P('r3'));
    var Mid: TRiskRow:= RowOf(Rows3, 'Middling');
    var M3: TJSONValue:= (if Newest(Fx.P('r3'), 'meta.json') = '' then nil else ParseAny(TFile.ReadAllText(Newest(Fx.P('r3'), 'meta.json'))));
    try
      FRec.Add('PC-3 no import', (JVal(M3, 'emitter.CoverageImported') = 'false') and (JVal(M3, 'emitter.WithCoverage') = '0') and (Mid.Rank > 0) and (Abs(Mid.Score - G51MiddlingNoCov) < G51ScoreEps), RowsText(Rows3));
    finally
      M3.Free;
    end;

    // PC-4: not a report
    Fx.Put('not-a-report.xml', '<?xml version="1.0"?><project><name>x</name></project>');
    var R4: TDLRunResult:= TTwinKit.Eng(Fx, ['import-coverage', '--file', Fx.P('not-a-report.xml'), '--db', Db3]);
    FRec.Add('PC-4 refused', (R4.ExitCode = G51NotAReportExit) and not TFile.Exists(Db3 + '.coverage.json'), 'exit ' + IntToStr(R4.ExitCode) + ' ' + R4.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2l1G51Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2l1G51Test.L1G51Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>A verb's own help block: from its "drag-lint verb " line to the next "drag-lint " line.</summary>
function VerbBlock(const pHelp, pVerb: string): string;
begin
  var M: TMatch:= TRegEx.Match(pHelp, '^\s*drag-lint ' + TRegEx.Escape(pVerb) + ' .*?(?=^\s*drag-lint \S|\z)', [roMultiLine, roSingleLine]);
  Result:= M.Value;
end;

/// <summary>The flag name followed by its OFF-by-default meaning.</summary>
function HasDescription(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, GlyphDescription);
end;

procedure TDLT2l1GlyphTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2lglyph');
  try
    var Info: TJSONValue:= ParseAny(TTwinKit.Eng(Fx, ['info', '--json']).StdOut);
    try
      FRec.Add('G1 info', JVal(Info, 'capabilities.glyph_stitch') = 'true', 'capabilities.glyph_stitch = [' + JVal(Info, 'capabilities.glyph_stitch') + ']');
    finally
      Info.Free;
    end;
    var Help: string:= TTwinKit.Eng(Fx, ['--help']).Both;
    FRec.Add('G2 help apply', HasDescription(VerbBlock(Help, 'convert-apply')), 'convert-apply help does not describe --glyph-stitch');
    FRec.Add('G3 help validate', HasDescription(VerbBlock(Help, 'convert-validate')), 'convert-validate help does not describe --glyph-stitch');
    FRec.Add('G4 readme', TRegEx.IsMatch(TFile.ReadAllText(TDLPaths.Repo('README.md')), '--glyph-stitch` \(OFF by default'), 'README.md does not describe the flag');
    FRec.Add('G5 ai-usage', TRegEx.IsMatch(TFile.ReadAllText(TDLPaths.Repo('docs\AI-USAGE.md')), '--glyph-stitch` \(OFF by default'), 'AI-USAGE.md does not describe the flag');

    var Entry: TJSONValue:= nil;
    var EntryPath: string:= TDLPaths.Repo('features\entries\convert-glyph-stitch.json');
    if TFile.Exists(EntryPath) then
      Entry:= ParseAny(TFile.ReadAllText(EntryPath));
    try
      var Workflows: Integer:= 0;
      for var S: TJSONObject in (if Entry = nil then nil else C4Objs(Entry, 'surfaces')) do
        if C4Str(S, 'type') = 'workflow' then
          Inc(Workflows);
      var Asks: Integer:= 0;
      for var Q: TJSONObject in (if Entry = nil then nil else C4Objs(Entry, 'questions')) do
        if C4Rx(C4Str(Q, 'command'), '--glyph-stitch') then
          Inc(Asks);
      FRec.Add('G6 registry', (Entry <> nil) and (JVal(Entry, 'id') = 'convert-glyph-stitch') and (Workflows = 1) and (Asks >= 1), 'registry entry convert-glyph-stitch is missing or incomplete');
      var Doc: string:= JVal(Entry, 'surfaces[0].doc');
      FRec.Add('G7 wiki', (Entry <> nil) and TFile.Exists(TDLPaths.Repo('docs\wiki\' + JVal(Entry, 'wikiPage') + '.md')) and (Doc <> '') and TFile.Exists(TDLPaths.Repo(Doc)), 'wiki page or surface doc missing');
    finally
      Entry.Free;
    end;
    FRec.Add('G8 control', not HasDescription('  drag-lint convert-apply --unit <F.pas> --rules <file> [--glyph-stitch] [--apply]   (rewrites the five surfaces)'), 'the matcher accepts a usage-line-only text');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2l1GlyphTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2l1GlyphTest.L1GlyphCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('L1IdxuCheck', ['indexed', 'regions', 'region1', 'region2', 'outline text', 'usages wide', 'control narrow', 'find-callers write', 'find-callers read', 'sql ampersand']);
  TC4Registry.Add('L1G51Check', ['import --in', 'import exit', 'import counts', 'unmatched file', 'unmatched records', 'sidecar', 'text unmatched', 'risk exit', 'risk table', 'risk meta', 'PC-2 comparer', 'PC-1 raised', 'PC-3 no import', 'PC-4 refused']);
  TC4Registry.Add('L1GlyphCheck', ['G1 info', 'G2 help apply', 'G3 help validate', 'G4 readme', 'G5 ai-usage', 'G6 registry', 'G7 wiki', 'G8 control']);
  TDUnitX.RegisterTestFixture(TDLT2l1IdxuTest);
  TDUnitX.RegisterTestFixture(TDLT2l1G51Test);
  TDUnitX.RegisterTestFixture(TDLT2l1GlyphTest);

end.
