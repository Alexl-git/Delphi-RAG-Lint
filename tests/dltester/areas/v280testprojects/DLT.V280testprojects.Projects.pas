unit DLT.V280testprojects.Projects;

/// <summary>Guard: every test project in the repository compiles, or NOT-BUILT.tsv in this area says why not.</summary>
/// <remarks>A test project is a tracked .dpr / .dpk below a folder named tests, without fixture data (folders fixtures, areas,
/// tests\lint, tests\lint-project) and without DLTester1 itself (running it proves it built). "Compiles" = dcc64 with every
/// source folder of the repository on the unit path: the guard is about code that rotted (a removed unit, a changed
/// signature), not about an incomplete uses clause. Category v280testprojects.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>The outcome of one compile.</summary>
  TTPBuild = record
    /// <summary>Repository path with forward slashes, as git prints it.</summary>
    Project: string;
    /// <summary>True when dcc64 ended with exit code 0.</summary>
    Ok: Boolean;
    /// <summary>The first error line of a failed compile.</summary>
    Error: string;
  end;

  /// <summary>The test-project guard.</summary>
  [TestFixture]
  [Category('v280testprojects')]
  TDLTV280TestProjects = class
  strict private
    FBuilds: TArray<TTPBuild>;
    FListed: TDictionary<string, string>;
  public
    /// <summary>Compiles every test project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the list.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The discovery sees the projects; a filter that matched nothing would make the other tests empty.</summary>
    [Test] procedure DiscoveryFindsTheTestProjects;
    /// <summary>No test project fails to compile unless it is listed.</summary>
    [Test] procedure EveryTestProjectBuildsOrIsListed;
    /// <summary>A list line names an existing test project that still fails, and gives a reason.</summary>
    [Test] procedure EveryListedLineIsStillTrue;
    /// <summary>Negative control: a broken project that is not listed is reported, a good one is not.</summary>
    [Test] procedure AnUnlistedBrokenProjectIsReported;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.SyncObjs,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  DCC64 = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\dcc64.exe';
  NAMESPACES = '-NSSystem;System.Win;Winapi;Vcl;Data;Xml';
  LIST_FILE = 'tests\dltester\areas\v280testprojects\NOT-BUILT.tsv';
  WORKERS = 4;
  COMPILE_TIMEOUT_MS = 300000;
  MIN_PROJECTS = 100;

function IsTestProject(const pPath: string): Boolean;
begin
  var P: string:= '/' + pPath.ToLower;
  var Fixture: Boolean:= P.Contains('/fixtures/') or P.Contains('/areas/') or P.StartsWith('/tests/lint/') or P.StartsWith('/tests/lint-project/');
  Result:= P.Contains('/tests/') and not Fixture and (P <> '/tests/dltester/dltester1.dpr');
end;

