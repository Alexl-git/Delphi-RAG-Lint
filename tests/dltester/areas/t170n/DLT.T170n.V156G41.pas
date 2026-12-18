unit DLT.T170n.V156G41;

/// <summary>Twin of run_v156_G41.ps1 (lane G41, 1.56): `ask hotspots` (G-41), the size / complexity treemap. Fixture tests\fixtures\g41 (HA: 40 lines, cc 25, the
/// hotspot; HC: 27 lines, cc 12; HB: 18 lines, cc 3) indexed into a scratch DB. The tiles are read from the .dot (label lines / cc, fill, width x height), the
/// meta.json emitter block and hotspots_metrics.csv; --cap 2 keeps the two largest units. POSITIVE CONTROLS: PC-2 the pin comparer rejects a wrong table; PC-1 a
/// variant fixture moves the hotspot; PC-3 a variant where HB grows to 200 lines changes the area order.</summary>
/// <remarks>All 14 checks of the runner's GREEN run, one test case each (the ids are the runner's messages). The runner's -ExpectRed mode (BASE engine refuses the
/// question) is not part of the battery run and is not ported. Scratch folders only; DRAGLINT_DOT is inherited from the test environment. Spawned engine.
/// Category t170n.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_G41.ps1 twin.</summary>
  [TestFixture]
  [Category('t170n')]
  TDLT170nV156G41Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V156G41Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

type
  /// <summary>One tile of the treemap .dot.</summary>
  TTile = record
    Lines: Integer;
    Cc: Integer;
    Fill: string;
    Area: Double;
  end;

  TTiles = TDictionary<string, TTile>;

/// <summary>Newest file under a folder whose name matches a mask ('' when none) -- the runner's Newest.</summary>
function Newest(const pOut, pMask: string): string;
begin
  Result:= '';
  if not TDirectory.Exists(pOut) then
    Exit;
  var Best: TDateTime:= 0;
  for var F: string in TDirectory.GetFiles(pOut, pMask, TSearchOption.soAllDirectories) do
    if (Result = '') or (TFile.GetLastWriteTime(F) >= Best) then
    begin
      Result:= F;
      Best:= TFile.GetLastWriteTime(F);
    end;
end;

function Ask(pFx: TC4Fx; const pDb, pOut: string; const pExtra: array of string; out pCode: Integer): string;
begin
  var A: TArray<string>:= ['ask', 'hotspots', '--target', 'project', '--db', pDb, '--plain', '--out-root', pOut];
  for var S: string in pExtra do
    A:= A + [S];
  var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, A, pFx.Work, 600000);  // dl:ok large-magic-number@1980, magic-literal@1980 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
  pCode:= R.ExitCode;
  Result:= R.Both;
end;

procedure IndexFixture(pFx: TC4Fx; const pDir, pDb: string);
begin
  var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', pDir, '--db', pDb], pFx.Work, 600000);  // dl:ok large-magic-number@bc0b, magic-literal@bc0b -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
  if R.ExitCode <> 0 then
    raise EInvalidOpException.Create('index failed: ' + R.Both);
end;

/// <summary>The unit -> tile table read from the newest .dot of a folder (the caller frees it).</summary>
function ReadTiles(const pOut: string): TTiles;
begin
  Result:= TTiles.Create;
  var Dot: string:= Newest(pOut, '*.dot');
  if Dot = '' then
    Exit;
  var Rx: string:= '(?m)^\s*u\d+ \[label="(\w+)\\n(\d+) lines  cc (\d+)", fillcolor="(#\w+)", width=([\d.]+), height=([\d.]+)';
  for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(Dot), Rx) do
  begin
    var T: TTile;
    T.Lines:= StrToInt(M.Groups[2].Value);
    T.Cc:= StrToInt(M.Groups[3].Value);
    T.Fill:= M.Groups[4].Value;
    T.Area:= StrToFloat(M.Groups[5].Value, TFormatSettings.Invariant) * StrToFloat(M.Groups[6].Value, TFormatSettings.Invariant);
    Result.AddOrSetValue(M.Groups[1].Value, T);
  end;
end;

function SamePins(pGot, pExp: TTiles): Boolean;
begin
  Result:= False;
  if pGot.Count <> pExp.Count then
    Exit;
  for var K: string in pExp.Keys do
  begin
    var G: TTile;
    if not pGot.TryGetValue(K, G) then
      Exit;
    var E: TTile:= pExp[K];
    if (G.Lines <> E.Lines) or (G.Cc <> E.Cc) or (G.Fill <> E.Fill) then
      Exit;
  end;
  Result:= True;
end;

