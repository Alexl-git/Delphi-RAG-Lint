unit DLT.T4fs9.V152BkTooling2b;

/// <summary>Twin of run_v152_BK-TOOLING2B.ps1 (lane BK-TOOLING2B, 1.52): M the manifest writer round-trip (settings.ignoreLocalConfig survives register-project --apply, manifest migrate --apply and migrate-dbs --apply; each path is checked for the KEY in the written text and for its EFFECT, with M0 as the positive control that an engine without the key DOES load the CWD defaults), P no ADVANCED runner under tests\autotest has a param() default derived from $PSScriptRoot / $MyInvocation / $PSCommandPath (with a positive-control fixture and a behavioural control under Windows PowerShell 5 -File), X run_exception_unit_writer.ps1 is green on this engine.</summary>
/// <remarks>Twin of run_v152_BK-TOOLING2B.ps1. 15 checks, 1:1 with the runner (M0-M8, the P1 control and the two P1 checks, the P2 control and P2, X1). The runner's PowerShell AST scan (Parser.ParseFile + ParamBlock) is ported natively: the script's own param block is found after comments, using lines and attribute lists, its parameters are split at top-level commas, a script is ADVANCED with a CmdletBinding attribute or a [Parameter] attribute on any parameter, and a default is flagged when its text names PSScriptRoot, MyInvocation or PSCommandPath. The P2 control and P2 spawn powershell.exe -File on the two fixture scripts and X1 spawns pwsh on run_exception_unit_writer.ps1 against the private engine, as the runner does. The engine copies (exe, dll, castlib, rules) live in the scratch folder; APPDATA, LOCALAPPDATA, DRAGLINT_LAYOUT and DRAGLINT_MANIFEST are set for the whole fixture and restored at its end. No real database. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-TOOLING2B.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9V152BkTooling2bTest = class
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
    procedure T1V152BkTooling2bFullCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

const
  SpawnMs = 300000;
  ExcWriterMs = 900000;
  SavedVars: array[0..3] of string = ('APPDATA', 'LOCALAPPDATA', 'DRAGLINT_LAYOUT', 'DRAGLINT_MANIFEST');

type
  /// <summary>One engine call of the runner's Invoke-Engine.</summary>
  TEngRun = record
    Rc: Integer;
    Out: string;
  end;

  /// <summary>The runner's script variables and its M / P / X parts.</summary>
  TToolingScript = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FExe: string;
    FSrcDir: string;
    FRoam: string;
    FLocal: string;
    FCwd: string;
    FLastOut: string;
    function NewEngine(const pName, pManifestJson: string): string;
    function Invoke(const pCopy: string; const pArgs: array of string; const pVarName: string = ''; const pVarValue: string = ''): TEngRun;
    function NoDefaults(const pCopy: string; const pVarName: string = ''; const pVarValue: string = ''): Boolean;
    procedure PartM;
    procedure PartMigrateDbs;
    procedure PartP;
    procedure PartX;
  public
    /// <summary>Makes the script over the recorder and the scratch folder.</summary>
    /// <param name="pRec">The recorder the checks are added to.</param>
    /// <param name="pFx">The scratch folder.</param>
    constructor Create(pRec: TC4Rec; pFx: TC4Fx);
    /// <summary>Runs the whole script.</summary>
    procedure Execute;
  end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

// ---- the runner's Get-PathDefaultsInParam, ported (Parser.ParseFile + ParamBlock) ----

