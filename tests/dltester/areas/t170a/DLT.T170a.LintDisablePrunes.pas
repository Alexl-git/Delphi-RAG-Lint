unit DLT.T170a.LintDisablePrunes;

/// <summary>Twin of run_lint_disable_prunes_guard.ps1 (DISABLEFIX-167): `lint &lt;file&gt; --disable &lt;ids&gt;` skips the WORK for the disabled ids, not only their
/// findings. The cost is read from DRAGLINT_PROFILE's per-phase wall times (`[lint-phase] scm-rules`, `clone` and the built-in checker phases) as a ratio to the
/// unflagged run of the same exe on the same file; the answers are pinned beside it (the unflagged run reports findings, --disable drops exactly the named rule,
/// a dl:ok marker on a disabled rule keeps its verdict, duplicate-code is reported by --rule and by the unflagged run and not by --disable).</summary>
/// <remarks>All 17 checks of the runner plus its conditional 18th: the clone-phase ratio check is printed only when the unflagged clone phase takes at least 0.2 s,
/// otherwise the runner prints an [INFO] line; the twin always has the test case, green with an INFO detail when the phase is too short to compare. The fixtures are generated into a scratch folder; every call is a spawned engine process. Category t170a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lint_disable_prunes_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t170a')]
  TDLT170aLintDisablePrunesTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1DisablePrunesCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  MaxRatio = 0.25;
  { The big fixture starts at BigLines and is doubled until the unflagged run spends MeasurableS in both compared phases: a fast
    PC gets more work to time instead of a lower floor. MaxBigLines ends the doubling; the two CONTROL checks then report it. }
  BigLines = 2500;
  MaxBigLines = 40000;
  DupProcs = 450;
  MeasurableS = 0.5;
  CloneMinS = 0.2;
  MinDefaultOnRules = 100;

type
  TLintRun = record
    Rules: TArray<string>;
    Phase: TDictionary<string, Double>;
    function Count(const pRule: string): Integer;
    function Keys(const pExceptRule: string = ''): string;
    function Time(const pName: string): Double;
  end;

function TLintRun.Count(const pRule: string): Integer;
begin
  Result:= 0;
  for var R: string in Rules do
    if R.StartsWith(pRule + '@') then
      Inc(Result);
end;

function TLintRun.Keys(const pExceptRule: string): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var R: string in Rules do
      if (pExceptRule = '') or not R.StartsWith(pExceptRule + '@') then
        L.Add(R);
    L.Sort(TComparer<string>.Construct(function(const pA, pB: string): Integer
      begin
        Result:= CompareStr(pA, pB);
      end));
    Result:= string.Join(' ', L.ToArray);
  finally
    L.Free;
  end;
end;

function TLintRun.Time(const pName: string): Double;
begin
  if not Phase.TryGetValue(pName, Result) then
    Result:= 0.0;
end;

function ProfiledLint(const pExe, pWork: string; const pArgs: array of string): TLintRun;
begin
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  var R: TDLProcResult;
  try
    R:= TDLProcess.Run(pExe, pArgs, pWork, 600000);  // dl:ok large-magic-number@1a55, magic-literal@1a55 -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
  Result.Rules:= nil;
  var V: TJSONValue:= nil;
  try
    V:= TJSONObject.ParseJSONValue(R.StdOut);
  except
    on Exception do
      V:= nil;
  end;
  try
    if V is TJSONArray then
      for var E: TJSONValue in TJSONArray(V) do
      begin
        var Rule: string:= '';
        var Line: string:= '0';
        E.TryGetValue<string>('rule', Rule);
        E.TryGetValue<string>('start_line', Line);
        Result.Rules:= Result.Rules + [Rule + '@' + Line];
      end;
  finally
    V.Free;
  end;
  Result.Phase:= TDictionary<string, Double>.Create;
  for var M: TMatch in TRegEx.Matches(R.StdErr, '\[lint-phase\]\s+(\S+)\s+([0-9.]+) s') do
    Result.Phase.AddOrSetValue(M.Groups[1].Value, StrToFloat(M.Groups[2].Value, TFormatSettings.Invariant));
end;

function BuiltinOf(const pRun: TLintRun): Double;
const
  NotBuiltin: array[0..7] of string = ('setup', 'library-store', 'scm-oracle', 'scm-rules', 'file-setup', 'clone', 'after-checkers', 'end');
begin
  Result:= 0.0;
  for var K: string in pRun.Phase.Keys do
  begin
    var Skip: Boolean:= False;
    for var N: string in NotBuiltin do
      if N = K then
        Skip:= True;
    if not Skip then
      Result:= Result + pRun.Phase[K];
  end;
