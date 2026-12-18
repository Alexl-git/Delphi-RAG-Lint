unit DLT.T4e7.CyclefixRaisecastDcc;

/// <summary>Twin of run_cyclefix_raisecast_dcc.ps1 (lane 148 CY, fabcyc case 8): a member hand-over (R2) whose consumer
/// handles EInvalidCast and casts with an UNGUARDED `as` goes through the raise-preserving helper `AsDemoGagePortSurface(X)`.
/// Fixture: tests\fixtures\cyclefix\memberwrite, Attach rewritten to the unguarded try/except shape and the .dpr attaching a
/// TDemoUIConnect to a plain TComponent once. r0 the untouched copy builds and shows the EInvalidCast path; r1 the plan is
/// mechanical and names the helper; r2 `--fix --apply` exits 0, the applied copy builds, stdout and stderr byte-identical, the
/// helper is in the consumer, no cycle after a re-index; pc1 the helper raising EIntfCastError builds and its output differs;
/// u1 / u2 an unknown-type receiver (GetOwner) goes through the helper (with and without a handler); u3 a known guarded receiver
/// keeps `as IDemoGagePortSurface`; h1 a hard cast under the handler states the behaviour change.</summary>
/// <remarks>18 checks as the runner -> 18 tests with the runner's labels. The engine reads the per-process scratch COPY of the
/// platform library (TS11Lib.Path); `--fix --apply` holds a dcc slot of the machine-wide gate while the engine's own compile
/// gate runs; msbuild through TT4e7.GatedBat. The program output compared is stdout + `|stderr:` + stderr, as the runner's. Without
/// RAD Studio / the library every test passes as SKIP, as the runner exits SKIP. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_raisecast_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7CyclefixRaisecastDccTest = class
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
    procedure TT4e7CyclefixRaisecastDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e7.Common,
  DLT.T4e7.CycDcc,
  DLT.T4fs11.Common;

type
  /// <summary>One private copy of the fixture, indexed.</summary>
  TProj = record
    Root, Dproj, Db: string;
  end;

  /// <summary>Run-Fix's result.</summary>
  TFixRun = record
    Exit: Integer;
    Kinds: Integer;
    Text: string;
  end;

const
  CHK: array[0..17] of string = ('r0.1 the untouched copy builds', 'r0.2 its stdout shows the EInvalidCast path ran',
    'r1.1 the plan is mechanical, no exception-semantics refusal', 'r1.2 the cast goes through AsDemoGagePortSurface(Owner)',
    'r1.3 the Exceptions line names the helper and EInvalidCast', 'r2.1 --apply: exit 0, no refusal',
    'r2.2 the applied copy builds (independent msbuild)', 'r2.3 stdout (and stderr) byte-identical to the untouched build',
    'r2.4 the consumer holds the helper, before Attach', 'r2.5 no cycle after a re-index', 'pc1a the EIntfCastError variant compiles',
    'pc1b its output DIFFERS (EInvalidCast handler bypassed)',
    'u1.1 planned through AsDemoGagePortSurface(GetOwner), no receiver-unknown; the Exceptions line says why   (RED on 1.48.0: receiver-unknown)',
    'u1.2 --apply: exit 0, both copies build, stdout identical',
    'u2.1 planned through AsDemoGagePortSurface(GetOwner), no receiver-unknown; the Exceptions line says why   (RED on 1.48.0: receiver-unknown)',
    'u2.2 --apply: exit 0, both copies build, stdout identical',
    'u3 control: a known, guarded receiver and no handler keep `as IDemoGagePortSurface`, no helper',
    'h1 a hard cast under the EInvalidCast handler: the plan states the behaviour change   (RED on 1.48.0: no such line)');
  ATTACH_OLD = 'procedure TDemoUIConnect.Attach;~begin~  if not (Owner is TDemoGagePort) then~    Exit;~  with Owner as TDemoGagePort do~' +
    '    Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));~end;';
  ATTACH_NEW = 'procedure TDemoUIConnect.Attach;~begin~  try~    with Owner as TDemoGagePort do~' +
    '      Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));~  except~    on E: EInvalidCast do~' +
    '      Writeln(''[ui] '', E.ClassName, '': '', E.Message);~  end;~end;';
  UNK_HANDLER = 'procedure TDemoUIConnect.Attach;~begin~  try~    with GetOwner as TDemoGagePort do~' +
    '      Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));~  except~    on E: EInvalidCast do~' +
    '      Writeln(''[ui] '', E.ClassName, '': '', E.Message);~  end;~end;';
  UNK_PLAIN = 'procedure TDemoUIConnect.Attach;~begin~  with GetOwner as TDemoGagePort do~' +
    '    Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));~end;';
  UNK_WHY_1 = 'handles EInvalidCast and casts with `as TDemoGagePort` unguarded';
  UNK_WHY_2 = 'casts with `as TDemoGagePort` on a receiver whose static type is not known';

function Ids: TArray<string>;
begin
  SetLength(Result, Length(CHK));
  for var I: Integer:= 0 to High(CHK) do
    Result[I]:= CHK[I];
