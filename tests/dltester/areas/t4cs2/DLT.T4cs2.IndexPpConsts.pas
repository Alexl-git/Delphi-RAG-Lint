unit DLT.T4cs2.IndexPpConsts;

/// <summary>Twin of run_index_pp_consts.ps1 (lane INC3): {$IF} sees the true constants Delphi lets it see: declared earlier in the same file (active text only) or in a unit of the uses clause (a project unit scanned by a per-unit pre-pass, a library unit answered from the library DB's const signature); typed constants are not true constants; Declared(X) asks the same symbol table; a name nothing resolves keeps the False branch AND raises the pp-unresolved-if hint (with "typed constant" wording for typed ones). Fixture tests\fixtures\pp_consts: one {$IF} per case picks CASE_YES.INC or CASE_NO.INC, which is read back from the .inc rows of the index; editing DEBUG2 = 3 to 4 flips the picks (positive control).</summary>
/// <remarks>30 runner checks -> 30 tests, 1:1 (ids = the runner's Check names; the five "silent on resolved line n" checks keep the line in the id). Every engine call is a SPAWNED engine; the fixture folder is copied into the scratch folder and the library is the FIXTURE's own lib folder indexed into a scratch DB (no real library DB). Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_pp_consts.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IndexPpConstsTest = class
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
    procedure T1PpConstsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  ID_LIBSIG = 'library DB: LIB_LEVEL const carries its value signature';
  ID_OWNER = 'owner case: same-file const DEBUG2 = 3 -> only A.INC indexed';
  ID_SUM = 'same-file const expression LOCAL_SUM = DEBUG2 * 2 + 1 -> SUM_YES';
  ID_PROJ = 'const from a used PROJECT unit (UConsts, indexed later) -> PROJ_YES';
  ID_LIB = 'const from a used LIBRARY unit (library DB, LIB_BASE + 5) -> LIB_YES';
  ID_GHOST = 'const declared only in an inactive branch does NOT count -> GHOST_NO';
  ID_TYPED = 'typed const is not a true constant (like dcc) -> TYPED_NO';
  ID_DECL = 'Declared(): same-file const, library type, unknown name -> DECL_YES';
  ID_NOSUCH = 'unresolved name keeps the False branch -> NOSUCH_NO';
  ID_LTYPED = 'EXT-E4: typed const from a LIBRARY unit is not a true constant -> LTYPED_NO';
  ID_TC_MODS = 'EXT-E4: TYPED_C modifiers carry typed';
  ID_TC_SIG = 'EXT-E4: TYPED_C signature unchanged (Integer = 3)';
  ID_D2_MODS = 'EXT-E4: true const DEBUG2 has no typed modifier';
  ID_D2_SIG = 'EXT-E4: true const DEBUG2 signature unchanged (Integer = 3)';
  ID_LT_MODS = 'EXT-E4: library LIB_TYPED modifiers carry typed';
  ID_LB_MODS = 'EXT-E4: library true const LIB_BASE has no typed modifier';
  ID_L64 = 'pp-unresolved-if fires on {$IF NOSUCHNAME = 1} (line 64)';
  ID_L46 = 'pp-unresolved-if fires on the inactive-only GHOST (line 46)';
  ID_L52 = 'pp-unresolved-if fires on the typed const TYPED_C (line 52)';
  ID_L70 = 'EXT-E4: pp-unresolved-if fires on the LIBRARY typed const LIB_TYPED (line 70)';
  ID_H52 = 'EXT-E4: hint names TYPED_C as a typed constant';
  ID_H70 = 'EXT-E4: hint names LIB_TYPED as a typed constant';
  ID_H64 = 'EXT-E4 control: NOSUCHNAME hint does NOT say typed constant';
  ID_FLIP_B = 'positive control: DEBUG2 = 4 -> only B.INC indexed';
  ID_FLIP_SUM = 'positive control: LOCAL_SUM = 9 now -> SUM_NO';
  SILENT_LINES: array[0..4] of Integer = (22, 28, 34, 40, 58);

function IdSilent(pLine: Integer): string;
begin
  Result:= 'pp-unresolved-if silent on resolved line ' + IntToStr(pLine);
end;

