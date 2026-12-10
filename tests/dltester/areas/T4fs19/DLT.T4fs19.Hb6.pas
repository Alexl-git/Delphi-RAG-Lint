unit DLT.T4fs19.Hb6;

/// <summary>Twin of run_v156_HB6.ps1 (1.56 lane HB6): the in-force question of `happens-before` and its three presets use-after-free, finalization and lock-held-when, asked of the fixture folders of tests\fixtures\v156-hb6 (uaf, lock, fin) indexed into scratch DBs. Every family is a set of twins that differ by ONE construct and must give DIFFERENT verdicts (YES / NO / MAY with reason and method codes), so an engine that answers one verdict for everything fails; X checks the usage errors (exit 2).</summary>
/// <remarks>Twin of run_v156_HB6.ps1. Check for check: V1, U1..U12b, L1..L5, F1..F7, X1..X5 (33 cases, same condition each: verdict, exit code 0 for YES else 1, question 'in-force', reason / method code membership, limits, event names and site counts, judged / proven counts, text-output regexes, usage exit 2 with the stderr phrase). The runner's BASE arm (a -BaseExe engine at the HB5 commit must not know the presets, exit 2 + 'unknown preset|names both events') is a SECOND test, T2S19Hb6BaseArmCheck: it runs when the environment variable DLTESTER_HB6_BASE_EXE names an engine (the runner's -BaseExe) and is skipped (Assert.Pass 'SKIP-ARM') when it is empty, exactly as the runner skips the arm without -BaseExe. Every engine call is a spawned engine (DLTESTER_ENGINE_EXE) in a scratch folder; stderr is read separately, as the runner redirects it to a file. Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_HB6.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19Hb6Test = class
  strict private
    FRec: TC4Rec;
    FBaseRan: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One case per Check of the runner (V, U, L, F, X).</summary>
    /// <param name="pId">The runner's Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19Hb6Check(const pId: string);
    /// <summary>The BASE arm: an old engine does not know the presets; SKIP-ARM without DLTESTER_HB6_BASE_EXE.</summary>
    [Test]
    procedure T2S19Hb6BaseArmCheck;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  System.StrUtils,
  DLT.Process,
  DLT.T3s1.Common;

const
  BASE_ID = 'BASE the HB5 engine does not know the preset';
  BASE_ENV = 'DLTESTER_HB6_BASE_EXE';

type
  /// <summary>One `happens-before` answer: exit code, stdout, stderr, parsed JSON (nil when stdout is not JSON).</summary>
  THbAns = record
    Rc: Integer;
    Out: string;
    Err: string;
    J: TJSONObject;
  end;

  /// <summary>The scratch folder, the engine and the answers made so far (the JSON objects are freed with the asker).</summary>
  THbAsker = class
  strict private
    FWork: string;
    FKeep: TObjectList<TJSONValue>;
  public
    /// <summary>Makes the asker.</summary>
    /// <param name="pWork">Scratch folder (child cwd).</param>
    constructor Create(const pWork: string);
    /// <summary>Frees the parsed answers.</summary>
    destructor Destroy; override;
    /// <summary>Spawns `happens-before` with arguments on an engine and parses stdout as JSON (the runner's Lane-Ask).</summary>
    /// <param name="pEngine">The engine exe.</param>
    /// <param name="pArgs">The verb arguments.</param>
    /// <returns>The answer; J is owned by this asker.</returns>
    function Ask(const pEngine: string; const pArgs: array of string): THbAns;
  end;

constructor THbAsker.Create(const pWork: string);
begin
  inherited Create;
  FWork:= pWork;
  FKeep:= TObjectList<TJSONValue>.Create(True);
end;

destructor THbAsker.Destroy;
begin
  FKeep.Free;
  inherited Destroy;
end;

function THbAsker.Ask(const pEngine: string; const pArgs: array of string): THbAns;
begin
  var A: TArray<string>:= ['happens-before'];
  for var S: string in pArgs do
    A:= A + [S];
  var R: TDLProcResult:= TDLProcess.Run(pEngine, A, FWork);
  Result.Rc:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
  Result.J:= nil;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Trim);
  if V is not TJSONObject then
    FreeAndNil(V);
  if V <> nil then
  begin
    FKeep.Add(V);
    Result.J:= TJSONObject(V);
  end;
end;

function Has(const pItems: TArray<string>; const pWhat: string): Boolean;
begin
  Result:= MatchText(pWhat, pItems);
end;

