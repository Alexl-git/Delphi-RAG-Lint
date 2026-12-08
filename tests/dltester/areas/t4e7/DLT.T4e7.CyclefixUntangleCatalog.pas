unit DLT.T4e7.CyclefixUntangleCatalog;

/// <summary>Twin of run_cyclefix_untangle_catalog.ps1: `cycles --plan` names its leaf units &lt;Source&gt;.Untangle and REUSES an
/// existing leaf (circular-demo; tests\fixtures\cyclefix\untangle-reuse, followed, compiled, re-indexed to the predicted
/// result), creates &lt;Source&gt;.Untangle2 when the existing one uses the cycle (positive control), and never plans a
/// self-use of the leaf (selfuse, partbselfuse).</summary>
/// <remarks>FIXDCC: index / `cycles` on the process route (TT4e7Fx, scratch DBs, stdout only); the follower is the repo's own
/// tools\follow-cycle-plan.ps1 in a spawned pwsh; every dcc64 compile runs through TT4e7.GatedBat with the runner's line. As in
/// the runner, a missing rsvars.bat makes each compile check pass unrun. 32 checks -> 32 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_untangle_catalog.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7CyclefixUntangleCatalogTest = class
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
    procedure TT4e7CyclefixUntangleCatalogCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e7.Common;

type
  /// <summary>Get-Cycles' result.</summary>
  TUcCycles = record
    Exit_: Integer;
    Out, PlanFile: string;
  end;

const
  CRLF = #13#10;
  LOG_MAX = 600;
  REUSE = 'tests\fixtures\cyclefix\untangle-reuse';
  C_A0 = 'a0 demo indexed';
  C_A1 = 'a1 Step 3 creates DemoSession/DemoLogger/DemoAudit.Untangle';
  C_A2 = 'a2 no `.Contracts` anywhere in the plan';
  C_B0 = 'b0 the fixture compiles as shipped';
  C_B1 = 'b1 fixture indexed';
  C_B2 = 'b2 Step 3 creates only DemoSession.Untangle and DemoLogger.Untangle';
  C_B3 = 'b3 Step 4 inserts into DemoAudit.Untangle.pas after line 15 (its last interface declaration)';
  C_B4 = 'b4 the insert carries TDemoAuditKind';
  C_B5 = 'b5 the uses clause of DemoAudit.Untangle gains System.Classes (lexer add)';
  C_B6 = 'b6 the .dproj registers the two new units, not the existing one';
  C_B7 = 'b7 the follower applies cycle 1 (exit 0)';
  C_B8 = 'b8 DemoAudit.Untangle.pas holds both enums, no DemoAudit.Untangle2.pas';
  C_B8B = 'b8b the .dpr names DemoAudit.Untangle once, as before';
  C_B9 = 'b9 the followed tree compiles';
  C_B10 = 'b10 re-indexed';
  C_B11 = 'b11 `cycles` prints the predicted implementation-only result';
  C_C0 = 'c0 control fixture indexed';
  C_C1 = 'c1 Step 3 creates DemoAudit.Untangle2 (and the other two)';
  C_C2 = 'c2 the plan says why';
  C_C3 = 'c3 nothing is inserted into the colliding unit';
  C_D0 = 'd0 DemoAudit now uses DemoAudit.Untangle in its interface';
  C_D1 = 'd1 fixture indexed';
  C_D2 = 'd2 the existing leaf is still extended (positive control: the edits are there)';
  C_D3 = 'd3 no edit of DemoAudit.Untangle.pas adds DemoAudit.Untangle to its own uses';
  C_D4 = 'd4 the follower applies cycle 1 (exit 0)';
  C_D5 = 'd5 the followed tree compiles (no F2092 self-use)';
  C_E1 = 'e1 fixture indexed';
  C_E2 = 'e2 the cycle is implementation-only (Part B)';
  C_E3 = 'e3 the existing leaf receives CSuMaxVia (positive control: the edits are there)';
  C_E4 = 'e4 no edit of SuFacts.Untangle.pas adds SuFacts.Untangle to its own uses';
  C_E5 = 'e5 the follower applies cycle 1 (exit 0)';
  C_E6 = 'e6 the followed tree compiles (no F2092 self-use)';
  KIND_LINE = '  TDemoAuditKind = (akOpen, akWork, akClose);';

