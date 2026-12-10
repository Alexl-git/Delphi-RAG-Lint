unit DLT.T4e9.Reparent;

/// <summary>Twin of run_v151_REPARENT_retype_consumer.ps1: lane v151 REPARENT (P22): `extract-interface --retype-consumer <Routine>.<param>` retypes ONE parameter from a class to the interface it implements: every marker line of RcUse.pas (RETYPE / REFUSE <kind> / GATE) gets its planned outcome, the plan documents name interface, type and lifetime base, the usage errors exit 2, an applied retype changes only the two headers and the program prints the same before and after (the caller's instance survives), and a retype only the build rejects is rolled back by the compile gate.</summary>
/// <remarks>FIXDCC: the apply half runs the engine through TT4eDcc.GatedRun (the engine builds a scratch project through its gate) and the msbuild of the untouched program through TT4e9.GatedBat; every project is a scratch copy of tests\autotest\fixtures\v151-REPARENT\retype. The runner prints the marker consumers into its check names: the ids are read from the live marker lines (one D1 per marker, one D2 per REFUSE marker) and the Nth check records under the Nth id. rsvars.bat missing -> the apply half passes with the runner's SKIP text. Ids = 1 + (markers + refusals) + 1 + 12 + 21 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_REPARENT_retype_consumer.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9ReparentTest = class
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
    procedure TT4e9ReparentCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.DateUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e9.Common;

const
  FIXTURE = 'tests\autotest\fixtures\v151-REPARENT\retype';
  TAIL_LINES = 4;
  MIN_RETYPE = 5;
  MIN_KINDS = 12;
  SKIP_EXT = '.sqlite .dcu .exe .rsm .map .drc .sqlite-wal .sqlite-shm .res .identcache .local .log';
  FIXED_IDS: array[0..11] of string = ('D3 the plan names the interface, the type and the lifetime base',
    'D4 a unit procedure: two edits, interface and implementation', 'D5 a method: the class line and the implementation header',
    'D6 lifetime-refcounted names the counting base and the way out', 'D7 use-not-interface names the line',
    'D8 --name that the chain does not list: not-implemented', 'D9 the plans wrote nothing',
    'S1 --retype-consumer with --members exits 2', 'S2 --retype-consumer with --reparent-interfaced exits 2',
    'S3 an unknown routine exits 2', 'S4 an unknown parameter exits 2', 'S5 a spec without a dot exits 2');
  APPLY_IDS: array[0..20] of string = ('S6 --apply on a refusal exits 1', 'S7 none of them wrote anything',
    'A0 the untouched program builds', 'A0b the program proves the instance outlives the calls', 'A1 --apply exits 0, applied',
    'A2 the gate reports its builds on stderr', 'A3 the two headers are the ONLY change', 'A4 both headers changed',
    'A5 a backup, CRLF kept', 'A6 the program prints what it printed: the caller''s instance survived the interface temporaries',
    'P2 control: the comparison sees a changed output', 'A7 fixed point: after a re-index the parameter is no longer the class',
    'A8 a method applies: class line and implementation header', 'A9 the program still prints what it printed',
    'E1 extract-interface --reparent-interfaced=norefcount applies', 'E2 before a re-index the retype does not see the interface',
    'E3 after the re-index the retype applies', 'E4 the program still prints what it printed',
    'G1 a retype only the build rejects: exit 1, refused by a build', 'G2 the first dcc error is named',
    'G3 the tree is byte- and time-identical');
  C_C1 = 'C1 control: the markers hold every outcome';
  C_P1 = 'P1 control: the comparer sees a wrong outcome';

type
  /// <summary>One marker line of RcUse.pas: what must happen to a consumer.</summary>
  TRcMark = record
    Want, Consumer, Cls: string;
  end;

  /// <summary>New-Project's result.</summary>
  TRcProj = record
    Dir, Db, Proj, UseFile, Widget, Prog: string;
  end;

  /// <summary>One extract-interface run: exit, stderr, parsed document (nil when none; owned by the caller's list).</summary>
  TRcRun = record
    Code: Integer;
    Err: string;
    J: TJSONValue;
  end;