function FirstErrLine(const pErr: string): string;
begin
  var L: TArray<string>:= pErr.Split([#10]);
  Result:= (if Length(L) > 0 then L[0].Trim else '');
end;

/// <summary>The runner's Check-Verdict: verdict, exit code (0 for YES, else 1), the in-force question and the optional reason / method code.</summary>
procedure CheckVerdict(pRec: TC4Rec; const pName: string; const pAns: THbAns; const pVerdict: string; const pReason: string = ''; const pMethod: string = '');
begin
  var V: string:= (if pAns.J <> nil then C4Str(pAns.J, 'verdict') else '(no JSON)');
  var WantRc: Integer:= (if pVerdict = 'YES' then 0 else 1);
  var Reasons: TArray<string>:= (if pAns.J <> nil then C4Strs(pAns.J, 'reasons') else nil);
  var Methods: TArray<string>:= (if pAns.J <> nil then C4Strs(pAns.J, 'methods') else nil);
  var Q: string:= (if pAns.J <> nil then C4Str(pAns.J, 'question') else '');
  var Ok: Boolean:= SameText(V, pVerdict) and (pAns.Rc = WantRc) and SameText(Q, 'in-force');
  if pReason <> '' then
    Ok:= Ok and Has(Reasons, pReason);
  if pMethod <> '' then
    Ok:= Ok and Has(Methods, pMethod);
  pRec.Add(pName, Ok, 'verdict=' + V + ' rc=' + IntToStr(pAns.Rc) + ' question=' + Q + ' reasons=[' + string.Join(',', Reasons) + '] methods=[' + string.Join(',', Methods) + '] ' + FirstErrLine(pAns.Err));
end;

procedure TDLT4fs19Hb6Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19-hb6');
  var Asker: THbAsker:= THbAsker.Create(Fx.Work);
  try
    var Exe: string:= TT3.Exe;
    // Lane-Index: copy the folder, index it into hb6-<folder>.sqlite; the exit code and the DB
    var IndexOf: TFunc<string, TArray<string>>:= function(pFolder: string): TArray<string>
      begin
        Fx.CopyFixture('tests\fixtures\v156-hb6\' + pFolder, 'fx-' + pFolder);
        var Db: string:= Fx.P('hb6-' + pFolder + '.sqlite');
        var R: TDLProcResult:= TDLProcess.Run(Exe, ['index', Fx.P('fx-' + pFolder), '--db', Db], Fx.Work);
        Result:= [IntToStr(R.ExitCode), Db];
      end;
    var Uaf: TArray<string>:= IndexOf('uaf');
    var Lock: TArray<string>:= IndexOf('lock');
    var Fin: TArray<string>:= IndexOf('fin');
    FRec.Add('V1 the three fixture folders index', (Uaf[0] = '0') and (Lock[0] = '0') and (Fin[0] = '0'), 'rc=' + Uaf[0] + ',' + Lock[0] + ',' + Fin[0]);

    // U: use-after-free
    var AskUaf: TFunc<string, THbAns>:= function(pVar: string): THbAns
      begin
        Result:= Asker.Ask(Exe, ['--preset', 'use-after-free', '--a', pVar, '--db', Uaf[1], '--json']);
      end;
    var U1: THbAns:= AskUaf('uUaf.GA');
    CheckVerdict(FRec, 'U1 Free; use -> YES', U1, 'YES', '', 'in-force');
    CheckVerdict(FRec, 'U2 Free; re-assign; use -> NO', AskUaf('uUaf.GB'), 'NO', 'b-never-after-a', 'reassigned-first');
    CheckVerdict(FRec, 'U3 conditional Free; use -> MAY', AskUaf('uUaf.GC'), 'MAY', 'b-may-run-after-a');
    CheckVerdict(FRec, 'U4 Free; callee re-assigns; use -> MAY', AskUaf('uUaf.GD'), 'MAY', 'b-may-run-after-a');
    CheckVerdict(FRec, 'U5 never freed -> NO', AskUaf('uUaf.GE'), 'NO', 'a-never-happens');
    var U6: THbAns:= AskUaf('uUaf.TBox.FItems');
    CheckVerdict(FRec, 'U6 field: FItems.Free; FItems.Add -> YES', U6, 'YES', '', 'in-force');
    FRec.Add('U6b a field answer carries the limit instance-insensitive', (U6.J <> nil) and Has(C4Strs(U6.J, 'limits'), 'instance-insensitive'));
    CheckVerdict(FRec, 'U7 field freed on ANOTHER object; use on Self -> MAY', AskUaf('uUaf.TBox.FOther'), 'MAY', 'b-may-run-after-a');
    FRec.Add('U8 the events are free:<var> and use:<var>, one site each for GA', (U1.J <> nil) and (C4Str(U1.J, 'a.event') = 'free:uUaf.GA') and
      (C4Str(U1.J, 'b.event') = 'use:uUaf.GA') and (C4Len(U1.J, 'a.sites') = 1) and (C4Len(U1.J, 'b.sites') = 1));
    FRec.Add('U9 a use-after-free answer carries the limit aliases-not-followed', (U1.J <> nil) and Has(C4Strs(U1.J, 'limits'), 'aliases-not-followed'));
    var U1t: THbAns:= Asker.Ask(Exe, ['--preset', 'use-after-free', '--a', 'uUaf.GA', '--db', Uaf[1]]);
    FRec.Add('U10 text output: verdict line and the judged use', C4Rx(U1t.Out, 'verdict\s+YES') and C4Rx(U1t.Out, 'B\s+uUaf\.pas:\d+:\d+\s+in uUaf\.UafAfter\s+in-force'));
    CheckVerdict(FRec, 'U11 use; Free in a loop (the back edge) -> MAY, never NO', AskUaf('uUaf.GF'), 'MAY', 'b-may-run-after-a');
    var U12: THbAns:= AskUaf('uUaf.GG');
    CheckVerdict(FRec, 'U12 Free; try re-assign; use except use -> MAY (an undo inside try..except is refused)', U12, 'MAY', 'b-may-run-after-a');
    var Proven: Integer:= 0;
    var ProvenMethod: string:= '';
    if U12.J <> nil then
      for var Item: TJSONObject in C4Objs(U12.J, 'judged') do
        if Item.FindValue('proven') is TJSONTrue then
        begin
          Inc(Proven);
          if Proven = 1 then
            ProvenMethod:= C4Str(Item, 'method');
        end;
    FRec.Add('U12b only the use after the re-assignment is proven (reassigned-first); the use in the handler stays open', (Proven = 1) and
      (ProvenMethod = 'reassigned-first') and (U12.J <> nil) and (C4Len(U12.J, 'judged') = 2), 'proven=' + IntToStr(Proven));

    // L: lock-held-when
    var AskLock: TFunc<string, THbAns>:= function(pN: string): THbAns
      begin
        Result:= Asker.Ask(Exe, ['--preset', 'lock-held-when', '--a', 'uLock.TAcct.FLock' + pN, '--b', 'write:uLock.TAcct.FBal' + pN, '--db', Lock[1], '--json']);
      end;
    CheckVerdict(FRec, 'L1 Enter; try write finally Leave -> YES', AskLock('1'), 'YES', '', 'in-force');
    CheckVerdict(FRec, 'L2 Enter; Leave; write -> MAY', AskLock('2'), 'MAY', 'b-may-run-after-a');
    CheckVerdict(FRec, 'L3 conditional Enter; write -> MAY', AskLock('3'), 'MAY', 'b-may-run-after-a');
    CheckVerdict(FRec, 'L4 lock never entered -> NO', AskLock('4'), 'NO', 'a-never-happens');
    CheckVerdict(FRec, 'L5 Enter; callee leaves; write -> MAY', AskLock('5'), 'MAY', 'b-may-run-after-a');

    // F: finalization
    var AskFin: TFunc<string, THbAns>:= function(pVar: string): THbAns
      begin
        Result:= Asker.Ask(Exe, ['--preset', 'finalization', '--a', 'uFinRes.' + pVar, '--db', Fin[1], '--json']);
      end;
    CheckVerdict(FRec, 'F1 used by normal code only -> NO', AskFin('GLog'), 'NO', 'b-never-after-a', 'finalization-order');
    CheckVerdict(FRec, 'F2 used in a destructor -> MAY', AskFin('GCache'), 'MAY', 'b-may-run-after-a');
    CheckVerdict(FRec, 'F3 used by a routine another finalization calls -> MAY', AskFin('GLate'), 'MAY', 'b-may-run-after-a');
    CheckVerdict(FRec, 'F4 not freed by a finalization -> NO', AskFin('GPlain'), 'NO', 'a-never-happens');
    CheckVerdict(FRec, 'F5 freed by a routine the section calls -> MAY', AskFin('GHelper'), 'MAY', 'a-sites-incomplete');
    CheckVerdict(FRec, 'F6 use; free in the section -> NO', AskFin('GOrder1'), 'NO', 'b-never-after-a', 'finalization-order');
    CheckVerdict(FRec, 'F7 free; use in the section -> MAY', AskFin('GOrder2'), 'MAY', 'b-may-run-after-a');

    // X: usage
    var X1: THbAns:= Asker.Ask(Exe, ['--preset', 'use-after-free', '--db', Uaf[1]]);
    FRec.Add('X1 use-after-free without --a -> exit 2', (X1.Rc = 2) and C4Rx(X1.Err, 'use-after-free needs --a'), 'rc=' + IntToStr(X1.Rc));
    var X2: THbAns:= Asker.Ask(Exe, ['--preset', 'finalization', '--a', 'write:uFinRes.GLog', '--db', Fin[1]]);
    FRec.Add('X2 an event in place of the variable -> exit 2', (X2.Rc = 2) and C4Rx(X2.Err, 'variable'), 'rc=' + IntToStr(X2.Rc));
    var X3: THbAns:= Asker.Ask(Exe, ['--preset', 'lock-held-when', '--a', 'uLock.TAcct.FLock1', '--db', Lock[1]]);
    FRec.Add('X3 lock-held-when without --b -> exit 2', (X3.Rc = 2) and C4Rx(X3.Err, '--b'), 'rc=' + IntToStr(X3.Rc));
    var X4: THbAns:= Asker.Ask(Exe, ['--preset', 'finalization', '--a', 'uUaf.TBox.FItems', '--db', Uaf[1]]);
    FRec.Add('X4 finalization of an instance field -> exit 2', (X4.Rc = 2) and C4Rx(X4.Err, 'unit variable'), 'rc=' + IntToStr(X4.Rc));
    var X5: THbAns:= Asker.Ask(Exe, ['--a', 'write:uUaf.GA', '--b', 'read:uUaf.GA', '--db', Uaf[1], '--json']);
    FRec.Add('X5 a plain --a / --b question stays the happens-before question (no "question" key)', (X5.J <> nil) and
      (X5.J.GetValue('question') = nil) and (C4Str(X5.J, 'verdict') = 'YES'), 'verdict=' + (if X5.J <> nil then C4Str(X5.J, 'verdict') else ''));

    // BASE: the HB5 engine (only when the runner's -BaseExe is given)
    var Base: string:= GetEnvironmentVariable(BASE_ENV);
    if Base <> '' then
    begin
      FBaseRan:= True;
      var B1: THbAns:= Asker.Ask(Base, ['--preset', 'use-after-free', '--a', 'uUaf.GA', '--db', Uaf[1], '--json']);
      FRec.Add(BASE_ID, (B1.Rc = 2) and C4Rx(B1.Err, 'unknown preset|names both events'), 'rc=' + IntToStr(B1.Rc));
    end;
  finally
    Asker.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs19Hb6Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19Hb6Test.T1S19Hb6Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT4fs19Hb6Test.T2S19Hb6BaseArmCheck;
begin
  if FBaseRan then
  begin
    FRec.AssertCheck(BASE_ID);
    Exit;
  end;
  // SKIP-ARM, as the runner without -BaseExe. Control (spawns the engine under test): it DOES know the preset, so a BASE engine is the only one that can fail the arm.
  var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['happens-before', '--preset', 'use-after-free']);
  Assert.IsTrue((R.ExitCode = 2) and C4Rx(R.Both, 'use-after-free needs --a'), 'the engine under test does not know the use-after-free preset: ' + R.Both);
  Assert.Pass('SKIP-ARM: ' + BASE_ENV + ' is empty (the runner skips the BASE arm without -BaseExe)');
end;

initialization
  TC4Registry.Add('T1S19Hb6Check', ['V1 the three fixture folders index',
    'U1 Free; use -> YES', 'U2 Free; re-assign; use -> NO', 'U3 conditional Free; use -> MAY', 'U4 Free; callee re-assigns; use -> MAY',
    'U5 never freed -> NO', 'U6 field: FItems.Free; FItems.Add -> YES', 'U6b a field answer carries the limit instance-insensitive',
    'U7 field freed on ANOTHER object; use on Self -> MAY', 'U8 the events are free:<var> and use:<var>, one site each for GA',
    'U9 a use-after-free answer carries the limit aliases-not-followed', 'U10 text output: verdict line and the judged use',
    'U11 use; Free in a loop (the back edge) -> MAY, never NO', 'U12 Free; try re-assign; use except use -> MAY (an undo inside try..except is refused)',
    'U12b only the use after the re-assignment is proven (reassigned-first); the use in the handler stays open',
    'L1 Enter; try write finally Leave -> YES', 'L2 Enter; Leave; write -> MAY', 'L3 conditional Enter; write -> MAY',
    'L4 lock never entered -> NO', 'L5 Enter; callee leaves; write -> MAY',
    'F1 used by normal code only -> NO', 'F2 used in a destructor -> MAY', 'F3 used by a routine another finalization calls -> MAY',
    'F4 not freed by a finalization -> NO', 'F5 freed by a routine the section calls -> MAY', 'F6 use; free in the section -> NO',
    'F7 free; use in the section -> MAY',
    'X1 use-after-free without --a -> exit 2', 'X2 an event in place of the variable -> exit 2', 'X3 lock-held-when without --b -> exit 2',
    'X4 finalization of an instance field -> exit 2', 'X5 a plain --a / --b question stays the happens-before question (no "question" key)']);
  TDUnitX.RegisterTestFixture(TDLT4fs19Hb6Test);

end.
