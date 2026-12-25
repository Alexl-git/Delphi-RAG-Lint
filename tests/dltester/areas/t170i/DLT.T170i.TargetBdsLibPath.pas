unit DLT.T170i.TargetBdsLibPath;

/// <summary>Twin of run_target_bds_libpath_guard.ps1 (GH #13): the index of a project that targets an older Delphi takes the library path, the platform
/// list, the IDE Environment Variables and $(BDS) from THAT Studio's BDS key. Three Studios exist only in a JSON file named by DRAGLINT_TEST_BDS_REGISTRY
/// (the real registry is never read or written, every run passes --db into the scratch folder with --library-db none). Twelve groups: the issue repro,
/// the missing-key fallback note, --target-compiler, the Delphi 13 positive control, no noise for an unmapped target, reconcile-project / lint /
/// dry-run agreement, incremental path changes, index --all and --jobs, $(BDSCOMMONDIR), a non-ASCII project folder, bad paths never abort a section,
/// and the tail being one walk over the real project.</summary>
/// <remarks>All 69 checks of the runner, one test case each (the ids are the runner's messages). The twin sets DRAGLINT_TEST_BDS_REGISTRY, PUBLIC and
/// TMP / TEMP only around single engine calls and restores them; the tester runs one test at a time. Category t170i.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_target_bds_libpath_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t170i')]
  TDLT170iTargetBdsLibPathTest = class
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
    procedure T1LibPathCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  System.RegularExpressions,
  System.Math,
  System.DateUtils,
  System.Classes,
  Winapi.Windows,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170i.Common;

const
  CMaxJobs = 2;
  CCcedil = $E7;
  CAtilde = $E3;

type
  /// <summary>The machine of one run: the engine, the scratch folder and the registry JSON helpers.</summary>
  TLp = class
  strict private
    FExe: string;
    FScratch: string;
  public
    constructor Create(const pExe, pScratch: string);
    function Dl(const pArgs: array of string; const pRegistry: string): string;
    function DlExit(const pArgs: array of string; const pRegistry: string; out pExit: Integer): string;
    function ClosureOf(const pProject, pRegistry: string; const pMore: array of string): TArray<string>;
    property Scratch: string read FScratch;
  end;

/// <summary>The kinds of entries in a folder tree, each once and sorted: file extensions, and 'folder'.</summary>
function KindsIn(const pDir: string): string;
begin
  var Kinds: TStringList:= TStringList.Create(dupIgnore, True, False);
  try
    for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
      Kinds.Add(ExtractFileExt(F));
    if Length(TDirectory.GetDirectories(pDir)) > 0 then
      Kinds.Add('folder');
    Result:= Kinds.CommaText;
  finally
    Kinds.Free;
  end;
end;

constructor TLp.Create(const pExe, pScratch: string);
begin
  inherited Create;
  FExe:= pExe;
  FScratch:= pScratch;
end;

function TLp.DlExit(const pArgs: array of string; const pRegistry: string; out pExit: Integer): string;
begin
  var R: TDLProcResult:= TI17.EngEnv(FExe, pArgs, FScratch, 'DRAGLINT_TEST_BDS_REGISTRY', pRegistry);
  pExit:= R.ExitCode;
  Result:= R.Both;
end;

function TLp.Dl(const pArgs: array of string; const pRegistry: string): string;
begin
  var X: Integer:= 0;
  Result:= DlExit(pArgs, pRegistry, X);
end;

function TLp.ClosureOf(const pProject, pRegistry: string; const pMore: array of string): TArray<string>;
begin
  var A: TArray<string>:= ['selftest', 'closure', '--project', pProject];
  for var S: string in pMore do
    A:= A + [S];
  Result:= nil;
  for var L: string in TI17.Lines(Dl(A, pRegistry)) do
    if TRegEx.IsMatch(L, '\.pas$', [roIgnoreCase]) then
      Result:= Result + [L];
end;