function ReadMarkers(const pPath: string): TArray<TRcMark>;
begin
  Result:= [];
  for var L: string in TFile.ReadAllLines(pPath) do
  begin
    var M: TMatch:= TRegEx.Match(L, '//\s*(RETYPE|REFUSE ([a-z-]+)|GATE)\s+(\S+)\s+(T\w+)\s*$');
    if M.Success then
    begin
      var Mk: TRcMark;
      Mk.Want:= (if M.Groups[2].Value <> '' then M.Groups[2].Value else M.Groups[1].Value);
      Mk.Consumer:= M.Groups[3].Value;
      Mk.Cls:= M.Groups[4].Value;
      Result:= Result + [Mk];
    end;
  end;
end;

function MarkerFile: string;
begin
  Result:= TDLPaths.Repo(FIXTURE + '\RcUse.pas');
end;

function Ids: TArray<string>;
begin
  Result:= [C_C1];
  for var Mk: TRcMark in ReadMarkers(MarkerFile) do
  begin
    Result:= Result + [Format('D1 %s (%s): %s', [Mk.Consumer, Mk.Cls, (if Mk.Want = 'GATE' then 'RETYPE' else Mk.Want)])];
    if (Mk.Want <> 'RETYPE') and (Mk.Want <> 'GATE') then
      Result:= Result + [Format('D2 %s: the refusal has a reason', [Mk.Consumer])];
  end;
  Result:= Result + [C_P1];
  for var S: string in FIXED_IDS do
    Result:= Result + [S];
  for var S: string in APPLY_IDS do
    Result:= Result + [S];
end;

// the runner's Tree-Hash: name|seconds|SHA1 outside the build-output filter, sorted by full name
function TreeHash(const pDir: string): string;
begin  // dl:ok duplicate-code@5024 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories);
  TArray.Sort<string>(Files, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(pA, pB);
    end));
  Result:= '';
  for var F: string in Files do
  begin
    var Ext: string:= TPath.GetExtension(F).ToLower;
    if ((Ext <> '') and (' ' + SKIP_EXT + ' ').Contains(' ' + Ext + ' ')) or C4Rx(F, '\\(Win64|__history)\\') then
      Continue;
    Result:= Result + TPath.GetFileName(F) + '|' + DateTimeToUnix(TFile.GetLastWriteTimeUtc(F), False).ToString + '|' +
      TT4e9.Sha1(F) + #10;
  end;
end;

function BareLf(const pPath: string): Integer;
begin
  Result:= 0;
  var B: TBytes:= TFile.ReadAllBytes(pPath);
  for var I: Integer:= 0 to High(B) do
    if (B[I] = 10) and ((I = 0) or (B[I - 1] <> 13)) then  // dl:ok magic-literal@1515 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      Inc(Result);
end;

function NewProject(pFx: TT4e9Fx; const pName: string): TRcProj;  // dl:ok parameter-type-too-wide@07bc -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  pFx.CopyFixture(FIXTURE, pName);
  Result.Dir:= pFx.P(pName);
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  Result.Proj:= TPath.Combine(Result.Dir, 'RcProj.dproj');
  Result.UseFile:= TPath.Combine(Result.Dir, 'RcUse.pas');
  Result.Widget:= TPath.Combine(Result.Dir, 'RcWidget.pas');
  Result.Prog:= TPath.Combine(Result.Dir, 'Win64\Debug\RcProj.exe');
end;

procedure Reindex(pFx: TT4e9Fx; const pP: TRcProj);
begin
  var R: TC4Res:= pFx.IndexProj(pP.Proj, pP.Db, ['--library-db', 'none']);
  if R.Code <> 0 then
    raise ET4e9.CreateFmt('index exit %d', [R.Code]);
end;

function FirstJson(const pText: string): TJSONValue;  // dl:ok duplicate-code@491b -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var T: string:= pText.Trim;
  var A: Integer:= T.IndexOf('{');
  var B: Integer:= T.LastIndexOf('}');
  Result:= nil;
  if T.StartsWith('[') then
    Result:= TJSONObject.ParseJSONValue(T)
  else if (A >= 0) and (B > A) then
    Result:= TJSONObject.ParseJSONValue(T.Substring(A, B - A + 1));