/// <summary>Skips whitespace, # comments and &lt;# #&gt; comment blocks.</summary>
procedure SkipTrivia(const pText: string; var pI: Integer);
begin
  while pI <= Length(pText) do
    if CharInSet(pText[pI], [' ', #9, #10, #13]) then
      Inc(pI)
    else if pText[pI] = '#' then
    begin
      while (pI <= Length(pText)) and (pText[pI] <> #10) do
        Inc(pI);
    end
    else if (pText[pI] = '<') and (pI < Length(pText)) and (pText[pI + 1] = '#') then
    begin
      var E: Integer:= pText.IndexOf('#>', pI + 1);
      pI:= (if E < 0 then Length(pText) + 1 else E + 3);  // dl:ok magic-literal@7059 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    end
    else
      Exit;
end;

/// <summary>The index of the last character of the string literal or comment that starts at pK (pK itself when none starts there).</summary>
function SkipToken(const pText: string; pK: Integer): Integer;
begin
  Result:= pK;
  var C: Char:= pText[pK];
  if C = '''' then
  begin
    Inc(Result);
    while (Result <= Length(pText)) and not ((pText[Result] = '''') and ((Result = Length(pText)) or (pText[Result + 1] <> ''''))) do
      Inc(Result, (if pText[Result] = '''' then 2 else 1));
  end
  else if C = '"' then
  begin
    Inc(Result);
    while (Result <= Length(pText)) and (pText[Result] <> '"') do
      Inc(Result, (if pText[Result] = '`' then 2 else 1));
  end
  else if (C = '#') and ((pK = 1) or CharInSet(pText[pK - 1], [' ', #9, #10, #13])) then
  begin
    while (Result < Length(pText)) and (pText[Result + 1] <> #10) do
      Inc(Result);
  end
  else if (C = '<') and (pK < Length(pText)) and (pText[pK + 1] = '#') then
  begin
    var E: Integer:= pText.IndexOf('#>', pK + 1);
    Result:= (if E < 0 then Length(pText) else E + 2);
  end;
end;

/// <summary>The index of the closing bracket matching the opener at pI (string and comment aware); 0 when none.</summary>
function MatchClose(const pText: string; pI: Integer): Integer;
begin
  Result:= 0;
  var Depth: Integer:= 0;
  var K: Integer:= pI;
  while K <= Length(pText) do
  begin
    var Skip: Integer:= SkipToken(pText, K);
    if Skip > K then
      K:= Skip
    else if CharInSet(pText[K], ['(', '[', '{']) then
      Inc(Depth)
    else if CharInSet(pText[K], [')', ']', '}']) then
    begin
      Dec(Depth);
      if Depth = 0 then
        Exit(K);
    end;
    Inc(K);
  end;
end;

/// <summary>Finds the script's own param block: the attribute text before it and the text between its parentheses.</summary>
function ScriptParamBlock(const pText: string; out pAttrs, pBody: string): Boolean;
begin
  Result:= False;
  pAttrs:= '';
  pBody:= '';
  var I: Integer:= 1;
  SkipTrivia(pText, I);
  while (I <= Length(pText)) and SameText(Copy(pText, I, 5), 'using') do  // dl:ok magic-literal@02a8 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
  begin
    while (I <= Length(pText)) and (pText[I] <> #10) do
      Inc(I);
    SkipTrivia(pText, I);
  end;
  while (I <= Length(pText)) and (pText[I] = '[') do
  begin
    var E: Integer:= MatchClose(pText, I);
    if E = 0 then
      Exit;
    pAttrs:= pAttrs + Copy(pText, I, E - I + 1);  // dl:ok concat-in-loop@3484 -- REVIEWED 2026-12-09 DTEST4F: a handful of iterations over a short list
    I:= E + 1;
    SkipTrivia(pText, I);
  end;
  if not (SameText(Copy(pText, I, 5), 'param') and ((I + 5 > Length(pText)) or not CharInSet(pText[I + 5], ['A'..'Z', 'a'..'z', '0'..'9', '_', '-']))) then  // dl:ok magic-literal@90da -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    Exit;
  Inc(I, 5);  // dl:ok magic-literal@47f0 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
  SkipTrivia(pText, I);
  if (I > Length(pText)) or (pText[I] <> '(') then
    Exit;
  var E: Integer:= MatchClose(pText, I);
  if E = 0 then
    Exit;
  pBody:= Copy(pText, I + 1, E - I - 1);
  Result:= True;
end;

/// <summary>Splits a param list at top-level commas (quote and bracket aware).</summary>
function SplitParams(const pBody: string): TArray<string>;
begin
  Result:= nil;
  var Start: Integer:= 1;
  var K: Integer:= 1;
  var Depth: Integer:= 0;
  while K <= Length(pBody) do
  begin
    var Skip: Integer:= SkipToken(pBody, K);
    if Skip > K then
      K:= Skip
    else if CharInSet(pBody[K], ['(', '[', '{']) then
      Inc(Depth)
    else if CharInSet(pBody[K], [')', ']', '}']) then
      Dec(Depth)
    else if (pBody[K] = ',') and (Depth = 0) then
    begin
      Result:= Result + [Copy(pBody, Start, K - Start)];
      Start:= K + 1;
    end;
    Inc(K);
  end;
  Result:= Result + [Copy(pBody, Start, Length(pBody) - Start + 1)];
end;

/// <summary>One parameter piece: its name, whether it carries a [Parameter] attribute, and its default text ('' when none).</summary>
procedure ParamPiece(const pPiece: string; out pName: string; out pParameterAttr: Boolean; out pDefault: string);
begin
  pName:= '';
  pDefault:= '';
  pParameterAttr:= False;
  var Dollar: Integer:= 0;
  var Depth: Integer:= 0;
  for var K: Integer:= 1 to Length(pPiece) do
  begin
    if CharInSet(pPiece[K], ['(', '[', '{']) then
      Inc(Depth)
    else if CharInSet(pPiece[K], [')', ']', '}']) then
      Dec(Depth)
    else if (pPiece[K] = '$') and (Depth = 0) then
    begin
      Dollar:= K;
      Break;
    end;
  end;
  if Dollar = 0 then
    Exit;
  pParameterAttr:= TRegEx.IsMatch(Copy(pPiece, 1, Dollar - 1), '\[\s*Parameter\s*[(\]]', [roIgnoreCase]);
  var E: Integer:= Dollar + 1;
  while (E <= Length(pPiece)) and CharInSet(pPiece[E], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
    Inc(E);
  pName:= Copy(pPiece, Dollar + 1, E - Dollar - 1);
  var Eq: Integer:= pPiece.IndexOf('=', E - 1);
  if Eq >= 0 then
    pDefault:= Trim(Copy(pPiece, Eq + 2, MaxInt));
end;

/// <summary>The runner's Get-PathDefaultsInParam: "file -param" of every default, in an ADVANCED script's own param block, derived from the script path.</summary>
function PathDefaultsInParam(const pFiles: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var F: string in pFiles do
  begin
    var Attrs, Body: string;
    if not ScriptParamBlock(TFile.ReadAllText(F), Attrs, Body) then
      Continue;
    var Adv: Boolean:= TRegEx.IsMatch(Attrs, 'CmdletBinding', [roIgnoreCase]);
    var Found: TArray<string>:= nil;
    for var Piece: string in SplitParams(Body) do
    begin
      var Name, Def: string;
      var ParAttr: Boolean;
      ParamPiece(Piece, Name, ParAttr, Def);
      Adv:= Adv or ParAttr;
      if (Name <> '') and (Def <> '') and TRegEx.IsMatch(Def, 'PSScriptRoot|MyInvocation|PSCommandPath', [roIgnoreCase]) then
        Found:= Found + [ExtractFileName(F) + ' -' + Name];
    end;
    if Adv then
      Result:= Result + Found;
  end;
end;

// ---- the script ----

constructor TToolingScript.Create(pRec: TC4Rec; pFx: TC4Fx);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= pFx;
end;

function TToolingScript.NewEngine(const pName, pManifestJson: string): string;
begin
  var D: string:= FFx.P(pName);
  TDirectory.CreateDirectory(D);
  for var F: string in TDirectory.GetFiles(FSrcDir) do
    if TRegEx.IsMatch(ExtractFileName(F), '\.(exe|dll|castlib)$', [roIgnoreCase]) and not TRegEx.IsMatch(ExtractFileName(F), '\.bak', [roIgnoreCase]) then
      TFile.Copy(F, TPath.Combine(D, ExtractFileName(F)), True);
  var RulesSrc: string:= TPath.Combine(FSrcDir, 'rules');
  if TDirectory.Exists(RulesSrc) then
    for var F: string in TDirectory.GetFiles(RulesSrc, '*', TSearchOption.soAllDirectories) do
    begin
      var Dst: string:= TPath.Combine(TPath.Combine(D, 'rules'), F.Substring(RulesSrc.Length + 1));
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
  if pManifestJson <> '' then
    TFile.WriteAllText(TPath.Combine(D, 'drag-lint.json'), pManifestJson, TEncoding.ASCII);
  Result:= TPath.Combine(D, 'drag-lint.exe');
end;

function TToolingScript.Invoke(const pCopy: string; const pArgs: array of string; const pVarName, pVarValue: string): TEngRun;
begin
  SetEnvironmentVariable('APPDATA', PChar(FRoam));
  SetEnvironmentVariable('LOCALAPPDATA', PChar(FLocal));
  SetEnvironmentVariable('DRAGLINT_LAYOUT', nil);
  SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
  if pVarName <> '' then
    SetEnvironmentVariable(PChar(pVarName), PChar(pVarValue));
  try
    var R: TDLProcResult:= TDLProcess.Run(pCopy, pArgs, FCwd, SpawnMs);
    Result.Rc:= R.ExitCode;
    Result.Out:= (R.StdOut.Replace(#13#10, #10) + (if (R.StdOut <> '') and (R.StdErr <> '') then #10 else '') + R.StdErr.Replace(#13#10, #10)).TrimRight([#10]);
  finally
    if pVarName <> '' then
      SetEnvironmentVariable(PChar(pVarName), nil);
  end;
end;

function TToolingScript.NoDefaults(const pCopy, pVarName, pVarValue: string): Boolean;
begin
  FLastOut:= Invoke(pCopy, ['--version'], pVarName, pVarValue).Out;
  Result:= not Rx(FLastOut, 'loaded defaults from');
end;

/// <summary>The runner's Get-Ignore: settings.ignoreLocalConfig of a manifest file as text ('True', 'False', '' when absent, 'unparsable').</summary>
function Ignore(const pPath: string): string;
begin
  var J: TJSONValue:= nil;
  try
    J:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pPath));
    Result:= 'unparsable';
    if J <> nil then
    begin
      Result:= '';
      var V: TJSONValue:= J.FindValue('settings.ignoreLocalConfig');
      if V is TJSONBool then
        Result:= (if TJSONBool(V).AsBoolean then 'True' else 'False')
      else if V <> nil then
        Result:= V.Value;
    end;
  finally
    J.Free;
  end;
end;

procedure TToolingScript.PartM;
begin
  // ---- M: manifest writers
  var Ctl: string:= NewEngine('eng-ctl', '{"settings":{},"indexes":{"sections":[]}}');
  var Ctl0: Boolean:= NoDefaults(Ctl);
  FRec.Add('M0 CONTROL an engine WITHOUT the key loads the CWD .drag-lint.json', not Ctl0, FLastOut);

  // register-project --apply -> AppendSectionToText
  var RegManifest: string:= '{"settings":{"ignoreLocalConfig":true,"defaultPlatform":"Win32"},"indexes":{"sections":[{"name":"Other","include":["C:\\nowhere\\Other.dproj"]}]}}';
  var Reg: string:= NewEngine('eng-reg', RegManifest);
  var ProjDir: string:= FFx.P('proj');
  TDirectory.CreateDirectory(ProjDir);
  var Proj: string:= TPath.Combine(ProjDir, 'RegP.dproj');
  TFile.WriteAllText(Proj, '<Project/>', TEncoding.ASCII);
  FRec.Add('M1 register-project engine honours the key before the write', NoDefaults(Reg), '');
  var R: TEngRun:= Invoke(Reg, ['register-project', Proj, '--apply']);
  var RegFile: string:= TPath.Combine(ExtractFileDir(Reg), 'drag-lint.json');
  var RegText: string:= TFile.ReadAllText(RegFile);
  FRec.Add('M2 register-project --apply wrote the new section', (R.Rc = 0) and Rx(RegText, '"RegP"'), 'rc=' + IntToStr(R.Rc) + ' ' + R.Out);
  FRec.Add('M3 register-project --apply kept settings.ignoreLocalConfig=true in the text', Ignore(RegFile) = 'True', RegText);
  FRec.Add('M4 register-project: the key still takes EFFECT after the write', NoDefaults(Reg), '');

  // manifest migrate --apply -> RebasedManifestText
  var Mig: string:= NewEngine('eng-mig', '{"settings":{"ignoreLocalConfig":true},"indexes":{"sections":[{"name":"SecM","include":["src"]}]}}');
  TDirectory.CreateDirectory(TPath.Combine(ExtractFileDir(Mig), 'src'));
  R:= Invoke(Mig, ['manifest', 'migrate', '--apply', '--json'], 'DRAGLINT_LAYOUT', 'v2');
  var RoamFile: string:= TPath.Combine(FRoam, 'drag-lint\drag-lint.json');
  FRec.Add('M5 manifest migrate --apply wrote the roaming file and kept settings.ignoreLocalConfig=true', (R.Rc = 0) and TFile.Exists(RoamFile) and (Ignore(RoamFile) = 'True'),
    'rc=' + IntToStr(R.Rc) + ' ' + R.Out);
  FRec.Add('M6 manifest migrate: the key still takes EFFECT from the roaming file (exe-side file renamed away)', not TFile.Exists(TPath.Combine(ExtractFileDir(Mig), 'drag-lint.json')) and
    NoDefaults(Mig, 'DRAGLINT_LAYOUT', 'v2'), '');
end;

procedure TToolingScript.PartMigrateDbs;
begin
  // migrate-dbs --apply -> TManifestIO.SaveEdits (the Config / migrate-dbs save path)
  var MdDir: string:= FFx.P('mdb');
  TDirectory.CreateDirectory(TPath.Combine(MdDir, 'proj'));
  TDirectory.CreateDirectory(TPath.Combine(MdDir, 'elsewhere'));
  TFile.WriteAllText(TPath.Combine(MdDir, 'proj\App.dpr'), 'program App;'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  var OldDb: string:= TPath.Combine(MdDir, 'elsewhere\App.sqlite');
  var NewDb: string:= TPath.Combine(MdDir, 'proj\_D-RAG\App.sqlite');
  Invoke(FExe, ['index', '--project', TPath.Combine(MdDir, 'proj\App.dpr'), '--db', OldDb]);
  var Esc: string:= MdDir.Replace('\', '\\');
  var MdCfg: string:= TPath.Combine(MdDir, 'm.json');
  TFile.WriteAllText(MdCfg, '{"settings":{"ignoreLocalConfig":true},"indexes":{"sections":[{"name":"App","include":["' + Esc + '\\proj\\App.dpr"],"db":"' + Esc + '\\elsewhere\\App.sqlite"}]}}', TEncoding.ASCII);  // dl:ok hardcoded-absolute-path@dda9 -- REVIEWED 2026-12-09 DTEST4F: fixture text or an installed Firebird 4 the runner copies files FROM (read only), no filesystem operation on it
  var R: TEngRun:= Invoke(FExe, ['migrate-dbs', '--config', MdCfg, '--apply']);
  var MdText: string:= TFile.ReadAllText(MdCfg);
  FRec.Add('M7 migrate-dbs --apply took the SaveEdits path (DB moved, section "db" key gone)', (R.Rc = 0) and TFile.Exists(NewDb) and not Rx(MdText, '"db"'), 'rc=' + IntToStr(R.Rc) + ' ' + R.Out + ' ' + MdText);
  FRec.Add('M8 migrate-dbs --apply (SaveEdits) kept settings.ignoreLocalConfig=true in the text', Ignore(MdCfg) = 'True', MdText);
end;

procedure TToolingScript.PartP;
begin
  // ---- P: runner param defaults. Any param() default derived from the script path (-Exe, -RulesDir, -Repo, ...) is the bug, whatever its name.
  var Bad: TArray<string>:= PathDefaultsInParam(TDirectory.GetFiles(TDLPaths.Repo('tests\autotest'), '*.ps1', TSearchOption.soAllDirectories));
  var PcDir: string:= FFx.P('p1ctl');
  TDirectory.CreateDirectory(PcDir);
  TFile.WriteAllText(TPath.Combine(PcDir, 'ctl.ps1'), '[CmdletBinding()]'#13#10'param([string]$Exe = "$PSScriptRoot\..\x.exe", [string]$RulesDir = (Join-Path $PSScriptRoot ''r''))'#13#10, TEncoding.ASCII);
  var CtlBad: TArray<string>:= PathDefaultsInParam(TDirectory.GetFiles(PcDir, '*.ps1'));
  FRec.Add('P1 CONTROL a fixture with $PSScriptRoot-derived -Exe and -RulesDir defaults inside param() is flagged', Length(CtlBad) = 2, string.Join('; ', CtlBad));
  var Shown: string:= IntToStr(Length(Bad)) + ': ' + string.Join('; ', Copy(Bad, 0, 8));  // dl:ok magic-literal@9ed5 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
  FRec.Add('P1 no advanced runner has ANY default (-Exe, -RulesDir, -Repo, ...) derived from the script path inside param()', Length(Bad) = 0, Shown);
  FRec.Add('P1 no advanced runner has a param() default derived from $PSScriptRoot / $MyInvocation / $PSCommandPath (-Exe, -RulesDir, -Repo, ...)', Length(Bad) = 0, Shown);
  var PDir: string:= FFx.P('p\a\b');
  TDirectory.CreateDirectory(PDir);
  TFile.WriteAllText(TPath.Combine(PDir, 'old.ps1'), '[CmdletBinding()]'#13#10'param([string]$Repo = (Resolve-Path "$PSScriptRoot\..\.." -ErrorAction SilentlyContinue).Path)'#13#10'"REPO=[$Repo]"'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(PDir, 'new.ps1'), '[CmdletBinding()]'#13#10'param([string]$Repo = '''')'#13#10'if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }'#13#10'"REPO=[$Repo]"'#13#10, TEncoding.ASCII);
  var Want: string:= TPath.GetFullPath(TPath.Combine(PDir, '..\..')).TrimRight(['\']);
  var OldRun: TDLProcResult:= TDLProcess.Run('powershell.exe', ['-NoProfile', '-File', TPath.Combine(PDir, 'old.ps1')], FCwd, SpawnMs);
  var NewRun: TDLProcResult:= TDLProcess.Run('powershell.exe', ['-NoProfile', '-File', TPath.Combine(PDir, 'new.ps1')], FCwd, SpawnMs);
  FRec.Add('P2 CONTROL the old shape under powershell -File does NOT get the repo (the bug is real here)', not Rx(OldRun.Both, TRegEx.Escape('REPO=[' + Want + ']')), OldRun.Both.Trim);
  FRec.Add('P2 the new shape under powershell -File gets the repo', Rx(NewRun.Both, TRegEx.Escape('REPO=[' + Want + ']')), NewRun.Both.Trim);
end;

procedure TToolingScript.PartX;
begin
  // ---- X: exception unit writer
  var Xo: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tests\autotest\run_exception_unit_writer.ps1'), '-Exe', FExe, '-WorkDir', FFx.P('excw')], FCwd, ExcWriterMs);
  var Xf: string:= '';
  for var L: string in Xo.Both.Replace(#13#10, #10).Split([#10]) do
    if Rx(L, '\[FAIL\]') then
      Xf:= Xf + (if Xf = '' then '' else ' | ') + L;
  FRec.Add('X1 run_exception_unit_writer.ps1 passes on this engine', Xo.ExitCode = 0, 'exit=' + IntToStr(Xo.ExitCode) + ' ' + Xf);
end;

procedure TToolingScript.Execute;
begin
  FExe:= TT3.Exe;
  FSrcDir:= ExtractFileDir(FExe);
  FRoam:= FFx.P('roam');
  FLocal:= FFx.P('local');
  FCwd:= FFx.P('cwd');
  TDirectory.CreateDirectory(FRoam);
  TDirectory.CreateDirectory(FLocal);
  TDirectory.CreateDirectory(FCwd);
  TFile.WriteAllText(TPath.Combine(FCwd, '.drag-lint.json'), '{"rule":"magic-literal"}', TEncoding.ASCII);
  PartM;
  PartMigrateDbs;
  PartP;
  PartX;
end;

procedure TDLT4fs9V152BkTooling2bTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: TArray<string>:= nil;
  for var N: string in SavedVars do
    Saved:= Saved + [GetEnvironmentVariable(N)];
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-t2b');
  try
    var Script: TToolingScript:= TToolingScript.Create(FRec, Fx);
    try
      Script.Execute;
    finally
      Script.Free;
    end;
  finally
    for var I: Integer:= 0 to High(SavedVars) do
      SetEnvironmentVariable(PChar(SavedVars[I]), (if Saved[I] = '' then nil else PChar(Saved[I])));
    Fx.Free;
  end;
end;

procedure TDLT4fs9V152BkTooling2bTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9V152BkTooling2bTest.T1V152BkTooling2bFullCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152BkTooling2bFullCheck', ['M0 CONTROL an engine WITHOUT the key loads the CWD .drag-lint.json', 'M1 register-project engine honours the key before the write',
    'M2 register-project --apply wrote the new section', 'M3 register-project --apply kept settings.ignoreLocalConfig=true in the text', 'M4 register-project: the key still takes EFFECT after the write',
    'M5 manifest migrate --apply wrote the roaming file and kept settings.ignoreLocalConfig=true', 'M6 manifest migrate: the key still takes EFFECT from the roaming file (exe-side file renamed away)',
    'M7 migrate-dbs --apply took the SaveEdits path (DB moved, section "db" key gone)', 'M8 migrate-dbs --apply (SaveEdits) kept settings.ignoreLocalConfig=true in the text',
    'P1 CONTROL a fixture with $PSScriptRoot-derived -Exe and -RulesDir defaults inside param() is flagged',
    'P1 no advanced runner has ANY default (-Exe, -RulesDir, -Repo, ...) derived from the script path inside param()',
    'P1 no advanced runner has a param() default derived from $PSScriptRoot / $MyInvocation / $PSCommandPath (-Exe, -RulesDir, -Repo, ...)',
    'P2 CONTROL the old shape under powershell -File does NOT get the repo (the bug is real here)', 'P2 the new shape under powershell -File gets the repo',
    'X1 run_exception_unit_writer.ps1 passes on this engine']);
  TDUnitX.RegisterTestFixture(TDLT4fs9V152BkTooling2bTest);

end.
