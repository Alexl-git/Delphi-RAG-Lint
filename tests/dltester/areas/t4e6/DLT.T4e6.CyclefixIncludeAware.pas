unit DLT.T4e6.CyclefixIncludeAware;

/// <summary>Twin of run_cyclefix_include_aware.ps1: `cycles --plan` is include-aware. It never plans an edit that needs text
/// inside an include and never calls an include-borne use "nothing is used"; the inlined copy (positive control) plans
/// mechanically and `cycles --fix --apply` passes its compile gate.</summary>
/// <remarks>ENGDCC: the plan / causes / index verbs run in process (TT4e6Fx.Run, scratch DBs only); the compile-gated
/// `--fix --apply --rsvars` runs the engine exe through TT4eDcc.GatedRun. Two cases (incdecl, incref), ten checks each:
/// 20 checks -> 20 tests. The runner's -NoApply switch is not twinned (default off: the p3 rows always run). A SKIP of the
/// runner (no rsvars.bat) passes every test with the runner's SKIP text. Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_include_aware.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CyclefixIncludeAwareTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs both cases once (index, plan, causes, inlined control, gated apply).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CyclefixIncludeAwareCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e6.Common;

type
  /// <summary>A fixture patch anchor was not found.</summary>
  EIncPatch = class(Exception);

  /// <summary>One case of the runner's $Cases table.</summary>
  TIncCase = record
    Tag, Name, HostPas, Inc, Kind, Why: string;
    IncLine, HostLine: Integer;
  end;

  /// <summary>One project copy: root folder, .dproj, DB.</summary>
  TIncProj = record
    Root, Dproj, Db: string;
  end;

const
  FIXTURES = 'tests\fixtures\cyclefix\';
  BUILD_TIMEOUT = '1800';
  CASE_COUNT = 2;

function Cases: TArray<TIncCase>;
begin
  SetLength(Result, CASE_COUNT);
  Result[0].Tag:= 'incdecl';
  Result[0].Name:= 'IncDecl';
  Result[0].HostPas:= 'IncDeclA.pas';
  Result[0].Inc:= 'IncDeclTypes.inc';
  Result[0].Kind:= 'declaration-in-include';
  Result[0].IncLine:= 2;
  Result[0].HostLine:= 8;
  Result[0].Why:= '`incdeclb` interface uses `TIncDeclARec` (record) at `IncDeclB.pas:12`; declared in `IncDeclA` through ' +
    '`IncDeclTypes.inc:2` (`{$I}` at `IncDeclA.pas:8`).';
  Result[1].Tag:= 'incref';
  Result[1].Name:= 'IncRef';
  Result[1].HostPas:= 'IncRefA.pas';
  Result[1].Inc:= 'IncRefCalls.inc';
  Result[1].Kind:= 'reference-in-include';
  Result[1].IncLine:= 3;
  Result[1].HostLine:= 19;
  Result[1].Why:= '`IncRefCalls.inc:3` through `{$I}` at `IncRefA.pas:19`: `IncRefBWrite`  [procedure]  -> declared in `increfb`';
end;

function CaseIds(const pC: TIncCase): TArray<string>;
begin
  Result:= [pC.Tag + '.0 the plan is not empty',
    pC.Tag + '.1 no ''could not resolve'' / ''no specific symbol resolved'' / ''resolved no symbol''',
    pC.Tag + '.2 no remove / delete edit for the uses entry',
    pC.Tag + '.3 ''Why it cycles'' names the include and its {$I} site',
    pC.Tag + '.4 Fix it: not available -- ' + pC.Kind,
    pC.Tag + '.5 the refusal names the include, its line, the {$I} site, the remedy and the rule',
    pC.Tag + '.6 json fix.available = false, reason starts with ' + pC.Kind,
    pC.Tag + '.p1 inlined: the plan is mechanical',
    pC.Tag + '.p2 inlined: no include refusal',
    pC.Tag + '.p3 inlined: --fix --apply exits 0 with no refusal (compile gate passed)'];
end;

