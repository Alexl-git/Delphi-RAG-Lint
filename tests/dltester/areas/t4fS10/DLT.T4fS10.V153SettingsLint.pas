unit DLT.T4fS10.V153SettingsLint;

/// <summary>Twin of run_v153_SETTINGS_LINT.ps1: the 1.53 SETTINGS-CORE lint read side -- `lint.config`, `lint.profile` and `taint.envSource` from the project settings file (_D-RAG\drag-lint-project.json) reach `lint &lt;file&gt;` (criteria L1-L5).</summary>
/// <remarks>Twin of run_v153_SETTINGS_LINT.ps1, check for check (15 checks, loop-free). The fixture tests\autotest\fixtures\v153-SETTINGS\proj is copied to a scratch folder; the taint library types come from tests\lint-project\taint-lib\lib indexed into a scratch DB; the private engine is spawned. Never touches a real DB.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v153_SETTINGS_LINT.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10V153SettingsLintTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SettingsLintCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common;

type
  { One run context of the runner's Findings / Settings helpers. }
  TCtx = record
    Eng, Db, Lib, Dproj, Work, LastErr: string;
    { The runner's Findings: sorted "rule:start_line" of one unit's findings; stderr goes to LastErr. }
    function Findings(const pUnit: string; const pExtra: array of string): TArray<string>;
    { The runner's Settings: the settings verb on the project. }
    procedure Settings(const pArgs: array of string);
  end;

function Join(const pList: TArray<string>): string;
begin
  Result:= string.Join('|', pList);
end;

{ The runner's Has: any entry of the rule. }
function HasRule(const pList: TArray<string>; const pRule: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if S.StartsWith(pRule + ':') then Exit(True);
end;

function TCtx.Findings(const pUnit: string; const pExtra: array of string): TArray<string>;
begin
  var A: TArray<string>:= ['lint', pUnit, '--db', Db, '--library-db', Lib, '--json', '--quiet'];
  for var E: string in pExtra do A:= A + [E];
  var R: TDLProcResult:= TDLProcess.Run(Eng, A, Work);
  LastErr:= R.StdErr;
  Result:= nil;
  var B: Integer:= R.StdOut.IndexOf('[');
  if B < 0 then Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Substring(B));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        if V is TJSONObject then
          Result:= Result + [TJSONObject(V).GetValue('rule').Value + ':' + TJSONObject(V).GetValue('start_line').Value];
  finally
    J.Free;
  end;
  TArray.Sort<string>(Result);
end;

procedure TCtx.Settings(const pArgs: array of string);
begin
  var A: TArray<string>:= ['settings'];
  for var E: string in pArgs do A:= A + [E];
  A:= A + ['--project', Dproj];
  TDLProcess.Run(Eng, A, Work);
end;

procedure TDLT4fS10V153SettingsLintTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fS10-setlint');
  try
    var C: TCtx;
    C.Eng:= TT3.Exe;
    C.Work:= Fx.Work;
    Fx.CopyFixture('tests\autotest\fixtures\v153-SETTINGS\proj', 'proj');
    var Proj: string:= Fx.P('proj');
    TDirectory.CreateDirectory(TPath.Combine(Proj, '_D-RAG'));
    C.Dproj:= TPath.Combine(Proj, 'App.dproj');
    C.Db:= TT4fDb.Guard(TPath.Combine(TPath.Combine(Proj, '_D-RAG'), 'fx.sqlite'));
    C.Lib:= TT4fDb.Guard(Fx.P('lib.sqlite'));
    var ProjFile: string:= TPath.Combine(TPath.Combine(Proj, '_D-RAG'), 'drag-lint-project.json');
    var UMagic: string:= TPath.Combine(Proj, 'uMagic.pas');
    var UEnv: string:= TPath.Combine(Proj, 'uEnv.pas');
    var None: TArray<string>:= nil;

    TDLProcess.Run(C.Eng, ['index', Proj, '--db', C.Db, '--quiet'], Fx.Work);
    TDLProcess.Run(C.Eng, ['index', TDLPaths.Repo('tests\lint-project\taint-lib\lib'), '--db', C.Lib, '--quiet'], Fx.Work);

    // baseline, taken before any settings file exists (L4 reference + positive controls)
    var BaseMagic: TArray<string>:= C.Findings(UMagic, None);
    var BaseEnv: TArray<string>:= C.Findings(UEnv, None);
    FRec.Add('baseline POSITIVE CONTROL: magic-literal fires in uMagic (drag-lint-lint.json beside the .dproj)', HasRule(BaseMagic, 'magic-literal'), Join(BaseMagic));
    FRec.Add('baseline POSITIVE CONTROL: taint-path-traversal fires in uEnv', HasRule(BaseEnv, 'taint-path-traversal'), Join(BaseEnv));
    FRec.Add('baseline POSITIVE CONTROL: taint-command-injection fires in uEnv', HasRule(BaseEnv, 'taint-command-injection'), Join(BaseEnv));

    // L1 lint.config beats the discovered config; --config beats lint.config
    C.Settings(['set', 'lint.config', 'alt-lint.json']);
    var F: TArray<string>:= C.Findings(UMagic, None);
    FRec.Add('L1 lint.config alt-lint.json: no magic-literal despite drag-lint-lint.json beside the .dproj', not HasRule(F, 'magic-literal'), Join(F));
    F:= C.Findings(UMagic, ['--config', TPath.Combine(Proj, 'drag-lint-lint.json')]);
    FRec.Add('L1 POSITIVE CONTROL: --config wins over lint.config (magic-literal fires)', HasRule(F, 'magic-literal'), Join(F));

    // L2 lint.profile; --profile wins
    C.Settings(['set', 'lint.config', 'prof-lint.json']);
    F:= C.Findings(UMagic, None);
    FRec.Add('L2 prof-lint.json without a profile: magic-literal fires', HasRule(F, 'magic-literal'), Join(F));
    C.Settings(['set', 'lint.profile', 'quiet']);
    F:= C.Findings(UMagic, None);
    FRec.Add('L2 lint.profile quiet: no magic-literal', not HasRule(F, 'magic-literal'), Join(F));
    F:= C.Findings(UMagic, ['--profile', 'loud']);
    FRec.Add('L2 POSITIVE CONTROL: --profile loud wins over lint.profile', HasRule(F, 'magic-literal'), Join(F));
    DeleteFile(ProjFile);  // dl:ok ignored-must-use-result@2775 -- REVIEWED 2026-12-09 DTEST4F: DeleteFile on a path that may not exist: absent is the expected state (the runner guards with Test-Path and ignores the outcome)

    // L3 taint.envSource
    C.Settings(['set', 'taint.envSource', 'false']);
    F:= C.Findings(UEnv, None);
    FRec.Add('L3 taint.envSource false: the GetEnvironmentVariable finding is gone', not HasRule(F, 'taint-path-traversal'), Join(F));
    FRec.Add('L3 ParamStr -> CreateProcess still fires', HasRule(F, 'taint-command-injection'), Join(F));
    C.Settings(['unset', 'taint.envSource']);
    F:= C.Findings(UEnv, None);
    FRec.Add('L3 POSITIVE CONTROL: unset -> the finding is back', HasRule(F, 'taint-path-traversal'), Join(F));
    DeleteFile(ProjFile);  // dl:ok ignored-must-use-result@2775 -- REVIEWED 2026-12-09 DTEST4F: DeleteFile on a path that may not exist: absent is the expected state (the runner guards with Test-Path and ignores the outcome)

    // L4 no settings files: identical to the baseline
    var M: TArray<string>:= C.Findings(UMagic, None);
    var E: TArray<string>:= C.Findings(UEnv, None);
    FRec.Add('L4 no settings file: uMagic findings equal the baseline', Join(M) = Join(BaseMagic));
    FRec.Add('L4 no settings file: uEnv findings equal the baseline', Join(E) = Join(BaseEnv));

    // L5 malformed settings file: one warning line naming it, findings as L4
    TFile.WriteAllText(ProjFile, '{'#13#10, TEncoding.ASCII);
    M:= C.Findings(UMagic, None);
    var Warn: Integer:= 0;
    for var Ln: string in C.LastErr.Replace(#13#10, #10).Split([#10]) do
      if TRegEx.IsMatch(Ln, 'drag-lint-project\.json') then Inc(Warn);
    FRec.Add('L5 malformed file: exactly one stderr line names it', Warn = 1, 'lines=' + IntToStr(Warn) + ' err=[' + C.LastErr + ']');
    FRec.Add('L5 malformed file: findings equal the baseline', Join(M) = Join(BaseMagic), Join(M));
    DeleteFile(ProjFile);  // dl:ok ignored-must-use-result@2775 -- REVIEWED 2026-12-09 DTEST4F: DeleteFile on a path that may not exist: absent is the expected state (the runner guards with Test-Path and ignores the outcome)
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fS10V153SettingsLintTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10V153SettingsLintTest.T1SettingsLintCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SettingsLintCheck', ['baseline POSITIVE CONTROL: magic-literal fires in uMagic (drag-lint-lint.json beside the .dproj)',
    'baseline POSITIVE CONTROL: taint-path-traversal fires in uEnv', 'baseline POSITIVE CONTROL: taint-command-injection fires in uEnv',
    'L1 lint.config alt-lint.json: no magic-literal despite drag-lint-lint.json beside the .dproj', 'L1 POSITIVE CONTROL: --config wins over lint.config (magic-literal fires)',
    'L2 prof-lint.json without a profile: magic-literal fires', 'L2 lint.profile quiet: no magic-literal', 'L2 POSITIVE CONTROL: --profile loud wins over lint.profile',
    'L3 taint.envSource false: the GetEnvironmentVariable finding is gone', 'L3 ParamStr -> CreateProcess still fires', 'L3 POSITIVE CONTROL: unset -> the finding is back',
    'L4 no settings file: uMagic findings equal the baseline', 'L4 no settings file: uEnv findings equal the baseline',
    'L5 malformed file: exactly one stderr line names it', 'L5 malformed file: findings equal the baseline']);
  TDUnitX.RegisterTestFixture(TDLT4fS10V153SettingsLintTest);

end.
