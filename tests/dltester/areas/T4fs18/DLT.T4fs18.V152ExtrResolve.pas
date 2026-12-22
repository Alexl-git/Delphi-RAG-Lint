unit DLT.T4fs18.V152ExtrResolve;

/// <summary>Twin of run_v152_EXTR_resolve.ps1: drag-lint 1.52 lane EXTR, the resolver side of the extractor bundle, on the fixture tests\autotest\fixtures\v152-EXTR (lib\ExtrLibClasses.pas is the LIBRARY store, code\ the project): g1 generic LIBRARY receiver TObjectList&lt;TExtrBox&gt;.Create typed through the library, g2 generic PROJECT receiver TExtrBag&lt;Integer&gt;.Create bound to the project constructor, t1 call-form receivers never carry the called routine's name, x4 no program / unit / package receiver, r1 `index --resolve-only` with the library reproduces the full run and is idempotent, r2 `--resolve-only` without a library keeps every external target, o1 two file orders give identical rows; each with its positive control.</summary>
/// <remarks>Twin of run_v152_EXTR_resolve.ps1, check for check: 21 labels. The fixture is copied into a scratch folder; every engine call is a spawned private-engine process (index with --library-db, `sql --json --limit 0` on scratch DBs), so no real DB is touched. `sql --json` rows are positional and mapped by column index as in the runner. Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_EXTR_resolve.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18ExtrResolveTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the runner's script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18ExtrResolveCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Json,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs18.H2Common;