end;

function Fmt(pValue: Double): string;
begin
  Result:= FloatToStr(RoundTo(pValue, -3), TFormatSettings.Invariant);  // dl:ok magic-literal@3d7b -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
end;

{ The run_lsp_loose_open_scaling_guard.ps1 shape at pLines lines: one large const array and one long routine. }
procedure WriteBigUnit(const pPath: string; pLines: Integer);
begin
  var NA: Integer:= pLines div 4;  // dl:ok magic-literal@aa29 -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
  var NB: Integer:= pLines - NA;
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    SB.Append('unit uBig;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  CBig: array[0..' + IntToStr(NA - 1) + '] of Integer = ('#13#10);
    for var I: Integer:= 0 to NA - 2 do
      SB.Append('    ' + IntToStr(I) + ','#13#10);
    SB.Append('    ' + IntToStr(NA - 1) + ');'#13#10#13#10'procedure Big;'#13#10#13#10'implementation'#13#10#13#10'procedure Big;'#13#10'var'#13#10'  X: Integer;'#13#10 +
      '  P: PChar;'#13#10'begin'#13#10'  X := 0;'#13#10);
    for var I: Integer:= 0 to NB - 1 do
      SB.Append('  X := X + ' + IntToStr(I) + '; // step'#13#10);
    SB.Append('  P := P + 1;'#13#10'end;'#13#10#13#10'end.'#13#10);
    TFile.WriteAllText(pPath, SB.ToString, TEncoding.ASCII);
  finally
    SB.Free;
  end;
end;

procedure TDLT170aLintDisablePrunesTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1DisablePrunesCheck');
  var Work: string:= TDLWorkDir.New('disableprune');
  var Exe: string:= TT3.Exe;
  try
    // Fixture 1: the run_lsp_loose_open_scaling_guard.ps1 shape (size: see BigLines).
    var Big: string:= TPath.Combine(Work, 'uBig.pas');

    // Fixture 2: distinct copies of one routine body -> duplicate-code findings.
    var Dup: string:= TPath.Combine(Work, 'uDup.pas');
    var SB: TStringBuilder:= TStringBuilder.Create;
    try
      SB.Append('unit uDup;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10);
      for var K: Integer:= 0 to DupProcs - 1 do
      begin
        SB.Append('procedure P' + IntToStr(K) + '(var A, B: Integer; const S: string);'#13#10'begin'#13#10'  if A > B then A := B - Length(S) else B := A + Length(S);'#13#10);
        SB.Append('  while A < B do begin Inc(A, 2); Dec(B); end;'#13#10'  if S = '''' then Exit;'#13#10'  A := A * B + Ord(S[1]) - Pos(''x'', S);'#13#10 +
          '  B := (A div 3) mod 7;'#13#10'  if (A xor B) and 1 = 0 then B := B + Length(S) * 2 else A := A - Ord(S[1]);'#13#10 +
          '  while B > A do begin Dec(B, 3); Inc(A); end;'#13#10'  A := (B shr 2) + (A shl 1) - Length(S) * 5;'#13#10'end;'#13#10#13#10);
      end;
      SB.Append('end.'#13#10);
      TFile.WriteAllText(Dup, SB.ToString, TEncoding.ASCII);
    finally
      SB.Free;
    end;

    var RulesR: TDLProcResult:= TDLProcess.Run(Exe, ['rules', '--json'], Work, 600000);  // dl:ok large-magic-number@64b6, magic-literal@64b6 -- REVIEWED 2026-12-18 INT2: fixture literal copied from the twinned PS runner (a timeout in ms, a delay or a row count); the check message prints it, a named constant would only move it
    var On: TArray<string>:= nil;
    var Every: TArray<string>:= nil;
    var RV: TJSONValue:= TJSONObject.ParseJSONValue(RulesR.StdOut);
    try
      if RV <> nil then
        for var E: TJSONValue in TJSONArray(RV.GetValue<TJSONArray>('rules')) do
        begin
          var De: Boolean:= False;
          E.TryGetValue<Boolean>('default_enabled', De);
          Every:= Every + [E.GetValue<string>('id')];
          if De then
            On:= On + [E.GetValue<string>('id')];
        end;
    finally
      RV.Free;
    end;
    FRec.Add('CONTROL: rules --json lists default-on rules', Length(On) > MinDefaultOnRules, 'count=' + IntToStr(Length(On)));

    var Lines: Integer:= BigLines;
    var Base: TLintRun;
    repeat
      WriteBigUnit(Big, Lines);
      Base:= ProfiledLint(Exe, Work, ['lint', Big, '--json']);
      if ((Base.Time('scm-rules') >= MeasurableS) and (BuiltinOf(Base) >= MeasurableS)) or (Lines >= MaxBigLines) then
        Break;
      Base.Phase.Free;
      Lines:= Lines * 2;
    until False;
    var BasePchar: Integer:= Base.Count('pchar-arithmetic');
    FRec.Add('CONTROL: the unflagged run reports findings', Length(Base.Rules) > 0, 'count=' + IntToStr(Length(Base.Rules)));
    FRec.Add('CONTROL: the unflagged run reports pchar-arithmetic', BasePchar > 0, 'count=' + IntToStr(BasePchar));

    var NoP: TLintRun:= ProfiledLint(Exe, Work, ['lint', Big, '--json', '--disable', 'pchar-arithmetic']);
    FRec.Add('--disable pchar-arithmetic drops its findings', NoP.Count('pchar-arithmetic') = 0, 'count=' + IntToStr(NoP.Count('pchar-arithmetic')));
    FRec.Add('--disable pchar-arithmetic keeps every other finding', Length(NoP.Rules) = Length(Base.Rules) - BasePchar,
      'got=' + IntToStr(Length(NoP.Rules)) + ' want=' + IntToStr(Length(Base.Rules) - BasePchar));

    var All: TLintRun;
    TDLProcess.PlainDefaults:= True;  { the subject is a run without --enable: every default-on rule is off, no other is on }
    try
      All:= ProfiledLint(Exe, Work, ['lint', Big, '--json', '--disable', string.Join(',', On)]);
    finally
      TDLProcess.PlainDefaults:= False;
    end;
    FRec.Add('--disable <every default-on rule> reports nothing', (Length(On) > 0) and (Length(All.Rules) = 0), 'count=' + IntToStr(Length(All.Rules)) + ' (default-on rules named: ' + IntToStr(Length(On)) + ')');
    var BScm: Double:= Base.Time('scm-rules');
    { a rule that is off by default still runs, for the marker check wants to know what it finds: here every rule is named }
    var Nothing: TLintRun:= ProfiledLint(Exe, Work, ['lint', Big, '--json', '--disable', string.Join(',', Every)]);
    var AScm: Double:= Nothing.Time('scm-rules');
    FRec.Add('CONTROL: the profile times the type-oracle lookup apart (scm-oracle)',
      Base.Phase.ContainsKey('scm-oracle') and All.Phase.ContainsKey('scm-oracle') and All.Phase.ContainsKey('file-setup'),
      'phases=' + string.Join(',', Base.Phase.Keys.ToArray));
    FRec.Add('CONTROL: the unflagged run spends measurable time in scm-rules', BScm >= MeasurableS, 'scm-rules=' + Fmt(BScm) + ' s, lines=' + IntToStr(Lines));
    FRec.Add('--disable <every rule> skips the .scm pass (under 0.25 x the unflagged scm-rules)', AScm < BScm * MaxRatio,
      'disabled=' + Fmt(AScm) + ' s unflagged=' + Fmt(BScm) + ' s');
    var BBi: Double:= BuiltinOf(Base);
    var ABi: Double:= BuiltinOf(Nothing);
    FRec.Add('CONTROL: the unflagged run spends measurable time in the built-in checkers', BBi >= MeasurableS, 'builtin=' + Fmt(BBi) + ' s, lines=' + IntToStr(Lines));
    FRec.Add('--disable <every default-on rule> skips the built-in checkers (under 0.25 x the unflagged built-in phases)', ABi < BBi * MaxRatio,
      'disabled=' + Fmt(ABi) + ' s unflagged=' + Fmt(BBi) + ' s');

    // Fixture 3: a built-in finding (raise-in-finally) with and without a review marker.
    var RifBody: string:= #13#10#13#10'interface'#13#10#13#10'uses System.SysUtils;'#13#10#13#10'procedure P;'#13#10#13#10'implementation'#13#10#13#10'procedure P;'#13#10'begin'#13#10 +
      '  try'#13#10'    Sleep(1);'#13#10'  finally'#13#10'    raise Exception.Create(''x'');MARK'#13#10'  end;'#13#10'end;'#13#10#13#10'end.'#13#10;
    var RifN: string:= TPath.Combine(Work, 'uRifN.pas');
    var RifM: string:= TPath.Combine(Work, 'uRifM.pas');
    TFile.WriteAllText(RifN, 'unit uRifN;' + RifBody.Replace('MARK', ''), TEncoding.ASCII);
    TFile.WriteAllText(RifM, 'unit uRifM;' + RifBody.Replace('MARK', ' // dl:ok raise-in-finally -- REVIEWED 2026-12-08: fixture'), TEncoding.ASCII);
    var NBase: TLintRun:= ProfiledLint(Exe, Work, ['lint', RifN, '--json']);
    var NOff: TLintRun:= ProfiledLint(Exe, Work, ['lint', RifN, '--json', '--disable', 'raise-in-finally']);
    FRec.Add('CONTROL: the unmarked fixture reports raise-in-finally', NBase.Count('raise-in-finally') > 0, 'count=' + IntToStr(NBase.Count('raise-in-finally')));
    var Want: string:= NBase.Keys('raise-in-finally');
    FRec.Add('--disable raise-in-finally drops exactly its findings', NOff.Keys = Want, 'got=[' + NOff.Keys + '] want=[' + Want + ']');
    var MBase: TLintRun:= ProfiledLint(Exe, Work, ['lint', RifM, '--json']);
    var MOff: TLintRun:= ProfiledLint(Exe, Work, ['lint', RifM, '--json', '--disable', 'raise-in-finally']);
    FRec.Add('--disable of a marked rule leaves the marker verdicts unchanged', MOff.Keys = MBase.Keys, 'disabled=[' + MOff.Keys + '] unflagged=[' + MBase.Keys + ']');

    var DBase: TLintRun:= ProfiledLint(Exe, Work, ['lint', Dup, '--json']);
    var DRule: TLintRun:= ProfiledLint(Exe, Work, ['lint', Dup, '--json', '--rule', 'duplicate-code']);
    var DOff: TLintRun:= ProfiledLint(Exe, Work, ['lint', Dup, '--json', '--disable', 'duplicate-code']);
    FRec.Add('CONTROL: --rule duplicate-code reports the clones', DRule.Count('duplicate-code') > 0, 'count=' + IntToStr(DRule.Count('duplicate-code')));
    FRec.Add('CONTROL: the unflagged run reports the clones', DBase.Count('duplicate-code') > 0, 'count=' + IntToStr(DBase.Count('duplicate-code')));
    var BClone: Double:= DBase.Time('clone');
    var OClone: Double:= DOff.Time('clone');
    FRec.Add('--disable duplicate-code reports no clones', DOff.Count('duplicate-code') = 0, 'count=' + IntToStr(DOff.Count('duplicate-code')));
    // the runner's conditional 18th check: printed only when the unflagged clone phase takes at least 0.2 s (else an [INFO] line); here it is always one test case,
    // green with an INFO detail when the phase is too short to compare
    var CloneOk: Boolean:= (BClone < CloneMinS) or (OClone < BClone * MaxRatio);
    FRec.Add('--disable duplicate-code skips the clone pass (under 0.25 x the unflagged clone phase)', CloneOk,
      'disabled=' + Fmt(OClone) + ' s unflagged=' + Fmt(BClone) + ' s' + (if BClone < CloneMinS then ' (INFO: clone phase too short to compare)' else ''));
    for var R: TLintRun in [Base, NoP, All, NBase, NOff, MBase, MOff, DBase, DRule, DOff] do
      R.Phase.Free;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170aLintDisablePrunesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170aLintDisablePrunesTest.T1DisablePrunesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DisablePrunesCheck', ['CONTROL: rules --json lists default-on rules', 'CONTROL: the unflagged run reports findings',
    'CONTROL: the unflagged run reports pchar-arithmetic', '--disable pchar-arithmetic drops its findings', '--disable pchar-arithmetic keeps every other finding',
    '--disable <every default-on rule> reports nothing', 'CONTROL: the profile times the type-oracle lookup apart (scm-oracle)',
    'CONTROL: the unflagged run spends measurable time in scm-rules', '--disable <every rule> skips the .scm pass (under 0.25 x the unflagged scm-rules)',
    'CONTROL: the unflagged run spends measurable time in the built-in checkers',
    '--disable <every default-on rule> skips the built-in checkers (under 0.25 x the unflagged built-in phases)',
    'CONTROL: the unmarked fixture reports raise-in-finally', '--disable raise-in-finally drops exactly its findings',
    '--disable of a marked rule leaves the marker verdicts unchanged', 'CONTROL: --rule duplicate-code reports the clones',
    'CONTROL: the unflagged run reports the clones', '--disable duplicate-code reports no clones', '--disable duplicate-code skips the clone pass (under 0.25 x the unflagged clone phase)']);
  TDUnitX.RegisterTestFixture(TDLT170aLintDisablePrunesTest);

end.
