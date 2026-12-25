unit DLT.V260fpfix263.Kit;

/// <summary>Shared fixture steps of area v260fpfix263: write a source, index a project, run one rule.</summary>

interface

uses
  System.SysUtils;

type
  /// <summary>Raised when a fixture project cannot be indexed.</summary>
  EFixtureSetup = class(Exception);

  /// <summary>One scratch folder with fixture projects and their indexes.</summary>
  TFixtureKit = class
  strict private
    FRoot: string;
  public
    /// <summary>Constructor: makes the scratch folder.</summary>
    constructor Create;
    /// <summary>Deletes the scratch folder.</summary>
    destructor Destroy; override;
    /// <summary>Full path of a file of the scratch folder.</summary>
    /// <param name="pRelative">Path below the folder.</param>
    /// <returns>The full path.</returns>
    function Path(const pRelative: string): string;
    /// <summary>Writes a source (ASCII, CRLF), making its folder.</summary>
    /// <param name="pRelative">Path below the folder.</param>
    /// <param name="pLines">The lines.</param>
    procedure Put(const pRelative: string; const pLines: array of string);
    /// <summary>Writes a .dproj that names pMainSource.</summary>
    /// <param name="pRelative">Path below the folder.</param>
    /// <param name="pMainSource">The .dpr / .dpk beside it.</param>
    procedure PutProject(const pRelative, pMainSource: string);
    /// <summary>Indexes a project into db\pName.sqlite.</summary>
    /// <param name="pProject">The .dproj, below the folder.</param>
    /// <param name="pName">Base name of the index.</param>
    /// <exception cref="EFixtureSetup">The run left no index.</exception>
    procedure Index(const pProject, pName: string);
    /// <summary>The messages lint-all reports for one rule, one per line.</summary>
    /// <param name="pName">Base name of the index.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The messages; empty when there is none.</returns>
    /// <exception cref="EFixtureSetup">The run failed or printed no finding list.</exception>
    function Messages(const pName, pRule: string): string;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';  // dl:ok hardcoded-absolute-path@3270 -- REVIEWED 2026-12-24 FPFIX26-3: the platform library DB lives at this fixed machine path; read only
  STEP_TIMEOUT_MS = 300000;
  EXIT_FINDINGS = 1; { lint-all: 0 = no finding, 1 = findings }
  MSG_LEN = 900;

constructor TFixtureKit.Create;
begin
  inherited Create;
  FRoot:= TDLWorkDir.New('v260fpfix263');
end;

destructor TFixtureKit.Destroy;
begin
  if FRoot <> '' then TDLWorkDir.Drop(FRoot);
  inherited Destroy;
end;

function TFixtureKit.Path(const pRelative: string): string;
begin
  Result:= TPath.Combine(FRoot, pRelative);
end;

procedure TFixtureKit.Put(const pRelative: string; const pLines: array of string);
begin
  TDirectory.CreateDirectory(ExtractFileDir(Path(pRelative)));
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    for var L: string in pLines do Text.Append(L).Append(#10);
    TDLWorkDir.WriteAsciiCrlf(Path(pRelative), Text.ToString);
  finally
    Text.Free;
  end;
end;

procedure TFixtureKit.PutProject(const pRelative, pMainSource: string);
begin
  Put(pRelative, ['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '  <PropertyGroup>',
    '    <MainSource>' + pMainSource + '</MainSource>', '    <Platform>Win32</Platform>', '  </PropertyGroup>', '</Project>']);
end;

procedure TFixtureKit.Index(const pProject, pName: string);
begin
  TDirectory.CreateDirectory(Path('db'));
  var Db: string:= Path('db\' + pName + '.sqlite');
  var Run: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Path(pProject), '--db', Db], '', STEP_TIMEOUT_MS);
  if (Run.ExitCode <> 0) or not TFile.Exists(Db) then
    raise EFixtureSetup.CreateFmt('index %s exit %d: %s', [pName, Run.ExitCode, Copy(Run.Both, 1, MSG_LEN)]);
end;

function TFixtureKit.Messages(const pName, pRule: string): string;
begin
  var Run: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['lint-all', '--db', Path('db\' + pName + '.sqlite'),
    '--library-db', LIBRARY_DB, '--no-reindex', '--rule', pRule, '--json'], '', STEP_TIMEOUT_MS);
  if (Run.ExitCode < 0) or (Run.ExitCode > EXIT_FINDINGS) then
    raise EFixtureSetup.CreateFmt('lint-all %s exit %d: %s', [pName, Run.ExitCode, Copy(Run.Both, 1, MSG_LEN)]);
  var Text: TStringBuilder:= TStringBuilder.Create;
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(Run.StdOut);
  try
    if Json is not TJSONArray then
      raise EFixtureSetup.CreateFmt('lint-all %s printed no array: %s', [pName, Copy(Run.Both, 1, MSG_LEN)]);
    for var Item: TJSONValue in TJSONArray(Json) do
      Text.Append(Item.GetValue<string>('message', '')).Append(#10);
    Result:= Text.ToString;
  finally
    Json.Free;
    Text.Free;
  end;
end;

end.
