unit DLT.T3s5b.CyclefixShadow;

/// <summary>Twin of run_cyclefix_shadow.ps1 (E18 Task 9): `cycles --fix` stages a SHADOW TREE. For the demo's three kinds of group (Part A, R2 --unit demogageport, R1 --unit demoblueprint) the dry run leaves the project byte-identical and its --shadow-out tree equals, file by file, what tools\follow-cycle-plan.ps1 produces from `cycles --plan` on another copy; controls c1 / c2, the explicit --shadow-out positive control (c4) and the fix-round cases e1 (non-ASCII copied into a new unit), e1b (cp1252 in a replaced line), e2 (a UTF-8 BOM file), e3 (the anchor-mismatch seam) and e4 (a non-empty --shadow-out).</summary>
/// <remarks>PARTIAL: 40 of the runner's 56 checks, one test per Check line. NOT twinned (owner ruling 2026-12-05): c3 x2, c4 "default dir gone", c4 "Shadow line", c5 x3, c6 (they use the product's fixed default root C:\TEMP\draglint_cyclefix_&lt;pid&gt; or plant dirs there), c7 x3, c7b x2, c8 x2 (they need RAD Studio: a real build) and z1 (it stamps the REAL library DBs). The R2 case reads class ancestry from the ONE scratch copy of the platform library DB (DLT.T3s5b.Common TT3s5bLib); without the library DB its 7 tests pass as SKIP, as the runner skips it. Every engine call is a spawned hermetic engine with --shadow-out inside a TC4Fx scratch folder; the oracle follower runs in a pwsh child. Category t3s5b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_shadow.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s5b')]
  TDLT3s5bCyclefixShadowTest = class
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
    procedure T1CyclefixShadowCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s5.Common,
  DLT.T3s5b.Common;

const
  /// <summary>The runner's --build-timeout of every --fix run (seconds).</summary>
  BuildTimeout = '1800';
  /// <summary>The tamper seam of e3 (DemoLogger.pas, llError renamed in the staged text).</summary>
  Tamper = 'DemoLogger.pas|llWarn, llError|llWarn, llXError';
  TamperVar = 'DRAGLINT_CYCLEFIX_TEST_TAMPER';
  Mechanical = 'mechanical';
  Utf8Bom0 = $EF;
  Utf8Bom1 = $BB;
  Utf8Bom2 = $BF;
  /// <summary>The uses entry of DemoConfig.pas Part A rewrites (e1b).</summary>
  UsesEntry = 'DemoLogger;';
  /// <summary>The trailing comment e1b gives that entry (its last char, e-acute, is appended as a byte).</summary>
  CafeComment = ' // caf';
  /// <summary>Length of the UTF-8 BOM; the runner's checks want MORE bytes than that.</summary>
  BomLen = 3;
  /// <summary>The new leaf units Part A stages (c2).</summary>
  PartALeaves = 3;
  /// <summary>The prefix of the R2 case's check ids (they pass as SKIP without the library DB).</summary>
  R2Prefix = 'r2: ';

type
  /// <summary>Relative path (lower case) and SHA-256 of one file (the runner's Get-Map entry).</summary>
  TMapEntry = TPair<string, string>;
  /// <summary>The runner's Get-Map hashtable.</summary>
  TMap = TArray<TMapEntry>;

  /// <summary>One `cycles --fix --format json` run.</summary>
  TFixRes = record
    Code: Integer;
    HasJson: Boolean;
    HasCycles: Boolean;
    Verdict: string;
    N: Integer;
    Kinds: TArray<string>;
    Out: string;
    Err: string;
    Shadow: string;
    ShadowFiles: Integer;
    function HasKind(const pKind: string): Boolean;
  end;

  /// <summary>What Run-Case returns: the shadow dir, the oracle's delta and the shadow map.</summary>
  TCaseRes = record
    Done: Boolean;
    Shadow: string;
    Want: TMap;
    Got: TMap;
  end;

  /// <summary>The run state of one script run.</summary>
  TShadow = class  // dl:ok high-response@070a -- REVIEWED 2026-12-06 DTEST3: one runner script transcribed check for check; its run state class calls every fixture helper the runner calls
  strict private
    FFx: TC4Fx;
    FRec: TC4Rec;
    FPristine: TMap;
    FDflt: string;
    FDdb: string;
    function Fix(const pArgs: array of string; const pShadow: string): TFixRes;
    function RunCase(const pTag: string; const pSelect: array of string; const pLib: string): TCaseRes;
    function RunPatched(const pTag: string; const pPatch: TProc<string>; const pTamper: Boolean; const pExtra: array of string): TFixRes;
    procedure RunParts;
    procedure RunDefault;
    procedure RunE;
  public
    constructor Create(pFx: TC4Fx; pRec: TC4Rec);
    procedure Run;
  end;