function AreaOrder(pTiles: TTiles): string;
begin
  var Names: TArray<string>:= pTiles.Keys.ToArray;
  TArray.Sort<string>(Names, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareValue(pTiles[pB].Area, pTiles[pA].Area);
    end));
  Result:= string.Join('>', Names);
end;

function TilesText(pTiles: TTiles): string;
begin
  Result:= '';
  for var K: string in pTiles.Keys do
    Result:= Result + (if Result = '' then '' else ' ') + K + '=' + IntToStr(pTiles[K].Lines) + '/' + IntToStr(pTiles[K].Cc) + '/' + pTiles[K].Fill;
end;

/// <summary>The meta.json emitter block of the newest meta.json of a folder (the caller frees the parsed document through pDoc).</summary>
function EmitterOf(const pOut: string; out pDoc: TJSONValue): TJSONObject;
begin
  Result:= nil;
  pDoc:= nil;
  var M: string:= Newest(pOut, 'meta.json');
  if M = '' then
    Exit;
  pDoc:= TJSONObject.ParseJSONValue(TFile.ReadAllText(M));
  if pDoc <> nil then
    Result:= pDoc.FindValue('emitter') as TJSONObject;
end;

function EmInt(pE: TJSONObject; const pKey: string): Integer;
begin
  Result:= -1;
  if (pE <> nil) and (pE.GetValue(pKey) <> nil) then
    Result:= StrToIntDef(pE.GetValue(pKey).Value, -1);
end;

/// <summary>Splits one CSV line (quoted fields, doubled quotes) into its fields.</summary>
function CsvFields(const pLine: string): TArray<string>;
begin
  Result:= nil;
  var Cur: TStringBuilder:= TStringBuilder.Create;
  try
    var InQ: Boolean:= False;
    var I: Integer:= 1;
    while I <= Length(pLine) do
    begin
      var C: Char:= pLine[I];
      if InQ then
      begin
        if (C = '"') and (I < Length(pLine)) and (pLine[I + 1] = '"') then
        begin
          Cur.Append('"');
          Inc(I);
        end
        else if C = '"' then
          InQ:= False
        else
          Cur.Append(C);
      end
      else if C = '"' then
        InQ:= True
      else if C = ',' then
      begin
        Result:= Result + [Cur.ToString];
        Cur.Clear;
      end
      else
        Cur.Append(C);
      Inc(I);
    end;
    Result:= Result + [Cur.ToString];
  finally
    Cur.Free;
  end;
end;
/// <summary>The rows of hotspots_metrics.csv of a folder as column-name -> value dictionaries (the caller frees each).</summary>
function CsvRows(const pOut: string): TObjectList<TDictionary<string, string>>;
begin
  Result:= TObjectList<TDictionary<string, string>>.Create(True);
  var P: string:= Newest(pOut, 'hotspots_metrics.csv');
  if P = '' then
    Exit;
  var Ls: TArray<string>:= TFile.ReadAllLines(P);
  if Length(Ls) = 0 then
    Exit;
  var H: TArray<string>:= CsvFields(Ls[0]);
  for var I: Integer:= 1 to High(Ls) do
  begin
    if Ls[I].Trim = '' then
      Continue;
    var F: TArray<string>:= CsvFields(Ls[I]);
    var D: TDictionary<string, string>:= TDictionary<string, string>.Create;
    for var J: Integer:= 0 to High(H) do
      D.AddOrSetValue(H[J], (if J <= High(F) then F[J] else ''));
    Result.Add(D);
  end;
end;

function CsvGet(pRow: TDictionary<string, string>; const pCol: string): string;
begin
  if not pRow.TryGetValue(pCol, Result) then
    Result:= '';
end;

