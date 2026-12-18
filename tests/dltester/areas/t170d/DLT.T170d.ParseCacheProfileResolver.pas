unit DLT.T170d.ParseCacheProfileResolver;

/// <summary>Twin of run_parsecache_profile_resolver_guard.ps1 (LSP C10 / A7-L): TAstParseCache consults a per-file profile resolver, so `lint &lt;file&gt; --json
/// --db proj\_D-RAG\App.sqlite` (no --project) parses a project unit under the project's active Debug config. Fixture: App.dproj with Config=Debug defining
/// MYFEATURE, uUnit.pas in the project holding garbage inside {$IFNDEF MYFEATURE}, uLoose.pas outside any project with the same body. Checks: the project
/// index builds; a) uUnit.pas has no parser-error; b) uLoose.pas has one (POSITIVE CONTROL); c) uUnit.pas with `--project --no-preprocess` has one (SETUP);
/// d) the with-statement stays on its original line.</summary>
/// <remarks>All 5 checks of the runner, one test case each (the ids are the runner's messages). Only a scratch folder is written; the project index is a
/// scratch DB. Category t170d.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_parsecache_profile_resolver_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t170d')]
  TDLT170dParseCacheProfileResolverTest = class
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
    procedure T1ProfileResolverCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  CDproj =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '    <PropertyGroup>'#10 +
    '        <ProjectGuid>{11111111-2222-3333-4444-555555555555}</ProjectGuid>'#10 +
    '        <Config Condition="''$(Config)''==''''">Debug</Config>'#10 +
    '        <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#10 +
    '        <MainSource>App.dpr</MainSource>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#10 +
    '        <CfgParent>Base</CfgParent>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">'#10 +
    '        <CfgParent>Base</CfgParent>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#10 +
    '        <DCC_Define>MYFEATURE;$(DCC_Define)</DCC_Define>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Cfg_2)''!=''''">'#10 +
    '    </PropertyGroup>'#10 +
    '    <ItemGroup>'#10 +
    '        <DCCReference Include="uUnit.pas"/>'#10 +
    '    </ItemGroup>'#10 +
    '</Project>'#10;

function NewBody(const pUnit: string): string;
begin
  Result:= string.Join(#10, ['unit ' + pUnit + ';', '', 'interface', '', 'function CurDir: string;', 'procedure Other(X: TObject);', '', 'implementation', '',
    'function CurDir: string;', 'begin', '{$IFNDEF MYFEATURE}', '  Result := := ) ;', '{$ENDIF}', '  Result := ''C:\'';', 'end;', '', 'procedure Other(X: TObject);',
    'begin', '  X.Free;', '  X := nil;', '', '', '', '', '  with X do Free;', 'end;', '', 'end.']) + #10;
end;

/// <summary>Start lines of the findings of one rule from `lint --json` (stdout only, as the runner's 2>$null).</summary>
function LintRule(const pExe, pDb, pFile, pRule: string; const pExtra: array of string): TArray<Integer>;
begin
  var Args: TArray<string>:= ['lint', pFile, '--json', '--db', pDb];
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLProcResult:= TDLProcess.Run(pExe, Args, '', CTimeoutMs);
  Result:= nil;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  if V = nil then
    Exit;
  try
    if V is TJSONArray then
      for var I: TJSONValue in TJSONArray(V) do
        if (I is TJSONObject) and (TJSONObject(I).GetValue<string>('rule', '') = pRule) then
          Result:= Result + [TJSONObject(I).GetValue<Integer>('start_line', 0)];
  finally
    V.Free;
  end;
end;

function JoinLines(const pLines: TArray<Integer>): string;
begin
  var S: TArray<string>:= nil;
  for var L: Integer in pLines do
    S:= S + [IntToStr(L)];
  Result:= string.Join(',', S);
end;

function HasLine(const pLines: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pLines do
    if L = pLine then
      Exit(True);
end;

procedure TDLT170dParseCacheProfileResolverTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1ProfileResolverCheck');
  var Work: string:= TDLWorkDir.New('pcres');
  try
    var Exe: string:= TT3.Exe;
    TDirectory.CreateDirectory(TPath.Combine(Work, 'proj\_D-RAG'));
    TDirectory.CreateDirectory(TPath.Combine(Work, 'other'));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Work, 'proj\App.dproj'), CDproj);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Work, 'proj\App.dpr'), 'program App;'#10'uses uUnit in ''uUnit.pas'';'#10'begin'#10'end.'#10);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Work, 'proj\uUnit.pas'), NewBody('uUnit'));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Work, 'other\uLoose.pas'), NewBody('uLoose'));
    var WithLine: Integer:= 0;
    var Ls: TArray<string>:= TFile.ReadAllText(TPath.Combine(Work, 'proj\uUnit.pas')).Split([#10]);
    for var I: Integer:= 0 to High(Ls) do
      if Ls[I].Contains('with X do Free') then
      begin
        WithLine:= I + 1;
        Break;
      end;
    var Db: string:= TPath.Combine(Work, 'proj\_D-RAG\App.sqlite');
    var Idx: TDLProcResult:= TDLProcess.Run(Exe, ['index', '--project', TPath.Combine(Work, 'proj\App.dproj'), '--db', Db], '', CTimeoutMs);
    var Files: Integer:= 0;
    var M: TMatch:= TRegEx.Match(Idx.Both, 'Files:\s*(\d+)', [roIgnoreCase]);
    if M.Success then
      Files:= StrToInt(M.Groups[1].Value);
    FRec.Add('SETUP project index built', Files >= 2, 'files=' + IntToStr(Files));
    var A: TArray<Integer>:= LintRule(Exe, Db, TPath.Combine(Work, 'proj\uUnit.pas'), 'parser-error', []);
    FRec.Add('a uUnit.pas: 0 parser-error (active Debug config)', Length(A) = 0, 'lines=' + JoinLines(A));
    var B: TArray<Integer>:= LintRule(Exe, Db, TPath.Combine(Work, 'other\uLoose.pas'), 'parser-error', []);
    FRec.Add('b uLoose.pas: >= 1 parser-error (POSITIVE CONTROL)', Length(B) >= 1, 'lines=' + JoinLines(B));
    var C: TArray<Integer>:= LintRule(Exe, Db, TPath.Combine(Work, 'proj\uUnit.pas'), 'parser-error',
      ['--project', TPath.Combine(Work, 'proj\App.dproj'), '--no-preprocess']);
    FRec.Add('c --no-preprocess: >= 1 parser-error (SETUP)', Length(C) >= 1, 'lines=' + JoinLines(C));
    var D: TArray<Integer>:= LintRule(Exe, Db, TPath.Combine(Work, 'proj\uUnit.pas'), 'with-statement', []);
    FRec.Add('d with-statement on line ' + IntToStr(WithLine), HasLine(D, WithLine), 'lines=' + JoinLines(D));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170dParseCacheProfileResolverTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170dParseCacheProfileResolverTest.T1ProfileResolverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ProfileResolverCheck', ['SETUP project index built', 'a uUnit.pas: 0 parser-error (active Debug config)',
    'b uLoose.pas: >= 1 parser-error (POSITIVE CONTROL)', 'c --no-preprocess: >= 1 parser-error (SETUP)', 'd with-statement on line 26']);
  TDUnitX.RegisterTestFixture(TDLT170dParseCacheProfileResolverTest);

end.