function TFixRes.HasKind(const pKind: string): Boolean;
begin
  Result:= False;
  for var K: string in Kinds do
    if SameText(K, pKind) then
      Exit(True);
end;

/// <summary>Get-Map: relative path (lower case) -> SHA-256 for every file under pDir (empty when pDir is missing).</summary>
function MapOf(const pDir: string): TMap;
begin
  Result:= nil;
  if not TDirectory.Exists(pDir) then
    Exit;
  var Base: string:= IncludeTrailingPathDelimiter(TPath.GetFullPath(pDir));
  for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
    Result:= Result + [TMapEntry.Create(LowerCase(F.Substring(Base.Length)), THashSHA2.GetHashStringFromFile(F))];
end;

function Lookup(const pMap: TMap; const pKey: string; out pHash: string): Boolean;
begin
  for var E: TMapEntry in pMap do
    if E.Key = pKey then
    begin
      pHash:= E.Value;
      Exit(True);
    end;
  pHash:= '';
  Result:= False;
end;

/// <summary>Get-Delta: the entries of pAfter that are new or differ from pPristine.</summary>
function Delta(const pPristine, pAfter: TMap): TMap;
begin
  Result:= nil;
  var H: string;
  for var E: TMapEntry in pAfter do
    if (not Lookup(pPristine, E.Key, H)) or (H <> E.Value) then
      Result:= Result + [E];
end;

/// <summary>Compare-Maps: '' when equal, else the differences.</summary>
function CompareMaps(const pWant, pGot: TMap): string;
begin
  var Bad: TArray<string>:= nil;
  var H: string;
  for var E: TMapEntry in pWant do
    if not Lookup(pGot, E.Key, H) then
      Bad:= Bad + ['missing in shadow: ' + E.Key]
    else if H <> E.Value then
      Bad:= Bad + ['differs: ' + E.Key];
  for var E: TMapEntry in pGot do
    if not Lookup(pWant, E.Key, H) then
      Bad:= Bad + ['unexpected in shadow: ' + E.Key];
  Result:= string.Join('; ', Bad);
end;

/// <summary>Get-TreeHash: "name=sha256" of every file under pDir, sorted by full path, joined by ';'.</summary>
function TreeHash(const pDir: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories);
  TArray.Sort<string>(Files, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(pA, pB);
    end));
  var Parts: TArray<string>:= nil;
  for var F: string in Files do
    Parts:= Parts + [ExtractFileName(F) + '=' + THashSHA2.GetHashStringFromFile(F)];
  Result:= string.Join(';', Parts);
end;

function CountFiles(const pDir: string): Integer;
begin
  Result:= (if TDirectory.Exists(pDir) then Length(TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories)) else 0);
end;

/// <summary>Patch-Bytes: replaces the first occurrence of pFrom (bytes read as code page 28591) by pTo.</summary>
procedure PatchBytes(const pPath, pFrom: string; const pTo: TBytes);
begin
  var B: TBytes:= TFile.ReadAllBytes(pPath);
  var I: Integer:= TT3s5bTx.Latin1(B).IndexOf(pFrom);
  if I < 0 then
    raise EArgumentException.Create('patch anchor not found: ' + pFrom);
  var Nb: TBytes:= Copy(B, 0, I) + pTo + Copy(B, I + Length(pFrom), Length(B) - I - Length(pFrom));
  TFile.WriteAllBytes(pPath, Nb);
end;

/// <summary>One byte per char (code page 28591): the runner's byte lists of e1 / e1b.</summary>
function Latin1Bytes(const pText: string): TBytes;
begin
  SetLength(Result, Length(pText));
  for var I: Integer:= 1 to Length(pText) do
    Result[I - 1]:= Byte(Ord(pText[I]));
end;