function Ids: TArray<string>;
begin
  Result:= [];
  for var C: TIncCase in Cases do
    Result:= Result + CaseIds(C);
end;

/// <summary>PowerShell -match: case-insensitive, line ends normalised to LF.</summary>
function MatchI(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText.Replace(#13#10, #10), pRx, [roIgnoreCase]);
end;

/// <summary>ConvertFrom-Json of a whole output; nil when it is no JSON.</summary>
function ParseJson(const pText: string): TJSONValue;
begin
  Result:= TJSONValue.ParseJSONValue(pText.Trim);
end;

/// <summary>`ConvertFrom-Json | ForEach-Object { $_ }`: the elements of an array, or the value itself.</summary>
function Items(pJ: TJSONValue): TArray<TJSONValue>;
begin
  Result:= [];
  if pJ is TJSONArray then
    for var V: TJSONValue in TJSONArray(pJ) do
      Result:= Result + [V]
  else if pJ <> nil then
    Result:= [pJ];
end;

/// <summary>A member of an object, nil when absent or pJ is no object.</summary>
function Member(pJ: TJSONValue; const pName: string): TJSONValue;
begin
  Result:= (if pJ is TJSONObject then TJSONObject(pJ).Values[pName] else nil);
end;

/// <summary>The "kind: reason" texts of every refusal of a cycle-fix document (cycles[].refusals and refusals).</summary>
function Refusals(pJ: TJSONValue): string;
begin
  var K: TArray<string>:= [];
  for var Doc: TJSONValue in Items(pJ) do
  begin
    for var C: TJSONValue in Items(Member(Doc, 'cycles')) do
      for var X: TJSONValue in Items(Member(C, 'refusals')) do
        if X is TJSONObject then
          K:= K + [X.GetValue<string>('kind', '') + ': ' + X.GetValue<string>('reason', '')];
    for var X: TJSONValue in Items(Member(Doc, 'refusals')) do
      if X is TJSONObject then
        K:= K + [X.GetValue<string>('kind', '') + ': ' + X.GetValue<string>('reason', '')];
  end;
  Result:= string.Join(' || ', K);
end;

/// <summary>New-Proj: a copy of the fixture; pInline replaces the {$I} line by the include's text and drops the include;
/// then `index --project`.</summary>
function NewProj(pFx: TT4e6Fx; const pC: TIncCase; pInline: Boolean): TIncProj;  // dl:ok boolean-flag-parameter@3d25 -- REVIEWED 2026-12-06 DTEST4E t4e6: the switch mirrors the same switch of the runner helper it ports
begin
  Result.Root:= pFx.P(pC.Tag + (if pInline then '-inl' else '-inc'));
  TDirectory.CreateDirectory(Result.Root);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURES + pC.Tag)) do
    TFile.Copy(F, TPath.Combine(Result.Root, TPath.GetFileName(F)), True);
  if pInline then
  begin
    var HostPas: string:= TPath.Combine(Result.Root, pC.HostPas);
    var IncPath: string:= TPath.Combine(Result.Root, pC.Inc);
    var T: string:= TFile.ReadAllText(HostPas, TEncoding.ASCII);
    var Site: string:= '{$I ' + pC.Inc + '}';
    if not T.Contains(Site) then
      raise EIncPatch.Create('no ' + Site + ' in ' + HostPas);
    var IncText: string:= TFile.ReadAllText(IncPath, TEncoding.ASCII).TrimRight([#13, #10]);
    TFile.WriteAllText(HostPas, T.Replace(Site, IncText), TEncoding.ASCII);
    TFile.Delete(IncPath);
  end;
  Result.Dproj:= TPath.Combine(Result.Root, pC.Name + '.dproj');
  Result.Db:= Result.Root + '.sqlite';
  pFx.Run(['index', '--project', Result.Dproj, '--db', Result.Db, '--library-db', 'none']);
end;

/// <summary>Get-Plan: `cycles --plan`, stdout only.</summary>
function GetPlan(pFx: TT4e6Fx; const pP: TIncProj): string;
begin
  pFx.OutOnly:= True;
  try
    Result:= pFx.Run(['cycles', '--plan', '--project', pP.Dproj, '--db', pP.Db, '--library-db', 'none']).Out;
  finally
    pFx.OutOnly:= False;
  end;
end;

procedure TDLT4e6CyclefixIncludeAwareTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6incaware');
  try
    try
      for var C: TIncCase in Cases do
      begin
        var Id: TArray<string>:= CaseIds(C);
        var P: TIncProj:= NewProj(Fx, C, False);
        var Plan: string:= GetPlan(Fx, P);
        FRec.Add(Id[0], MatchI(Plan, '(?m)^## Cycle 1:'), 'plan: ' + Plan.Length.ToString + ' chars');
        FRec.Add(Id[1], not MatchI(Plan, 'could not resolve|no specific symbol resolved|resolved no symbol'));
        FRec.Add(Id[2], not MatchI(Plan, '-> \*\*remove\*\*|Delete lines'));
        FRec.Add(Id[3], Plan.Contains(C.Why), C.Why);
        FRec.Add(Id[4], MatchI(Plan, '(?m)^Fix it: not available -- ' + TRegEx.Escape(C.Kind) + '\s*$'));
        var Text: string:= Format('%0:s (line %1:d), which %2:s includes through {$I %0:s} at line %3:d: drag-lint never edits an include',
          [C.Inc, C.IncLine, C.HostPas, C.HostLine]);
        FRec.Add(Id[5], Plan.Contains(Text) and Plan.Contains('into ' + C.HostPas + ', then run `cycles --plan` again') and
          Plan.Contains('`cycle-edge-in-include`'), Text);
        Fx.OutOnly:= True;
        var CausesOut: string;
        try
          CausesOut:= Fx.Run(['cycles', '--causes', '--format', 'json', '--project', P.Dproj, '--db', P.Db, '--library-db',
            'none']).Out;
        finally
          Fx.OutOnly:= False;
        end;
        var J: TJSONValue:= ParseJson(CausesOut);
        try
          var All: TArray<TJSONValue>:= Items(J);
          var Fix: TJSONValue:= (if Length(All) > 0 then Member(All[0], 'fix') else nil);
          var Avail: TJSONValue:= Member(Fix, 'available');
          var Reason: TJSONValue:= Member(Fix, 'reason');
          var ReasonText: string:= (if Reason = nil then '' else Reason.Value);
          FRec.Add(Id[6], (Fix <> nil) and (Avail is TJSONFalse) and ReasonText.StartsWith(C.Kind + ':'),
            'fix=' + (if Fix = nil then 'null' else Fix.ToJSON));
        finally
          J.Free;
        end;

        var Q: TIncProj:= NewProj(Fx, C, True);
        Plan:= GetPlan(Fx, Q);
        var FirstFix: string:= '';
        for var L: string in TT4e6.Lines(Plan) do
          if MatchI(L, 'Fix it') then
          begin
            FirstFix:= L;
            Break;
          end;
        FRec.Add(Id[7], MatchI(Plan, '(?m)^Fix it \(mechanical, compile-gated\):'), FirstFix);
        FRec.Add(Id[8], not MatchI(Plan, 'declaration-in-include|reference-in-include'));
        var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['cycles', '--fix', '--build-timeout', BUILD_TIMEOUT,
          '--rsvars', T4E_RSVARS, '--project', Q.Dproj, '--db', Q.Db, '--library-db', 'none', '--format', 'json', '--cycle',
          '1', '--apply'], Fx.Work);
        var AJ: TJSONValue:= ParseJson(R.StdOut);
        try
          var Ref: string:= Refusals(AJ);
          FRec.Add(Id[9], (R.ExitCode = 0) and (Ref = ''), 'exit=' + R.ExitCode.ToString + ' ' + Ref);
        finally
          AJ.Free;
        end;
      end;
    except
      on E: Exception do
        TT4e6.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6CyclefixIncludeAwareTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CyclefixIncludeAwareTest.TT4e6CyclefixIncludeAwareCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CyclefixIncludeAwareCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6CyclefixIncludeAwareTest);

end.
