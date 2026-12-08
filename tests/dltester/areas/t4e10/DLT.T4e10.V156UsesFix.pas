unit DLT.T4e10.V156UsesFix;

/// <summary>Twin of run_v156_USESFIX.ps1: v156 USESFIX, uses-fix moves an interface entry that compiles whatever the shape of its uses clause (cases A..D: dry run MOVED, --apply writes it, the copy is built with dcc64 and run) and still refuses a move the compiler rejects (N) or an entry shape it will not edit (S).</summary>
/// <remarks>FIXDCC: uses-fix verifies by compiling, so every engine call runs inside one TT4eDcc.Slot and the per-case dcc64 build goes through TT4e10.GatedBat (scratch copy of tests\cyclefix\shop, never the tree). rsvars missing -> the runner's FATAL exit 2, here every check passes as SKIP. 4 x 7 + 5 + 3 = 36 checks -> 36 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_USESFIX.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V156UsesFixTest = class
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
    procedure TT4e10UsesFixCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e10.Common;

const
  CASES = 'ABCD';
  TAIL_LINES = 2;
  RUN_TIMEOUT_MS = 60000;
  POS_SUFFIX: array[0..6] of string = (': dry run MOVES AppMain', ': no skip line for AppMain', ': --apply reports 1 move',
    ': AppMain is gone from the interface and present in the implementation uses', ': the written file is CRLF, 7-bit',
    ': the copy BUILDS with dcc64 (Shop.exe written)', ': the built Shop.exe runs');
  C_N: array[0..4] of string = ('N: CONTROL the edited copy builds as it stands (AppMain in the interface)', 'N: the move is skipped',
    'N: the reason is the VERIFY half, with the compiler code', 'N: the reason is not the entry shape',
    'N: --apply left Orders.pas byte-identical');
  C_S: array[0..2] of string = ('S: a commented entry line is skipped as "not a clean entry"', 'S: and is not reported as a failed verify',
    'S: --apply left Orders.pas byte-identical');

type
  TCase = record
    Dir: string;
    Db: string;
    Proj: string;
    UnitPath: string;
  end;

function Ids: TArray<string>;
begin
  Result:= [];
  for var K: Integer:= 1 to Length(CASES) do
    for var I: Integer:= 0 to 6 do  // dl:ok magic-literal@5e20 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      Result:= Result + [CASES[K] + POS_SUFFIX[I]];
  for var S: string in C_N do
    Result:= Result + [S];
  for var S: string in C_S do
    Result:= Result + [S];
end;