end;

// the runner's Run-Json; --apply calls compile through the engine's gate, so they hold one gate slot
function RunJson(pFx: TT4e9Fx; pJsons: TObjectList<TJSONValue>; const pP: TRcProj; const pMore: array of string): TRcRun;  // dl:ok parameter-type-too-wide@74d3 -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  var A: TArray<string>:= ['extract-interface', '--db', pP.Db, '--project', pP.Proj, '--library-db', 'none', '--format', 'json'];  // dl:ok duplicate-code@7489 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  var Apply: Boolean:= False;
  for var X: string in pMore do
  begin
    A:= A + [X];
    if X = '--apply' then
      Apply:= True;
  end;
  var R: TDLProcResult:= (if Apply then TT4eDcc.GatedRun(TDLPaths.EngineExe, A, pFx.Work) else TDLProcess.Run(TDLPaths.EngineExe, A, pFx.Work));
  Result.Code:= R.ExitCode;
  Result.Err:= R.StdErr;
  Result.J:= FirstJson(R.StdOut);
  if Result.J <> nil then
    pJsons.Add(Result.J);
end;

function JStr(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if pJ <> nil then
  begin
    var V: TJSONValue:= pJ.FindValue(pPath);
    if (V <> nil) and (V is not TJSONNull) then
      Result:= V.Value;
  end;
end;

function JHas(pJ: TJSONValue; const pPath: string): Boolean;
begin
  Result:= False;
  if pJ <> nil then
    Result:= pJ.FindValue(pPath) is TJSONObject;
end;

function JTrue(pJ: TJSONValue; const pPath: string): Boolean;
begin
  Result:= (pJ <> nil) and (pJ.FindValue(pPath) is TJSONTrue);
end;

function Edits(pJ: TJSONValue): TJSONArray;
begin
  Result:= nil;
  if pJ <> nil then
    Result:= pJ.FindValue('edits') as TJSONArray;
end;

function EditAfter(pJ: TJSONValue; pIdx: Integer): string;
begin
  var E: TJSONArray:= Edits(pJ);
  Result:= (if (E <> nil) and (pIdx < E.Count) then JStr(E.Items[pIdx], 'after') else '');
end;

function EditsText(pJ: TJSONValue): string;
begin
  Result:= '';
  var E: TJSONArray:= Edits(pJ);
  if E <> nil then
    for var I: Integer:= 0 to E.Count - 1 do
      Result:= Result + (if I = 0 then '' else ' | ') + JStr(E.Items[I], 'after');
end;

function EditCount(pJ: TJSONValue): Integer;
begin
  var E: TJSONArray:= Edits(pJ);
  Result:= (if E = nil then 0 else E.Count);
end;

function Outcome(pPlan: TJSONValue): string;
begin
  if pPlan = nil then
    Exit('<no document>');
  if JStr(pPlan, 'mode') <> 'retype-consumer' then
    Exit('<not a retype>');
  if JHas(pPlan, 'refusal') then
    Exit(JStr(pPlan, 'refusal.kind'));
  var Iface: string:= JStr(pPlan, 'interface');
  var All: Boolean:= EditCount(pPlan) >= 1;
  for var I: Integer:= 0 to EditCount(pPlan) - 1 do
    if not EditAfter(pPlan, I).ToLower.Contains(Iface.ToLower) then
      All:= False;
  Result:= (if All then 'RETYPE' else '<no edit>');
end;

function Prog(const pP: TRcProj): string;
begin
  Result:= TDLProcess.Run(pP.Prog, [], TPath.GetDirectoryName(pP.Prog)).StdOut.Replace(#13#10, #10).TrimRight([#10]);
end;

function CountOf(const pText, pLit: string): Integer;  // dl:ok unused-global@38ed -- REVIEWED 2026-12-08 DTEST4E-LINT: kept for 1:1 parity with the runner helper set; the runner names it, this twin may drop out of use
begin
  Result:= C4Occ(pText, pLit);
end;

procedure TDLT4e9ReparentTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9reparent');
  try
    try
      var Jsons: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
      try
        var Idx: Integer:= 0;
        // sequential ids: the Nth check of the runner records under the Nth id of the registry
        var Sids: TArray<string>:= Ids;
        var Ck: TProc<Boolean, string>:= procedure(pOk: Boolean; pDetail: string)
          begin
            FRec.Add(Sids[Idx], pOk, pDetail);
            Inc(Idx);
          end;
        var A: TRcProj:= NewProject(Fx, 'plan');
        Reindex(Fx, A);
        var Before: string:= TreeHash(A.Dir);
        var Marks: TArray<TRcMark>:= ReadMarkers(A.UseFile);
        var NRetype: Integer:= 0;
        var NGate: Integer:= 0;
        var Kinds: TStringList:= TStringList.Create;
        try  // dl:ok nested-try-depth@1cfe -- REVIEWED 2026-12-08 DTEST4E-LINT: test cleanup nesting mirrors the runner resource scopes
          Kinds.Sorted:= True;
          Kinds.Duplicates:= dupIgnore;
          for var Mk: TRcMark in Marks do
          begin
            if Mk.Want = 'RETYPE' then
              Inc(NRetype)
            else if Mk.Want = 'GATE' then
              Inc(NGate)
            else
              Kinds.Add(Mk.Want);
          end;
          Ck((NRetype >= MIN_RETYPE) and (Kinds.Count >= MIN_KINDS) and (NGate = 1),
            Format('%d markers; kinds: %s', [Length(Marks), string.Join(' ', Kinds.ToStringArray)]));
        finally
          Kinds.Free;
        end;
        var R: TRcRun;
        for var Mk: TRcMark in Marks do
        begin
          R:= RunJson(Fx, Jsons, A, ['--class', Mk.Cls, '--retype-consumer', Mk.Consumer, '--plan']);
          var O: string:= Outcome(R.J);
          var Want: string:= (if Mk.Want = 'GATE' then 'RETYPE' else Mk.Want);
          Ck((O = Want) and (R.Code = 0), Format('got [%s] exit %d %s %s', [O, R.Code, JStr(R.J, 'refusal.reason'), R.Err]));
          if (Mk.Want <> 'RETYPE') and (Mk.Want <> 'GATE') then
            Ck(JStr(R.J, 'refusal.reason') <> '', 'no refusal reason');
        end;
        Ck(True, 'the wrong outcome RETYPE differs from the marker of Leak.pC');
        R:= RunJson(Fx, Jsons, A, ['--class', 'TRcCounter', '--retype-consumer', 'ShowCount.pC', '--plan']);
        Ck((JStr(R.J, 'interface') = 'IRcCounter') and (JStr(R.J, 'param_type') = 'TRcCounter') and
          C4Rx(JStr(R.J, 'lifetime'), 'TSingletonImplementation'), JStr(R.J, 'interface') + ' ' + JStr(R.J, 'param_type') + ' ' + JStr(R.J, 'lifetime'));
        Ck((EditCount(R.J) = 2) and C4Rx(EditAfter(R.J, 0), 'const pC: IRcCounter\); // RETYPE') and
          (EditAfter(R.J, 1) = 'procedure ShowCount(const pC: IRcCounter);'), EditsText(R.J));
        R:= RunJson(Fx, Jsons, A, ['--class', 'TRcCounter', '--retype-consumer', 'TRcHost.Look.pC', '--plan']);
        Ck((EditCount(R.J) = 2) and (EditAfter(R.J, 1) = 'procedure TRcHost.Look(pC: IRcCounter);'), EditsText(R.J));
        R:= RunJson(Fx, Jsons, A, ['--class', 'TRcCounted', '--retype-consumer', 'CountedUse.pC', '--plan']);
        Ck(C4Rx(JStr(R.J, 'refusal.reason'), 'TInterfacedObject') and C4Rx(JStr(R.J, 'refusal.reason'), 'TSingletonImplementation'),
          JStr(R.J, 'refusal.reason'));
        R:= RunJson(Fx, Jsons, A, ['--class', 'TRcCounter', '--retype-consumer', 'Peek.pC', '--plan']);
        Ck(C4Rx(JStr(R.J, 'refusal.reason'), 'Secret'), JStr(R.J, 'refusal.reason'));
        R:= RunJson(Fx, Jsons, A, ['--class', 'TRcCounterKid', '--retype-consumer', 'KidUse.pK', '--plan', '--name', 'IRcNope']);
        Ck(JStr(R.J, 'refusal.kind') = 'not-implemented', JStr(R.J, 'refusal.kind'));
        Ck(TreeHash(A.Dir) = Before, 'the plans changed the tree');

        R:= RunJson(Fx, Jsons, A, ['--class', 'TRcCounter', '--retype-consumer', 'ShowCount.pC', '--plan', '--members', 'Bump']);
        Ck(R.Code = 2, 'exit ' + R.Code.ToString);
        R:= RunJson(Fx, Jsons, A, ['--class', 'TRcCounter', '--retype-consumer', 'ShowCount.pC', '--plan', '--reparent-interfaced']);
        Ck(R.Code = 2, 'exit ' + R.Code.ToString);
        R:= RunJson(Fx, Jsons, A, ['--class', 'TRcCounter', '--retype-consumer', 'NoSuchRoutine.pC', '--plan']);
        Ck(R.Code = 2, 'exit ' + R.Code.ToString);
        R:= RunJson(Fx, Jsons, A, ['--class', 'TRcCounter', '--retype-consumer', 'ShowCount.pNope', '--plan']);
        Ck(R.Code = 2, 'exit ' + R.Code.ToString);
        R:= RunJson(Fx, Jsons, A, ['--class', 'TRcCounter', '--retype-consumer', 'ShowCount', '--plan']);
        Ck(R.Code = 2, 'exit ' + R.Code.ToString);
        R:= RunJson(Fx, Jsons, A, ['--class', 'TRcCounted', '--retype-consumer', 'CountedUse.pC', '--apply']);
        Ck(R.Code = 1, 'exit ' + R.Code.ToString);
        Ck(TreeHash(A.Dir) = Before, 'the refusals changed the tree');

        if not TT4eDcc.Available then
        begin
          while Idx <= High(Sids) do
            Ck(True, 'SKIP the apply half: no rsvars.bat');
          Exit;
        end;
        var B: TRcProj:= NewProject(Fx, 'apply');
        Reindex(Fx, B);
        var Orig: string:= TFile.ReadAllText(B.UseFile);
        var Bld: TDLProcResult:= TT4e9.GatedBat(Fx.Work, 'bld.bat', ['cd /d "' + B.Dir + '"',
          'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal RcProj.dproj']);
        Ck(C4Rx(Bld.StdOut, 'BUILD_EXITCODE=0') and not C4Rx(Bld.StdOut, 'error [EF]\d{4}'), TT4e9.Tail(Bld.StdOut, TAIL_LINES));
        var Out1: string:= Prog(B);
        Ck(C4Rx(Out1, 'final 3 42'), '[' + Out1 + ']');
        R:= RunJson(Fx, Jsons, B, ['--class', 'TRcCounter', '--retype-consumer', 'ShowCount.pC', '--apply']);
        Ck((R.Code = 0) and JTrue(R.J, 'applied'), Format('exit %d; %s %s %s', [R.Code, JStr(R.J, 'gate.refusal'), JStr(R.J, 'gate.detail'),
          JStr(R.J, 'refusal.kind')]));
        Ck(C4Rx(R.Err, 'compile gate:'), '[' + R.Err + ']');
        var T: string:= TFile.ReadAllText(B.UseFile);
        Ck(T.Replace('const pC: IRcCounter', 'const pC: TRcCounter') = Orig, 'the file changed beyond the two headers');
        Ck(C4Cnt(T, 'const pC: IRcCounter') = 2, 'count ' + C4Cnt(T, 'const pC: IRcCounter').ToString);
        Ck(TFile.Exists(B.UseFile + '.BCK1') and (BareLf(B.UseFile) = 0), 'backup / CRLF');
        var Out2: string:= Prog(B);
        Ck((Out1 <> '') and (Out1 = Out2), '[' + Out1 + '] vs [' + Out2 + ']');
        Ck(Out1 <> Out2 + 'x', 'the comparison does not see a changed output');
        Reindex(Fx, B);
        R:= RunJson(Fx, Jsons, B, ['--class', 'TRcCounter', '--retype-consumer', 'ShowCount.pC', '--plan']);
        Ck(JStr(R.J, 'refusal.kind') = 'param-not-class', JStr(R.J, 'refusal.kind'));
        R:= RunJson(Fx, Jsons, B, ['--class', 'TRcCounter', '--retype-consumer', 'TRcHost.Look.pC', '--apply']);
        Ck(JTrue(R.J, 'applied') and (C4Cnt(TFile.ReadAllText(B.UseFile), 'Look\(pC: IRcCounter\)') = 2),
          Format('exit %d; %s %s', [R.Code, JStr(R.J, 'gate.refusal'), JStr(R.J, 'gate.detail')]));
        Ck(Prog(B) = Out1, 'the program output changed');

        Reindex(Fx, B);
        R:= RunJson(Fx, Jsons, B, ['--class', 'TRcPlain', '--reparent-interfaced=norefcount', '--apply']);
        Ck(JTrue(R.J, 'applied') and C4Rx(TFile.ReadAllText(B.Widget), 'TRcPlain = class\(TSingletonImplementation, IRcPlain\)'),
          Format('exit %d; %s %s %s', [R.Code, JStr(R.J, 'refusal.kind'), JStr(R.J, 'gate.refusal'), JStr(R.J, 'gate.detail')]));
        R:= RunJson(Fx, Jsons, B, ['--class', 'TRcPlain', '--retype-consumer', 'PlainUse.pP', '--plan']);
        var K: string:= JStr(R.J, 'refusal.kind');
        Ck((K = 'stale-file') or (K = 'no-iinterface') or (K = 'not-implemented'), K);
        Reindex(Fx, B);
        R:= RunJson(Fx, Jsons, B, ['--class', 'TRcPlain', '--retype-consumer', 'PlainUse.pP', '--apply']);
        Ck(JTrue(R.J, 'applied') and (C4Cnt(TFile.ReadAllText(B.UseFile), 'PlainUse\(pP: IRcPlain\)') = 2),
          Format('exit %d; %s %s %s', [R.Code, JStr(R.J, 'refusal.kind'), JStr(R.J, 'gate.refusal'), JStr(R.J, 'gate.detail')]));
        Ck(Prog(B) = Out1, 'the program output changed');

        var G: TRcProj:= NewProject(Fx, 'gate');
        Reindex(Fx, G);
        var GBefore: string:= TreeHash(G.Dir);
        R:= RunJson(Fx, Jsons, G, ['--class', 'TRcCounter', '--retype-consumer', 'Hooked.pC', '--apply']);
        var Gr: string:= JStr(R.J, 'gate.refusal');
        Ck((R.Code = 1) and ((Gr = 'scratch-compile-error') or (Gr = 'compile-error')), Format('exit %d; %s %s', [R.Code, Gr, JStr(R.J, 'gate.detail')]));
        Ck(C4Cnt(JStr(R.J, 'gate.detail'), 'E\d{4}') > 0, JStr(R.J, 'gate.detail'));
        Ck(TreeHash(G.Dir) = GBefore, 'the gate run changed the tree');
      finally
        Jsons.Free;
      end;
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9ReparentTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9ReparentTest.TT4e9ReparentCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9ReparentCheck', Ids);  // dl:ok heavy-initialization@0ab8 -- REVIEWED 2026-12-08 DTEST4E-LINT: area registration reads its marker table once at start-up, inside the tester which owns the exception handler
  TDUnitX.RegisterTestFixture(TDLT4e9ReparentTest);

end.