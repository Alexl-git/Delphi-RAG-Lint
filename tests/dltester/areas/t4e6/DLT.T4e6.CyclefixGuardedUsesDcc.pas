unit DLT.T4e6.CyclefixGuardedUsesDcc;

/// <summary>Twin of run_cyclefix_guarded_uses_dcc.ps1 (lane 148 CY, fabcyc case 9): a removed uses entry inside a
/// single-branch conditional region ($IFDEF X ... $ENDIF) is removed WITH its guard when every entry of the region goes; real
/// msbuild proves it. Also: an ELSE branch, a region entry that stays and a guarded entry that would MOVE still refuse
/// directive; an inactive region gives no edge; the unguarded move is the positive control.</summary>
/// <remarks>FIXDCC: every msbuild goes through TT4e6.GatedBat (the runner's own bat lines: cd + msbuild /v:minimal) and every
/// `cycles --fix --apply` through TT4eDcc.GatedRun on TDLPaths.EngineExe (the runner defaults to third_party\dll-win64 first;
/// the twin always uses the private engine); plan / dry-run / index verbs run in process on a scratch DB per copy. 18 checks ->
/// 18 tests. SKIP (no rsvars.bat) passes every id with the runner's SKIP text; an exception (a patch anchor missing, the gate
/// timing out) fails the rest as "not reached". Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_guarded_uses_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CyclefixGuardedUsesDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner once (gated builds) and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CyclefixGuardedUsesDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e6.Common;

const
  FIX_TIMEOUT = '1800';
  NO_EXE = '<no exe>';
  NO_CYCLE = 'No circular unit dependencies found\.';
  ERROR_RX = '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$';
  CRLF = #13#10;

type
  ECycTwin = class(Exception);

  TCycProj = record
    Root: string;
    Dproj: string;
    Db: string;
    Name: string;
  end;

  TCycFix = record
    Code: Integer;
    Out: string;
    Kinds: TArray<string>;
    Reasons: string;
    function Has(const pKind: string): Boolean;
    function Detail: string;
  end;

  TCycBuild = record
    Ok: Boolean;
    Errors: string;
  end;

  TCycLab = class
  strict private
    FFx: TT4e6Fx;
    FRec: TC4Rec;
    FIds: TArray<string>;
    FN: Integer;
  public
    constructor Create(pFx: TT4e6Fx; pRec: TC4Rec; const pIds: TArray<string>);
    function OutOnly(const pArgs: array of string): string;
    procedure Check(const pKey: string; pOk: Boolean; const pDetail: string = '');
    function NewProj(const pFix, pName: string; const pPatch: TProc<string> = nil): TCycProj;
    function RunFix(const pP: TCycProj; const pExtra: array of string): TCycFix;
    function Refused(const pP: TCycProj): TCycFix;
    function Plan(const pP: TCycProj): string;
    function Cycles(const pP: TCycProj): string;
    function Build(const pP: TCycProj): TCycBuild;
    function Prog(const pP: TCycProj): string;
    function ProveApply(const pTag, pFix, pName: string; const pPatch: TProc<string> = nil): TCycProj;
  end;

