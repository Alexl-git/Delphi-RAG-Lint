unit DLT.T5bs1.ReceiverTypeText;

/// <summary>Twin of tests\callresolve\run_receiver_type_text.ps1: refs.receiver_type_text carries the receiver's declared type text (project only, part A) and, with --library-db, receivers typed by name bind to refs.external_target (part B); the local call_edges stay identical, --resolve-only is idempotent and schema_meta names the library DB.</summary>
/// <remarks>45 Checks -> 45 tests (ids built from the site table by the runner's strings). The fixtures (tests\\callresolve\\fixtures\\xtyped) are copied into scratch lib and app folders; the library DB is the one-unit fixture index, never the platform library. Spawned engine; sql rows are read with --limit 5000 like the runner. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_receiver_type_text.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1ReceiverTypeTextTest = class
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
    procedure T1ReceiverTypeTextCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

type
  /// <summary>One call site of the runner's table.</summary>
  TSite = record
    Id, Name, Rcv, T, Tb, X: string;
    HasTb, HasX: Boolean;
  end;

const
  SQL_REFS = 'select name_text, receiver_text, receiver_type_text, external_target from refs';
  SQL_EDGES = 'select r.name_text, r.receiver_text, e.target_symbol_id from call_edges e join refs r on r.id = e.ref_id order by 1,2,3';
  SQL_DUMP = 'select id, receiver_type_text, external_target from refs order by id';

/// <summary>The runner's 12 sites.</summary>
function Sites: TArray<TSite>;
  function S(const pId, pName, pRcv, pT: string; const pTb: string; pHasTb: Boolean; const pX: string; pHasX: Boolean): TSite;  // dl:ok too-many-parameters@c8b9 -- REVIEWED 2026-12-07 DTEST5B: test helper mirroring the runner function signature
  begin
    Result.Id:= pId;
    Result.Name:= pName;
    Result.Rcv:= pRcv;
    Result.T:= pT;
    Result.Tb:= pTb;
    Result.HasTb:= pHasTb;
    Result.X:= pX;
    Result.HasX:= pHasX;
  end;
begin
  Result:= [S('P1', 'Read', 'S', 'TLibStream', '', False, 'xt_lib.TLibStream.Read', True), S('P2', 'Add', 'S.Defs', 'TLibStream.Defs', '', False, 'xt_lib.TLibDefs.Add', True),
    S('P3', 'Pos', 'A', 'TAppStream', '', False, 'xt_lib.TLibBase.Pos', True), S('P4', 'Own', 'A', 'TAppStream', '', False, '', False),
    S('P5', 'GetBytes', 'TLibEnc.UTF8', '', 'TLibEnc.UTF8', True, 'xt_lib.TLibEnc.GetBytes', True), S('P6', 'Base', 'LibApp', '', 'TLibBase', True, 'xt_lib.TLibBase.Base', True),
    S('P7', 'Own', 'GArr[1]', 'TAppStream', '', False, '', False), S('P8', 'Base', 'E', 'ELibError', '', False, 'xt_lib.TLibBase.Base', True),
    S('P9', 'LibFormat', '', '', '', False, 'xt_lib.LibFormat', True), S('N1', 'Anything', 'D', 'TAppDup', '', False, '', False),
    S('N2', 'Add', 'Nowhere', '', '', False, '', False), S('N3', 'Missing', 'S', 'TLibStream', '', False, '', False)];
end;

