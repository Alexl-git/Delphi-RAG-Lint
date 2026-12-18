unit DLT.T4e7.CyclefixShop;

/// <summary>Twin of run_cyclefix_shop.ps1 (lane v1521 SHOPDEMO): the circular-uses article's Shop project (tests\cyclefix\shop:
/// Shop.dpr + AppMain / Orders / Stock / Reports, one hub-shaped implementation-only group) as a fixture; the article's commands
/// run on fresh copies and the assertions are the article's. c0 the cycle IS found before the fix (positive control), c1
/// `cycles --hub` names appmain, c2 the `--fix --hub-surface` dry run is mechanical and writes nothing, c3 `--apply` writes 5 files
/// (1 new), compiles, is verified, leaves 4 backups, c4 the fix removes the cycle, c5 two fresh copies give byte-identical
/// sources, n1 / n2 / n3 each refuse (with-block, dirty baseline, var parameter) with the sources unchanged.</summary>
/// <remarks>18 checks as the runner -> 18 tests with the runner's labels. `--apply` runs the engine's own dcc compile gate, so every
/// `--fix` call holds a dcc slot of the machine-wide gate (DLT.T4e.Dcc). The engine runs with the project folder as its working
/// directory, DB in `_D-RAG\Shop.sqlite` and `--library-db none`, as the article does. Source identity is a SHA-1 per file. Without
/// RAD Studio every test passes as SKIP, as the runner exits SKIP. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_shop.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7CyclefixShopTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7CyclefixShopCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e7.Common,
  DLT.T4e7.CycDcc,
  DLT.T4fs11.Common;

const
  CHK: array[0..17] of string = ('c0 cycle found: 1 group, 4 units, implementation-only', 'c0 six implementation edges',
    'c1 hub is appmain, AppMainForm surface 7 refs / 4 members', 'c0 reading and planning wrote no source',
    'c2 dry run: exit 0, Verdict mechanical', 'c2 dry run wrote no source', 'c3 apply: exit 0, 5 files written (1 new), compile ok',
    'c3 prediction verified by the re-indexed cycles', 'c3 four .BCK1 backups and AppMain.Hub.pas', 'c4 no cycle left after the fix',
    'c4 spokes use AppMain.Hub, not AppMain', 'c5 written sources byte-identical on two fresh copies',
    'n1 with-block: refused, exit 1', 'n1 sources byte-identical, no AppMain.Hub.pas', 'n2 dirty baseline: refused, exit 1',
    'n2 sources byte-identical', 'n3 var parameter: refused member-write (E2197), group stays, exit 1',
    'n3 sources byte-identical, no AppMain.Hub.pas');
  DB = '_D-RAG\Shop.sqlite';
  EDGE_COUNT = 6;
  BACKUP_COUNT = 4;

function Ids: TArray<string>;
begin
  SetLength(Result, Length(CHK));
  for var I: Integer:= 0 to High(CHK) do
    Result[I]:= CHK[I];
end;

/// <summary>Get-SrcHash: name=SHA of every .pas / .dpr / .dproj of a folder, sorted by name.</summary>
function SrcHash(const pDir: string): string;
begin
  var Names: TStringList:= TStringList.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir) do
    begin
      var Ext: string:= TPath.GetExtension(F);
      if SameText(Ext, '.pas') or SameText(Ext, '.dpr') or SameText(Ext, '.dproj') then
        Names.Add(TPath.GetFileName(F));
    end;
    Names.CaseSensitive:= False;
    Names.Sort;
    Result:= '';
    for var N: string in Names do
      Result:= Result + (if Result = '' then '' else ';') + N + '=' + TT4e7.Sha1(TPath.Combine(pDir, N));
  finally
    Names.Free;
  end;
end;

/// <summary>Invoke-Dl: the engine in the project folder, stdout and stderr kept apart.</summary>
function Dl(const pRoot: string; const pArgs: array of string; pHoldSlot: Boolean): TDLProcResult;
begin
  var Held: IT4eSlot:= nil; // dl:ok write-only-local@a59a -- REVIEWED 2026-12-18 TESTCONVAJ: the reference IS the held gate slot; dropping it releases the slot
  if pHoldSlot then
    Held:= TT4eDcc.Slot(False);
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pRoot);
  Held:= nil;
