unit DLT.T4e7.CyclefixR1r2ComposeDcc;

/// <summary>Twin of run_cyclefix_r1r2_compose_dcc.ps1 (lane 150 CY1, 150-CY-11): R1 (routine-call inversion) and R2 (member
/// hand-over through an extracted interface) composed on ONE edge. Fixture: tests\fixtures\cyclefix\memberwrite patched so
/// DemoUIConnect also calls a free routine GageBeep(pTimes) of DemoGagePort inside OnData. c0 the patched fixture builds and
/// prints the beep line; c1 the plan cuts demouiconnect -> demogageport by member hand-over AND routine-call inversion, no
/// edge-still-used; c2 `--fix --apply` exits 0, the consumer calls GageBeepPtr, the applied copy builds, stdout byte-identical,
/// no cycle after a re-index; pc1 the pointer assignment removed still compiles and its stdout differs; k1 a signature type the
/// composed leaf cannot carry (TStrings) is refused manual-edit.</summary>
/// <remarks>12 checks as the runner -> 12 tests with the runner's labels. The engine reads the per-process scratch COPY of the
/// platform library (TS11Lib.Path), where the runner passed the real one read-only; `--fix --apply` holds a dcc slot of the
/// machine-wide gate while the engine's own compile gate runs. msbuild through TT4e7.GatedBat. Without RAD Studio / the library
/// every test passes as SKIP, as the runner exits SKIP. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_r1r2_compose_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7CyclefixR1r2ComposeDccTest = class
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
    procedure TT4e7CyclefixR1r2ComposeDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e7.Common,
  DLT.T4e7.CycDcc,
  DLT.T4fs11.Common;

const
  N_BASE = 1;
  N_PLAN = 2;
  N_KCASE = 3;

type
  /// <summary>One indexed private copy of the patched fixture.</summary>
  TProj = record
    Root, Dproj, Db: string;
  end;

const
  CHK: array[0..11] of string = ('c0.1 the patched fixture builds', 'c0.2 it prints the beep line',
    'c1.1 the plan cuts demouiconnect -> demogageport by member hand-over',
    'c1.2 ... and routine-call inversion of GageBeep on the same edge, no edge-still-used',
    'c2.1 --fix --apply: exit 0 (the dcc gate passed)', 'c2.2 DemoUIConnect calls GageBeepPtr and no longer uses DemoGagePort',
    'c2.3 the applied copy builds (independent msbuild)', 'c2.4 stdout byte-identical to the untouched build',
    'c2.5 no cycle after a re-index', 'pc1a it still compiles', 'pc1b its stdout DIFFERS (the compare has teeth)',
    'k1 refused manual-edit naming TStrings, no composed cut');

function Ids: TArray<string>;
begin
  SetLength(Result, Length(CHK));
  for var I: Integer:= 0 to High(CHK) do
    Result[I]:= CHK[I];
end;

/// <summary>New-Proj: a private copy of the fixture, patched (GageBeep), optionally patched again, indexed.</summary>
function NewProj(pFx: TT4e7Fx; pN: Integer; pK: Boolean): TProj;
begin
  Result.Root:= pFx.P('p' + pN.ToString);
  TCycDcc.CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\memberwrite'), Result.Root);
  var G: string:= TPath.Combine(Result.Root, 'DemoGagePort.pas');
  TCycDcc.EditText(G, '  end;~~implementation', '  end;~~/// <summary>Beeps the gage.</summary>~/// <param name="pTimes">How often.</param>~' +
    'procedure GageBeep(pTimes: Integer);~~implementation');
  TCycDcc.EditText(G, 'constructor TDemoGagePort.Create',
    'procedure GageBeep(pTimes: Integer);~begin~  Writeln(''beep '', pTimes);~end;~~constructor TDemoGagePort.Create');
  var U: string:= TPath.Combine(Result.Root, 'DemoUIConnect.pas');
  TCycDcc.EditText(U, '    Log.Add(''data '' + InBuf);', '    Log.Add(''data '' + InBuf);~    GageBeep(2);');
  if pK then
  begin
    TCycDcc.EditText(G, 'procedure GageBeep(pTimes: Integer);', 'procedure GageBeep(pTimes: Integer; pLog: TStrings);');
    TCycDcc.EditText(U, '    GageBeep(2);', '    GageBeep(2, nil);');
  end;
  Result.Dproj:= TPath.Combine(Result.Root, 'MemberWrite.dproj');
  Result.Db:= Result.Root + '.sqlite';
  TCycDcc.IndexProject(pFx.Work, Result.Dproj, Result.Db, '');