/// <summary>Ids of all 45 checks in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['library index built', 'A: app index built'];
  for var S: TSite in Sites do
    Result:= Result + ['A: ' + S.Id + ' receiver_type_text = ''' + S.T + ''''];
  Result:= Result + ['A CONTROL: external_target NULL for ALL rows', 'A: stats line shows no-store', 'B: app index built with --library-db'];
  for var S: TSite in Sites do
  begin
    Result:= Result + ['B: ' + S.Id + ' receiver_type_text = ''' + (if S.HasTb then S.Tb else S.T) + ''''];
    Result:= Result + ['B: ' + S.Id + ' external_target = ''' + S.X + ''''];
  end;
  Result:= Result + ['B CONTROL: P2 is NOT TOtherLib.Add', 'B: local call_edges identical to part A (a library never changes a local edge)', 'B: --resolve-only twice is idempotent',
    'B: schema_meta.external_stores names the library db'];
end;

/// <summary>Rows of the refs result for a name and receiver text ('' also matches an empty receiver).</summary>
function RowsOf(const pRows: TTwinRows; const pName, pRcv: string): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer:= 0 to pRows.Count - 1 do
    if SameText(pRows.Cell(I, 'name_text'), pName) and (SameText(pRows.Cell(I, 'receiver_text'), pRcv) or ((pRcv = '') and (pRows.Cell(I, 'receiver_text') = ''))) then
      Result:= Result + [I];
end;

/// <summary>The rows as "a|b|c" text joined by newlines, for a set of columns.</summary>
function Dump(const pRows: TTwinRows; const pCols: array of string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to pRows.Count - 1 do
  begin
    var L: string:= '';
    for var C: string in pCols do
      L:= L + (if L = '' then '' else '|') + pRows.Cell(I, C);
    Result:= Result + (if Result = '' then '' else #10) + L;
  end;
end;

/// <summary>Number of the rows whose receiver_type_text differs (case-sensitive) from a text.</summary>
function TypeDiffers(const pRows: TTwinRows; const pIdx: TArray<Integer>; const pText: string): Integer;
begin
  Result:= 0;
  for var I: Integer in pIdx do
    if not (pRows.Cell(I, 'receiver_type_text') = pText) then  // dl:ok nonminimal-bool@408c -- REVIEWED 2026-12-07 DTEST5B: verbatim runner condition
      Inc(Result);
end;

procedure TDLT5bs1ReceiverTypeTextTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1rtt');
  try
    TT5.Stage(Fx, 'tests\callresolve\fixtures\xtyped', 'lib', 'xt_lib.pas');
    TT5.Stage(Fx, 'tests\callresolve\fixtures\xtyped', 'app', 'xt_app.pas');
    TT5.Stage(Fx, 'tests\callresolve\fixtures\xtyped', 'app', 'xt_app2.pas');
    var LibDb: string:= Fx.P('lib.sqlite');
    var DbA: string:= Fx.P('a.sqlite');
    var DbB: string:= Fx.P('b.sqlite');
    var Ids: TArray<string>:= AllIds;
    var N: Integer:= 0;  // dl:ok overwrite-before-read@e6f6 -- REVIEWED 2026-12-07 DTEST5B: verbatim port of the runner flow (value reset for clarity)
    var Ix: Integer;
    FRec.Add(Ids[0], TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]).ExitCode = 0);
    var RunA: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('app'), '--db', DbA]);
    FRec.Add(Ids[1], RunA.ExitCode = 0);
    var A: TTwinRows:= TT5.SqlN(Fx, DbA, SQL_REFS, '5000');
    Ix:= 2;
    for var S: TSite in Sites do
    begin
      var Rw: TArray<Integer>:= RowsOf(A, S.Name, S.Rcv);
      FRec.Add(Ids[Ix], (Length(Rw) > 0) and (TypeDiffers(A, Rw, S.T) = 0), 'rows=' + IntToStr(Length(Rw)));
      Inc(Ix);
    end;
    var ExtA: Integer:= 0;
    for var I: Integer:= 0 to A.Count - 1 do
      if A.Cell(I, 'external_target') <> '' then
        Inc(ExtA);
    FRec.Add(Ids[Ix], ExtA = 0);
    FRec.Add(Ids[Ix + 1], RunA.Both.Contains('no-store'));
    var RunB: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('app'), '--db', DbB, '--library-db', LibDb]);
    FRec.Add(Ids[Ix + 2], RunB.ExitCode = 0);
    Ix:= Ix + 3;  // dl:ok magic-literal@a450 -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
    var B: TTwinRows:= TT5.SqlN(Fx, DbB, SQL_REFS, '5000');
    for var S: TSite in Sites do
    begin
      var Rw: TArray<Integer>:= RowsOf(B, S.Name, S.Rcv);
      var Tb: string:= (if S.HasTb then S.Tb else S.T);
      FRec.Add(Ids[Ix], (Length(Rw) > 0) and (TypeDiffers(B, Rw, Tb) = 0), 'rows=' + IntToStr(Length(Rw)));
      var Ok: Boolean:= False;
      if S.HasX then
      begin
        for var I: Integer in Rw do
          if B.Cell(I, 'external_target') = S.X then
            Ok:= True;
      end
      else
      begin
        Ok:= Length(Rw) > 0;
        for var I: Integer in Rw do
          if B.Cell(I, 'external_target') <> '' then
            Ok:= False;
      end;
      FRec.Add(Ids[Ix + 1], Ok);
      Ix:= Ix + 2;
    end;
    var Other: Integer:= 0;
    for var I: Integer:= 0 to B.Count - 1 do
      if TT5.Like(B.Cell(I, 'external_target'), '*TOtherLib*') then
        Inc(Other);
    FRec.Add(Ids[Ix], Other = 0);
    var Ea: string:= Dump(TT5.SqlN(Fx, DbA, SQL_EDGES, '5000'), ['name_text', 'receiver_text', 'target_symbol_id']);
    var Eb: string:= Dump(TT5.SqlN(Fx, DbB, SQL_EDGES, '5000'), ['name_text', 'receiver_text', 'target_symbol_id']);
    FRec.Add(Ids[Ix + 1], (Ea.Length > 0) and (Ea = Eb));
    var D1: string:= Dump(TT5.SqlN(Fx, DbB, SQL_DUMP, '5000'), ['id', 'receiver_type_text', 'external_target']);
    TT3.Go(Fx, ['index', Fx.P('app'), '--db', DbB, '--library-db', LibDb, '--resolve-only']);
    TT3.Go(Fx, ['index', Fx.P('app'), '--db', DbB, '--library-db', LibDb, '--resolve-only']);
    var D2: string:= Dump(TT5.SqlN(Fx, DbB, SQL_DUMP, '5000'), ['id', 'receiver_type_text', 'external_target']);
    FRec.Add(Ids[Ix + 2], (D1.Length > 0) and (D1 = D2));
    var Meta: TTwinRows:= TT5.SqlN(Fx, DbB, 'select value from schema_meta where key = ''external_stores''', '5000');
    FRec.Add(Ids[Ix + 3], (Meta.Count > 0) and TT5.Like(Meta.Cell(0, 'value'), '*lib.sqlite*'));
    N:= Ix + 3;  // dl:ok magic-literal@2ba9 -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
    if N <> High(Ids) then
      raise Exception.Create('check count drift: ' + IntToStr(N) + ' vs ' + IntToStr(High(Ids)));  // dl:ok raise-bare-exception@c766 -- REVIEWED 2026-12-07 DTEST5B: test helper raises on a missing fixture; DUnitX reports it as the test failure
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1ReceiverTypeTextTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1ReceiverTypeTextTest.T1ReceiverTypeTextCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ReceiverTypeTextCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT5bs1ReceiverTypeTextTest);

end.
