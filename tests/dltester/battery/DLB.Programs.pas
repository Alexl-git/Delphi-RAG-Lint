unit DLB.Programs;

/// <summary>The window programs of this repo that tests start: where each one lies, which batch file builds it, when it must be built again.</summary>
/// <remarks>DLB.Prepare builds them once before the shards start; DLT.T4e.BuiltExes gives them to a test. One list, so both agree on what is stale. Stateless.</remarks>

interface

type
  /// <summary>A program built by a batch file in build\, with EurekaLog when that is wanted.</summary>
  TDLBProgram = record
    /// <summary>File name.</summary>
    Name: string;
    /// <summary>The exe, below the repo root.</summary>
    Exe: string;
    /// <summary>The batch file or the .dproj (Win64 Debug), below the repo root.</summary>
    Bat: string;
    /// <summary>Environment variable: 1 = prepare has built the exe, so nobody builds it again. The batch file reads it too. '' = no test builds the
    /// exe itself, and it carries no EurekaLog.</summary>
    Flag: string;
    /// <summary>The line the batch file ends with after a good build.</summary>
    Done: string;
    /// <summary>Folders with the sources, below the repo root.</summary>
    Sources: TArray<string>;
    /// <summary>dl-console.exe, Win64 Debug.</summary>
    /// <returns>The program.</returns>
    class function Console: TDLBProgram; static;
    /// <summary>drag-lint-view.exe, Win64 Debug.</summary>
    /// <returns>The program.</returns>
    class function ViewHost: TDLBProgram; static;
    /// <summary>The other window programs: settings, project setup, rule editor, field repository, link handler.</summary>
    /// <param name="pDevExpress">False leaves out the field repository editor with the DevExpress grid.</param>
    /// <returns>The programs; Flag is empty.</returns>
    class function Tools(pDevExpress: Boolean): TArray<TDLBProgram>; static;
    /// <summary>Whether a build of these programs uses EurekaLog, by the rule of the batch files.</summary>
    /// <returns>DL_EUREKALOG=1, or DL_EUREKALOG not set and ecc32.exe installed.</returns>
    class function WantsEurekaLog: Boolean; static;
    /// <summary>The full path of the exe.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>The path.</returns>
    function Path(const pRepo: string): string;
    /// <summary>Whether prepare has built the exe in this run.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>True when Flag is 1 and the exe exists.</returns>
    function Prebuilt(const pRepo: string): Boolean;
    /// <summary>Why the exe may not be used.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>The reason: missing, older than a source, or without its EurekaLog options (a build that was cut off before ecc32; such an exe stops
    /// at a modal box). '' = usable.</returns>
    function Stale(const pRepo: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DLB.Build,
  DLB.Engine;

const
  EL_VAR = 'DL_EUREKALOG';
  SOURCE_EXTS: array[0..5] of string = ('.pas', '.dpr', '.inc', '.dfm', '.res', '.rc');

class function TDLBProgram.Console: TDLBProgram;
begin
  Result.Name:= 'dl-console.exe';
  Result.Exe:= 'src\tools\dl-console\Win64\Debug\dl-console.exe';
  Result.Bat:= 'build\build_dl_console.bat';
  Result.Flag:= 'DL_CONSOLE_PREBUILT';
  Result.Done:= 'OK: built Win64 Debug dl-console.exe';
  Result.Sources:= ['src\tools\dl-console', 'src\delphi-plugin', 'src\common', 'src\core'];
end;

class function TDLBProgram.ViewHost: TDLBProgram;
begin
  Result.Name:= 'drag-lint-view.exe';
  Result.Exe:= 'src\tools\view-host\Win64\Debug\drag-lint-view.exe';
  Result.Bat:= 'build\build_view_host.bat';
  Result.Flag:= 'DL_VIEW_HOST_PREBUILT';
  Result.Done:= 'OK: built Win64 drag-lint-view.exe';
  Result.Sources:= ['src\tools\view-host', 'src\common', 'src\core'];
end;

class function TDLBProgram.Tools(pDevExpress: Boolean): TArray<TDLBProgram>;

  function Tool(const pExe, pBat: string; const pSources: array of string): TDLBProgram;
  begin
    Result:= Default(TDLBProgram);
    Result.Name:= ExtractFileName(pExe);
    Result.Exe:= pExe;
    Result.Bat:= pBat;
    Result.Sources:= ['src\common', 'src\core'];
    for var S: string in pSources do Result.Sources:= Result.Sources + [S];
  end;

const
  FIELD_REPO = 'src\tools\field-repo';
begin
  Result:= [
    Tool('src\config\Win64\Debug\drag-lint-config.exe', 'src\config\drag-lint-config.dproj', ['src\config']),
    Tool('src\tools\project-setup\dl-project-setup.exe', 'src\tools\project-setup\build.bat', ['src\tools\project-setup']),
    Tool('src\tools\convrules-editor\ConvRulesEditor.exe', 'build\_build_convrules_editor_local.bat', ['src\tools\convrules-editor']),
    Tool('src\tools\uri-handler\Win64\Debug\drag-lint-open.exe', 'src\tools\uri-handler\drag-lint-open.dproj', ['src\tools\uri-handler']),
    Tool(FIELD_REPO + '\dl-field-repo-std.exe', 'build\_build_field_repo_std_local.bat', [FIELD_REPO, 'src\sql'])];
  if pDevExpress then Result:= Result + [Tool(FIELD_REPO + '\dl-field-repo.exe', 'build\_build_field_repo_local.bat', [FIELD_REPO, 'src\sql'])];
end;

class function TDLBProgram.WantsEurekaLog: Boolean;
begin
  var V: string:= GetEnvironmentVariable(EL_VAR);
  Result:= (V = '1') or ((V = '') and TFile.Exists(TPath.Combine(TDLBBuildOptions.Defaults('').EurekaLogDir, 'Bin64\ecc32.exe')));
end;

function TDLBProgram.Path(const pRepo: string): string;
begin
  Result:= TPath.Combine(pRepo, Exe);
end;

function TDLBProgram.Prebuilt(const pRepo: string): Boolean;
begin
  Result:= (GetEnvironmentVariable(Flag) = '1') and TFile.Exists(Path(pRepo));
end;

function TDLBProgram.Stale(const pRepo: string): string;
begin
  var Built: string:= Path(pRepo);
  if not TFile.Exists(Built) then Exit(Name + ' is missing');
  var Time: TDateTime:= TFile.GetLastWriteTimeUtc(Built);
  var Files: TArray<string>:= [TPath.Combine(pRepo, Bat)];
  for var D: string in Sources do
    if TDirectory.Exists(TPath.Combine(pRepo, D)) then
      for var F: string in TDirectory.GetFiles(TPath.Combine(pRepo, D), '*', TSearchOption.soAllDirectories) do
        if MatchText(ExtractFileExt(F), SOURCE_EXTS) then Files:= Files + [F];
  for var F: string in Files do
    if TFile.Exists(F) and (TFile.GetLastWriteTimeUtc(F) > Time) then Exit(Format('%s is older than %s', [Name, F]));
  Result:= if (Flag <> '') and WantsEurekaLog and not TDLBEngine.HasEurekaLogOptions(Built) then Name + ' has no EurekaLog options (its build was cut off)' else '';
end;

end.