end;

/// <summary>New-Shop: a fresh copy of the fixture (optionally patched), indexed into its _D-RAG\Shop.sqlite.</summary>
function NewShop(pFx: TT4e7Fx; const pTag, pFile, pOld, pNew: string): string;
begin
  Result:= pFx.P(pTag);
  TCycDcc.CopyTree(TDLPaths.Repo('tests\cyclefix\shop'), Result);
  TDirectory.CreateDirectory(TPath.Combine(Result, '_D-RAG'));
  if pFile <> '' then
    TCycDcc.EditText(TPath.Combine(Result, pFile), pOld, pNew);
  Dl(Result, ['index', '--project', 'Shop.dproj', '--db', DB, '--library-db', 'none'], False);
end;

function Cycles(const pRoot: string; const pExtra: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['cycles', '--db', DB, '--format', 'text', '--library-db', 'none'];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= Dl(pRoot, A, False);
end;

function Fix(const pRoot: string; pApply: Boolean): TDLProcResult;
begin
  var A: TArray<string>:= ['cycles', '--fix', '--hub-surface', '--project', 'Shop.dproj', '--db', DB, '--cycle', '1', '--platform',
    'win64', '--library-db', 'none'];
  if pApply then
    A:= A + ['--apply'];
  Result:= Dl(pRoot, A, True);
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= PsMatch(pText, pPattern);
end;

function Bck1Count(const pDir: string): Integer;
begin
  Result:= Length(TDirectory.GetFiles(pDir, '*.BCK1'));
end;

procedure RunBefore(pRec: TC4Rec; pFx: TT4e7Fx; out pA: string);
begin
  pA:= NewShop(pFx, '1-main', '', '', '');
  var H0: string:= SrcHash(pA);
  var C0: TDLProcResult:= Cycles(pA, []);
  pRec.Add(CHK[0], (C0.ExitCode = 0) and Rx(C0.StdOut, '1 circular unit group\(s\) found') and
    Rx(C0.StdOut, '\[4 units\] reports <-> stock <-> orders <-> appmain') and Rx(C0.StdOut, 'implementation-only'), C0.StdOut);
  var C0e: TDLProcResult:= Cycles(pA, ['--edges']);
  pRec.Add(CHK[1], C4Cnt(C0e.StdOut, '\[implementation\]') = EDGE_COUNT, C0e.StdOut);
  var C1: TDLProcResult:= Cycles(pA, ['--hub']);
  pRec.Add(CHK[2], Rx(C1.StdOut, 'hub appmain:') and Rx(C1.StdOut,
    'var AppMainForm 7 refs in 3 units \(4 member names: Note 4, OrderCount 3, Log 1, Ready 1\)'), C1.StdOut);
  Dl(pA, ['cycles', '--plan', '--project', 'Shop.dproj', '--db', DB, '--format', 'text', '--library-db', 'none'], False);
  Dl(pA, ['cycles', '--fix', '--project', 'Shop.dproj', '--db', DB, '--platform', 'win64', '--format', 'text', '--library-db', 'none'], True);
  Dl(pA, ['cycles', '--causes', '--format', 'json', '--hub-surface', '--project', 'Shop.dproj', '--db', DB, '--library-db', 'none'], False);
  pRec.Add(CHK[3], H0 = SrcHash(pA));
  var D: TDLProcResult:= Fix(pA, False);
  pRec.Add(CHK[4], (D.ExitCode = 0) and Rx(D.StdOut, 'Verdict: mechanical \(dry run'), D.Both);
  pRec.Add(CHK[5], SrcHash(pA) = H0);
end;

procedure RunApply(pRec: TC4Rec; pFx: TT4e7Fx; const pA: string);
begin
  var Ap: TDLProcResult:= Fix(pA, True);
  pRec.Add(CHK[6], (Ap.ExitCode = 0) and Rx(Ap.StdOut, 'Applied: 5 file\(s\) written, 1 new; compile ok'), Ap.Both);
  pRec.Add(CHK[7], Rx(Ap.StdOut, 'Verified: the re-indexed `cycles` output matches the prediction'));
  pRec.Add(CHK[8], (Bck1Count(pA) = BACKUP_COUNT) and TFile.Exists(TPath.Combine(pA, 'AppMain.Hub.pas')));
  var C4: TDLProcResult:= Cycles(pA, []);
  pRec.Add(CHK[9], (C4.ExitCode = 0) and Rx(C4.StdOut, 'No circular unit dependencies found\.'), C4.StdOut);
  var Orders: string:= TCycDcc.ReadText(TPath.Combine(pA, 'Orders.pas'));
  pRec.Add(CHK[10], Rx(Orders, 'AppMain\.Hub') and not Rx(Orders, 'uses\s+System\.SysUtils, AppMain;'));
  var B: string:= NewShop(pFx, '2-repeat', '', '', '');
  Fix(B, False);
  var Bp: TDLProcResult:= Fix(B, True);
  var Same: Boolean:= True;
  for var F: string in ['AppMain.pas', 'AppMain.Hub.pas', 'Orders.pas', 'Stock.pas', 'Reports.pas'] do
    if TT4e7.Sha1(TPath.Combine(pA, F)) <> TT4e7.Sha1(TPath.Combine(B, F)) then
      Same:= False;
  pRec.Add(CHK[11], (Bp.ExitCode = 0) and Same);
end;

procedure RunRefusals(pRec: TC4Rec; pFx: TT4e7Fx);
begin
  var W: string:= NewShop(pFx, '3-with', 'Stock.pas', '  if AppMainForm.Ready then~    AppMainForm.Note(''stock checked'');',
    '  with AppMainForm do~    if Ready then~      Note(''stock checked'');');
  var Hw: string:= SrcHash(W);
  var Rw: TDLProcResult:= Fix(W, True);
  pRec.Add(CHK[12], (Rw.ExitCode = 1) and Rx(Rw.StdOut, 'Verdict: refused') and Rx(Rw.StdOut, 'with-member') and
    Rx(Rw.StdOut, 'hub-surface-group-stays'), Rw.Both);
  pRec.Add(CHK[13], (SrcHash(W) = Hw) and not TFile.Exists(TPath.Combine(W, 'AppMain.Hub.pas')));
  var Dd: string:= NewShop(pFx, '4-dirty', 'Reports.pas', '  AppMainForm.Log.Add(''report: '' + IntToStr(AppMainForm.OrderCount) + '' orders'');',
    '  AppMainForm.Log.Add(''report: '' + IntToStr(AppMainForm.OrderCount) + '' orders'');~  NoSuchRoutine;');
  var Hd: string:= SrcHash(Dd);
  var Rd: TDLProcResult:= Fix(Dd, True);
  pRec.Add(CHK[14], (Rd.ExitCode = 1) and Rx(Rd.StdOut, 'dirty-baseline') and Rx(Rd.StdOut, 'NoSuchRoutine'), Rd.Both);
  pRec.Add(CHK[15], SrcHash(Dd) = Hd);
  var Vv: string:= NewShop(pFx, '5-var', 'Orders.pas', 'procedure TakeOrders;~begin~  Inc(AppMainForm.OrderCount, 3);',
    'procedure AddThree(var pCount: Integer);~begin~  Inc(pCount, 3);~end;~~procedure TakeOrders;~begin~  AddThree(AppMainForm.OrderCount);');
  var Hv: string:= SrcHash(Vv);
  var Rv: TDLProcResult:= Fix(Vv, True);
  pRec.Add(CHK[16], (Rv.ExitCode = 1) and Rx(Rv.StdOut, 'Verdict: refused') and Rx(Rv.StdOut, 'member-write') and
    Rx(Rv.StdOut, 'E2197') and Rx(Rv.StdOut, 'hub-surface-group-stays'), Rv.Both);
  pRec.Add(CHK[17], (SrcHash(Vv) = Hv) and not TFile.Exists(TPath.Combine(Vv, 'AppMain.Hub.pas')));
end;

procedure TDLT4e7CyclefixShopTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat';
    Exit;
  end;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7shop');
  try
    try
      var A: string;
      RunBefore(FRec, Fx, A);
      RunApply(FRec, Fx, A);
      RunRefusals(FRec, Fx);
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7CyclefixShopTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7CyclefixShopTest.TT4e7CyclefixShopCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7CyclefixShopCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7CyclefixShopTest);

end.