function HasBom(const pB: TBytes): Boolean;
begin
  Result:= (Length(pB) > BomLen) and (pB[0] = Utf8Bom0) and (pB[1] = Utf8Bom1) and (pB[2] = Utf8Bom2);
end;

constructor TShadow.Create(pFx: TC4Fx; pRec: TC4Rec);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
end;

function TShadow.Fix(const pArgs: array of string; const pShadow: string): TFixRes;
begin
  var R: TDLProcResult:= TT3.Go(FFx, pArgs, True);
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
  Result.Shadow:= pShadow;
  Result.ShadowFiles:= CountFiles(pShadow);
  Result.HasJson:= False;
  Result.HasCycles:= False;
  Result.Verdict:= '';
  Result.N:= 0;
  Result.Kinds:= nil;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Result.HasJson:= J <> nil;
    var C: TJSONValue:= (if J = nil then nil else J.FindValue('cycles[0]'));
    if C = nil then
      Exit;
    Result.HasCycles:= True;
    Result.Verdict:= C.GetValue<string>('verdict', '');
    Result.N:= C.GetValue<Integer>('n', 0);
    var Rf: TJSONValue:= C.FindValue('refusals');
    if Rf is TJSONArray then
      for var Item: TJSONValue in TJSONArray(Rf) do
        Result.Kinds:= Result.Kinds + [Item.GetValue<string>('kind', '')];
  finally
    J.Free;
  end;
end;

function TShadow.RunCase(const pTag: string; const pSelect: array of string; const pLib: string): TCaseRes;
begin
  Result.Done:= False;
  var Proj: string:= TT3s5.Tree(FFx, 'circular-demo', pTag + '-proj', True);
  var Orc: string:= TT3s5.Tree(FFx, 'circular-demo', pTag + '-oracle', True);
  var Shadow: string:= FFx.P(pTag + '-shadow');
  var Db: string:= FFx.P(pTag + '.sqlite');
  var Code: Integer:= TT3s5.IndexProject(FFx, TPath.Combine(Proj, 'CircularDemo.dproj'), Db);
  FRec.Add(pTag + ': demo indexed', Code = 0, 'exit=' + IntToStr(Code));
  var Before: string:= TreeHash(Proj);
  var A: TArray<string>:= ['cycles', '--fix', '--build-timeout', BuildTimeout, '--project', TPath.Combine(Proj, 'CircularDemo.dproj'), '--db', Db];
  for var S: string in pSelect do
    A:= A + [S];
  var R: TFixRes:= Fix(A + ['--no-compile', '--library-db', pLib, '--shadow-out', Shadow, '--format', 'json'], Shadow);
  FRec.Add(pTag + ': dry run exit 0, mechanical', (R.Code = 0) and R.HasJson and SameText(R.Verdict, Mechanical), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
  FRec.Add(pTag + ': the project copy is byte-identical after the dry run', TreeHash(Proj) = Before);
  FRec.Add(pTag + ': shadow dir exists', TDirectory.Exists(Shadow), Shadow);
  if not (R.HasJson and R.HasCycles) then
    Exit;
  var PlanFile: string:= FFx.P(pTag + '-plan.txt');
  TT3s5bTx.SetText(PlanFile, TT3.Go(FFx, ['cycles', '--db', Db, '--edges', '--causes', '--plan', '--format', 'text', '--library-db', pLib], True).StdOut);
  var Fo: TCfFollow:= TT3s5.Follow(FFx, PlanFile, R.N, Orc);
  FRec.Add(pTag + ': oracle applied cycle ' + IntToStr(R.N) + ' (exit 0)', Fo.ExitCode = 0, Fo.Text);
  Result.Want:= Delta(FPristine, MapOf(Orc));
  Result.Got:= MapOf(Shadow);
  FRec.Add(pTag + ': the oracle changed something (non-vacuous)', Length(Result.Want) > 0);
  var Diff: string:= CompareMaps(Result.Want, Result.Got);
  FRec.Add(pTag + ': shadow == oracle, file by file, byte-identical (' + IntToStr(Length(Result.Want)) + ' file(s))', Diff = '', Diff);
  Result.Shadow:= Shadow;
  Result.Done:= True;
end;

function TShadow.RunPatched(const pTag: string; const pPatch: TProc<string>; const pTamper: Boolean; const pExtra: array of string): TFixRes;
begin
  var Proj: string:= TT3s5.Tree(FFx, 'circular-demo', pTag + '-proj', True);
  pPatch(Proj);
  var Db: string:= FFx.P(pTag + '.sqlite');
  TT3s5.IndexProject(FFx, TPath.Combine(Proj, 'CircularDemo.dproj'), Db);
  var Shadow: string:= FFx.P(pTag + '-shadow');
  var A: TArray<string>:= ['cycles', '--fix', '--build-timeout', BuildTimeout, '--project', TPath.Combine(Proj, 'CircularDemo.dproj'), '--db', Db, '--cycle', '1',
    '--no-compile', '--library-db', 'none', '--shadow-out', Shadow, '--format', 'json'];
  for var S: string in pExtra do
    A:= A + [S];
  if pTamper then
    SetEnvironmentVariable(TamperVar, Tamper);
  try
    Result:= Fix(A, Shadow);
  finally
    if pTamper then
      SetEnvironmentVariable(TamperVar, nil);
  end;
end;

procedure TShadow.RunParts;
begin
  var Pa: TCaseRes:= RunCase('partA', [], 'none');
  if Pa.Done then
  begin
    var Leaves: Integer:= 0;
    for var E: TMapEntry in Pa.Got do
      if E.Key.EndsWith('.untangle.pas') then
        Inc(Leaves);
    FRec.Add('c2: Part A shadow holds the 3 new leaf units', Leaves = PartALeaves);
    // c1: negative control of the comparison
    var Pas: TArray<string>:= TDirectory.GetFiles(Pa.Shadow, '*.pas');
    TArray.Sort<string>(Pas, TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareText(pA, pB);
      end));
    var Bytes: TBytes:= TFile.ReadAllBytes(Pas[0]);
    Bytes[0]:= Bytes[0] xor 1;
    var Tampered: string:= FFx.P('tampered');
    TDirectory.CreateDirectory(Tampered);
    for var F: string in TDirectory.GetFiles(Pa.Shadow) do
      TFile.Copy(F, TPath.Combine(Tampered, ExtractFileName(F)), True);
    TFile.WriteAllBytes(TPath.Combine(Tampered, ExtractFileName(Pas[0])), Bytes);
    FRec.Add('c1: CONTROL one flipped byte in a shadow file is reported', CompareMaps(Pa.Want, MapOf(Tampered)).Contains('differs:'));
  end;
  if TT3s5bLib.Available then
    RunCase('r2', ['--unit', 'demogageport'], TT3s5bLib.Path);
  RunCase('r1', ['--unit', 'demoblueprint'], 'none');
