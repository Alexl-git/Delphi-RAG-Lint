unit DLT.T3s9.V165Ext165Res;

/// <summary>Twin of run_v165_EXT165_RES.ps1 (1.65 EXT165-RES X1-X5, X12): library bindings the resolver and the library oracle missed or got wrong. A stub library (tests\fixtures\v165-res\lib, indexed as the library store) and an app (RxUse.pas) are indexed; per statement the ref (member-access / index-access) must carry the expected refs.external_target (empty = unbound): X1 default property, X2 pointer cast / implicit dereference, X3 library cast followed by subscripts, X4 overloaded default array property (no first-overload guess), X5 subscript arity; plus controls and negative twins. X12 pins that refs.access_mode '?' and 'addr' fall back to member_accesses.mode in the `usages` buckets (modes fixture).</summary>
/// <remarks>46 runner checks -> 46 tests, 1:1: the three setup checks, the 33 "line N: label -> target" checks (the line number is looked up in the fixture text, as the runner does, so the ids follow the fixture), the X12 index check, 6 X12 access_mode/mode checks and 3 X12 usages checks. The library is the STUB built from the fixture, never a real library DB. The runner's default scratch folder is $env:TEMP\drag-lint-v165-res-PID; the twin works in a scratch folder under the run root. Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go; `sql --json --limit 0`, `usages --json`). Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_EXT165_RES.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V165Ext165ResTest = class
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
    procedure T1Ext165ResCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T3s9.Common;

type
  /// <summary>One entry of the runner's $want table.</summary>
  TWant = record
    Stmt: string;
    Kind: string;
    Name: string;
    Target: string;
    Label_: string;
  end;

  /// <summary>One X12 pair: statement, name, expected 'access_mode/mode'.</summary>
  TModePair = record
    Stmt: string;
    Name: string;
    Expected: string;
  end;