function Crlf2(const pText: string): string;
begin
  Result:= pText.Replace(CRLF, #10).Replace(#10, CRLF);
end;

function ReadAscii(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ASCII);
end;

/// Edit-Text: replaces every occurrence of an anchor (LF written as CRLF); a missing anchor throws, as the runner.
procedure EditText(const pPath, pFrom, pTo: string);
begin
  var T: string:= ReadAscii(pPath);
  var F: string:= Crlf2(pFrom);
  if not T.Contains(F) then
    raise ECycTwin.Create('patch anchor not found in ' + pPath + ': ' + pFrom);
  TFile.WriteAllText(pPath, T.Replace(F, Crlf2(pTo)), TEncoding.ASCII);
end;

function IsSrc(const pPath: string): Boolean;
begin
  Result:= MatchText(TPath.GetExtension(pPath), ['.pas', '.dpr', '.dproj']);
end;

function ApplyIds(const pTag: string): TArray<string>;
begin
  Result:= [pTag + ' untouched copy builds', pTag + ' --apply: exit 0, no refusal',
    pTag + ' the applied copy builds (independent msbuild)', pTag + ' stdout is byte-identical to the untouched build'];
end;

{ TCycFix }

function TCycFix.Has(const pKind: string): Boolean;
begin
  Result:= MatchText(pKind, Kinds);
end;

function TCycFix.Detail: string;
begin
  Result:= 'exit=' + Code.ToString + ' kinds=' + string.Join(',', Kinds);
end;

{ TCycLab }

constructor TCycLab.Create(pFx: TT4e6Fx; pRec: TC4Rec; const pIds: TArray<string>);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
  FIds:= pIds;
end;

procedure TCycLab.Check(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  var I: Integer:= FRec.Count;
  if (I > High(FIds)) or not FIds[I].StartsWith(pKey) then
    raise ECycTwin.Create('twin defect: check ' + pKey + ' recorded out of order (next id #' + I.ToString + ')');
  FRec.Add(FIds[I], pOk, pDetail);
end;

function TCycLab.OutOnly(const pArgs: array of string): string;
begin
  FFx.OutOnly:= True;
  try
    Result:= FFx.Run(pArgs).Out;
  finally
    FFx.OutOnly:= False;
  end;
end;

function TCycLab.NewProj(const pFix, pName: string; const pPatch: TProc<string>): TCycProj;  // dl:ok duplicate-code@77d0 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  Inc(FN);
  Result.Root:= FFx.P('p' + FN.ToString);
  TDirectory.CreateDirectory(Result.Root);
  var From: string:= TDLPaths.Repo('tests\fixtures\cyclefix\' + pFix);
  if not TDirectory.Exists(From) then
    From:= TDLPaths.Repo(pFix);
  for var F: string in TDirectory.GetFiles(From) do
    if IsSrc(F) then
      TFile.Copy(F, TPath.Combine(Result.Root, TPath.GetFileName(F)), True);
  if Assigned(pPatch) then
    pPatch(Result.Root);
  Result.Name:= pName;
  Result.Dproj:= TPath.Combine(Result.Root, pName + '.dproj');
  Result.Db:= Result.Root + '.sqlite';
  FFx.Run(['index', '--project', Result.Dproj, '--db', Result.Db, '--library-db', 'none']);
end;

function TCycLab.RunFix(const pP: TCycProj; const pExtra: array of string): TCycFix;  // dl:ok duplicate-code@7346 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var A: TArray<string>:= ['cycles', '--fix', '--build-timeout', FIX_TIMEOUT, '--project', pP.Dproj, '--db', pP.Db,
    '--library-db', 'none', '--format', 'json'];
  var Compiles: Boolean:= False;
  for var X: string in pExtra do
  begin
    A:= A + [X];
    if X = '--apply' then
      Compiles:= True;
  end;
  if Compiles then
  begin
    var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, A, FFx.Work);
    Result.Code:= R.ExitCode;
    Result.Out:= R.StdOut;
  end
  else
  begin
    FFx.OutOnly:= True;
    try
      var R: TC4Res:= FFx.Run(A);
      Result.Code:= R.Code;
      Result.Out:= R.Out;
    finally
      FFx.OutOnly:= False;
    end;
  end;
  Result.Kinds:= [];
  var Why: TArray<string>:= [];
  var J: TJSONValue:= TJSONValue.ParseJSONValue(Result.Out.Trim);
  try
    if J <> nil then
    begin
      for var C: TJSONObject in C4Objs(J, 'cycles') do
        for var X: TJSONObject in C4Objs(C, 'refusals') do
        begin
          Result.Kinds:= Result.Kinds + [C4Str(X, 'kind')];
          Why:= Why + [C4Str(X, 'kind') + ': ' + C4Str(X, 'reason')];
        end;
      for var X: TJSONObject in C4Objs(J, 'refusals') do
        Result.Kinds:= Result.Kinds + [C4Str(X, 'kind')];
    end;
  finally
    J.Free;
  end;
  Result.Reasons:= string.Join(' || ', Why);
end;

function TCycLab.Refused(const pP: TCycProj): TCycFix;
begin
  Result:= RunFix(pP, ['--no-compile', '--shadow-out', pP.Root + '-shadow']);
end;

function TCycLab.Plan(const pP: TCycProj): string;
begin
  Result:= OutOnly(['cycles', '--plan', '--project', pP.Dproj, '--db', pP.Db, '--library-db', 'none']);
end;

function TCycLab.Cycles(const pP: TCycProj): string;
begin
  FFx.Run(['index', '--project', pP.Dproj, '--db', pP.Db, '--library-db', 'none']);
  Result:= OutOnly(['cycles', '--db', pP.Db, '--library-db', 'none']);
end;

function TCycLab.Build(const pP: TCycProj): TCycBuild;  // dl:ok duplicate-code@97f9 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var R: TDLProcResult:= TT4e6.GatedBat(FFx.Work, ['cd /d "' + pP.Root + '"',
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal "' + pP.Dproj + '" 2>&1']);
  var Text: string:= R.Both;
  var Errs: TArray<string>:= [];
  for var M: TMatch in TRegEx.Matches(Text, ERROR_RX) do
    if not MatchStr(M.Value.Trim, Errs) then
      Errs:= Errs + [M.Value.Trim];
  Result.Ok:= C4Rx(Text, 'BUILD_EXITCODE=0') and (Length(Errs) = 0);
  Result.Errors:= string.Join(' | ', Errs);
end;

function TCycLab.Prog(const pP: TCycProj): string;  // dl:ok method-could-be-static@53e0 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
begin
  var Exe: string:= TPath.Combine(pP.Root, 'Win64\Debug\' + pP.Name + '.exe');
  if not TFile.Exists(Exe) then
    Exit(NO_EXE);
  Result:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe)).StdOut;