function Ids: TArray<string>;
begin
  Result:= [C_A0, C_A1, C_A2, C_B0, C_B1, C_B2, C_B3, C_B4, C_B5, C_B6, C_B7, C_B8, C_B8B, C_B9, C_B10, C_B11, C_C0, C_C1, C_C2,
    C_C3, C_D0, C_D1, C_D2, C_D3, C_D4, C_D5, C_E1, C_E2, C_E3, C_E4, C_E5, C_E6];
end;

procedure CopyTree(const pFrom, pTo: string);  // dl:ok duplicate-code@a03f -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
  begin
    var Ext: string:= TPath.GetExtension(F);
    if SameText(Ext, '.pas') or SameText(Ext, '.dpr') or SameText(Ext, '.dproj') then
      TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
  end;
end;

function GetCycles(pFx: TT4e7Fx; const pDb, pTag: string; pPlan: Boolean): TUcCycles;  // dl:ok boolean-flag-parameter@cd68 -- REVIEWED 2026-12-06 DTEST4E t4e7: mirrors Get-Cycles' $Extra -contains '--plan'
begin
  var A: TArray<string>:= ['cycles', '--db', pDb];
  if pPlan then
    A:= A + ['--plan', '--library-db', 'none'];
  pFx.OutOnly:= True;
  try
    var R: TC4Res:= pFx.Run(A);
    Result.Exit_:= R.Code;
    Result.Out:= R.Out;
  finally
    pFx.OutOnly:= False;
  end;
  Result.PlanFile:= pFx.P('cycles-' + pTag + '.out');
  TFile.WriteAllText(Result.PlanFile, Result.Out);
end;