const
  FIX_REL = 'tests\fixtures\v165-res';
  ID_LIB = 'library stub indexes';
  ID_APP = 'project indexes against the stub library';
  ID_REFS = 'refs were read';
  ID_MODES = 'X12 modes fixture indexes';
  MEMBER = 'member-access';
  INDEX_ACCESS = 'index-access';
  WANT: array[0..32] of TWant = (
    (Stmt: 'L.Clear;'; Kind: MEMBER; Name: 'Clear'; Target: 'RxLib.TRxList.Clear'; Label_: 'CONTROL member on a library-typed parameter'),
    (Stmt: 'L[0].Run;'; Kind: INDEX_ACCESS; Name: 'L'; Target: 'RxLib.TRxList.Items'; Label_: 'X1 L[0] -> default property'),
    (Stmt: 'L[0].Run;'; Kind: MEMBER; Name: 'Run'; Target: 'RxLib.TRxItem.Run'; Label_: 'CONTROL L[0].Run'),
    (Stmt: 'H.Src.Lst[1].Run;'; Kind: INDEX_ACCESS; Name: 'H.Src.Lst'; Target: 'RxLib.TRxList.Items'; Label_: 'X1 member chain then [1]'),
    (Stmt: 'S := L.Items[2].Name;'; Kind: INDEX_ACCESS; Name: 'L.Items'; Target: ''; Label_: 'X1 TWIN own index of an indexed property'),
    (Stmt: 'H.Src.Arr[0].Run;'; Kind: INDEX_ACCESS; Name: 'H.Src.Arr'; Target: ''; Label_: 'X1 TWIN TArray member'),
    (Stmt: 'H.Src.Bag[0].Run;'; Kind: INDEX_ACCESS; Name: 'H.Src.Bag'; Target: 'RxLib.TRxBag.Items'; Label_: 'X1 overloaded default property: one name'),
    (Stmt: 'H.Src.Bag[0].Run;'; Kind: MEMBER; Name: 'Run'; Target: ''; Label_: 'X4 overloads of different types: no first-overload guess (was TRxOther.Run)'),
    (Stmt: 'S := H.Src.Bag[''k''].Name;'; Kind: MEMBER; Name: 'Name'; Target: ''; Label_: 'X4 TWIN'),
    (Stmt: 'H.Src.Grid[0, 1].Clear;'; Kind: MEMBER; Name: 'Clear'; Target: 'RxLib.TRxList.Clear'; Label_: 'CONTROL Grid[0, 1] (2-dim array, one group)'),
    (Stmt: 'H.Src.Grid[0, 1].Clear;'; Kind: INDEX_ACCESS; Name: 'H.Src.Grid'; Target: ''; Label_: 'X1 TWIN static array member'),
    (Stmt: 'H.Src.Grid[0][1].Clear;'; Kind: MEMBER; Name: 'Clear'; Target: 'RxLib.TRxList.Clear'; Label_: 'X5 Grid[0][1] takes both dimensions'),
    (Stmt: 'H.Src.Grid[0][1].Clear;'; Kind: INDEX_ACCESS; Name: 'H.Src.Grid[0]'; Target: ''; Label_: 'X1 TWIN half-indexed array'),
    (Stmt: 'S := H.Src.Grid[0][1].Name;'; Kind: MEMBER; Name: 'Name'; Target: ''; Label_: 'X5 Grid[0][1].Name unbound (was TRxItem.Name, WRONG)'),
    (Stmt: 'S := H.Src.Grid[0][1][2].Name;'; Kind: MEMBER; Name: 'Name'; Target: 'RxLib.TRxItem.Name'; Label_: 'X5 third group steps TRxList default property'),
    (Stmt: 'S := H.Src.Grid[0][1][2].Name;'; Kind: INDEX_ACCESS; Name: 'H.Src.Grid[0][1]'; Target: 'RxLib.TRxList.Items'; Label_: 'X1 subscript on an array element of a library type'),
    (Stmt: 'H.Src.Nest[0, 1].Clear;'; Kind: MEMBER; Name: 'Clear'; Target: 'RxLib.TRxList.Clear'; Label_: 'X5 Nest[0, 1] on array of array'),
    (Stmt: 'H.Src.Nest[0][1].Clear;'; Kind: MEMBER; Name: 'Clear'; Target: 'RxLib.TRxList.Clear'; Label_: 'CONTROL Nest[0][1]'),
    (Stmt: 'TRxList(O).Clear;'; Kind: MEMBER; Name: 'Clear'; Target: 'RxLib.TRxList.Clear'; Label_: 'CONTROL library cast'),
    (Stmt: 'N := PRxRec(P).Count;'; Kind: MEMBER; Name: 'Count'; Target: 'RxLib.TRxRec.Count'; Label_: 'X2 pointer cast, implicit dereference'),
    (Stmt: 'N := PRxRec(P)^.Count;'; Kind: MEMBER; Name: 'Count'; Target: 'RxLib.TRxRec.Count'; Label_: 'X2 pointer cast, explicit ^'),
    (Stmt: 'PRxRec(P).Item.Run;'; Kind: MEMBER; Name: 'Run'; Target: 'RxLib.TRxItem.Run'; Label_: 'X2 pointer cast, then a member'),
    (Stmt: 'S := TRxList(O).Missing;'; Kind: MEMBER; Name: 'Missing'; Target: ''; Label_: 'TWIN no such member'),
    (Stmt: 'TRxList(O)[0].Run;'; Kind: MEMBER; Name: 'Run'; Target: 'RxLib.TRxItem.Run'; Label_: 'X3 TRxList(O)[0].Run'),
    (Stmt: 'TRxList(O)[0].Run;'; Kind: INDEX_ACCESS; Name: 'TRxList(O)'; Target: 'RxLib.TRxList.Items'; Label_: 'X1 + X3 TRxList(O)[0]'),
    (Stmt: 'S := TRxList(O).Items[0].Name;'; Kind: MEMBER; Name: 'Name'; Target: 'RxLib.TRxItem.Name'; Label_: 'X3 TRxList(O).Items[0].Name'),
    (Stmt: 'S := TRxList(O).Items[0].Name;'; Kind: INDEX_ACCESS; Name: 'TRxList(O).Items'; Target: ''; Label_: 'X1 TWIN own index after a cast'),
    (Stmt: 'S := TRxSrc(O).Lst[0].Name;'; Kind: MEMBER; Name: 'Name'; Target: 'RxLib.TRxItem.Name'; Label_: 'X3 TRxSrc(O).Lst[0].Name'),
    (Stmt: 'S := TRxSrc(O).Lst[0].Name;'; Kind: INDEX_ACCESS; Name: 'TRxSrc(O).Lst'; Target: 'RxLib.TRxList.Items'; Label_: 'X1 + X3 TRxSrc(O).Lst[0]'),
    (Stmt: 'S := TRxSrc(O).Grid[0, 1][2].Name;'; Kind: MEMBER; Name: 'Name'; Target: 'RxLib.TRxItem.Name'; Label_: 'X3 + X5 TRxSrc(O).Grid[0, 1][2].Name'),
    (Stmt: 'N := Q^.Count;'; Kind: MEMBER; Name: 'Count'; Target: 'RxLib.TRxRec.Count'; Label_: 'X2 Q^ (Q: PRxRec)'),
    (Stmt: 'N := Q.Count;'; Kind: MEMBER; Name: 'Count'; Target: 'RxLib.TRxRec.Count'; Label_: 'X2 Q (Q: PRxRec), implicit dereference'),
    (Stmt: 'C := S[1];'; Kind: INDEX_ACCESS; Name: 'S'; Target: ''; Label_: 'X1 TWIN string subscript'));
  MODE_PAIRS: array[0..5] of TModePair = (
    (Stmt: 'B.Slots[0] := 1;'; Name: 'Slots'; Expected: '?/write'), (Stmt: 'P := @B.Count;'; Name: 'Count'; Expected: 'addr/read'),
    (Stmt: 'B.Cells[1] := 2;'; Name: 'Cells'; Expected: '?/write'), (Stmt: 'P := @B.Slots;'; Name: 'Slots'; Expected: 'addr/read'),
    (Stmt: 'if B.Count > 0 then'; Name: 'Count'; Expected: 'read/read'), (Stmt: 'B.Count := 0;'; Name: 'Count'; Expected: 'write/write'));
  USAGE_NAMES: array[0..2] of string = ('Slots', 'Count', 'Cells');
  ROWS_QUERY = 'SELECT r.start_line AS l, r.start_col AS c, r.kind AS k, r.name_text AS n, r.receiver_text AS rcv, r.external_target AS x ' +
    'FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%RxUse.pas'' AND r.kind IN (''member-access'', ''index-access'') ORDER BY r.start_line, r.start_col';
  MODE_QUERY = 'SELECT r.start_line AS l, r.name_text AS n, r.access_mode AS am, ma.mode AS mm FROM refs r ' +
    'JOIN member_accesses ma ON ma.ref_id = r.id WHERE r.kind = ''member-access'' ORDER BY r.start_line';