/// OrdersText of the runner: Orders.pas with the given interface uses lines; the implementation keeps System.SysUtils only.
function OrdersText(const pIntfUses: array of string; const pDecl, pEndLine: string): string;
begin
  var L: TArray<string>:= ['unit Orders;', '', 'interface', ''];
  for var U: string in pIntfUses do
    L:= L + [U];
  L:= L + ['', pDecl, '', 'implementation', '', 'uses', '  System.SysUtils;', '', 'procedure TakeOrders;', 'begin',
    '  Inc(AppMainForm.OrderCount, 3);', '  AppMainForm.Note(''orders taken: '' + IntToStr(AppMainForm.OrderCount));', pEndLine, '',
    'end.'];
  Result:= string.Join(#13#10, L) + #13#10;
end;

function NewCase(pFx: TT4e10Fx; const pId, pText: string): TCase;
begin
  Result.Dir:= pFx.P(pId);
  pFx.CopyFixture('tests\cyclefix\shop', pId);
  Result.UnitPath:= TPath.Combine(Result.Dir, 'Orders.pas');
  TFile.WriteAllText(Result.UnitPath, pText, TEncoding.ASCII);
  Result.Db:= TPath.Combine(Result.Dir, 'Shop.sqlite');
  Result.Proj:= TPath.Combine(Result.Dir, 'Shop.dproj');
  pFx.Run(['index', '--project', Result.Proj, '--db', Result.Db, '--library-db', 'none']);
end;

function UsesFix(pFx: TT4e10Fx; const pC: TCase; pApply: Boolean): TC4Res;  // dl:ok boolean-flag-parameter@4f4b -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  var A: TArray<string>:= ['uses-fix', pC.UnitPath, '--project', pC.Proj, '--db', pC.Db, '--platform', 'win64', '--format', 'text'];
  if pApply then
    A:= A + ['--apply'];
  var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-08 DTEST4E-LINT: the reference IS the held gate slot (uses-fix compiles); dropping it releases the slot
  Result:= pFx.Run(A);
  Held:= nil;
end;

/// BuildAndRun of the runner: dcc64 on Shop.dpr (gated), then the exe is run.
function BuildAndRun(const pC: TCase; out pRan: string): Boolean;
begin
  var Out: string:= TPath.Combine(pC.Dir, 'out');
  TDirectory.CreateDirectory(Out);
  var B: TDLProcResult:= TT4e10.GatedBat(pC.Dir, 'dcc.bat', ['cd /d "' + pC.Dir + '"',
    'dcc64 -B -Q -NSSystem -E"' + Out + '" -NU"' + Out + '" Shop.dpr']);
  var Exe: string:= TPath.Combine(Out, 'Shop.exe');
  Result:= TT4e10.BuildOk(B) and TFile.Exists(Exe);
  pRan:= '';
  if Result then
    pRan:= TDLProcess.Run(Exe, [], Out, RUN_TIMEOUT_MS).Both;
end;

procedure TDLT4e10V156UsesFixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10usesfix');
  try
    try
      if not TT4eDcc.Available then
      begin
        for var Id: string in Ids do
          FRec.Add(Id, True, 'SKIP: no rsvars');
        Exit;
      end;
      var UsesL: array[0..3] of TArray<string>;
      UsesL[0]:= ['uses', '  AppMain;'];
      UsesL[1]:= ['uses AppMain;'];
      UsesL[2]:= ['uses System.Classes, AppMain;'];
      UsesL[3]:= ['uses', '  System.Classes,', '  AppMain;'];
      for var K: Integer:= 1 to Length(CASES) do
      begin
        var Id: string:= CASES[K];
        var C: TCase:= NewCase(Fx, Id, OrdersText(UsesL[K - 1], 'procedure TakeOrders;', 'end;'));
        var Dry: TC4Res:= UsesFix(Fx, C, False);
        FRec.Add(Id + POS_SUFFIX[0], TRegEx.IsMatch(Dry.Out, '(?m)^\s+MOVED\s+AppMain\s+interface -> implementation'),
          'got: ' + TT4e10.Tail(Dry.Out, TAIL_LINES));
        FRec.Add(Id + POS_SUFFIX[1], not TRegEx.IsMatch(Dry.Out, '(?m)^\s+skip\s+AppMain'));
        var Ap: TC4Res:= UsesFix(Fx, C, True);
        FRec.Add(Id + POS_SUFFIX[2], C4Rx(Ap.Out, 'APPLIED 1 move\(s\)'));
        var Txt: string:= TFile.ReadAllText(C.UnitPath, TEncoding.ASCII);
        var P: Integer:= Txt.IndexOf(#13#10'implementation');
        var Impl: string:= Txt.Substring(P);
        var Intf: string:= Txt.Substring(0, P);
        var Live: string:= '';
        for var Ln: string in TT4e10.Lines(Intf) do
          if (not TRegEx.IsMatch(Ln, '^\s*//')) and TRegEx.IsMatch(TRegEx.Replace(Ln, '\{[^}]*\}', ''), '\bAppMain\b') then
            Live:= Live + Ln;  // dl:ok concat-in-loop@07ab -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
        FRec.Add(Id + POS_SUFFIX[3], (Live = '') and TRegEx.IsMatch(Impl, '(?m)^\s*AppMain,\s+\{ drag-lint: moved here \}'),
          'interface still has: ' + Live);
        var Raw: TBytes:= TFile.ReadAllBytes(C.UnitPath);
        var Crlf: Boolean:= True;
        for var J: Integer:= 0 to High(Raw) do
          if (Raw[J] > 127) or ((Raw[J] = 10) and ((J = 0) or (Raw[J - 1] <> 13))) then  // dl:ok magic-literal@8471, large-magic-number@8471 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
            Crlf:= False;
        FRec.Add(Id + POS_SUFFIX[4], Crlf);
        var Ran: string;
        var Built: Boolean:= BuildAndRun(C, Ran);
        FRec.Add(Id + POS_SUFFIX[5], Built, 'log=' + TPath.Combine(C.Dir, 'dcc.bat'));
        FRec.Add(Id + POS_SUFFIX[6], C4Rx(Ran, 'orders taken: 3'), 'got: ' + Ran.Trim);
      end;
      { N -- the compiler, not the index, has the last word }
      var CN: TCase:= NewCase(Fx, 'N', OrdersText(['uses', '  AppMain;'], 'procedure TakeOrders;', 'end;'));
      TFile.WriteAllText(CN.UnitPath, OrdersText(['uses', '  AppMain;'], 'procedure TakeOrders; function Main: TAppMain;',
        'end; function Main: TAppMain; begin Result:= AppMainForm; end;'), TEncoding.ASCII);
      var Ran2: string;
      FRec.Add(C_N[0], BuildAndRun(CN, Ran2));
      var H0: TBytes:= TFile.ReadAllBytes(CN.UnitPath);
      var Neg: TC4Res:= UsesFix(Fx, CN, True);
      FRec.Add(C_N[1], TRegEx.IsMatch(Neg.Out, '(?m)^\s+skip\s+AppMain') and not C4Rx(Neg.Out, 'MOVED'), 'got: ' + Neg.Out.Trim);
      FRec.Add(C_N[2], TRegEx.IsMatch(Neg.Out, 'skip\s+AppMain\s+\(move did not verify: .*E2003'), 'got: ' + Neg.Out.Trim);
      FRec.Add(C_N[3], not C4Rx(Neg.Out, 'not a clean entry'));
      FRec.Add(C_N[4], C4SameBytes(H0, TFile.ReadAllBytes(CN.UnitPath)));
      { S -- an entry the editor will not touch says so }
      var CS: TCase:= NewCase(Fx, 'S', OrdersText(['uses', '  AppMain; // main form'], 'procedure TakeOrders;', 'end;'));
      var HS: TBytes:= TFile.ReadAllBytes(CS.UnitPath);
      var Sh: TC4Res:= UsesFix(Fx, CS, True);
      FRec.Add(C_S[0], TRegEx.IsMatch(Sh.Out, 'skip\s+AppMain\s+\(not a clean entry: line 6 '), 'got: ' + Sh.Out.Trim);
      FRec.Add(C_S[1], not C4Rx(Sh.Out, 'did not verify'));
      FRec.Add(C_S[2], C4SameBytes(HS, TFile.ReadAllBytes(CS.UnitPath)));
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e10V156UsesFixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V156UsesFixTest.TT4e10UsesFixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10UsesFixCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V156UsesFixTest);

end.