end;

function TCycLab.ProveApply(const pTag, pFix, pName: string; const pPatch: TProc<string>): TCycProj;  // dl:ok duplicate-code@4633 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var Base: TCycProj:= NewProj(pFix, pName, pPatch);
  var B0: TCycBuild:= Build(Base);
  Check(pTag, B0.Ok, B0.Errors);
  var Out0: string:= Prog(Base);
  Result:= NewProj(pFix, pName, pPatch);
  var A: TCycFix:= RunFix(Result, ['--apply']);
  Check(pTag, (A.Code = 0) and (Length(A.Kinds) = 0), A.Detail + ' ' + A.Reasons + ' ' + A.Out);
  var B1: TCycBuild:= Build(Result);
  Check(pTag, B1.Ok, B1.Errors);
  var Out1: string:= Prog(Result);
  Check(pTag, (Out0 <> NO_EXE) and (Out1 = Out0), 'before=[' + Out0 + '] after=[' + Out1 + ']');
end;

{ the runner }

const
  T_G2 = 'g2';
  T_N4C = 'n4c';
  GUARD = '{$IFDEF GU_EXTRA}'#10'  GuB,'#10'{$ENDIF}';
  SAY_FROM = '  Result := UpperCase(''gu-a'');'#10'end;';
  SAY_TO = '  Result := UpperCase(''gu-a'');'#10'  if Result = '''' then'#10'    GuSay;'#10'end;';

function Ids: TArray<string>;
begin
  Result:= ['g1.1 the plan does not refuse directive', 'g1.2 the plan removes GuB from GuA''s interface'] + ApplyIds(T_G2) +
    ['g2.4 GuA.pas: the guard and the entry are gone, System.SysUtils stays', 'g3 no cycle after a re-index',
    'n1 an ELSE branch: refused directive', 'n2 an entry of the region stays: refused directive',
    'n3 the region inactive in the build: no edge, no cycle',
    'n4 lane 149 CYB: a guarded entry that MOVES to the implementation refuses directive, naming the move   (RED on 1.48.0: moved unguarded)',
    'n4b lane 150 CY2: the guarded n4 plan never MOVES GuB unguarded (no **move**, no implementation `uses GuB;` insert)   (RED on 1.48.0)',
    'n4c positive control: the unguarded entry MOVES to the implementation (no directive refusal)'] + ApplyIds(T_N4C);
end;

