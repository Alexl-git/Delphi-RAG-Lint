unit DLT.T3s3.X71UsagesModes;

/// <summary>Twin of run_v163_X71_usages_modes.ps1. 1.63 EXT163-FACTS.1b: `usages` buckets and member_accesses.mode on a DB that carries refs.access_mode (X6-1), and X7-1: a pre-1.63 DB read by the lane engine gives the buckets of the old engine line by line (part A); on a 1.63 DB read / write / readwrite / var land in reads / writes (part B); `Inc(P.Count)` is readwrite in refs and read in member_accesses, a var argument persists accessor_kind var-arg (part C).</summary>
/// <remarks>Same 10 checks as the runner (A x3 Filtered / Count / Tag, B x3, C x4 lines 38 39 35 37 -> 10 tests). Part A needs a frozen engine OLDER than the engine under test (DRAGLINT_OLD_EXE, used as the runner uses it: the runner exits 2 without one); without it the three A tests are Assert.Pass('SKIP...') (SKIP-ONLY in TWINNED.txt). Fixture tests\fixtures\v163\x61-member-mode is copied into scratch folders, indexed and read by SPAWNED engines (old engine for the old DB, the lane engine for both). Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_X71_usages_modes.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3X71UsagesModesTest = class
  strict private
    FRec: TC4Rec;
    FOldGone: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1X71UsagesModesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T3s3.Common,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s2.Common;

const
  OldId = 'A pre-1.63 DB: usages %s equals 1.61';
WantB: array[0..2] of string = ('reads=28,35 writes=30,32,34,37,39 calls=', 'reads= writes=38 calls=', 'reads= writes=33 calls=');  NamesB: array[0..2] of string = ('Filtered', 'Count', 'Tag');  LinesC: array[0..3] of Integer = (38, 39, 35, 37);  WantC: array[0..3] of string = ('read/readwrite/', 'read/var/var-arg', 'read/read/', 'write/write/');  WhyC: array[0..3] of string = ('X7-1 Inc(P.Count): readwrite in refs, read in member_accesses', 'X7-1 TakeVar(P.Filtered): the var-arg write persisted', 'control if P.Filtered', 'control P.Filtered :=');

/// <summary>The runner's Get-Buckets + Show: the sorted lines of the reads / writes / calls buckets of `usages --name --json` of one engine on one DB.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pExe">The engine that answers.</param>
/// <param name="pDb">The DB.</param>
/// <param name="pName">The member name.</param>
/// <param name="pOk">False when the answer was not JSON (the runner's $null).</param>
/// <returns>"reads=.. writes=.. calls=.." or "no answer".</returns>
function Buckets(pFx: TC4Fx; const pExe, pDb, pName: string; out pOk: Boolean): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(pExe, ['usages', '--name', pName, '--db', pDb, '--json'], pFx.Work, 120000);  // dl:ok large-magic-number@63a6, magic-literal@63a6 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  var J: TJSONValue:= TT3s2.Json(R.StdOut);
  pOk:= J <> nil;
  Result:= 'no answer';
  if not pOk then
    Exit;
  try
    Result:= '';
    for var B: string in ['reads', 'writes', 'calls'] do
    begin
      var Lines: TArray<Integer>:= nil;
      for var O: TJSONObject in C4Objs(J, B) do
        Lines:= Lines + [C4Int(O, 'line')];
      TArray.Sort<Integer>(Lines);
      Result:= Result + (if Result = '' then '' else ' ') + B + '=' + TT3.Show(Lines);
    end;
  finally
    J.Free;
  end;
end;