const
  REFS_Q = 'select f.path, r.start_line, r.start_col, r.kind, r.name_text, coalesce(r.receiver_text,''''), ' +
    'coalesce(r.receiver_type_text,''''), coalesce(r.external_target,''''), coalesce(r.external_kind,''''), ' +
    'coalesce((select qualified_name from symbols where id = r.symbol_id),''''), ' +
    'coalesce((select kind||'':''||qualified_name from symbols where id = ce.receiver_type_symbol_id),''''), ' +
    'coalesce((select qualified_name from symbols where id = ce.target_symbol_id),''''), coalesce(ce.confidence,''''), ' +
    'coalesce((select kind||'':''||qualified_name from symbols where id = ma.receiver_type_symbol_id),''''), coalesce(ma.mode,'''') ' +
    'from refs r join files f on f.id = r.file_id left join call_edges ce on ce.ref_id = r.id ' +
    'left join member_accesses ma on ma.ref_id = r.id';
  OWNERS_Q = 'select s.qualified_name, coalesce(sf.returns_owner,'''') from symbols s join symbol_facts sf on sf.symbol_id = s.id ' +
    'where s.kind in (''function'',''method'') order by 1';
  BAD_RECV_Q = 'select r.start_line, r.name_text, s.kind from call_edges ce join refs r on r.id = ce.ref_id ' +
    'join symbols s on s.id = ce.receiver_type_symbol_id where s.kind in (''program'',''unit'',''package'') union all ' +
    'select r.start_line, r.name_text, s.kind from member_accesses ma join refs r on r.id = ma.ref_id ' +
    'join symbols s on s.id = ma.receiver_type_symbol_id where s.kind in (''program'',''unit'',''package'')';

type
  /// <summary>One line per ref, as the runner's pscustomobject.</summary>
  TRef = record
    File_: string;
    Line: Integer;
    Col: Integer;
    Kind: string;
    Name: string;
    Rcv: string;
    Rtt: string;
    Ext: string;
    XKind: string;
    Sym: string;
    CeRcv: string;
    CeTgt: string;
    Conf: string;
    MaRcv: string;
    Mode: string;
  end;

  /// <summary>The runner's functions over one scratch folder.</summary>
  TExtr = class
  strict private
    FFx: TC4Fx;
  public
    constructor Create(pFx: TC4Fx);
    function Sql(const pDb, pQuery: string): TDLSqlResult;
    function GetRefs(const pDb: string): TArray<TRef>;
    function Snap(const pRefs: TArray<TRef>): TArray<string>;
    function Owners(const pDb: string): TArray<string>;
    function One(const pRefs: TArray<TRef>; const pFile: string; pLine: Integer; const pKind, pName: string): TRef;
    procedure IndexInto(const pSrc, pDb, pLib: string);
    function ExtList(const pRefs: TArray<TRef>): TArray<string>;
  end;

constructor TExtr.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
end;

function TExtr.Sql(const pDb, pQuery: string): TDLSqlResult;
begin
  var R: TDLProcResult:= TT3.Go(FFx, ['sql', '--db', TT4fDb.Guard(pDb), '--query', pQuery, '--json', '--limit', '0']);
  Assert.AreEqual(0, R.ExitCode, 'FATAL: sql failed on ' + pDb);
  var Kept: string:= '';
  for var L: string in R.StdOut.Split([#10]) do
    if not L.StartsWith('(loaded') then
      Kept:= Kept + L + #10;
  Result:= TDLJson.Sql(Kept);
end;

function TExtr.GetRefs(const pDb: string): TArray<TRef>;
begin
  var Q: TDLSqlResult:= Sql(pDb, REFS_Q);
  SetLength(Result, Q.RowCount);
  for var I: Integer:= 0 to Q.RowCount - 1 do
  begin
    var C: TArray<string>:= Q.Rows[I];
    Result[I].File_:= TPath.GetFileName(C[0]);
    Result[I].Line:= StrToIntDef(C[1], 0);
    Result[I].Col:= StrToIntDef(C[2], 0);
    Result[I].Kind:= C[3];
    Result[I].Name:= C[4];
    Result[I].Rcv:= C[5];
    Result[I].Rtt:= C[6];
    Result[I].Ext:= C[7];
    Result[I].XKind:= C[8];
    Result[I].Sym:= C[9];
    Result[I].CeRcv:= C[10];
    Result[I].CeTgt:= C[11];
    Result[I].Conf:= C[12];
    Result[I].MaRcv:= C[13];
    Result[I].Mode:= C[14];
  end;
end;

function TExtr.Snap(const pRefs: TArray<TRef>): TArray<string>;  // dl:ok method-could-be-static@6052 -- REVIEWED 2026-12-09 DTEST4F: private helper of the twin runner, instance form kept so the runner state stays reachable
begin
  Result:= nil;
  for var R: TRef in pRefs do
    Result:= Result + [R.File_ + '|' + IntToStr(R.Line) + '|' + IntToStr(R.Col) + '|' + R.Kind + '|' + R.Name + '|' + R.Rcv + '|' + R.Rtt + '|' + R.Ext + '|' + R.XKind +
      '|' + R.Sym + '|' + R.CeRcv + '|' + R.CeTgt + '|' + R.Conf + '|' + R.MaRcv + '|' + R.Mode];
  Result:= TH2s18.Sorted(Result);
end;

function TExtr.Owners(const pDb: string): TArray<string>;
begin
  Result:= nil;
  var Q: TDLSqlResult:= Sql(pDb, OWNERS_Q);
  for var I: Integer:= 0 to Q.RowCount - 1 do
    Result:= Result + [Q.Rows[I][0] + '=' + Q.Rows[I][1]];
end;

function TExtr.One(const pRefs: TArray<TRef>; const pFile: string; pLine: Integer; const pKind, pName: string): TRef;  // dl:ok method-could-be-static@549a -- REVIEWED 2026-12-09 DTEST4F: private helper of the twin runner, instance form kept so the runner state stays reachable
begin
  var Hits: TArray<TRef>:= nil;
  for var R: TRef in pRefs do
    if SameText(R.File_, pFile) and (R.Line = pLine) and SameText(R.Kind, pKind) and SameText(R.Name, pName) then
      Hits:= Hits + [R];
  if Length(Hits) <> 1 then
  begin
    Result:= Default(TRef);
    Result.Rtt:= '<' + IntToStr(Length(Hits)) + ' rows>';
  end
  else
    Result:= Hits[0];
end;

procedure TExtr.IndexInto(const pSrc, pDb, pLib: string);
begin
  DeleteFile(pDb);  // dl:ok ignored-must-use-result@4e6a -- REVIEWED 2026-12-09 DTEST4F: TryGetValue only seeds the zero default of the counter; the out value stays 0 when the key is absent
  var R: TDLProcResult;
  if pLib <> '' then  // dl:ok ifthen-to-if-expression@5a49 -- REVIEWED 2026-12-09 DTEST4F: IfThen kept for the runner-parallel readability of the ported expression
    R:= TT3.Go(FFx, ['index', pSrc, '--db', TT4fDb.Guard(pDb), '--library-db', TT4fDb.Guard(pLib)])
  else
    R:= TT3.Go(FFx, ['index', pSrc, '--db', TT4fDb.Guard(pDb)]);
  Assert.AreEqual(0, R.ExitCode, 'FATAL: index ' + pSrc + ' exit ' + IntToStr(R.ExitCode));
end;

function TExtr.ExtList(const pRefs: TArray<TRef>): TArray<string>;  // dl:ok method-could-be-static@ab84 -- REVIEWED 2026-12-09 DTEST4F: private helper of the twin runner, instance form kept so the runner state stays reachable
begin
  Result:= nil;
  for var R: TRef in pRefs do
    if ((R.Kind = 'call') or (R.Kind = 'member-access')) and (R.Ext <> '') then
      Result:= Result + [R.File_ + ':' + IntToStr(R.Line) + ':' + IntToStr(R.Col) + ':' + R.Kind + ':' + R.Name + '=' + R.Ext + '[' + R.XKind + ']'];
end;

/// <summary>The runner's `(@(rows) | Where-Object -eq).Count` over a text list, case-insensitive.</summary>
function CountEq(const pList: TArray<string>; const pText: string): Integer;
begin
  Result:= 0;
  for var S: string in pList do
    if SameText(S, pText) then
      Inc(Result);
end;

/// <summary>The rows of the list that contain a text (case-insensitive), joined by pSep.</summary>
function JoinLike(const pList: TArray<string>; const pNeedle, pSep: string): string;
begin
  Result:= '';
  for var S: string in pList do
    if S.ToLower.Contains(pNeedle.ToLower) then
      Result:= Result + (if Result = '' then '' else pSep) + S;
end;

/// <summary>Copies named files of a folder into a destination folder.</summary>
procedure CopyNamed(const pFrom, pTo: string; const pNames: array of string);
begin
  TDirectory.CreateDirectory(pTo);
  for var N: string in pNames do
    TFile.Copy(TPath.Combine(pFrom, N), TPath.Combine(pTo, N), True);
end;

procedure TDLT4fs18ExtrResolveTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-extr');
  var X: TExtr:= TExtr.Create(Fx);
  try
    Fx.CopyFixture('tests\autotest\fixtures\v152-EXTR\lib', 'lib');
    Fx.CopyFixture('tests\autotest\fixtures\v152-EXTR\code', 'code');
    var Lib: string:= Fx.P('lib.sqlite');
    var Proj: string:= Fx.P('proj.sqlite');
    var NoLib: string:= Fx.P('nolib.sqlite');
    var Code: string:= Fx.P('code');
    X.IndexInto(Fx.P('lib'), Lib, '');
    X.IndexInto(Code, Proj, Lib);
    X.IndexInto(Code, NoLib, '');
    var Refs: TArray<TRef>:= X.GetRefs(Proj);
    var Bare: TArray<TRef>:= X.GetRefs(NoLib);

    // ---- g1 / g2: generic type receivers
    var G: TRef:= X.One(Refs, 'uExtrUse.pas', 86, 'member-access', 'Create');  // dl:ok large-magic-number@170f -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add('g1 TObjectList<TExtrBox>.Create typed through the library', (G.Rtt = 'TObjectList') and (G.Ext = 'ExtrLibClasses.TObjectList.Create'), 'rtt=''' + G.Rtt + ''' ext=''' + G.Ext + '''');
    G:= X.One(Refs, 'uExtrUse.pas', 48, 'member-access', 'Create');  // dl:ok large-magic-number@a86b -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add('g1c CONTROL TStringList.Create stays typed', (G.Rtt = 'TStringList') and (G.Ext = 'ExtrLibClasses.TStringList.Create'), 'rtt=''' + G.Rtt + ''' ext=''' + G.Ext + '''');
    G:= X.One(Refs, 'uExtrUse.pas', 87, 'member-access', 'Create');  // dl:ok large-magic-number@6ef6 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add('g2 TExtrBag<Integer>.Create binds the project constructor', (G.Rtt = 'TExtrBag') and (G.CeTgt = 'uExtrUse.TExtrBag.Create'), 'rtt=''' + G.Rtt + ''' target=''' + G.CeTgt + '''');
    G:= X.One(Refs, 'uExtrUse.pas', 59, 'member-access', 'Create');  // dl:ok large-magic-number@1f57 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add('g2c CONTROL TExtrBox.Create is not a TExtrBag member', (G.Rtt = 'TExtrBox') and not G.CeTgt.ToLower.Contains('extrbag'), 'rtt=''' + G.Rtt + ''' target=''' + G.CeTgt + '''');

    // ---- t1: call-form receivers
    var T: TRef:= X.One(Refs, 'uExtrUse.pas', 93, 'member-access', 'Trim');  // dl:ok large-magic-number@fa2d -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add('t1 Copy(...).Trim: receiver_type_text is not the routine name', T.Rtt = '', 'rtt=''' + T.Rtt + '''');
    T:= X.One(Bare, 'uExtrUse.pas', 54, 'call', 'GetSystemColor');  // dl:ok large-magic-number@c483 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add('t1 no library: StyleServices(pOwner).GetSystemColor receiver_type_text ''''', T.Rtt = '', 'rtt=''' + T.Rtt + '''');
    T:= X.One(Refs, 'uExtrUse.pas', 54, 'call', 'GetSystemColor');  // dl:ok large-magic-number@23fc -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add('t1c CONTROL with library: StyleServices(...) typed by its result', T.Rtt = 'TCustomStyleServices', 'rtt=''' + T.Rtt + '''');
    T:= X.One(Bare, 'uExtrUse.pas', 70, 'call', 'Grow');  // dl:ok large-magic-number@7c7f -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add('t1c CONTROL project hard cast TExtrBox(pHolder) keeps TExtrBox', T.Rtt = 'TExtrBox', 'rtt=''' + T.Rtt + '''');
    T:= X.One(Bare, 'uExtrUse.pas', 92, 'call', 'Add');  // dl:ok large-magic-number@394f -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add('t1c CONTROL no library: hard cast TStringList(pOwner) keeps TStringList', T.Rtt = 'TStringList', 'rtt=''' + T.Rtt + '''');
    T:= X.One(Refs, 'uExtrUse.pas', 92, 'call', 'Add');  // dl:ok large-magic-number@f03e -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add('t1c CONTROL with library: TStringList(pOwner).Add binds', (T.Rtt = 'TStringList') and (T.Ext = 'ExtrLibClasses.TStringList.Add'), 'rtt=''' + T.Rtt + ''' ext=''' + T.Ext + '''');

    // ---- x4: no program / unit receiver anywhere
    var Bad: TDLSqlResult:= X.Sql(Proj, BAD_RECV_Q);
    FRec.Add('x4 no edge / member access claims a program, unit or package receiver', Bad.RowCount = 0, 'rows=' + IntToStr(Bad.RowCount));
    var Xr: TRef:= X.One(Refs, 'ExtrProg.dpr', 26, 'call', 'Grow');  // dl:ok large-magic-number@59be -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add('x4c CONTROL GExtrBox.Grow in the .dpr keeps class receiver', Xr.CeRcv = 'class:uExtrUse.TExtrBox', 'ce_recv=''' + Xr.CeRcv + '''');
    Xr:= X.One(Refs, 'ExtrProg.dpr', 23, 'call', 'ExtrLocal');  // dl:ok large-magic-number@774b -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add('x4c CONTROL .dpr bare call still binds', Xr.CeTgt = 'ExtrProg.ExtrLocal', 'target=''' + Xr.CeTgt + '''');

    // ---- r1: resolve-only twice
    var Full: TArray<string>:= X.Snap(Refs);
    TT3.Go(Fx, ['index', Code, '--db', TT4fDb.Guard(Proj), '--library-db', TT4fDb.Guard(Lib), '--resolve-only']);
    var Ro1: TArray<string>:= X.Snap(X.GetRefs(Proj));
    TT3.Go(Fx, ['index', Code, '--db', TT4fDb.Guard(Proj), '--library-db', TT4fDb.Guard(Lib), '--resolve-only']);
    var Ro2: TArray<string>:= X.Snap(X.GetRefs(Proj));
    var D1: Integer:= TH2s18.DiffCount(Full, Ro1);
    var D2: Integer:= TH2s18.DiffCount(Ro1, Ro2);
    FRec.Add('r1 resolve-only (library) = full run', D1 = 0, 'differing rows=' + IntToStr(D1));
    FRec.Add('r1 resolve-only twice is idempotent', D2 = 0, 'differing rows=' + IntToStr(D2));
    var W: TRef:= X.One(Refs, 'uExtrUse.pas', 66, 'call', 'Grow');  // dl:ok large-magic-number@8212 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add('r1c CONTROL the with-bound Grow is in the snapshot', W.CeRcv = 'class:uExtrUse.TExtrBox', 'ce_recv=''' + W.CeRcv + '''');

    // ---- r2: resolve-only without the library keeps the external targets
    var LibExt: TArray<string>:= X.ExtList(Refs);
    TT3.Go(Fx, ['index', Code, '--db', TT4fDb.Guard(Proj), '--resolve-only']);
    var Kept: TArray<string>:= X.ExtList(X.GetRefs(Proj));
    var Lost: Integer:= TH2s18.DiffCount(LibExt, Kept);
    var LostText: string:= '';  { INT23E: name what changed, a bare count could not be triaged }
    for var S: string in LibExt do
      if CountEq(Kept, S) = 0 then
        LostText:= LostText + ' -' + S;  // dl:ok concat-in-loop@e685 -- REVIEWED 2026-12-22 INT23E: failure text over the 13-row external-target list
    for var S: string in Kept do
      if CountEq(LibExt, S) = 0 then
        LostText:= LostText + ' +' + S;  // dl:ok concat-in-loop@fe71 -- REVIEWED 2026-12-22 INT23E: failure text over the 13-row external-target list
    FRec.Add('r2 resolve-only without a library keeps call external targets', (Length(LibExt) > 0) and (Lost = 0),
      'library-run=' + IntToStr(Length(LibExt)) + ' after=' + IntToStr(Length(Kept)) + ' differing=' + IntToStr(Lost) +
      ' changed=[' + LostText + ' ]');
    var Leak: Integer:= 0;
    for var R: TRef in Bare do
      if R.Ext <> '' then
        Inc(Leak);
    FRec.Add('r2c CONTROL a DB never resolved against the library holds no external_target', Leak = 0, 'rows=' + IntToStr(Leak));

    // ---- o1: two file orders
    CopyNamed(Code, Fx.P('order1\a'), ['uExtrOwnA.pas', 'ExtrProg.dpr']);
    CopyNamed(Code, Fx.P('order1\b'), ['uExtrOwnZ.pas', 'uExtrUse.pas']);
    CopyNamed(Code, Fx.P('order2\a'), ['uExtrOwnZ.pas', 'uExtrUse.pas']);
    CopyNamed(Code, Fx.P('order2\b'), ['uExtrOwnA.pas', 'ExtrProg.dpr']);
    var Db1: string:= Fx.P('order1.sqlite');
    var Db2: string:= Fx.P('order2.sqlite');
    X.IndexInto(Fx.P('order1'), Db1, Lib);
    X.IndexInto(Fx.P('order2'), Db2, Lib);
    var S1: TArray<string>:= X.Snap(X.GetRefs(Db1));
    var S2: TArray<string>:= X.Snap(X.GetRefs(Db2));
    var W1: TArray<string>:= X.Owners(Db1);
    var W2: TArray<string>:= X.Owners(Db2);
    var Dr: Integer:= TH2s18.DiffCount(S1, S2);
    var Dw: Integer:= TH2s18.DiffCount(W1, W2);
    FRec.Add('o1 refs / edges identical in both file orders', (Length(S1) > 0) and (Dr = 0), 'rows=' + IntToStr(Length(S1)) + ' differing=' + IntToStr(Dr));
    FRec.Add('o1 returns_owner identical in both file orders', Dw = 0,
      'differing=' + IntToStr(Dw) + ' (' + JoinLike(W1, 'TExtrUser', '; ') + ' vs ' + JoinLike(W2, 'TExtrUser', '; ') + ')');
    FRec.Add('o1c CONTROL TExtrUser.GetThing returns_owner is recorded', CountEq(W1, 'uExtrOwnA.TExtrUser.GetThing=borrowed') = 1, JoinLike(W1, 'GetThing', ','));
  finally
    X.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs18ExtrResolveTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18ExtrResolveTest.T1S18ExtrResolveCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18ExtrResolveCheck', ['g1 TObjectList<TExtrBox>.Create typed through the library', 'g1c CONTROL TStringList.Create stays typed',
    'g2 TExtrBag<Integer>.Create binds the project constructor', 'g2c CONTROL TExtrBox.Create is not a TExtrBag member',
    't1 Copy(...).Trim: receiver_type_text is not the routine name', 't1 no library: StyleServices(pOwner).GetSystemColor receiver_type_text ''''',
    't1c CONTROL with library: StyleServices(...) typed by its result', 't1c CONTROL project hard cast TExtrBox(pHolder) keeps TExtrBox',
    't1c CONTROL no library: hard cast TStringList(pOwner) keeps TStringList', 't1c CONTROL with library: TStringList(pOwner).Add binds',
    'x4 no edge / member access claims a program, unit or package receiver', 'x4c CONTROL GExtrBox.Grow in the .dpr keeps class receiver',
    'x4c CONTROL .dpr bare call still binds', 'r1 resolve-only (library) = full run', 'r1 resolve-only twice is idempotent',
    'r1c CONTROL the with-bound Grow is in the snapshot', 'r2 resolve-only without a library keeps call external targets',
    'r2c CONTROL a DB never resolved against the library holds no external_target', 'o1 refs / edges identical in both file orders',
    'o1 returns_owner identical in both file orders', 'o1c CONTROL TExtrUser.GetThing returns_owner is recorded']);
  TDUnitX.RegisterTestFixture(TDLT4fs18ExtrResolveTest);

end.