end;

procedure RunAll(pRec: TC4Rec; pFx: TT4e7Fx; const pLib: string);
begin
  var B: TProj:= NewProj(pFx, N_BASE, False);
  var B0: TCycBuild:= TCycDcc.Build(pFx.Work, B.Dproj);
  pRec.Add(CHK[0], B0.Ok, B0.Errors);
  var Out0: string:= TCycDcc.RunProgram(B.Dproj);
  pRec.Add(CHK[1], PsMatch(Out0, 'beep 2'), Out0);
  var P: TProj:= NewProj(pFx, N_PLAN, False);
  var Plan: string:= TCycDcc.Engine(pFx.Work, ['cycles', '--plan', '--db', P.Db, '--library-db', pLib]).StdOut;
  pRec.Add(CHK[2], PsMatch(Plan, 'Cut the edge `demouiconnect -> demogageport` by \*\*member hand-over'), Plan);
  pRec.Add(CHK[3], PsMatch(Plan, 'On the same edge, \*\*routine-call inversion\*\* of `GageBeep`') and
    not PsMatch(Plan, 'refused: edge-still-used'), Plan);
  var F: TDLProcResult;
  begin
    var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-18 TESTCONVAJ: the reference IS the held gate slot; dropping it releases the slot
    F:= TCycDcc.Engine(pFx.Work, ['cycles', '--fix', '--apply', '--no-backup', '--build-timeout', '1800', '--project', P.Dproj,
      '--db', P.Db, '--library-db', pLib]);
    Held:= nil;
  end;
  pRec.Add(CHK[4], F.ExitCode = 0, 'exit=' + F.ExitCode.ToString + ' ' + F.StdOut);
  var Ui: string:= TCycDcc.ReadText(TPath.Combine(P.Root, 'DemoUIConnect.pas'));
  pRec.Add(CHK[5], PsMatch(Ui, 'GageBeepPtr\(2\)') and not PsMatch(Ui, '(?m)^\s*DemoGagePort[;,]'), Ui);
  var B1: TCycBuild:= TCycDcc.Build(pFx.Work, P.Dproj);
  pRec.Add(CHK[6], B1.Ok, B1.Errors);
  var Out1: string:= TCycDcc.RunProgram(P.Dproj);
  pRec.Add(CHK[7], (Out0 <> TCycDcc.NO_EXE) and (Out1 = Out0), 'before=[' + Out0 + '] after=[' + Out1 + ']');
  TCycDcc.Engine(pFx.Work, ['index', '--project', P.Dproj, '--db', P.Db]);
  var C1: string:= TCycDcc.Engine(pFx.Work, ['cycles', '--db', P.Db]).StdOut;
  pRec.Add(CHK[8], PsMatch(C1, 'No circular unit dependencies found\.'), C1);
  TCycDcc.EditText(TPath.Combine(P.Root, 'DemoGagePort.pas'), '  GageBeepPtr := GageBeep;~', '');
  var Bc: TCycBuild:= TCycDcc.Build(pFx.Work, P.Dproj);
  pRec.Add(CHK[9], Bc.Ok, Bc.Errors);
  var OutC: string:= TCycDcc.RunProgram(P.Dproj);
  pRec.Add(CHK[10], (OutC <> TCycDcc.NO_EXE) and (OutC <> Out0), 'after=[' + OutC + ']');
  var K: TProj:= NewProj(pFx, N_KCASE, True);
  var Kp: string:= TCycDcc.Engine(pFx.Work, ['cycles', '--plan', '--db', K.Db, '--library-db', pLib]).StdOut;
  pRec.Add(CHK[11], PsMatch(Kp, 'routine-call inversion and member hand-over on one edge: `GageBeep` names `TStrings`') and
    not TRegEx.IsMatch(Kp, 'On the same edge, \*\*routine-call inversion'), Kp);
end;

procedure TDLT4e7CyclefixR1r2ComposeDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat';
    Exit;
  end;
  if not TS11Lib.Available(True) then
  begin
    FSkip:= 'SKIP: no platform library DB';
    Exit;
  end;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7r1r2');
  try
    try
      RunAll(FRec, Fx, TS11Lib.Path(True));
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7CyclefixR1r2ComposeDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7CyclefixR1r2ComposeDccTest.TT4e7CyclefixR1r2ComposeDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7CyclefixR1r2ComposeDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7CyclefixR1r2ComposeDccTest);

end.