end;

/// <summary>New-Raise: a private copy of the fixture with Attach rewritten, optionally patched, indexed with the library copy.</summary>
function NewRaise(pFx: TT4e7Fx; const pLib, pTag, pPatchOld, pPatchNew: string): TProj;
begin
  Result.Root:= pFx.P(pTag);
  TCycDcc.CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\memberwrite'), Result.Root);
  TCycDcc.EditText(TPath.Combine(Result.Root, 'DemoUIConnect.pas'), ATTACH_OLD, ATTACH_NEW);
  var Dpr: string:= TPath.Combine(Result.Root, 'MemberWrite.dpr');
  TCycDcc.EditText(Dpr, 'uses~  System.SysUtils,', 'uses~  System.SysUtils,~  System.Classes,');
  TCycDcc.EditText(Dpr, '      GPort.ReadGage(43);', '      GPort.ReadGage(43);~      var O := TComponent.Create(nil);~      try~' +
    '        TDemoUIConnect.Create(O).Attach;~      finally~        O.Free;~      end;');
  if pPatchOld <> '' then
    TCycDcc.EditText(TPath.Combine(Result.Root, 'DemoUIConnect.pas'), pPatchOld, pPatchNew);
  Result.Dproj:= TPath.Combine(Result.Root, 'MemberWrite.dproj');
  Result.Db:= Result.Root + '.sqlite';
  TCycDcc.IndexProject(pFx.Work, Result.Dproj, Result.Db, pLib);
end;

function PlanText(pFx: TT4e7Fx; const pLib: string; const pP: TProj): string;
begin
  Result:= TCycDcc.Engine(pFx.Work, ['cycles', '--plan', '--project', pP.Dproj, '--db', pP.Db, '--library-db', pLib]).StdOut;
end;

/// <summary>Run-Fix: `cycles --fix --apply` as JSON under a held dcc slot; counts the refusals of every cycle.</summary>
function RunFix(pFx: TT4e7Fx; const pLib: string; const pP: TProj): TFixRun;
begin
  var R: TDLProcResult;
  begin
    var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-18 TESTCONVAJ: the reference IS the held gate slot; dropping it releases the slot
    R:= TCycDcc.Engine(pFx.Work, ['cycles', '--fix', '--build-timeout', '1800', '--project', pP.Dproj, '--db', pP.Db,
      '--library-db', pLib, '--format', 'json', '--apply']);
    Held:= nil;
  end;
  Result.Exit:= R.ExitCode;
  Result.Text:= R.StdOut;
  Result.Kinds:= 0;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Trim);
  try
    var Cycles: TJSONValue:= nil;
    if J is TJSONObject then
      Cycles:= TJSONObject(J).GetValue('cycles');
    if Cycles is TJSONArray then
      for var C: TJSONValue in TJSONArray(Cycles) do
      begin
        var Refs: TJSONValue:= (if C is TJSONObject then TJSONObject(C).GetValue('refusals') else nil);
        if Refs is TJSONArray then
          Inc(Result.Kinds, TJSONArray(Refs).Count);
      end;
  finally
    J.Free;
  end;
end;

procedure RunR(pRec: TC4Rec; pFx: TT4e7Fx; const pLib: string);
begin
  var B: TProj:= NewRaise(pFx, pLib, 'base', '', '');
  var B0: TCycBuild:= TCycDcc.Build(pFx.Work, B.Dproj);
  pRec.Add(CHK[0], B0.Ok, B0.Errors);
  var Out0: string:= TCycDcc.RunProgram(B.Dproj, True);
  pRec.Add(CHK[1], Out0.Contains('[ui] EInvalidCast: '), '[' + Out0 + ']');
  var P: TProj:= NewRaise(pFx, pLib, 'edit', '', '');
  var Plan: string:= PlanText(pFx, pLib, P);
  pRec.Add(CHK[2], not PsMatch(Plan, 'refused: exception-semantics') and PsMatch(Plan, 'member hand-over through an extracted interface'), Plan);
  pRec.Add(CHK[3], Plan.Contains('with AsDemoGagePortSurface(Owner) do'));
  pRec.Add(CHK[4], PsMatch(Plan, 'through `AsDemoGagePortSurface\(X\)`.*EInvalidCast\.CreateRes\(@SInvalidCast\)'));
  var A: TFixRun:= RunFix(pFx, pLib, P);
  pRec.Add(CHK[5], (A.Exit = 0) and (A.Kinds = 0), 'exit=' + A.Exit.ToString);
  var B1: TCycBuild:= TCycDcc.Build(pFx.Work, P.Dproj);
  pRec.Add(CHK[6], B1.Ok, B1.Errors);
  var Out1: string:= TCycDcc.RunProgram(P.Dproj, True);
  pRec.Add(CHK[7], (Out0 <> TCycDcc.NO_EXE) and (Out1 = Out0), 'before=[' + Out0 + '] after=[' + Out1 + ']');
  var Ui: string:= TCycDcc.ReadText(TPath.Combine(P.Root, 'DemoUIConnect.pas'));
  pRec.Add(CHK[8], PsMatch(Ui, '(?s)function AsDemoGagePortSurface\(const pX: TObject\): IDemoGagePortSurface;.*raise ' +
    'EInvalidCast\.CreateRes\(@SInvalidCast\);.*procedure TDemoUIConnect\.Attach;'));
  TCycDcc.Engine(pFx.Work, ['index', '--project', P.Dproj, '--db', P.Db, '--library-db', pLib]);
  var Left: string:= TCycDcc.Engine(pFx.Work, ['cycles', '--db', P.Db, '--library-db', 'none']).StdOut;
  pRec.Add(CHK[9], PsMatch(Left, 'No circular unit dependencies found\.'), Left);
  TCycDcc.EditText(TPath.Combine(P.Root, 'DemoUIConnect.pas'), 'raise EInvalidCast.CreateRes(@SInvalidCast);',
    'raise EIntfCastError.CreateRes(@SInvalidCast);');
  var Bc: TCycBuild:= TCycDcc.Build(pFx.Work, P.Dproj);
  pRec.Add(CHK[10], Bc.Ok, Bc.Errors);
  var OutC: string:= TCycDcc.RunProgram(P.Dproj, True);
  pRec.Add(CHK[11], (OutC <> TCycDcc.NO_EXE) and (OutC <> Out0), '[' + OutC + ']');