/// <summary>The runner's IncLeaves: the sorted leaf names of every indexed .inc file.</summary>
function IncLeaves(pFx: TC4Fx; const pDb: string): TArray<string>;
begin
  Result:= nil;
  var R: TTwinRows:= TT3.Sql(pFx, pDb, 'SELECT path FROM files WHERE path LIKE ''%.inc''');
  for var I: Integer:= 0 to R.Count - 1 do
    Result:= Result + [ExtractFileName(R.Cell(I, 'path').Replace('/', '\'))];
  TArray.Sort<string>(Result);
end;

function HasLeaf(const pSet: TArray<string>; const pLeaf: string): Boolean;
begin
  Result:= False;
  for var S: string in pSet do
    if SameText(S, pLeaf) then
      Exit(True);
end;

/// <summary>The runner's Picks: the wanted branch's include was indexed and the other one was not.</summary>
function Picks(const pSet: TArray<string>; const pCase, pWant: string): Boolean;
begin
  var Other: string:= (if pWant = 'YES' then 'NO' else 'YES');
  Result:= HasLeaf(pSet, pCase + '_' + pWant + '.INC') and not HasLeaf(pSet, pCase + '_' + Other + '.INC');
end;

/// <summary>The runner's ConstRow: modifiers and signature of one const symbol ('&lt;none&gt;' twice when absent).</summary>
procedure ConstRow(pFx: TC4Fx; const pDb, pName: string; out pMods, pSig: string);
begin
  var R: TTwinRows:= TT3.Sql(pFx, pDb, 'SELECT COALESCE(modifiers,'''') AS m, COALESCE(signature,'''') AS s FROM symbols WHERE name = ''' + pName + ''' AND kind = ''const''');  // dl:ok sql-injection-concat@9514 -- REVIEWED 2026-12-06 DTEST4C: the concatenated part is a constant symbol name or key of this twin's own fixture, queried on a scratch DB; no outside input
  pMods:= (if R.Count > 0 then R.Cell(0, 'm') else '<none>');
  pSig:= (if R.Count > 0 then R.Cell(0, 's') else '<none>');
end;

function HintAt(const pFinds: TArray<TTwinFind>; pLine: Integer): string;
begin
  Result:= '';
  for var F: TTwinFind in pFinds do
    if (F.Rule = 'pp-unresolved-if') and (F.Line = pLine) then
      Result:= Result + F.Msg + ' ';
  Result:= Result.Trim;
end;

function FiresAt(const pFinds: TArray<TTwinFind>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in pFinds do
    if (F.Rule = 'pp-unresolved-if') and (F.Line = pLine) then
      Exit(True);
end;

procedure TDLT4cs2IndexPpConstsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2ppconsts');
  try
    Fx.CopyFixture('tests\fixtures\pp_consts', 'pp_consts');
    var Proj: string:= Fx.P('pp_consts\app\PPC.dproj');
    var Main: string:= Fx.P('pp_consts\app\UMain.pas');
    var LibDb: string:= Fx.P('lib.sqlite');
    var Db: string:= Fx.P('p.sqlite');
    TT3.Go(Fx, ['index', Fx.P('pp_consts\lib'), '--db', LibDb, '--library-db', 'none']);
    var Sig: TTwinRows:= TT3.Sql(Fx, LibDb, 'SELECT signature FROM symbols WHERE name = ''LIB_LEVEL'' AND kind = ''const''');
    var SigText: string:= '';
    for var I: Integer:= 0 to Sig.Count - 1 do
      SigText:= SigText + Sig.Cell(I, 'signature');  // dl:ok concat-in-loop@25ce -- REVIEWED 2026-12-06 DTEST4C: a few characters per cell / line of a small fixture file
    FRec.Add(ID_LIBSIG, C4Rx(SigText, 'LIB_BASE\s*\+\s*5'), SigText);
    TT3.Go(Fx, ['index', '--project', Proj, '--db', Db, '--platform', 'win64', '--library-db', LibDb]);
    var Inc: TArray<string>:= IncLeaves(Fx, Db);
    FRec.Add(ID_OWNER, HasLeaf(Inc, 'A.INC') and not HasLeaf(Inc, 'B.INC'), '');
    FRec.Add(ID_SUM, Picks(Inc, 'SUM', 'YES'), '');
    FRec.Add(ID_PROJ, Picks(Inc, 'PROJ', 'YES'), '');
    FRec.Add(ID_LIB, Picks(Inc, 'LIB', 'YES'), '');
    FRec.Add(ID_GHOST, Picks(Inc, 'GHOST', 'NO'), '');
    FRec.Add(ID_TYPED, Picks(Inc, 'TYPED', 'NO'), '');
    FRec.Add(ID_DECL, Picks(Inc, 'DECL', 'YES'), '');
    FRec.Add(ID_NOSUCH, Picks(Inc, 'NOSUCH', 'NO'), '');
    FRec.Add(ID_LTYPED, Picks(Inc, 'LTYPED', 'NO'), '');

    var TcMods, TcSig, D2Mods, D2Sig, LtMods, LtSig, LbMods, LbSig: string;
    ConstRow(Fx, Db, 'TYPED_C', TcMods, TcSig);
    ConstRow(Fx, Db, 'DEBUG2', D2Mods, D2Sig);
    ConstRow(Fx, LibDb, 'LIB_TYPED', LtMods, LtSig);
    ConstRow(Fx, LibDb, 'LIB_BASE', LbMods, LbSig);
    FRec.Add(ID_TC_MODS, C4Rx(TcMods, '\btyped\b'), 'mods=''' + TcMods + '''');
    FRec.Add(ID_TC_SIG, SameText(TcSig, 'Integer = 3'), 'sig=''' + TcSig + '''');
    FRec.Add(ID_D2_MODS, (D2Mods <> '<none>') and not C4Rx(D2Mods, '\btyped\b'), 'mods=''' + D2Mods + '''');
    FRec.Add(ID_D2_SIG, SameText(D2Sig, 'Integer = 3'), 'sig=''' + D2Sig + '''');
    FRec.Add(ID_LT_MODS, C4Rx(LtMods, '\btyped\b'), 'mods=''' + LtMods + '''');
    FRec.Add(ID_LB_MODS, (LbMods <> '<none>') and not C4Rx(LbMods, '\btyped\b'), 'mods=''' + LbMods + '''');

    var Finds: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint', Main, '--db', Db, '--library-db', LibDb, '--project', Proj, '--platform', 'win64',
      '--rule', 'pp-unresolved-if', '--json']).Both);
    FRec.Add(ID_L64, FiresAt(Finds, 64), '');  // dl:ok magic-literal@8f77 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(ID_L46, FiresAt(Finds, 46), '');  // dl:ok magic-literal@ad12, large-magic-number@ad12 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_L52, FiresAt(Finds, 52), '');  // dl:ok large-magic-number@1574, magic-literal@1574 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(ID_L70, FiresAt(Finds, 70), '');  // dl:ok large-magic-number@4185, magic-literal@4185 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var M52: string:= HintAt(Finds, 52);  // dl:ok large-magic-number@35f8, magic-literal@35f8 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var M70: string:= HintAt(Finds, 70);  // dl:ok large-magic-number@079c, magic-literal@079c -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var M64: string:= HintAt(Finds, 64);  // dl:ok magic-literal@468d -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(ID_H52, C4Rx(M52, 'TYPED_C \(typed constant'), M52);
    FRec.Add(ID_H70, C4Rx(M70, 'LIB_TYPED \(typed constant'), M70);
    FRec.Add(ID_H64, C4Rx(M64, 'NOSUCHNAME') and not C4Rx(M64, 'typed constant'), M64);
    for var L: Integer in SILENT_LINES do
      FRec.Add(IdSilent(L), not FiresAt(Finds, L), '');

    TFile.WriteAllText(Main, TFile.ReadAllText(Main, TEncoding.ASCII).Replace('DEBUG2 = 3;', 'DEBUG2 = 4;'), TEncoding.ASCII);
    TT3.Go(Fx, ['index', '--project', Proj, '--db', Db, '--platform', 'win64', '--library-db', LibDb]);
    var Inc2: TArray<string>:= IncLeaves(Fx, Db);
    FRec.Add(ID_FLIP_B, HasLeaf(Inc2, 'B.INC') and not HasLeaf(Inc2, 'A.INC'), '');
    FRec.Add(ID_FLIP_SUM, Picks(Inc2, 'SUM', 'NO'), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IndexPpConstsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IndexPpConstsTest.T1PpConstsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PpConstsCheck', [ID_LIBSIG, ID_OWNER, ID_SUM, ID_PROJ, ID_LIB, ID_GHOST, ID_TYPED, ID_DECL, ID_NOSUCH, ID_LTYPED, ID_TC_MODS,
    ID_TC_SIG, ID_D2_MODS, ID_D2_SIG, ID_LT_MODS, ID_LB_MODS, ID_L64, ID_L46, ID_L52, ID_L70, ID_H52, ID_H70, ID_H64,
    IdSilent(22), IdSilent(28), IdSilent(34), IdSilent(40), IdSilent(58), ID_FLIP_B, ID_FLIP_SUM]);  // dl:ok magic-literal@e196, large-magic-number@e196 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
  TDUnitX.RegisterTestFixture(TDLT4cs2IndexPpConstsTest);

end.