procedure WriteUnit(const pPath, pName, pUses, pDecl, pBody: string);
begin
  var U: string:= (if pUses <> '' then 'uses ' + pUses + ';'#10 else '');
  TI17.Put(pPath, 'unit ' + pName + ';'#10'interface'#10 + pDecl + #10'implementation'#10 + U + pBody + #10'end.'#10);
end;

function DprojText(const pVersion, pName: string): string;
begin
  var Pv: string:= (if pVersion <> '' then '<ProjectVersion>' + pVersion + '</ProjectVersion>' else '');
  Result:= '<Project><PropertyGroup>' + Pv + '<MainSource>' + pName + '.dpr</MainSource></PropertyGroup><ItemGroup><DCCReference Include="uCaller.pas"/></ItemGroup></Project>'#10;
end;

procedure WriteProject(const pDir, pVersion: string);
begin
  TI17.Put(TPath.Combine(pDir, 'P.dproj'), DprojText(pVersion, 'P'));
  TI17.Put(TPath.Combine(pDir, 'P.dpr'), 'program P;'#10'uses uCaller in ''uCaller.pas'';'#10'begin'#10'end.'#10);
  WriteUnit(TPath.Combine(pDir, 'uCaller.pas'), 'uCaller', 'uLibOnly, uStudioOwned, uCommon', 'procedure CallIt;', 'procedure CallIt;'#10'begin'#10'  LibProc;'#10'end;');
end;

function Studio(const pRoot, pSearch, pEnvName, pEnvValue: string): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('RootDir', pRoot);
  var Lib: TJSONObject:= TJSONObject.Create;
  for var Plat: string in ['Win32', 'Win64'] do
  begin
    var P: TJSONObject:= TJSONObject.Create;
    P.AddPair('Search Path', pSearch);
    P.AddPair('Browsing Path', '');
    Lib.AddPair(Plat, P);
  end;
  Result.AddPair('Library', Lib);
  var Env: TJSONObject:= TJSONObject.Create;
  if pEnvName <> '' then
    Env.AddPair(pEnvName, pEnvValue);
  Result.AddPair('Environment Variables', Env);
end;

procedure WriteRegistry(const pPath: string; const pKeys: array of string; const pStudios: array of TJSONObject);
begin
  var Tree: TJSONObject:= TJSONObject.Create;
  try
    for var I: Integer:= 0 to Min(High(pKeys), High(pStudios)) do
      Tree.AddPair(pKeys[I], pStudios[I]);
    TFile.WriteAllText(pPath, Tree.ToJSON, TEncoding.ASCII);
  finally
    Tree.Free;
  end;
end;

function Named(const pFiles: TArray<string>; const pLeaf: string): Boolean;
begin
  Result:= False;
  for var F: string in pFiles do
    if SameText(ExtractFileName(F), pLeaf) then
      Exit(True);
end;

function Under(const pFiles: TArray<string>; const pPrefix: string): TArray<string>;
begin
  Result:= nil;
  for var F: string in pFiles do
    if StartsText(pPrefix, F) then
      Result:= Result + [F];
end;

function NormClosure(const pFiles: TArray<string>; const pRoot: string): string;
begin
  var Norm: TArray<string>:= nil;
  for var F: string in pFiles do
    Norm:= Norm + [F.Replace(pRoot, '<P>')];
  Result:= string.Join(#10, Norm);
end;

function Joined(const pFiles: TArray<string>): string;
begin
  Result:= string.Join(';', pFiles);
end;

function CountLines(const pText, pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in TI17.Lines(pText) do
    if S8Match(L, pPattern) then
      Inc(Result);
end;

function LastLineMatching(const pText, pPattern: string): string;
begin
  Result:= '';
  for var L: string in TI17.Lines(pText) do
    if S8Match(L, pPattern) then
      Result:= L;
end;

procedure TDLT170iTargetBdsLibPathTest.SetupFixture;  // dl:ok method-too-long@322d -- REVIEWED 2026-12-18 IDXTWINS: a straight-line port of the runner's 12 numbered groups that share its scratch variables; splitting would only turn them into fields
begin
  FRec:= TS8Rec.Create('T1LibPathCheck');
  var Scratch: string:= TDLWorkDir.New('gh13');
  var L: TLp:= TLp.Create(TT3.Exe, Scratch);
  var SavedPublic: string:= GetEnvironmentVariable('PUBLIC');
  try
    // --- the machine: three Studios that exist only in JSON
    var S20: string:= TPath.Combine(Scratch, 'Studio\20.0');
    var S23: string:= TPath.Combine(Scratch, 'Studio\23.0');
    var S37: string:= TPath.Combine(Scratch, 'Studio\37.0');
    var Team20: string:= TPath.Combine(Scratch, 'D\Team20');
    var Team23: string:= TPath.Combine(Scratch, 'D\Team23');
    var Common: string:= TPath.Combine(Scratch, 'D\Common');
    WriteUnit(TPath.Combine(S20, 'source\rtl\uStudioOwned.pas'), 'uStudioOwned', '', '', '');
    WriteUnit(TPath.Combine(S23, 'source\rtl\uStudioOwned.pas'), 'uStudioOwned', '', '', '');
    TDirectory.CreateDirectory(S37);
    WriteUnit(TPath.Combine(Team20, 'uLibOnly.pas'), 'uLibOnly', 'uLibDeep', 'procedure LibProc;', 'procedure LibProc;'#10'begin'#10'  DeepProc;'#10'end;');
    WriteUnit(TPath.Combine(Team20, 'uLibDeep.pas'), 'uLibDeep', '', 'procedure DeepProc;', 'procedure DeepProc;'#10'begin'#10'end;');
    WriteUnit(TPath.Combine(Team23, 'uLibOnly.pas'), 'uLibOnly', '', 'procedure LibProc;', 'procedure LibProc;'#10'begin'#10'end;');
    WriteUnit(TPath.Combine(Common, 'uCommon.pas'), 'uCommon', '', '', '');

    var Search20: string:= '$(BDS)\source\rtl;$(TEAMLIB);' + Common;
    var Search23: string:= '$(BDS)\source\rtl;' + Team23 + ';' + Common;
    var Reg: string:= TPath.Combine(Scratch, 'registry.json');
    WriteRegistry(Reg, ['20.0', '23.0', '37.0'], [Studio(S20, Search20, 'TEAMLIB', Team20), Studio(S23, Search23, '', ''), Studio(S37, Common, '', '')]);
    var RegNo20: string:= TPath.Combine(Scratch, 'registry-no20.json');
    WriteRegistry(RegNo20, ['37.0'], [Studio(S37, Common, '', '')]);
    var RegPathless: string:= TPath.Combine(Scratch, 'registry-pathless.json');
    WriteRegistry(RegPathless, ['20.0', '37.0'], [Studio(S20, '$(BDS)\source\rtl;' + Common, 'TEAMLIB', Team20), Studio(S37, Common, '', '')]);

    var P103: string:= TPath.Combine(Scratch, 'P103');
    WriteProject(P103, '18.8');
    var P13: string:= TPath.Combine(Scratch, 'P13');
    WriteProject(P13, '20.5');
    var PNone: string:= TPath.Combine(Scratch, 'PNone');
    WriteProject(PNone, '');
    var POld: string:= TPath.Combine(Scratch, 'POld');
    WriteProject(POld, '14.4');
    var P103Proj: string:= TPath.Combine(P103, 'P.dproj');

    // [1] the issue repro: a 10.3 project, a library-only unit
    var Db: string:= TPath.Combine(Scratch, 'p103.sqlite');
    var Idx: string:= L.Dl(['index', '--project', P103Proj, '--platform', 'win32', '--db', Db, '--library-db', 'none'], Reg);
    var Callers: string:= L.Dl(['query', 'find-callers', '--name', 'LibProc', '--resolved', '--db', Db], Reg);
    var Dump: string:= L.Dl(['selftest', 'files', '--db', Db], Reg);
    FRec.Add('uLibOnly.pas is indexed', ContainsText(Dump, TPath.Combine(Team20, 'uLibOnly.pas')), Dump);
    FRec.Add('its own use uLibDeep.pas is indexed too (the walk continues through the tail)', S8Match(Dump, 'uLibDeep\.pas'), Dump);
    FRec.Add('find-callers --resolved lists the caller', S8Match(Callers, 'CallIt'), Callers);
    FRec.Add('$(BDS) expanded to 20.0''s root: its own source stays out', not S8Match(Dump, 'uStudioOwned\.pas'), Dump);
    FRec.Add('a folder Delphi 13''s library DB covers stays out', not S8Match(Dump, 'uCommon\.pas'), Dump);
    FRec.Add('no fallback note when the key is installed', not S8Match(Idx, 'not installed'), Idx);
    FRec.Add('the run says which Studio it read', S8Match(Idx, 'Library path: BDS 20\.0'), Idx);

    // [2] key missing: fall back to 37.0, one line naming both
    var Db2: string:= TPath.Combine(Scratch, 'fallback.sqlite');
    var Idx2: string:= L.Dl(['index', '--project', P103Proj, '--platform', 'win32', '--db', Db2, '--library-db', 'none', '--json'], RegNo20);
    var NoteLines: TArray<string>:= nil;
    var NoteCount: Integer:= 0;
    for var Ln: string in TI17.Lines(Idx2) do
      if S8Match(Ln, '^(drag-lint: )?note: library path') then
      begin
        Inc(NoteCount);
        NoteLines:= NoteLines + [Ln];
      end;
    FRec.Add('exactly one note line', NoteCount = 1, Idx2);
    FRec.Add('the note names requested and used', S8Match(string.Join('', NoteLines), 'BDS 20\.0.*not installed.*BDS 37\.0'), Idx2);
    var JsonLine: string:= LastLineMatching(Idx2, '^\{.*"library_path"');
    FRec.Add('--json summary carries the same facts', S8Match(JsonLine, '"requested_bds":"20\.0"') and S8Match(JsonLine, '"used_bds":"37\.0"') and S8Match(JsonLine, '"note":"'), JsonLine);
    var Cf: TArray<string>:= L.ClosureOf(P103Proj, RegNo20, []);
    FRec.Add('the fallback closure has no library-only unit (as today)', not Named(Cf, 'uLibOnly.pas'), Joined(Cf));

    // [3] --target-compiler wins over ProjectVersion
    var C12: TArray<string>:= L.ClosureOf(P103Proj, Reg, ['--target-compiler', '12', '--platform', 'win32']);
    FRec.Add('Delphi 12: 23.0''s copy of uLibOnly', Named(Under(C12, Team23), 'uLibOnly.pas'), Joined(C12));
    FRec.Add('and not 20.0''s', not Named(Under(C12, Team20), 'uLibOnly.pas'), Joined(C12));
    var C13: TArray<string>:= L.ClosureOf(P103Proj, Reg, ['--target-compiler', '13']);
    FRec.Add('--target-compiler 13 on a 10.3 project: the Delphi 13 closure', not Named(C13, 'uLibOnly.pas'), Joined(C13));

    // [4] positive control: a Delphi 13 project has exactly the closure it has without a target
    var CA: string:= NormClosure(L.ClosureOf(TPath.Combine(P13, 'P.dproj'), Reg, []), P13);
    var CB: string:= NormClosure(L.ClosureOf(TPath.Combine(PNone, 'P.dproj'), Reg, []), PNone);
    FRec.Add('ProjectVersion 20.5 = no ProjectVersion, byte for byte', CA = CB, '[' + CA + '] vs [' + CB + ']');
    FRec.Add('and it holds the project''s own unit (the comparison is not of two empties)', S8Match(CA, 'uCaller\.pas'), CA);
    FRec.Add('and no library-only unit', not S8Match(CA, 'uLibOnly\.pas'), CA);

    // [5] no noise: no target, or an older ProjectVersion the table does not map
    var Cases: TArray<TArray<string>>:= [['no ProjectVersion', PNone], ['ProjectVersion 14.4', POld]];
    for var Case_: TArray<string> in Cases do
    begin
      var DbQ: string:= TPath.Combine(Scratch, 'quiet-' + TDLWorkDir.UniqueTag + '.sqlite');
      var Q: string:= L.Dl(['index', '--project', TPath.Combine(Case_[1], 'P.dproj'), '--platform', 'win32', '--db', DbQ, '--library-db', 'none'], RegNo20);
      FRec.Add(Case_[0] + ': no library-path note', not S8Match(Q, 'library path'), Q);
      FRec.Add(Case_[0] + ': the index still ran', S8Match(Q, 'Done\. Files:'), Q);
    end;

    // [6] the verbs that compute a closure agree: a library unit is not a project gap
    var Rec: string:= L.Dl(['reconcile-project', P103Proj, '--json'], Reg);
    FRec.Add('reconcile-project does not report uLibOnly MISSING', not S8Match(Rec, 'uLibOnly'), Rec);
    FRec.Add('reconcile-project --json names the Studio it read', S8Match(Rec, '"used_bds"\s*:\s*"20\.0"'), Rec);
    var RecNo: string:= L.Dl(['reconcile-project', P103Proj, '--json'], RegNo20);
    FRec.Add('reconcile-project --json carries the fallback note', S8Match(RecNo, '"requested_bds"\s*:\s*"20\.0"') and S8Match(RecNo, '"used_bds"\s*:\s*"37\.0"'), RecNo);
    var LintDpr: string:= L.Dl(['lint', '--project', P103Proj, '--rule', 'unit-not-in-dpr', '--db', Db], Reg);
    FRec.Add('unit-not-in-dpr does not flag the library-only unit', not S8Match(LintDpr, 'uLibOnly|uLibDeep'), LintDpr);
    var Dry: string:= L.Dl(['index', '--project', P103Proj, '--platform', 'win32', '--db', TPath.Combine(Scratch, 'dry.sqlite'), '--library-db', 'none', '--dry-run'], Reg);
    FRec.Add('a dry run lists the same closure', S8Match(Dry, 'uLibOnly\.pas'), Dry);

    // [7] incremental: a path change alone reaches the next index --project
    var DbI: string:= TPath.Combine(Scratch, 'incremental.sqlite');
    L.Dl(['index', '--project', P103Proj, '--platform', 'win32', '--db', DbI, '--library-db', 'none'], RegPathless);
    var Before: string:= L.Dl(['selftest', 'files', '--db', DbI], RegPathless);
    FRec.Add('before: not indexed', not S8Match(Before, 'uLibOnly\.pas'), Before);
    L.Dl(['index', '--project', P103Proj, '--platform', 'win32', '--db', DbI, '--library-db', 'none'], Reg);
    var After: string:= L.Dl(['selftest', 'files', '--db', DbI], Reg);
    var CAfter: string:= L.Dl(['query', 'find-callers', '--name', 'LibProc', '--resolved', '--db', DbI], Reg);
    FRec.Add('after the path change, no source touched: indexed', S8Match(After, 'uLibOnly\.pas'), After);
    FRec.Add('and the caller that was already stored now resolves', S8Match(CAfter, 'CallIt'), CAfter);
    L.Dl(['index', '--project', P103Proj, '--platform', 'win32', '--db', DbI, '--library-db', 'none'], RegPathless);
    var Left: string:= L.Dl(['selftest', 'files', '--db', DbI], RegPathless);
    FRec.Add('a folder leaving the path keeps its rows until --rebuild (the documented files > walked state)', S8Match(Left, 'uLibOnly\.pas'), Left);
    L.Dl(['index', '--project', P103Proj, '--platform', 'win32', '--db', DbI, '--library-db', 'none', '--rebuild'], RegPathless);
    var Gone: string:= L.Dl(['selftest', 'files', '--db', DbI], RegPathless);
    FRec.Add('--rebuild removes them', not S8Match(Gone, 'uLibOnly\.pas'), Gone);

    // [8] index --all and --jobs read the same key, section by section
    var Cfg: string:= TPath.Combine(Scratch, 'all.json');
    var CfgJson: TJSONObject:= TJSONObject.Create;
    try
      var Sets: TJSONObject:= TJSONObject.Create;
      Sets.AddPair('defaultPlatform', 'Win32');
      Sets.AddPair('maxJobs', TJSONNumber.Create(CMaxJobs));
      CfgJson.AddPair('settings', Sets);
      var Secs: TJSONArray:= TJSONArray.Create;
      var Pairs: TArray<TArray<string>>:= [['P103', P103Proj], ['P13', TPath.Combine(P13, 'P.dproj')]];
      for var Pair: TArray<string> in Pairs do
      begin
        var Sec: TJSONObject:= TJSONObject.Create;
        Sec.AddPair('name', Pair[0]);
        var Inc_: TJSONArray:= TJSONArray.Create;
        Inc_.Add(Pair[1]);
        Sec.AddPair('include', Inc_);
        Secs.AddElement(Sec);
      end;
      var Ixs: TJSONObject:= TJSONObject.Create;
      Ixs.AddPair('sections', Secs);
      CfgJson.AddPair('indexes', Ixs);
      TFile.WriteAllText(Cfg, CfgJson.ToJSON, TEncoding.ASCII);
    finally
      CfgJson.Free;
    end;
    var PlanText: string:= L.Dl(['index', '--all', '--config', Cfg, '--dry-run', '--json'], Reg);
    var Plan: TJSONValue:= nil;
    var BracePos: Integer:= PlanText.IndexOf('{');
    if BracePos >= 0 then
      Plan:= TJSONObject.ParseJSONValue(PlanText.Substring(BracePos));
    try
      var Sec103: TJSONObject:= nil;
      var Sec13: TJSONObject:= nil;
      if Plan is TJSONObject then
      begin
        var SecArr: TJSONValue:= TJSONObject(Plan).GetValue('sections');
        if SecArr is TJSONArray then
          for var E: TJSONValue in TJSONArray(SecArr) do
            if E is TJSONObject then
            begin
              var Nm: string:= TJSONObject(E).GetValue<string>('name', '');
              if (Sec103 = nil) and StartsText('P103', Nm) then
                Sec103:= TJSONObject(E);
              if (Sec13 = nil) and StartsText('P13', Nm) then
                Sec13:= TJSONObject(E);
            end;
      end;
      FRec.Add('the dry-run JSON names 20.0 for the 10.3 section', (Sec103 <> nil) and SameText(Sec103.GetValue<string>('used_bds', ''), '20.0'), PlanText);
      FRec.Add('and 37.0 for the Delphi 13 section', (Sec13 <> nil) and SameText(Sec13.GetValue<string>('used_bds', ''), '37.0'), PlanText);
      var PlanNo: string:= L.Dl(['index', '--all', '--config', Cfg, '--dry-run', '--json'], RegNo20);
      FRec.Add('the dry-run JSON carries the fallback note', S8Match(PlanNo, 'not installed'), PlanNo);
      var AllOut: string:= L.Dl(['index', '--all', '--config', Cfg, '--jobs', '2'], Reg);
      FRec.Add('--all --jobs prints the section''s Studio', S8Match(AllOut, 'Library path: BDS 20\.0'), AllOut);
      var F103: string:= '';
      var F13: string:= '';
      if Sec103 <> nil then
        F103:= L.Dl(['selftest', 'files', '--db', Sec103.GetValue<string>('db', '')], Reg);
      if Sec13 <> nil then
        F13:= L.Dl(['selftest', 'files', '--db', Sec13.GetValue<string>('db', '')], Reg);
      FRec.Add('--jobs: the 10.3 section indexed the library-only unit', S8Match(F103, 'uLibOnly\.pas'), F103);
      FRec.Add('--jobs: the Delphi 13 section did not', not S8Match(F13, 'uLibOnly\.pas'), F13);
    finally
      Plan.Free;
    end;

    // [9] $(BDSCOMMONDIR) follows the target: that Studio's rsvars.bat, else Public Documents by key
    var P103c: string:= TPath.Combine(Scratch, 'P103c');
    WriteProject(P103c, '18.8');
    WriteUnit(TPath.Combine(P103c, 'uCaller.pas'), 'uCaller', 'uCommonDirLib', 'procedure CallIt;', 'procedure CallIt;'#10'begin'#10'end;');
    var CommonA: string:= TPath.Combine(Scratch, 'CommonA\Lib');
    var PublicB: string:= TPath.Combine(Scratch, 'PublicB');
    var CommonB: string:= TPath.Combine(PublicB, 'Documents\Embarcadero\Studio\20.0\Lib');
    WriteUnit(TPath.Combine(CommonA, 'uCommonDirLib.pas'), 'uCommonDirLib', '', '', '');
    WriteUnit(TPath.Combine(CommonB, 'uCommonDirLib.pas'), 'uCommonDirLib', '', '', '');
    var S20c: string:= TPath.Combine(Scratch, 'Studio\20.0c');
    TDirectory.CreateDirectory(S20c);
    var RegCommon: string:= TPath.Combine(Scratch, 'registry-common.json');
    WriteRegistry(RegCommon, ['20.0', '37.0'], [Studio(S20c, '$(BDSCOMMONDIR)\Lib', '', ''), Studio(S37, Common, '', '')]);
    TI17.Put(TPath.Combine(S20c, 'bin\rsvars.bat'), '@SET BDS=' + S20c + #10'@SET BDSCOMMONDIR=' + TPath.Combine(Scratch, 'CommonA') + #10);
    var CRs: TArray<string>:= L.ClosureOf(TPath.Combine(P103c, 'P.dproj'), RegCommon, []);
    var RsN: Integer:= 0;
    for var F: string in CRs do
      if StartsText(CommonA, F) and EndsText('uCommonDirLib.pas', F) then
        Inc(RsN);
    FRec.Add('rsvars.bat names it: the unit under its Lib folder is reached', RsN = 1, Joined(CRs));
    TFile.Delete(TPath.Combine(S20c, 'bin\rsvars.bat'));
    // The fallback lands under \Embarcadero\, which is Studio-owned, so it is a library root and stays OUT of the closure
    var P103d: string:= TPath.Combine(Scratch, 'P103d');
    WriteProject(P103d, '18.8');
    WriteUnit(TPath.Combine(P103d, 'uCaller.pas'), 'uCaller', 'uCommonDirLib', 'procedure CallIt;', 'procedure CallIt;'#10'begin'#10'end;');
    TI17.Put(TPath.Combine(P103d, 'P.dproj'), '<Project><PropertyGroup><ProjectVersion>18.8</ProjectVersion><DCC_UnitSearchPath>' + CommonB +
      '</DCC_UnitSearchPath><MainSource>P.dpr</MainSource></PropertyGroup><ItemGroup><DCCReference Include="uCaller.pas"/></ItemGroup></Project>'#10);
    SetEnvironmentVariable('PUBLIC', PChar(PublicB));
    var CPub: TArray<string>:= L.ClosureOf(TPath.Combine(P103d, 'P.dproj'), RegCommon, []);
    SetEnvironmentVariable('PUBLIC', PChar(TPath.Combine(Scratch, 'NoSuchPublic')));
    var CPubOther: TArray<string>:= L.ClosureOf(TPath.Combine(P103d, 'P.dproj'), RegCommon, []);
    SetEnvironmentVariable('PUBLIC', (if SavedPublic = '' then nil else PChar(SavedPublic)));
    FRec.Add('no rsvars.bat: PUBLIC\Documents\Embarcadero\Studio\<key> is the library root', not Named(CPub, 'uCommonDirLib.pas'), Joined(CPub));
    FRec.Add('control: with PUBLIC elsewhere the same project keeps the unit', Named(CPubOther, 'uCommonDirLib.pas'), Joined(CPubOther));

    // [10] a project folder with non-ASCII characters still reaches the library tail
    var Accented: string:= TPath.Combine(Scratch, 'Automa' + Char(CCcedil) + Char(CAtilde) + 'o');
    WriteProject(Accented, '18.8');
    var CAcc: TArray<string>:= L.ClosureOf(TPath.Combine(Accented, 'P.dproj'), Reg, []);
    FRec.Add('uLibOnly.pas is in the closure', Named(Under(CAcc, Team20), 'uLibOnly.pas'), Joined(CAcc));
    FRec.Add('and its own use uLibDeep.pas', Named(CAcc, 'uLibDeep.pas'), Joined(CAcc));
    FRec.Add('and no temp-project path leaked into the closure', not S8Match(Joined(CAcc), 'dl-closure-tail'), Joined(CAcc));

    // [11] a bad path never aborts a section (BDS23: a foreign target once scanned .dpr text for `in`)
    var Bodies: TArray<TArray<string>>:= [
      ['next-line', 'Writeln(''it is in '' + pPath);'#10'  Writeln(''next'');'],
      ['less-than', 'Writeln(''a in '', pPath < ''b'', '' c'');']];
    for var B: TArray<string> in Bodies do
    begin
      var PText: string:= TPath.Combine(Scratch, 'PText-' + B[0]);
      TI17.Put(TPath.Combine(PText, 'P.dproj'), '<Project><PropertyGroup><ProjectVersion>18.8</ProjectVersion><MainSource>P.dpr</MainSource></PropertyGroup></Project>'#10);
      TI17.Put(TPath.Combine(PText, 'P.dpr'), 'program P;'#10'uses uCaller in ''sub\uCaller.pas'';'#10'procedure Say(const pPath: string);'#10'begin'#10'  ' + B[1] + #10'end;'#10'begin'#10'end.'#10);
      WriteUnit(TPath.Combine(PText, 'sub\uCaller.pas'), 'uCaller', 'uLibOnly', 'procedure CallIt;', 'procedure CallIt;'#10'begin'#10'  LibProc;'#10'end;');
      var DbT: string:= TPath.Combine(Scratch, 'text-' + B[0] + '.sqlite');
      var ExitT: Integer:= 0;
      var IdxT: string:= L.DlExit(['index', '--project', TPath.Combine(PText, 'P.dproj'), '--platform', 'win32', '--db', DbT, '--library-db', 'none'], Reg, ExitT);
      var FilesT: string:= L.Dl(['selftest', 'files', '--db', DbT], Reg);
      FRec.Add(B[0] + ': foreign target, index exits 0', ExitT = 0, IdxT);
      FRec.Add(B[0] + ': no exception reached the run', not S8Match(IdxT, 'Invalid characters|FATAL'), IdxT);
      FRec.Add(B[0] + ': control, the real in-clause unit is indexed', S8Match(FilesT, 'sub\\uCaller\.pas'), FilesT);
      FRec.Add(B[0] + ': control, the library-only unit behind it is reached through the tail', S8Match(FilesT, 'uLibOnly\.pas'), FilesT);
      var Walk: string:= L.Dl(['check-unit', TPath.Combine(PText, 'sub\uCaller.pas'), '--project', TPath.Combine(PText, 'P.dproj'), '--db', DbT], Reg);
      FRec.Add(B[0] + ': check-unit does not die on the text', not S8Match(Walk, 'Invalid characters|FATAL'), Walk);
      FRec.Add(B[0] + ': check-unit reached the compiler', S8Match(Walk, '-- \d+ error'), Walk);
    end;

    var PBad: string:= TPath.Combine(Scratch, 'PBad');
    WriteProject(PBad, '18.8');
    var BadEntries: string:= 'C:\bad|dir;C:\bad<dir;$(NOT_A_MACRO)\x;"' + Team20 + '"';  // dl:ok hardcoded-absolute-path@3118 -- REVIEWED 2026-12-18 IDXTWINS: a deliberately unusable library-path entry fed to the engine, never a filesystem path of the twin
    var RegBad: string:= TPath.Combine(Scratch, 'registry-bad.json');
    WriteRegistry(RegBad, ['20.0', '37.0'], [Studio(S20, BadEntries + ';' + Common, '', ''), Studio(S37, Common, '', '')]);
    var DbB: string:= TPath.Combine(Scratch, 'bad.sqlite');
    var ExitB: Integer:= 0;
    var IdxB: string:= L.DlExit(['index', '--project', TPath.Combine(PBad, 'P.dproj'), '--platform', 'win32', '--db', DbB, '--library-db', 'none'], RegBad, ExitB);
    var FilesB: string:= L.Dl(['selftest', 'files', '--db', DbB], RegBad);
    FRec.Add('bad library entries: index exits 0', ExitB = 0, IdxB);
    FRec.Add('each unusable entry is named, once, in a warning',
      (CountLines(IdxB, 'warning: .*path entry skipped.*bad\|dir') = 1) and (CountLines(IdxB, 'warning: .*path entry skipped.*bad<dir') = 1), IdxB);
    FRec.Add('a real path in double quotes is still used', S8Match(FilesB, 'uLibOnly\.pas'), FilesB);
    FRec.Add('and is not warned about', not S8Match(IdxB, 'warning: .*path entry skipped.*Team20'), IdxB);
    FRec.Add('an unexpanded macro is an absent folder, as ever, not a warning', not S8Match(IdxB, 'warning: .*NOT_A_MACRO'), IdxB);

    // [12] the tail is one walk over the real project: no temp project, own copies first
    var QuietTemp: string:= TPath.Combine(Scratch, 'QuietTemp');
    TDirectory.CreateDirectory(QuietTemp);
    var LongAgo: TDateTime:= ISO8601ToDate('2000-01-01T00:00:00Z', True);
    var SavedTmp: string:= GetEnvironmentVariable('TMP');  // dl-hyg:ok saved to restore it, nothing is written there
    var SavedTemp: string:= GetEnvironmentVariable('TEMP');  // dl-hyg:ok saved to restore it, nothing is written there
    SetEnvironmentVariable('TMP', PChar(QuietTemp));
    SetEnvironmentVariable('TEMP', PChar(QuietTemp));
    var CTemp: TArray<string>;
    var StartLeaves: string:= '';
    var StartTouches: Boolean;
    try
      { a Debug engine leaves files of its exception handler at every start: only what the closure adds counts }
      TDirectory.SetLastWriteTimeUtc(QuietTemp, LongAgo);
      L.Dl(['--version'], Reg);
      StartTouches:= CompareDateTime(TDirectory.GetLastWriteTimeUtc(QuietTemp), LongAgo) <> 0;
      StartLeaves:= KindsIn(QuietTemp);
      TDirectory.SetLastWriteTimeUtc(QuietTemp, LongAgo);
      CTemp:= L.ClosureOf(P103Proj, Reg, []);
    finally
      SetEnvironmentVariable('TMP', PChar(SavedTmp));
      SetEnvironmentVariable('TEMP', PChar(SavedTemp));
    end;
    var Untouched: Boolean:= CompareDateTime(TDirectory.GetLastWriteTimeUtc(QuietTemp), LongAgo) = 0;
    FRec.Add('a foreign-target closure writes nothing under the temp folder', Untouched or (StartTouches and SameStr(KindsIn(QuietTemp), StartLeaves)),
      Format('a start leaves [%s], now [%s]', [StartLeaves, KindsIn(QuietTemp)]));
    FRec.Add('control: that closure did reach the library-only unit', Named(CTemp, 'uLibOnly.pas'), Joined(CTemp));
    // The using unit's own folder beats the tail, and the tail copy is not added beside it.
    var PTwin: string:= TPath.Combine(Scratch, 'PTwin');
    TI17.Put(TPath.Combine(PTwin, 'P.dproj'), DprojText('18.8', 'P'));
    TI17.Put(TPath.Combine(PTwin, 'P.dpr'), 'program P;'#10'uses uCaller in ''sub\uCaller.pas'';'#10'begin'#10'end.'#10);
    WriteUnit(TPath.Combine(PTwin, 'sub\uCaller.pas'), 'uCaller', 'uTwin', 'procedure CallIt;', 'procedure CallIt;'#10'begin'#10'end;');
    WriteUnit(TPath.Combine(PTwin, 'sub\uTwin.pas'), 'uTwin', '', '', '');
    WriteUnit(TPath.Combine(Team20, 'uTwin.pas'), 'uTwin', '', '', '');
    var CTwin: TArray<string>:= L.ClosureOf(TPath.Combine(PTwin, 'P.dproj'), Reg, []);
    FRec.Add('the unit''s own folder wins over the tail', Named(Under(CTwin, PTwin), 'uTwin.pas'), Joined(CTwin));
    FRec.Add('and the tail copy is not added beside it', not Named(Under(CTwin, Team20), 'uTwin.pas'), Joined(CTwin));
    // The project's own search path beats the tail.
    var POwn: string:= TPath.Combine(Scratch, 'POwn');
    TI17.Put(TPath.Combine(POwn, 'P.dproj'), '<Project><PropertyGroup><ProjectVersion>18.8</ProjectVersion><DCC_UnitSearchPath>own</DCC_UnitSearchPath><MainSource>P.dpr</MainSource></PropertyGroup></Project>'#10);
    TI17.Put(TPath.Combine(POwn, 'P.dpr'), 'program P;'#10'uses uLibOnly;'#10'begin'#10'end.'#10);
    WriteUnit(TPath.Combine(POwn, 'own\uLibOnly.pas'), 'uLibOnly', '', 'procedure LibProc;', 'procedure LibProc;'#10'begin'#10'end;');
    var COwn: TArray<string>:= L.ClosureOf(TPath.Combine(POwn, 'P.dproj'), Reg, []);
    FRec.Add('the project search path wins over the tail', Named(Under(COwn, POwn), 'uLibOnly.pas'), Joined(COwn));
    FRec.Add('and the tail copy stays out', not Named(Under(COwn, Team20), 'uLibOnly.pas'), Joined(COwn));
    // The main source's own uses reach the tail, without a DCCReference.
    var PSeed: string:= TPath.Combine(Scratch, 'PSeed');
    TI17.Put(TPath.Combine(PSeed, 'P.dproj'), '<Project><PropertyGroup><ProjectVersion>18.8</ProjectVersion><MainSource>P.dpr</MainSource></PropertyGroup></Project>'#10);
    TI17.Put(TPath.Combine(PSeed, 'P.dpr'), 'program P;'#10'uses uLibOnly;'#10'begin'#10'end.'#10);
    var CSeed: TArray<string>:= L.ClosureOf(TPath.Combine(PSeed, 'P.dproj'), Reg, []);
    FRec.Add('a library-only unit named by the .dpr itself is reached', Named(Under(CSeed, Team20), 'uLibOnly.pas'), Joined(CSeed));
    FRec.Add('and through it its own use', Named(CSeed, 'uLibDeep.pas'), Joined(CSeed));
    // An in-clause outside the project folder is one file, not two spellings of it.
    var PRel: string:= TPath.Combine(Scratch, 'PRel\app');
    TI17.Put(TPath.Combine(PRel, 'P.dproj'), '<Project><PropertyGroup><ProjectVersion>18.8</ProjectVersion><MainSource>P.dpr</MainSource></PropertyGroup></Project>'#10);
    TI17.Put(TPath.Combine(PRel, 'P.dpr'), 'program P;'#10'uses uRel in ''..\lib\uRel.pas'';'#10'begin'#10'end.'#10);
    WriteUnit(TPath.Combine(Scratch, 'PRel\lib\uRel.pas'), 'uRel', '', '', '');
    var CRel: TArray<string>:= L.ClosureOf(TPath.Combine(PRel, 'P.dproj'), Reg, []);
    var RelN: Integer:= 0;
    for var F: string in CRel do
      if SameText(ExtractFileName(F), 'uRel.pas') then
        Inc(RelN);
    FRec.Add('a project-relative reference is listed once', RelN = 1, Joined(CRel));
  finally
    SetEnvironmentVariable('PUBLIC', (if SavedPublic = '' then nil else PChar(SavedPublic)));
    L.Free;
    TDLWorkDir.Drop(Scratch);
  end;
end;

procedure TDLT170iTargetBdsLibPathTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170iTargetBdsLibPathTest.T1LibPathCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LibPathCheck', [
    'uLibOnly.pas is indexed', 'its own use uLibDeep.pas is indexed too (the walk continues through the tail)', 'find-callers --resolved lists the caller',
    '$(BDS) expanded to 20.0''s root: its own source stays out', 'a folder Delphi 13''s library DB covers stays out', 'no fallback note when the key is installed',
    'the run says which Studio it read', 'exactly one note line', 'the note names requested and used', '--json summary carries the same facts',
    'the fallback closure has no library-only unit (as today)', 'Delphi 12: 23.0''s copy of uLibOnly', 'and not 20.0''s',
    '--target-compiler 13 on a 10.3 project: the Delphi 13 closure', 'ProjectVersion 20.5 = no ProjectVersion, byte for byte',
    'and it holds the project''s own unit (the comparison is not of two empties)', 'and no library-only unit',
    'no ProjectVersion: no library-path note', 'no ProjectVersion: the index still ran', 'ProjectVersion 14.4: no library-path note', 'ProjectVersion 14.4: the index still ran',
    'reconcile-project does not report uLibOnly MISSING', 'reconcile-project --json names the Studio it read', 'reconcile-project --json carries the fallback note',
    'unit-not-in-dpr does not flag the library-only unit', 'a dry run lists the same closure', 'before: not indexed', 'after the path change, no source touched: indexed',
    'and the caller that was already stored now resolves', 'a folder leaving the path keeps its rows until --rebuild (the documented files > walked state)', '--rebuild removes them',
    'the dry-run JSON names 20.0 for the 10.3 section', 'and 37.0 for the Delphi 13 section', 'the dry-run JSON carries the fallback note', '--all --jobs prints the section''s Studio',
    '--jobs: the 10.3 section indexed the library-only unit', '--jobs: the Delphi 13 section did not', 'rsvars.bat names it: the unit under its Lib folder is reached',
    'no rsvars.bat: PUBLIC\Documents\Embarcadero\Studio\<key> is the library root', 'control: with PUBLIC elsewhere the same project keeps the unit',
    'uLibOnly.pas is in the closure', 'and its own use uLibDeep.pas', 'and no temp-project path leaked into the closure',
    'next-line: foreign target, index exits 0', 'next-line: no exception reached the run', 'next-line: control, the real in-clause unit is indexed',
    'next-line: control, the library-only unit behind it is reached through the tail', 'next-line: check-unit does not die on the text', 'next-line: check-unit reached the compiler',
    'less-than: foreign target, index exits 0', 'less-than: no exception reached the run', 'less-than: control, the real in-clause unit is indexed',
    'less-than: control, the library-only unit behind it is reached through the tail', 'less-than: check-unit does not die on the text', 'less-than: check-unit reached the compiler',
    'bad library entries: index exits 0', 'each unusable entry is named, once, in a warning', 'a real path in double quotes is still used', 'and is not warned about',
    'an unexpanded macro is an absent folder, as ever, not a warning', 'a foreign-target closure writes nothing under the temp folder',
    'control: that closure did reach the library-only unit', 'the unit''s own folder wins over the tail', 'and the tail copy is not added beside it',
    'the project search path wins over the tail', 'and the tail copy stays out', 'a library-only unit named by the .dpr itself is reached', 'and through it its own use',
    'a project-relative reference is listed once']);
  TDUnitX.RegisterTestFixture(TDLT170iTargetBdsLibPathTest);

end.