/// <summary>The runner's Gen-Unit: a unit with one routine holding pIfs ifs, then pPad comment lines.</summary>
procedure GenUnit(const pDir, pName: string; pIfs, pPad: Integer);
begin
  var L: TArray<string>:= ['unit ' + pName + ';', '', 'interface', '', 'procedure Work' + pName + '(A: Integer);', '', 'implementation', '',
    'procedure Work' + pName + '(A: Integer);', 'var', '  N: Integer;', 'begin', '  N:= 0;'];
  for var I: Integer:= 1 to pIfs do
    L:= L + ['  if A = ' + IntToStr(I) + ' then Inc(N);'];
  L:= L + ['end;'];
  for var I: Integer:= 1 to pPad do
    L:= L + ['// pad ' + IntToStr(I)];
  L:= L + ['', 'end.'];
  TFile.WriteAllText(TPath.Combine(pDir, pName + '.pas'), string.Join(#13#10, L) + #13#10, TEncoding.ASCII);
end;

/// <summary>Copies the fixture's .pas files into a new folder of the scratch tree.</summary>
function NewVariant(pFx: TC4Fx; const pFxDir, pName: string): string;
begin
  Result:= pFx.P(pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in TDirectory.GetFiles(pFxDir, '*.pas') do
    TFile.Copy(F, TPath.Combine(Result, ExtractFileName(F)), True);
end;

function Tile(pLines, pCc: Integer; const pFill: string): TTile;
begin
  Result.Lines:= pLines;
  Result.Cc:= pCc;
  Result.Fill:= pFill;
  Result.Area:= 0;
end;

procedure TDLT170nV156G41Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170ng41');
  var Want: TTiles:= TTiles.Create;
  var Got: TTiles:= nil;
  try
    var FxDir: string:= TDLPaths.Repo('tests\fixtures\g41');
    var Db: string:= Fx.P('g41.sqlite');
    IndexFixture(Fx, FxDir, Db);
    Want.Add('HA', Tile(40, 25, '#FBD9B5'));  // dl:ok large-magic-number@3880 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
    Want.Add('HC', Tile(27, 12, '#FFF4CC'));  // dl:ok large-magic-number@717e -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
    Want.Add('HB', Tile(18, 3, '#E2F1EF'));  // dl:ok large-magic-number@d46d -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
    for var U: string in Want.Keys do
      FRec.Add('fixture ' + U + ' is ' + IntToStr(Want[U].Lines) + ' lines on disk', Length(TFile.ReadAllLines(TPath.Combine(FxDir, U + '.pas'))) = Want[U].Lines);
    var O1: string:= Fx.P('h1');
    var Code: Integer;
    var Text: string:= Ask(Fx, Db, O1, [], Code);
    FRec.Add('hotspots exits 0', Code = 0, Text);
    Got:= ReadTiles(O1);
    FRec.Add('sizes, complexities and fills equal the pinned table', SamePins(Got, Want), TilesText(Got));
    FRec.Add('area order follows the sizes: HA>HC>HB', AreaOrder(Got) = 'HA>HC>HB', AreaOrder(Got));
    var Sum: Double:= 0;
    for var T: TTile in Got.Values do
      Sum:= Sum + T.Area;
    var Prop: Boolean:= True;
    for var U: string in Want.Keys do
    begin
      var Tl: TTile;
      if Got.TryGetValue(U, Tl) then
      begin
        var Share: Double:= Tl.Area / Sum;
        var Exp: Double:= Want[U].Lines / 85.0;  // dl:ok magic-literal@9d24 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
        if Abs(Share - Exp) / Exp > 0.15 then  // dl:ok magic-literal@3ba6 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
          Prop:= False;
      end;
    end;
    FRec.Add('areas are proportional to the line counts within 15 percent', Prop);
    var Doc: TJSONValue;
    var Em: TJSONObject:= EmitterOf(O1, Doc);
    try
      var Findings: string:= '';
      if (Em <> nil) and (Em.GetValue('Findings') <> nil) then
        Findings:= Em.GetValue('Findings').Value;
      FRec.Add('meta: Units=3, Hot=1, Hidden=0, Findings=not stored', (Em <> nil) and (EmInt(Em, 'Units') = 3) and (EmInt(Em, 'Hot') = 1) and  // dl:ok magic-literal@1611 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
        (EmInt(Em, 'Hidden') = 0) and (Findings = 'not stored'));
    finally
      Doc.Free;
    end;
    var DotPath: string:= Newest(O1, '*.dot');
    FRec.Add('the chart states that no findings are stored', (DotPath <> '') and TFile.ReadAllText(DotPath).Contains('no findings in this DB'));
    var Csv: TObjectList<TDictionary<string, string>>:= CsvRows(O1);
    try
      var CsvOk: Boolean:= False;
      for var Row: TDictionary<string, string> in Csv do
        if CsvGet(Row, 'unit') = 'HA' then
          CsvOk:= TRegEx.IsMatch(CsvGet(Row, 'hottest_routine'), 'WorkHA') and (StrToIntDef(CsvGet(Row, 'hottest_cyclomatic'), -1) = 25) and  // dl:ok large-magic-number@24de, magic-literal@24de -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
            (StrToIntDef(CsvGet(Row, 'cyclomatic_max'), -1) = 25);  // dl:ok large-magic-number@a300, magic-literal@a300 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
      FRec.Add('csv: HA hottest routine WorkHA with cyclomatic 25', CsvOk);
    finally
      Csv.Free;
    end;
    var O2: string:= Fx.P('h2');
    Ask(Fx, Db, O2, ['--cap', '2'], Code);
    var Em2: TJSONObject:= EmitterOf(O2, Doc);
    var Tiles2: TTiles:= ReadTiles(O2);
    try
      FRec.Add('--cap 2 draws the two largest units (HA, HC), Hidden=1', (Code = 0) and (Em2 <> nil) and (EmInt(Em2, 'Units') = 2) and (EmInt(Em2, 'Hidden') = 1) and
        (AreaOrder(Tiles2) = 'HA>HC'));
    finally
      Tiles2.Free;
      Doc.Free;
    end;
    var Bad: TTiles:= TTiles.Create;
    try
      for var U: string in Want.Keys do
        Bad.Add(U, Want[U]);
      Bad.AddOrSetValue('HA', Tile(40, 25, '#E2F1EF'));  // dl:ok large-magic-number@4a9b -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
      FRec.Add('PC-2 the pin comparer rejects the table with HA fill changed', not SamePins(Got, Bad));
    finally
      Bad.Free;
    end;
    var V1: string:= NewVariant(Fx, FxDir, 'fxv1');
    GenUnit(V1, 'HA', 2, 21);  // dl:ok large-magic-number@166d -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
    GenUnit(V1, 'HC', 30, 0);
    var DbV1: string:= Fx.P('g41v1.sqlite');
    IndexFixture(Fx, V1, DbV1);
    var O3: string:= Fx.P('h3');
    Ask(Fx, DbV1, O3, [], Code);
    var T3: TTiles:= ReadTiles(O3);
    var Csv3: TObjectList<TDictionary<string, string>>:= CsvRows(O3);
    try
      var Hottest: string:= '';
      var Best: Integer:= -1;
      for var Row: TDictionary<string, string> in Csv3 do
        if StrToIntDef(CsvGet(Row, 'cyclomatic_max'), -1) > Best then
        begin
          Best:= StrToIntDef(CsvGet(Row, 'cyclomatic_max'), -1);
          Hottest:= CsvGet(Row, 'unit');
        end;
      var Moved: Boolean:= T3.ContainsKey('HC') and T3.ContainsKey('HA') and (Hottest = 'HC');
      if Moved then
        Moved:= (T3['HC'].Cc = 31) and (T3['HC'].Fill = '#FBD9B5') and (T3['HA'].Fill = '#E2F1EF');  // dl:ok large-magic-number@f89b, magic-literal@f89b -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
      FRec.Add('PC-1 variant (HA 2 ifs, HC 30 ifs): the hottest unit is HC (cc 31, high fill), HA falls to the low fill', Moved, TilesText(T3));
    finally
      Csv3.Free;
      T3.Free;
    end;
    var V2: string:= NewVariant(Fx, FxDir, 'fxv2');
    GenUnit(V2, 'HB', 2, 182);  // dl:ok large-magic-number@2929 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
    var DbV2: string:= Fx.P('g41v2.sqlite');
    IndexFixture(Fx, V2, DbV2);
    var O4: string:= Fx.P('h4');
    Ask(Fx, DbV2, O4, [], Code);
    var T4: TTiles:= ReadTiles(O4);
    try
      FRec.Add('PC-3 variant (HB grows to 200 lines): HB has the largest area', AreaOrder(T4).StartsWith('HB>'), AreaOrder(T4));
    finally
      T4.Free;
    end;
  finally
    Got.Free;
    Want.Free;
    Fx.Free;
  end;
end;

procedure TDLT170nV156G41Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170nV156G41Test.T1V156G41Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V156G41Check', [
    'fixture HC is 27 lines on disk',
    'fixture HB is 18 lines on disk',
    'fixture HA is 40 lines on disk',
    'hotspots exits 0',
    'sizes, complexities and fills equal the pinned table',
    'area order follows the sizes: HA>HC>HB',
    'areas are proportional to the line counts within 15 percent',
    'meta: Units=3, Hot=1, Hidden=0, Findings=not stored',
    'the chart states that no findings are stored',
    'csv: HA hottest routine WorkHA with cyclomatic 25',
    '--cap 2 draws the two largest units (HA, HC), Hidden=1',
    'PC-2 the pin comparer rejects the table with HA fill changed',
    'PC-1 variant (HA 2 ifs, HC 30 ifs): the hottest unit is HC (cc 31, high fill), HA falls to the low fill',
    'PC-3 variant (HB grows to 200 lines): HB has the largest area']);
  TDUnitX.RegisterTestFixture(TDLT170nV156G41Test);

end.