end;

procedure RunU(pRec: TC4Rec; pFx: TT4e7Fx; const pLib, pTag, pAttach, pWhy: string; pIdx: Integer);
begin
  var Ub: TProj:= NewRaise(pFx, pLib, pTag + '-base', ATTACH_NEW, pAttach);
  var Ub0: TCycBuild:= TCycDcc.Build(pFx.Work, Ub.Dproj);
  var UOut0: string:= TCycDcc.RunProgram(Ub.Dproj, True);
  var Up: TProj:= NewRaise(pFx, pLib, pTag + '-edit', ATTACH_NEW, pAttach);
  var UPlan: string:= PlanText(pFx, pLib, Up);
  pRec.Add(CHK[pIdx], not PsMatch(UPlan, 'receiver-unknown') and UPlan.Contains('with AsDemoGagePortSurface(GetOwner) do') and
    UPlan.Contains(pWhy), UPlan);
  var Ua: TFixRun:= RunFix(pFx, pLib, Up);
  var Ub1: TCycBuild:= TCycDcc.Build(pFx.Work, Up.Dproj);
  var UOut1: string:= TCycDcc.RunProgram(Up.Dproj, True);
  var Applied: Boolean:= (Ua.Exit = 0) and (Ua.Kinds = 0) and Ub0.Ok and Ub1.Ok;
  var Same: Boolean:= (UOut0 <> TCycDcc.NO_EXE) and (UOut1 = UOut0) and PsMatch(UOut0, 'ui connected|EInvalidCast');
  pRec.Add(CHK[pIdx + 1], Applied and Same, 'exit=' + Ua.Exit.ToString + ' base=[' + Ub0.Errors + '] applied=[' + Ub1.Errors +
    '] before=[' + UOut0 + '] after=[' + UOut1 + ']');
end;

procedure RunAll(pRec: TC4Rec; pFx: TT4e7Fx; const pLib: string);
begin
  RunR(pRec, pFx, pLib);
  RunU(pRec, pFx, pLib, 'u1', UNK_HANDLER, UNK_WHY_1, 12);
  RunU(pRec, pFx, pLib, 'u2', UNK_PLAIN, UNK_WHY_2, 14);
  var K: TProj:= NewRaise(pFx, pLib, 'u3', ATTACH_NEW, ATTACH_OLD);
  var Kplan: string:= PlanText(pFx, pLib, K);
  pRec.Add(CHK[16], Kplan.Contains('with Owner as IDemoGagePortSurface do') and not Kplan.Contains('AsDemoGagePortSurface('), Kplan);
  var H: TProj:= NewRaise(pFx, pLib, 'h1', '    with Owner as TDemoGagePort do~      Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));~  except',
    '    if Owner is TDemoGagePort then~      TDemoGagePort(Owner).Log.Add(''ui connected'');~  except');
  var Hplan: string:= PlanText(pFx, pLib, H);
  pRec.Add(CHK[17], Hplan.Contains('- Behaviour change: `DemoUIConnect.pas` handles EInvalidCast and reads through a hard cast ' +
    '`TDemoGagePort(X).M`, which becomes `(X as IDemoGagePortSurface).M`'), Hplan);
end;

procedure TDLT4e7CyclefixRaisecastDccTest.SetupFixture;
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
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7raise');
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

procedure TDLT4e7CyclefixRaisecastDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7CyclefixRaisecastDccTest.TT4e7CyclefixRaisecastDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7CyclefixRaisecastDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7CyclefixRaisecastDccTest);

end.