end;

procedure TShadow.RunDefault;
begin
  // the runner's c3 copy: only its explicit --shadow-out arms are twinned (the default-dir arms write the product's fixed root)
  FDflt:= TT3s5.Tree(FFx, 'circular-demo', 'dflt', True);
  FDdb:= FFx.P('dflt.sqlite');
  TT3s5.IndexProject(FFx, TPath.Combine(FDflt, 'CircularDemo.dproj'), FDdb);
  var Own: string:= FFx.P('c4-own-shadow');
  Fix(['cycles', '--fix', '--project', TPath.Combine(FDflt, 'CircularDemo.dproj'), '--db', FDdb, '--no-compile', '--library-db', 'none', '--shadow-out', Own], Own);
  FRec.Add('c4: POSITIVE CONTROL an explicit --shadow-out dir survives the run, with files', TDirectory.Exists(Own) and (CountFiles(Own) > 0));
end;

procedure TShadow.RunE;
begin
  // e1: a non-ASCII char in a line the recipe copies into a new unit (staged UTF-8 + BOM)
  var R: TFixRes:= RunPatched('e1',
    procedure(pProj: string)
    begin
      PatchBytes(TPath.Combine(pProj, 'DemoLogger.pas'), 'Severity of a log line', Latin1Bytes('S' + #$E9 + 'v' + #$E9 + 'rit' + #$E9));
    end, False, []);
  FRec.Add('e1: exit 0, mechanical (no non-ascii-text refusal)', (R.Code = 0) and not R.HasKind('non-ascii-text'), R.Out);
  var Nu: TArray<string>:= (if TDirectory.Exists(R.Shadow) then TDirectory.GetFiles(R.Shadow, 'DemoLogger.Untangle.pas', TSearchOption.soAllDirectories) else nil);
  var Nb: TBytes:= (if Length(Nu) > 0 then TFile.ReadAllBytes(Nu[0]) else nil);
  FRec.Add('e1: the new unit is staged with the UTF-8 BOM', HasBom(Nb), 'units=' + IntToStr(Length(Nu)));
  FRec.Add('e1: the copied text survives as UTF-8 (S e-acute v ...)', TEncoding.UTF8.GetString(Nb).Contains('S' + #$E9 + 'v' + #$E9 + 'rit' + #$E9));
  // e1b (C6): a cp1252 char in a line the recipe REPLACES in an existing ANSI file (representable: no refusal)
  R:= RunPatched('e1b',
    procedure(pProj: string)
    begin
      PatchBytes(TPath.Combine(pProj, 'DemoConfig.pas'), UsesEntry, Latin1Bytes(UsesEntry + CafeComment + #$E9));
    end, False, []);
  FRec.Add('e1b: exit 0, mechanical (no non-ascii-text refusal: cp1252 represents e-acute)',
    (R.Code = 0) and R.HasJson and SameText(R.Verdict, Mechanical) and not R.HasKind('non-ascii-text'), R.Out);
  var CfgP: string:= TPath.Combine(R.Shadow, 'DemoConfig.pas');
  var Cb: TBytes:= (if TFile.Exists(CfgP) then TFile.ReadAllBytes(CfgP) else nil);
  FRec.Add('e1b: the staged DemoConfig.pas stays ANSI (no BOM) and keeps the 0xE9 byte on the rewritten uses line',
    (Length(Cb) > BomLen) and not ((Cb[0] = Utf8Bom0) and (Cb[1] = Utf8Bom1)) and TT3s5bTx.Latin1(Cb).Contains('DemoLogger.Untangle; // caf' + #$E9), 'bytes=' + IntToStr(Length(Cb)));
  // e2: a UTF-8 BOM file keeps its BOM and bytes outside the edits
  R:= RunPatched('e2',
    procedure(pProj: string)
    begin
      var F: string:= TPath.Combine(pProj, 'DemoLogger.pas');
      var Txt: string:= TFile.ReadAllText(F, TEncoding.ASCII).Replace('CYCLE ROLE', 'CYCLE R' + #$D4 + 'LE');
      TFile.WriteAllBytes(F, TBytes.Create(Utf8Bom0, Utf8Bom1, Utf8Bom2) + TEncoding.UTF8.GetBytes(Txt));
    end, False, []);
  FRec.Add('e2: exit 0, mechanical', (R.Code = 0) and R.HasJson and SameText(R.Verdict, Mechanical), R.Out);
  var Sb: string:= TPath.Combine(R.Shadow, 'DemoLogger.pas');
  var Bytes: TBytes:= (if TFile.Exists(Sb) then TFile.ReadAllBytes(Sb) else nil);
  FRec.Add('e2: staged DemoLogger.pas starts with the UTF-8 BOM', HasBom(Bytes));
  FRec.Add('e2: the non-ASCII char survives as UTF-8 (C3 94 not C3 83 ..)', TEncoding.UTF8.GetString(Bytes).Contains('CYCLE R' + #$D4 + 'LE'));
  // e3: anchor-mismatch (test seam: DRAGLINT_CYCLEFIX_TEST_TAMPER edits the staged text in memory only)
  var NoPatch: TProc<string>:=
    procedure(pProj: string)
    begin
    end;
  var R0: TFixRes:= RunPatched('e3c', NoPatch, False, []);
  FRec.Add('e3: CONTROL without the seam the same plan is mechanical (exit 0)', R0.Code = 0, R0.Out);
  R:= RunPatched('e3', NoPatch, True, []);
  FRec.Add('e3: exit 1, refusal anchor-mismatch', (R.Code = 1) and R.HasKind('anchor-mismatch'), R.Out);
  FRec.Add('e3: shadow empty or absent', R.ShadowFiles = 0, 'files=' + IntToStr(R.ShadowFiles));
  FRec.Add('e3: stderr announces the seam (dry run)', R.Err.Contains('cycles --fix: TEST TAMPER active (dry run only)'), R.Err);
  FRec.Add('e3: CONTROL no notice when the variable is unset', not R0.Err.Contains('TEST TAMPER'), R0.Err);
  var Ra: TFixRes:= RunPatched('e3a', NoPatch, True, ['--apply']);
  FRec.Add('e3: with --apply the seam is NOT honoured: no notice, exit 2, nothing staged', (not Ra.Err.Contains('TEST TAMPER')) and (Ra.Code = 2) and (Ra.ShadowFiles = 0),
    'exit=' + IntToStr(Ra.Code) + ' files=' + IntToStr(Ra.ShadowFiles) + ' ' + Ra.Err);
  // e4: --shadow-out must be empty
  var Busy: string:= FFx.P('busy');
  FFx.Put('busy\keep.txt', 'x');
  R:= Fix(['cycles', '--fix', '--project', TPath.Combine(FDflt, 'CircularDemo.dproj'), '--db', FDdb, '--no-compile', '--library-db', 'none', '--shadow-out', Busy,
    '--format', 'json'], Busy);
  FRec.Add('e4: exit 2, "shadow-out dir not empty"', (R.Code = 2) and C4Rx(R.Out, 'shadow-out dir not empty'), R.Out);
  FRec.Add('e4: the directory is untouched', TFile.Exists(TPath.Combine(Busy, 'keep.txt')) and (CountFiles(Busy) = 1));
end;

procedure TShadow.Run;
begin
  FPristine:= MapOf(TDLPaths.Repo('circular-demo'));
  RunParts;
  RunDefault;
  RunE;
end;

procedure TDLT3s5bCyclefixShadowTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s5bshadow');
  try
    var Run: TShadow:= TShadow.Create(Fx, FRec);
    try
      Run.Run;
    finally
      Run.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s5bCyclefixShadowTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s5bCyclefixShadowTest.T1CyclefixShadowCheck(const pId: string);
begin
  if pId.StartsWith(R2Prefix) and not TT3s5bLib.Available then
    Assert.Pass('SKIP r2: no platform library DB at ' + TT3s5bLib.Source);
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1CyclefixShadowCheck', [
    'partA: demo indexed', 'partA: dry run exit 0, mechanical', 'partA: the project copy is byte-identical after the dry run', 'partA: shadow dir exists',
    'partA: oracle applied cycle 1 (exit 0)', 'partA: the oracle changed something (non-vacuous)', 'partA: shadow == oracle, file by file, byte-identical (9 file(s))',
    'c2: Part A shadow holds the 3 new leaf units', 'c1: CONTROL one flipped byte in a shadow file is reported',
    'r2: demo indexed', 'r2: dry run exit 0, mechanical', 'r2: the project copy is byte-identical after the dry run', 'r2: shadow dir exists',
    'r2: oracle applied cycle 2 (exit 0)', 'r2: the oracle changed something (non-vacuous)', 'r2: shadow == oracle, file by file, byte-identical (5 file(s))',
    'r1: demo indexed', 'r1: dry run exit 0, mechanical', 'r1: the project copy is byte-identical after the dry run', 'r1: shadow dir exists',
    'r1: oracle applied cycle 3 (exit 0)', 'r1: the oracle changed something (non-vacuous)', 'r1: shadow == oracle, file by file, byte-identical (3 file(s))',
    'c4: POSITIVE CONTROL an explicit --shadow-out dir survives the run, with files',
    'e1: exit 0, mechanical (no non-ascii-text refusal)', 'e1: the new unit is staged with the UTF-8 BOM', 'e1: the copied text survives as UTF-8 (S e-acute v ...)',
    'e1b: exit 0, mechanical (no non-ascii-text refusal: cp1252 represents e-acute)',
    'e1b: the staged DemoConfig.pas stays ANSI (no BOM) and keeps the 0xE9 byte on the rewritten uses line',
    'e2: exit 0, mechanical', 'e2: staged DemoLogger.pas starts with the UTF-8 BOM', 'e2: the non-ASCII char survives as UTF-8 (C3 94 not C3 83 ..)',
    'e3: CONTROL without the seam the same plan is mechanical (exit 0)', 'e3: exit 1, refusal anchor-mismatch', 'e3: shadow empty or absent',
    'e3: stderr announces the seam (dry run)', 'e3: CONTROL no notice when the variable is unset',
    'e3: with --apply the seam is NOT honoured: no notice, exit 2, nothing staged',
    'e4: exit 2, "shadow-out dir not empty"', 'e4: the directory is untouched']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s5bCyclefixShadowTest);

end.