function TestProjects: TArray<string>;
begin
  Result:= nil;
  var R: TDLProcResult:= TDLProcess.Run('git.exe', ['-C', TDLPaths.RepoRoot, 'ls-files', '*.dpr', '*.dpk'], '');
  Assert.AreEqual(0, R.ExitCode, 'git ls-files: ' + R.Both);
  for var Line: string in R.StdOut.Split([#10]) do
    if IsTestProject(Line.Trim) then Result:= Result + [Line.Trim];
end;

{ Every folder with a Pascal unit below src and the tree-sitter binding, plus the harness units DLBattery shares. }
function UnitPath: string;
begin
  var Dirs: TStringList:= TStringList.Create;
  try
    Dirs.Sorted:= True;
    Dirs.Duplicates:= dupIgnore;
    for var Root: string in ['src', 'third_party\delphi-tree-sitter'] do
      for var F: string in TDirectory.GetFiles(TDLPaths.Repo(Root), '*.pas', TSearchOption.soAllDirectories) do
        if not F.Contains('\VCLDemo\') then Dirs.Add(ExtractFileDir(F));
    Dirs.Add(TDLPaths.Repo('tests\dltester\common'));
    Result:= string.Join(';', Dirs.ToStringArray);
  finally
    Dirs.Free;
  end;
end;

{ One compile; every output goes to pOut, so nothing is written beside a source. }
function Compile(const pFile, pUnits, pOut: string): TTPBuild;
begin
  Result:= Default(TTPBuild);
  TDirectory.CreateDirectory(pOut);
  var R: TDLProcResult:= TDLProcess.Run(DCC64, ['-B', '-Q', NAMESPACES, '-U' + pUnits, '-I' + pUnits, '-R' + pUnits, '-NU' + pOut, '-N0' + pOut,
    '-E' + pOut, '-LE' + pOut, '-LN' + pOut, '-NO' + pOut, '-NH' + pOut, '-NB' + pOut, ExtractFileName(pFile)], ExtractFileDir(pFile), COMPILE_TIMEOUT_MS);
  Result.Ok:= R.ExitCode = 0;
  if Result.Ok then Exit;
  Result.Error:= Format('exit code %d', [R.ExitCode]);
  for var Line: string in R.Both.Split([#10]) do
    if Line.Contains(' Fatal: ') or Line.Contains(' Error: ') then
    begin
      Result.Error:= Line.Trim;
      Break;
    end;
end;

function CompileAll(const pProjects: TArray<string>; const pWork: string): TArray<TTPBuild>;
begin
  var Builds: TArray<TTPBuild>;
  SetLength(Builds, Length(pProjects));
  var Units: string:= UnitPath;
  var Next: Integer:= -1;
  var Threads: TArray<TThread>:= nil;
  var Work: TProc:= procedure
    begin
      var I: Integer:= TInterlocked.Increment(Next);
      while I <= High(pProjects) do
      begin
        try
          Builds[I]:= Compile(TDLPaths.Repo(pProjects[I].Replace('/', '\')), Units, TPath.Combine(pWork, IntToStr(I)));
        except
          on E: Exception do Builds[I].Error:= E.ClassName + ': ' + E.Message;  // Ok stays False: reported, not lost with the thread
        end;
        Builds[I].Project:= pProjects[I];
        I:= TInterlocked.Increment(Next);
      end;
    end;
  try
    for var N: Integer:= 1 to WORKERS do
    begin
      var T: TThread:= TThread.CreateAnonymousThread(Work);
      T.FreeOnTerminate:= False;
      Threads:= Threads + [T];
      T.Start;
    end;
  finally
    for var T: TThread in Threads do
    begin
      T.WaitFor;
      T.Free;
    end;
  end;
  Result:= Builds;
end;

{ The failed builds nobody listed, one line each; '' = none. }
function Unlisted(const pBuilds: TArray<TTPBuild>; const pListed: TDictionary<string, string>): string;
begin
  Result:= '';
  for var B: TTPBuild in pBuilds do
    if not B.Ok and not pListed.ContainsKey(B.Project) then Result:= Result + sLineBreak + B.Project + ': ' + B.Error;
end;

procedure TDLTV280TestProjects.SetupFixture;
begin
  FListed:= TDictionary<string, string>.Create;
  var Name: string:= TDLPaths.Repo(LIST_FILE);
  if TFile.Exists(Name) then
    for var Line: string in TFile.ReadAllLines(Name) do
      if (Line.Trim <> '') and not Line.StartsWith('#') then
      begin
        var Parts: TArray<string>:= Line.Split([#9]);
        FListed.AddOrSetValue(Parts[0].Trim, if Length(Parts) > 1 then Parts[1].Trim else '');
      end;
  FBuilds:= CompileAll(TestProjects, TDLTemp.NewTestDir('v280testprojects', 'all'));
end;

procedure TDLTV280TestProjects.TearDownFixture;
begin
  FreeAndNil(FListed);
end;

procedure TDLTV280TestProjects.DiscoveryFindsTheTestProjects;
begin
  Assert.IsTrue(Length(FBuilds) >= MIN_PROJECTS, Format('only %d test projects found', [Length(FBuilds)]));
end;

procedure TDLTV280TestProjects.EveryTestProjectBuildsOrIsListed;
begin
  var Bad: string:= Unlisted(FBuilds, FListed);
  Assert.IsTrue(Bad = '', 'these test projects do not build and are not in ' + LIST_FILE + ':' + Bad);
end;

procedure TDLTV280TestProjects.EveryListedLineIsStillTrue;
begin
  var Bad: TArray<string>:= nil;
  for var Pair: TPair<string, string> in FListed do
  begin
    var Found: Boolean:= False;
    for var B: TTPBuild in FBuilds do
      if B.Project = Pair.Key then
      begin
        Found:= True;
        if B.Ok then Bad:= Bad + [Pair.Key + ': builds now, remove the line'];
      end;
    if not Found then Bad:= Bad + [Pair.Key + ': no such test project'];
    if Pair.Value = '' then Bad:= Bad + [Pair.Key + ': no reason'];
  end;
  Assert.IsTrue(Length(Bad) = 0, LIST_FILE + ' is out of date: ' + string.Join(sLineBreak, Bad));
end;

procedure TDLTV280TestProjects.AnUnlistedBrokenProjectIsReported;
begin
  var Dir: string:= TDLTemp.NewTestDir('v280testprojects', 'control');
  TFile.WriteAllText(TPath.Combine(Dir, 'Good.dpr'), 'program Good; begin end.', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'Broken.dpr'), 'program Broken; uses NoSuchUnit280; begin end.', TEncoding.ASCII);
  var Builds: TArray<TTPBuild>:= nil;
  for var Name: string in ['Good', 'Broken'] do
  begin
    var B: TTPBuild:= Compile(TPath.Combine(Dir, Name + '.dpr'), UnitPath, TPath.Combine(Dir, 'out' + Name));
    B.Project:= Name;
    Builds:= Builds + [B];
  end;
  var Bad: string:= Unlisted(Builds, FListed);
  Assert.Contains(Bad, 'Broken:');
  Assert.Contains(Bad, 'F2613');
  Assert.DoesNotContain(Bad, 'Good:');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280TestProjects);

end.