/// <summary>The runners' LineOf: the 1-based line whose trimmed text equals the statement.</summary>
function LineOf(const pLines: TArray<string>; const pStmt: string): Integer;
begin
  for var I: Integer:= 0 to High(pLines) do
    if Trim(pLines[I]) = pStmt then
      Exit(I + 1);
  raise EArgumentException.Create('fixture statement not found: ' + pStmt);
end;

function IdWant(const pLines: TArray<string>; const pW: TWant): string;
begin
  Result:= Format('line %d: %s -> %s', [LineOf(pLines, pW.Stmt), pW.Label_, (if pW.Target = '' then 'unbound' else pW.Target)]);
end;

function IdMode(const pLines: TArray<string>; const pP: TModePair): string;
begin
  Result:= Format('X12 line %d %s: access_mode/mode = %s', [LineOf(pLines, pP.Stmt), pP.Name, pP.Expected]);
end;

/// <summary>The `reads= writes= calls=` text of the runners for one `usages --json` answer.</summary>
function UsageText(const pJson: string): string;
begin
  Result:= 'no answer';
  var B: Integer:= pJson.IndexOf('{');
  var J: TJSONValue:= (if B < 0 then nil else TJSONObject.ParseJSONValue(pJson.Substring(B)));
  try
    if J = nil then
      Exit;
    Result:= '';
    for var Bucket: string in ['reads', 'writes', 'calls'] do
    begin
      var Lines: TList<Integer>:= TList<Integer>.Create;
      try
        var A: TJSONValue:= J.FindValue(Bucket);
        if A is TJSONArray then
          for var V: TJSONValue in TJSONArray(A) do
            Lines.Add(C4Int(V, 'line'));
        Lines.Sort;
        var Parts: TArray<string>:= nil;
        for var L: Integer in Lines do
          Parts:= Parts + [IntToStr(L)];
        Result:= Result + (if Result = '' then '' else ' ') + Bucket + '=' + string.Join(',', Parts);
      finally
        Lines.Free;
      end;
    end;
  finally
    J.Free;
  end;
end;

/// <summary>The runners' expected usage text of one name: the listed statements, in the listed order.</summary>
function UsageWant(const pLines: TArray<string>; const pName: string): string;
begin
  if pName = 'Slots' then
    Result:= Format('reads=%d,%d writes=%d calls=', [LineOf(pLines, 'P := @B.Slots;'), LineOf(pLines, 'if B.Slots[1] > 0 then'), LineOf(pLines, 'B.Slots[0] := 1;')])
  else if pName = 'Count' then
    Result:= Format('reads=%d,%d writes=%d calls=', [LineOf(pLines, 'P := @B.Count;'), LineOf(pLines, 'if B.Count > 0 then'), LineOf(pLines, 'B.Count := 0;')])
  else
    Result:= Format('reads= writes=%d calls=', [LineOf(pLines, 'B.Cells[1] := 2;')]);
end;

function IdUsage(const pLines: TArray<string>; const pName: string): string;
begin
  Result:= Format('X12 usages %s: ''?'' and ''addr'' fall back to member_accesses.mode (%s)', [pName, UsageWant(pLines, pName)]);