procedure TDLT3s3X71UsagesModesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3x71usagesmodes');
  try
    const FxRel = 'tests\fixtures\v163\x61-member-mode';
    var OldExe: string:= GetEnvironmentVariable('DRAGLINT_OLD_EXE');
    FOldGone:= (OldExe = '') or not TFile.Exists(OldExe);
    // Part A -- pre-1.63 DB: the lane exe reads it exactly as the old engine does
    if not FOldGone then
    begin
      Fx.CopyFixture(FxRel, 'old');
      TDLProcess.Run(OldExe, ['index', Fx.P('old'), '--db', Fx.P('old.sqlite')], Fx.Work, 600000);  // dl:ok large-magic-number@6374, magic-literal@6374 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      for var N: string in ['Filtered', 'Count', 'Tag'] do
      begin
        var OkW, OkG: Boolean;
        var Want: string:= Buckets(Fx, OldExe, Fx.P('old.sqlite'), N, OkW);
        var Got: string:= Buckets(Fx, TT3.Exe, Fx.P('old.sqlite'), N, OkG);
        FRec.Add(Format(OldId, [N]), OkW and (Want = Got), '1.61 ' + Want + ' / lane ' + Got);
      end;
    end;
    // Part B -- 1.63 DB
    var I: TT3Idx:= TT3s3.Idx(Fx, FxRel, 'new');
    for var K: Integer:= 0 to 2 do
    begin
      var Ok: Boolean;
      var Got: string:= Buckets(Fx, TT3.Exe, I.Db, NamesB[K], Ok);
      FRec.Add('B 1.63 DB: usages ' + NamesB[K], Got = WantB[K], 'got ' + Got);
    end;
    // Part C -- X7-1: the write of Inc / a var argument is carried by refs.access_mode and member_accesses.accessor_kind, not by member_accesses.mode
    var R: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT r.start_line AS ln, m.mode AS mm, r.access_mode AS am, m.accessor_kind AS ak FROM refs r JOIN member_accesses m ON m.ref_id = r.id ' +
      'WHERE r.kind = ''member-access'' AND r.start_line BETWEEN 35 AND 39');
    var Mm: TDictionary<Integer, string>:= TDictionary<Integer, string>.Create;
    try
      for var K: Integer:= 0 to R.Count - 1 do
        Mm.AddOrSetValue(StrToIntDef(R.Cell(K, 'ln'), 0), R.Cell(K, 'mm') + '/' + R.Cell(K, 'am') + '/' + R.Cell(K, 'ak'));
      for var K: Integer:= 0 to 3 do  // dl:ok magic-literal@f198 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      begin
        var Got: string:= '';
        Mm.TryGetValue(LinesC[K], Got);
        FRec.Add(Format('C mode/access_mode/accessor_kind line %d = %s (%s)', [LinesC[K], WantC[K], WhyC[K]]), Got = WantC[K], 'got=' + Got);
      end;
    finally
      Mm.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3X71UsagesModesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3X71UsagesModesTest.T1X71UsagesModesCheck(const pId: string);
begin
  if FOldGone and StartsText('A pre-1.63', pId) then
    Assert.Pass('SKIP: no frozen engine older than the one under test (DRAGLINT_OLD_EXE unset or missing); the runner exits 2 in that case');
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1X71UsagesModesCheck', ['A pre-1.63 DB: usages Filtered equals 1.61', 'A pre-1.63 DB: usages Count equals 1.61',
    'A pre-1.63 DB: usages Tag equals 1.61', 'B 1.63 DB: usages Filtered', 'B 1.63 DB: usages Count', 'B 1.63 DB: usages Tag',
    'C mode/access_mode/accessor_kind line 38 = read/readwrite/ (X7-1 Inc(P.Count): readwrite in refs, read in member_accesses)',
    'C mode/access_mode/accessor_kind line 39 = read/var/var-arg (X7-1 TakeVar(P.Filtered): the var-arg write persisted)',
    'C mode/access_mode/accessor_kind line 35 = read/read/ (control if P.Filtered)',
    'C mode/access_mode/accessor_kind line 37 = write/write/ (control P.Filtered :=)']);
  TDUnitX.RegisterTestFixture(TDLT3s3X71UsagesModesTest);

end.