function CycleBlock(const pPlan: string; pNo: Integer): TArray<string>;
begin
  Result:= nil;
  var InBlk: Boolean:= False;
  for var L: string in pPlan.Replace(CRLF, #10).Split([#10]) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^## Cycle (\d+):', [roIgnoreCase]);
    if M.Success then
    begin
      InBlk:= StrToInt(M.Groups[1].Value) = pNo;
      Continue;
    end;
    if InBlk then
      Result:= Result + [L];
  end;
end;

/// <summary>Get-NewUnits, sorted and joined with ','.</summary>
function NewUnits(const pBlk: TArray<string>): string;
begin
  var S: TStringList:= TStringList.Create;
  try
    var InStep: Boolean:= False;
    for var L: string in pBlk do
    begin
      if C4Rx(L, '^### Step 3') then
      begin
        InStep:= True;
        Continue;
      end;
      if C4Rx(L, '^### ') then
        InStep:= False;
      var M: TMatch:= TRegEx.Match(L, '^#### `([^`]+)` -> `', [roIgnoreCase]);
      if InStep and M.Success then
        S.Add(M.Groups[1].Value);
    end;
    S.Sort;
    Result:= string.Join(',', S.ToStringArray);
  finally
    S.Free;
  end;
end;

function FileEdits(const pBlk: TArray<string>; const pFileName: string): TArray<string>;
begin
  Result:= nil;
  var InFile: Boolean:= False;
  for var L: string in pBlk do
  begin
    if C4Rx(L, '^####? ') then
    begin
      InFile:= L.StartsWith('#### `' + pFileName + '`  (');
      Continue;
    end;
    if InFile then
      Result:= Result + [L];
  end;
end;

function Groups(const pLines: TArray<string>): string;
begin
  var S: TStringList:= TStringList.Create;
  try
    for var L: string in pLines do
    begin
      var M: TMatch:= TRegEx.Match(L, '^\s*\[(\d+) units\] (.+?)   (\(.+\))\s*$', [roIgnoreCase]);
      if M.Success then
      begin
        var Mem: TStringList:= TStringList.Create;
        try
          Mem.AddStrings(M.Groups[2].Value.Split([' <-> ']));
          Mem.Sort;
          S.Add('[' + M.Groups[1].Value + '] ' + string.Join(',', Mem.ToStringArray) + ' ' + M.Groups[3].Value);
        finally
          Mem.Free;
        end;
      end
      else if C4Rx(L, '^\d+ circular unit group\(s\) found:$|^No circular unit dependencies found\.$') then
        S.Add(L);
    end;
    S.Sort;
    Result:= string.Join(' | ', S.ToStringArray);
  finally
    S.Free;
  end;
end;

/// <summary>Invoke-Compile: gated dcc64 of a .dpr in its own folder; without rsvars.bat it passes unrun, as in the runner.</summary>
function InvokeCompile(pFx: TT4e7Fx; const pDir, pDpr: string; out pLog: string): Boolean;  // dl:ok parameter-type-too-wide@606a -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  pLog:= '';
  if not TT4eDcc.Available then
    Exit(True);
  var R: TDLProcResult:= TT4e7.GatedBat(pFx.Work, 'dcc-' + TPath.GetFileName(pDir) + '.bat', ['cd /d "' + pDir + '"',
    'dcc64 -Q -B -NU"' + pDir + '" -E"' + pDir + '" ' + pDpr, 'echo DCC_EXIT=%ERRORLEVEL%']);
  Result:= C4Rx(R.StdOut, 'DCC_EXIT=0') and not C4Rx(R.StdOut, '(?m)^\S+\(\d+\) (Error|Fatal)');
  for var L: string in TT4e7.Lines(R.StdOut) do
    if C4Rx(L, 'Error|Fatal') and (Length(pLog) < LOG_MAX) then
      pLog:= pLog + L + ' | ';
end;

procedure TDLT4e7CyclefixUntangleCatalogTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7untangle');
  try
    try
      var Log: string;
      { (a) the demo }
      var Demo: string:= Fx.P('circular-demo');
      CopyTree(TDLPaths.Repo('circular-demo'), Demo);
      var DbA: string:= Fx.P('demo.sqlite');
      FRec.Add(C_A0, Fx.IndexProj(TPath.Combine(Demo, 'CircularDemo.dproj'), DbA, []).Code = 0);
      var Pa: TUcCycles:= GetCycles(Fx, DbA, 'a', True);
      var NewA: string:= NewUnits(CycleBlock(Pa.Out, 1));
      FRec.Add(C_A1, SameText(NewA, 'DemoAudit.Untangle,DemoLogger.Untangle,DemoSession.Untangle'), '[' + NewA + ']');
      FRec.Add(C_A2, not Pa.Out.Contains('.Contracts'));

      { (b) an existing leaf is reused }
      var Rb: string:= Fx.P('reuse');
      CopyTree(TDLPaths.Repo(REUSE), Rb);
      FRec.Add(C_B0, InvokeCompile(Fx, Rb, 'UntangleReuse.dpr', Log), Log);
      var DbB: string:= Fx.P('reuse.sqlite');
      FRec.Add(C_B1, Fx.IndexProj(TPath.Combine(Rb, 'UntangleReuse.dproj'), DbB, []).Code = 0);
      var Pb: TUcCycles:= GetCycles(Fx, DbB, 'b', True);
      var Blk: TArray<string>:= CycleBlock(Pb.Out, 1);
      var NewB: string:= NewUnits(Blk);
      FRec.Add(C_B2, SameText(NewB, 'DemoLogger.Untangle,DemoSession.Untangle'), '[' + NewB + ']');
      var LeafTx: string:= string.Join(#10, FileEdits(Blk, 'DemoAudit.Untangle.pas'));
      FRec.Add(C_B3, C4Rx(LeafTx, '(?m)^E\d+\. After line 15 \(`TDemoAuditChannel = \(acFile, acConsole\);`\), insert:'), LeafTx);
      FRec.Add(C_B4, LeafTx.Contains(KIND_LINE));
      FRec.Add(C_B5, C4Rx(LeafTx, '(?s)Replace line 11\. Current text:\n```pascal\n  System\.SysUtils;\n```\nNew text:\n' +
        '```pascal\n  System\.SysUtils,\n  System\.Classes;\n```'), LeafTx);
      var PrjEd: string:= string.Join(#10, FileEdits(Blk, 'UntangleReuse.dproj'));
      FRec.Add(C_B6, not PrjEd.Contains('DemoAudit.Untangle.pas') and PrjEd.Contains('DemoLogger.Untangle.pas') and
        PrjEd.Contains('DemoSession.Untangle.pas'), PrjEd);
      var Fo: TDLProcResult:= TT4e7.Follow(Pb.PlanFile, 1, Rb, Fx.Work);
      FRec.Add(C_B7, Fo.ExitCode = 0, 'exit=' + Fo.ExitCode.ToString + ' ' + TT4e7.OneLine(Fo.Both));
      var LeafNow: string:= TFile.ReadAllText(TPath.Combine(Rb, 'DemoAudit.Untangle.pas'));
      FRec.Add(C_B8, LeafNow.Contains('TDemoAuditKind = (akOpen') and LeafNow.Contains('TDemoAuditChannel') and
        not TFile.Exists(TPath.Combine(Rb, 'DemoAudit.Untangle2.pas')));
      var DprNow: string:= TFile.ReadAllText(TPath.Combine(Rb, 'UntangleReuse.dpr'));
      FRec.Add(C_B8B, TRegEx.Matches(DprNow, 'DemoAudit\.Untangle in ').Count = 1);
      FRec.Add(C_B9, InvokeCompile(Fx, Rb, 'UntangleReuse.dpr', Log), Log);
      FRec.Add(C_B10, Fx.IndexProj(TPath.Combine(Rb, 'UntangleReuse.dproj'), DbB, []).Code = 0);
      var After: TUcCycles:= GetCycles(Fx, DbB, 'b-after', False);
      var Pred: TArray<string>:= nil;
      var InPred: Boolean:= False;
      for var L: string in Blk do
      begin
        if C4Rx(L, 'It must print exactly:') then
        begin
          InPred:= True;
          Continue;
        end;
        if InPred and (L = '```text') then
          Continue;
        if InPred and (L = '```') then
          Break;
        if InPred then
          Pred:= Pred + [L];
      end;
      var GP: string:= Groups(Pred);
      var GA: string:= Groups(After.Out.Replace(CRLF, #10).Split([#10]));
      FRec.Add(C_B11, (GP <> '') and SameText(GP, GA) and C4Rx(GA, 'implementation-only'),
        'predicted [' + GP + '] actual [' + GA + ']');

      { (c) positive control: a stem that uses the cycle is no leaf }
      var Rc: string:= Fx.P('collide');
      CopyTree(TDLPaths.Repo(REUSE), Rc);
      var Lp: string:= TPath.Combine(Rc, 'DemoAudit.Untangle.pas');
      TFile.WriteAllText(Lp, TFile.ReadAllText(Lp).Replace('implementation' + CRLF, 'implementation' + CRLF + CRLF + 'uses' +
        CRLF + '  DemoLogger;' + CRLF), TEncoding.ASCII);
      var DbC: string:= Fx.P('collide.sqlite');
      FRec.Add(C_C0, Fx.IndexProj(TPath.Combine(Rc, 'UntangleReuse.dproj'), DbC, []).Code = 0);
      var BlkC: TArray<string>:= CycleBlock(GetCycles(Fx, DbC, 'c', True).Out, 1);
      var NewC: string:= NewUnits(BlkC);
      FRec.Add(C_C1, SameText(NewC, 'DemoAudit.Untangle2,DemoLogger.Untangle,DemoSession.Untangle'), '[' + NewC + ']');
      FRec.Add(C_C2, string.Join(#10, BlkC).Contains(
        'existing DemoAudit.Untangle uses DemoLogger, a unit of this cycle -- creating DemoAudit.Untangle2'));
      FRec.Add(C_C3, Length(FileEdits(BlkC, 'DemoAudit.Untangle.pas')) = 0);

      { (d) the source already uses its leaf }
      var Rd: string:= Fx.P('selfuse');
      CopyTree(TDLPaths.Repo(REUSE), Rd);
      var Ap: string:= TPath.Combine(Rd, 'DemoAudit.pas');
      var T: string:= TFile.ReadAllText(Ap).Replace('  System.SysUtils,' + CRLF + '  System.Classes;' + CRLF + CRLF + 'type',
        '  System.SysUtils,' + CRLF + '  System.Classes,' + CRLF + '  DemoAudit.Untangle;' + CRLF + CRLF + 'type');
      TFile.WriteAllText(Ap, T, TEncoding.ASCII);
      FRec.Add(C_D0, T.Contains('  DemoAudit.Untangle;' + CRLF + CRLF + 'type'));
      var DbD: string:= Fx.P('selfuse.sqlite');
      FRec.Add(C_D1, Fx.IndexProj(TPath.Combine(Rd, 'UntangleReuse.dproj'), DbD, []).Code = 0);
      var Pd: TUcCycles:= GetCycles(Fx, DbD, 'd', True);
      var LeafD: string:= string.Join(#10, FileEdits(CycleBlock(Pd.Out, 1), 'DemoAudit.Untangle.pas'));
      FRec.Add(C_D2, LeafD.Contains(KIND_LINE), LeafD);
      FRec.Add(C_D3, not C4Rx(LeafD, '(?m)^\s*DemoAudit\.Untangle[;,]'), LeafD);
      Fo:= TT4e7.Follow(Pd.PlanFile, 1, Rd, Fx.Work);
      FRec.Add(C_D4, Fo.ExitCode = 0, TT4e7.OneLine(Fo.Both));
      FRec.Add(C_D5, InvokeCompile(Fx, Rd, 'UntangleReuse.dpr', Log), Log);

      { (e) Part B: an implementation cycle cut by moving a const into the existing leaf }
      var Re: string:= Fx.P('partbselfuse');
      CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\partbselfuse'), Re);
      var DbE: string:= Fx.P('partbselfuse.sqlite');
      FRec.Add(C_E1, Fx.IndexProj(TPath.Combine(Re, 'PartBSelfUse.dproj'), DbE, []).Code = 0);
      var Pe: TUcCycles:= GetCycles(Fx, DbE, 'e', True);
      var BlkE: TArray<string>:= CycleBlock(Pe.Out, 1);
      FRec.Add(C_E2, string.Join(#10, BlkE).Contains('**implementation-only**'));
      var LeafE: string:= string.Join(#10, FileEdits(BlkE, 'SuFacts.Untangle.pas'));
      FRec.Add(C_E3, LeafE.Contains('  CSuMaxVia = 3;'), LeafE);
      FRec.Add(C_E4, not C4Rx(LeafE, '(?m)^\s*SuFacts\.Untangle[;,]'), LeafE);
      Fo:= TT4e7.Follow(Pe.PlanFile, 1, Re, Fx.Work);
      FRec.Add(C_E5, Fo.ExitCode = 0, TT4e7.OneLine(Fo.Both));
      FRec.Add(C_E6, InvokeCompile(Fx, Re, 'PartBSelfUse.dpr', Log), Log);
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7CyclefixUntangleCatalogTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7CyclefixUntangleCatalogTest.TT4e7CyclefixUntangleCatalogCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7CyclefixUntangleCatalogCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7CyclefixUntangleCatalogTest);

end.