end;

function AppLines: TArray<string>;
begin
  Result:= TFile.ReadAllLines(TDLPaths.Repo(FIX_REL + '\app\RxUse.pas'));
end;

function ModeLines: TArray<string>;
begin
  Result:= TFile.ReadAllLines(TDLPaths.Repo(FIX_REL + '\modes\uModeQ.pas'));
end;

procedure TDLT3s9V165Ext165ResTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9ext165res');
  try
    Fx.CopyFixture(FIX_REL + '\lib', 'lib');
    Fx.CopyFixture(FIX_REL + '\app', 'app');
    var Lib: string:= Fx.P('lib.sqlite');
    var Db: string:= Fx.P('app.sqlite');
    var Src: TArray<string>:= AppLines;
    FRec.Add(ID_LIB, TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib, '--library-db', 'none']).ExitCode = 0);
    FRec.Add(ID_APP, TT3.Go(Fx, ['index', Fx.P('app'), '--db', Db, '--library-db', Lib]).ExitCode = 0);
    var Rows: TArray<TArray<string>>:= TT9.SqlAll(Fx, Db, ROWS_QUERY).Rows;
    FRec.Add(ID_REFS, Length(Rows) > 0);
    for var W: TWant in WANT do
    begin
      var Line: Integer:= LineOf(Src, W.Stmt);
      var Hits: Integer:= 0;
      var Target: string:= '';
      for var R: TArray<string> in Rows do
        if (StrToIntDef(R[0], -1) = Line) and SameText(R[2], W.Kind) and
          (if W.Kind = INDEX_ACCESS then SameText(R[4].Replace(' ', ''), W.Name.Replace(' ', '')) else SameText(R[3], W.Name)) then
        begin
          Inc(Hits);
          Target:= R[5];
        end;
      FRec.Add(IdWant(Src, W), (Hits = 1) and SameText(Target, W.Target), Format('hits=%d got: %s', [Hits, Target]));
    end;

    // X12: refs.access_mode '?' / 'addr' are undecided; member_accesses.mode decides the `usages` bucket
    Fx.CopyFixture(FIX_REL + '\modes', 'modes');
    var ModeDb: string:= Fx.P('modes.sqlite');
    FRec.Add(ID_MODES, TT3.Go(Fx, ['index', Fx.P('modes'), '--db', ModeDb, '--library-db', 'none']).ExitCode = 0);
    var ModeRows: TArray<TArray<string>>:= TT9.SqlAll(Fx, ModeDb, MODE_QUERY).Rows;
    var MSrc: TArray<string>:= ModeLines;
    for var P: TModePair in MODE_PAIRS do
    begin
      var Line: Integer:= LineOf(MSrc, P.Stmt);
      var Hits: Integer:= 0;
      var Got: string:= '';
      for var R: TArray<string> in ModeRows do
        if (StrToIntDef(R[0], -1) = Line) and SameText(R[1], P.Name) then
        begin
          Inc(Hits);
          Got:= R[2] + '/' + R[3];
        end;
      if Hits <> 1 then
        Got:= 'rows=' + IntToStr(Hits);
      FRec.Add(IdMode(MSrc, P), Got = P.Expected, 'got ' + Got);
    end;
    for var N: string in USAGE_NAMES do
    begin
      var Got: string:= UsageText(TT3.Go(Fx, ['usages', '--name', N, '--db', ModeDb, '--json']).StdOut);
      FRec.Add(IdUsage(MSrc, N), Got = UsageWant(MSrc, N), 'got ' + Got);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s9V165Ext165ResTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V165Ext165ResTest.T1Ext165ResCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order, with the line numbers read from the fixture text.</summary>
function Ids: TArray<string>;
begin
  Result:= [ID_LIB, ID_APP, ID_REFS];
  var Src: TArray<string>:= AppLines;
  for var W: TWant in WANT do
    Result:= Result + [IdWant(Src, W)];
  Result:= Result + [ID_MODES];
  var MSrc: TArray<string>:= ModeLines;
  for var P: TModePair in MODE_PAIRS do
    Result:= Result + [IdMode(MSrc, P)];
  for var N: string in USAGE_NAMES do
    Result:= Result + [IdUsage(MSrc, N)];
end;

initialization
  TC4Registry.Add('T1Ext165ResCheck', Ids);  // dl:ok heavy-initialization@42d4 -- REVIEWED 2026-12-06 DTEST3: the test ids are read from the fixture folder when the unit initialises (a small directory scan or one text file, no engine, no side effect), so a new FIRE / fixture line is a new test; same pattern as StoreTests in t3s8
  TDUnitX.RegisterTestFixture(TDLT3s9V165Ext165ResTest);

end.