procedure Steps(pLab: TCycLab);
begin
  var P0: TCycProj:= pLab.NewProj('guardeduses', 'GuardedUses');
  var Plan: string:= pLab.Plan(P0);
  pLab.Check('g1.1 ', not C4Rx(Plan, 'refused: directive'), Plan);
  pLab.Check('g1.2 ', C4Rx(Plan, '(?m)^- `GuA\.pas` / `GuB`:.*\*\*remove\*\*'), Plan);
  var P: TCycProj:= pLab.ProveApply(T_G2, 'guardeduses', 'GuardedUses');
  var Ga: string:= ReadAscii(TPath.Combine(P.Root, 'GuA.pas'));
  pLab.Check('g2.4 ', not C4Rx(Ga, 'GU_EXTRA') and not C4Rx(Ga, '\bGuB\b') and C4Rx(Ga, '(?m)^uses\s+System\.SysUtils;'), Ga);
  var Left: string:= pLab.Cycles(P);
  pLab.Check('g3 ', C4Rx(Left, NO_CYCLE), Left);

  var R: TCycFix:= pLab.Refused(pLab.NewProj('guardeduses', 'GuardedUses',
    procedure(pD: string)
    begin
      EditText(TPath.Combine(pD, 'GuA.pas'), GUARD, '{$IFDEF GU_EXTRA}'#10'  GuB,'#10'{$ELSE}'#10'  System.Classes,'#10'{$ENDIF}');
    end));
  pLab.Check('n1 ', (R.Code = 1) and R.Has('directive'), R.Detail + ' ' + R.Reasons);
  R:= pLab.Refused(pLab.NewProj('guardeduses', 'GuardedUses',
    procedure(pD: string)
    begin
      EditText(TPath.Combine(pD, 'GuA.pas'), GUARD, '{$IFDEF GU_EXTRA}'#10'  GuB,'#10'  System.Classes,'#10'{$ENDIF}');
    end));
  pLab.Check('n2 ', (R.Code = 1) and R.Has('directive'), R.Detail + ' ' + R.Reasons);
  var I: TCycProj:= pLab.NewProj('guardeduses', 'GuardedUses',
    procedure(pD: string)
    begin
      EditText(TPath.Combine(pD, 'GuardedUses.dproj'), 'GU_EXTRA;', '');
    end);
  var C: string:= pLab.OutOnly(['cycles', '--db', I.Db, '--library-db', 'none']);
  pLab.Check('n3 ', C4Rx(C, NO_CYCLE), C);
  var M: TCycProj:= pLab.NewProj('guardeduses', 'GuardedUses',
    procedure(pD: string)
    begin
      EditText(TPath.Combine(pD, 'GuA.pas'), SAY_FROM, SAY_TO);
    end);
  var Mp: string:= pLab.OutOnly(['cycles', '--plan', '--db', M.Db, '--library-db', 'none']);
  pLab.Check('n4 ', C4Rx(Mp, 'refused: directive -- the interface uses clause, line \d+, .*`GuB` moves from this section to the ' +
    'other one but sits in a conditional region') and C4Rx(Mp, 'Fix it: not available -- directive'), Mp);
  pLab.Check('n4b ', not C4Rx(Mp, '`GuA\.pas` / `GuB`:.*\*\*move\*\*') and not C4Rx(Mp, '(?m)^uses\r?\n\s+GuB;'), Mp);
  // n4c positive control: the SAME move with the guard removed is planned and applied -- the n4 refusal is the guard's
  var UnguardMove: TProc<string>:=
    procedure(pD: string)
    begin
      EditText(TPath.Combine(pD, 'GuA.pas'), GUARD + #10, '  GuB,'#10);
      EditText(TPath.Combine(pD, 'GuA.pas'), SAY_FROM, SAY_TO);
    end;
  var Cp: string:= pLab.Plan(pLab.NewProj('guardeduses', 'GuardedUses', UnguardMove));
  pLab.Check('n4c positive', not C4Rx(Cp, 'refused: directive') and
    C4Rx(Cp, '`GuA\.pas` / `GuB`:.*\*\*move\*\* it from the interface uses to the implementation uses'), Cp);
  pLab.ProveApply(T_N4C, 'guardeduses', 'GuardedUses', UnguardMove);
end;

{ TDLT4e6CyclefixGuardedUsesDccTest }

procedure TDLT4e6CyclefixGuardedUsesDccTest.SetupFixture;  // dl:ok duplicate-code@9a98 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  FRec:= TC4Rec.Create;
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var All: TArray<string>:= Ids;
  if TDLPaths.EngineExe = '' then
  begin
    TT4e6.NotReached(FRec, All, 0, 'FATAL: exe not found');
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6guarded');
  try
    var Lab: TCycLab:= TCycLab.Create(Fx, FRec, All);
    try
      try
        Steps(Lab);
      except
        on E: Exception do
          TT4e6.NotReached(FRec, All, FRec.Count, 'the script stopped: ' + E.ClassName + ': ' + E.Message);
      end;
    finally
      Lab.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6CyclefixGuardedUsesDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CyclefixGuardedUsesDccTest.TT4e6CyclefixGuardedUsesDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CyclefixGuardedUsesDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6CyclefixGuardedUsesDccTest);

end.
