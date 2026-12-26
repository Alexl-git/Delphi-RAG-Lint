unit DRagLint.CLI.DocExamples;

/// <summary>The command line side of DRagLint.Doc.ExampleCheck: the rule doc-example-does-not-compile of lint-all, and
/// `document --check-examples`.</summary>

interface

uses
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.CLI.Common;

/// <summary>Compiles the checked examples of the files of a lint-all run.</summary>
/// <param name="pArgs">The run's arguments (--platform, and how a note is printed).</param>
/// <param name="pStore">The project index.</param>
/// <param name="pFiles">The files the run reports on.</param>
/// <param name="pProject">The .dproj the examples are compiled against; '' = none is known.</param>
/// <returns>The findings. Without a project or a compiler there are none, and the run says why.</returns>
/// <remarks>One compile for each unit with a checked example, one more for each example that fails.</remarks>
function DocExampleFindings(const pArgs: TArgs; const pStore: ISymbolStore; const pFiles: TArray<string>; const pProject: string): TArray<TLintFinding>;

/// <summary>Runs `document --check-examples` with --qname, --unit or --project.</summary>
/// <param name="pArgs">The arguments of the verb.</param>
/// <param name="pProject">The .dproj the examples are compiled against; '' = none is known.</param>
/// <returns>0 = every checked example compiles; 1 = one does not, one could not be judged, or the index cannot be read;
/// 2 = wrong use, no index, no project or no compiler.</returns>
function DoCheckExamples(const pArgs: TArgs; const pProject: string): Integer;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding,
  DRagLint.Core.JsonFile,
  DRagLint.Doc.ExampleCheck,  // dl:ok uses-global-census@ec5b -- the id of the rule belongs to the check
  DRagLint.Project.DefineProfile,
  DRagLint.Refactor.CompileGate,
  DRagLint.CLI.Support;

const
  EXIT_FOUND = 1;
  EXIT_USAGE = 2;
  WORK_PREFIX = 'draglint_example_';
  GUID_CHARS = 8;
  NO_COMPILER = 'no Delphi compiler was found (RAD Studio is not installed, or its folder is unknown)';
  NO_PROJECT = 'no project is known for this index: give --project <file.dproj>';
  WRITES_NOTHING = '--check-examples writes no source file: leave %s out';

{ '' when the examples can be compiled }
function Hindrance(const pProject: string): string;
begin
  Result:= if pProject = '' then NO_PROJECT else if not CompilerAvailable then NO_COMPILER else '';
end;

type
  { the work folder and the build settings of one run }
  TExampleRun = class
  strict private
    FFolder: string;
    FCompile: TExampleCompile;
  public
    Report: TExampleReport;
    constructor Create(const pArgs: TArgs; const pProject: string);
    destructor Destroy; override;
    procedure Check(const pStore: ISymbolStore; const pFile: string; const pSymbols: TArray<TSymbol>);
  end;

constructor TExampleRun.Create(const pArgs: TArgs; const pProject: string);
begin
  inherited Create;
  var Temp:= TPath.GetTempPath;
  SweepDeadOwnerDirs(Temp, WORK_PREFIX);
  FFolder:= TPath.Combine(Temp, Format('%s%d_%s', [WORK_PREFIX, GetCurrentProcessId, Copy(TGUID.NewGuid.ToString, 2, GUID_CHARS)]));
  CreateFolderIfMissing(FFolder);
  var Build:= ResolveActiveBuild(pProject, pArgs.CheckPlatform, '', True);
  FCompile:=
    function(const pUnitPath, pFolder: string): TArray<TCompilerFinding>
    begin
      Result:= CompileUnitInContext(pUnitPath, pProject, Build.Platform, pFolder, string.Join(';', Build.Profile.Defines)).Findings;
    end;
end;

destructor TExampleRun.Destroy;
begin
  DropCheckUnitWorkDir;
  if TDirectory.Exists(FFolder) then
    try
      TDirectory.Delete(FFolder, True);
    except
      { a file the compiler still holds; the next run removes the folder }
      on E: EInOutError do
        TraceLintChecker('example folder kept: ' + E.Message);
    end;
  inherited Destroy;
end;

procedure TExampleRun.Check(const pStore: ISymbolStore; const pFile: string; const pSymbols: TArray<TSymbol>);
begin
  if not TFile.Exists(pFile) then
    Exit;
  var Changed: Boolean;
  var Examples:= CheckedExamples(pStore, pSymbols, ReadSourceFileLines(pFile), Changed);
  if Changed then
    Report.NotChecked:= Report.NotChecked + [ExtractFileName(pFile) + ': examples not checked: the file changed after it was indexed'];
  CheckExamplesOfUnit(pFile, Examples, FFolder, FCompile, Report);
end;

function DocExampleFindings(const pArgs: TArgs; const pStore: ISymbolStore; const pFiles: TArray<string>; const pProject: string): TArray<TLintFinding>;
begin
  Result:= nil;
  var Why:= Hindrance(pProject);
  if Why <> '' then
  begin
    EmitStatusLine(pArgs, Format('lint-all: note: %s not run: %s', [RULE_DOC_EXAMPLE, Why]));
    Exit;
  end;
  var Run:= TExampleRun.Create(pArgs, pProject);
  try
    for var F in pFiles do
      Run.Check(pStore, F, pStore.FindSymbolsByFile(F));
    for var Line in Run.Report.NotChecked do
      EmitStatusLine(pArgs, Format('lint-all: note: %s: %s', [RULE_DOC_EXAMPLE, Line]));
    EmitStatusLine(pArgs, Format('lint-all: note: %s: %d example(s) checked', [RULE_DOC_EXAMPLE, Run.Report.Checked]));
    Result:= Run.Report.Findings;
  finally
    Run.Free;
  end;
end;

function Usage(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'document: ' + pWhy);
  Writeln(ErrOutput, 'usage: drag-lint document --check-examples (--qname X | --unit F | --project P) [--platform <p>] [--json] [--db PATH]');
  Result:= EXIT_USAGE;
end;

{ '' when no flag of the run asks for a change of the source }
function WritingFlag(const pArgs: TArgs): string;
begin
  Result:= if pArgs.Apply then '--apply' else if pArgs.DocStrip then '--strip' else if pArgs.DocStubs then '--stubs' else if pArgs.DocOnlyStale then '--only-stale' else '';
end;

procedure PrintJson(const pReport: TExampleReport);
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('checked', TJSONNumber.Create(pReport.Checked));
    var Rows:= TJSONArray.Create;
    Root.AddPair('findings', Rows);
    for var F in pReport.Findings do
    begin
      var Row:= TJSONObject.Create;
      Rows.AddElement(Row);
      Row.AddPair('rule', F.RuleId);
      Row.AddPair('severity', F.Severity);
      Row.AddPair('file', F.FilePath);
      Row.AddPair('start_line', TJSONNumber.Create(F.StartLine));
      Row.AddPair('symbol', F.SymbolName);
      Row.AddPair('message', F.Message);
    end;
    var Notes:= TJSONArray.Create;
    Root.AddPair('not_checked', Notes);
    for var N in pReport.NotChecked do
      Notes.Add(N);
    Writeln(JsonDocText(Root));
  finally
    Root.Free;
  end;
end;

procedure PrintText(const pReport: TExampleReport);
begin
  for var F in pReport.Findings do
    Writeln(Format('%s:%d:%d  [%s] %s: %s', [F.FilePath, F.StartLine, F.StartCol, F.Severity, F.RuleId, F.Message]));
  for var N in pReport.NotChecked do
    Writeln('note: ' + N);
  Writeln(Format('document: %d example(s) checked, %d do not compile', [pReport.Checked, Length(pReport.Findings)]));
end;

{ the declarations of the scope go through pRun; '' or what is wrong with the scope }
function CheckScope(const pArgs: TArgs; const pStore: ISymbolStore; pRun: TExampleRun; out pExit: Integer): string;
begin
  Result:= '';
  pExit:= 0;
  if pArgs.QName <> '' then
  begin
    var Symbols:= pStore.FindSymbolsByQualifiedName(pArgs.QName);
    if Length(Symbols) = 0 then
    begin
      pExit:= EXIT_FOUND;
      Exit('symbol not found: ' + pArgs.QName);
    end;
    { overloads can stand in one file: one call for each file }
    var Done: TArray<string>:= [];
    for var S in Symbols do
    begin
      var Path:= pStore.GetFilePath(S.FileId);
      if MatchText(Path, Done) then
        Continue;
      Done:= Done + [Path];
      var Here: TArray<TSymbol>:= [];
      for var Other in Symbols do
        if Other.FileId = S.FileId then
          Here:= Here + [Other];
      pRun.Check(pStore, Path, Here);
    end;
    Exit;
  end;
  if pArgs.DocUnit <> '' then
  begin
    var Path:= TPath.GetFullPath(pArgs.DocUnit);
    var Symbols:= pStore.FindSymbolsByFile(Path);
    if Length(Symbols) = 0 then
    begin
      pExit:= EXIT_USAGE;
      Exit('no such unit in the index: ' + Path);
    end;
    pRun.Check(pStore, Path, Symbols);
    Exit;
  end;
  for var Id in pStore.GetAllFileIds do
  begin
    var Path:= pStore.GetFilePath(Id);
    if MatchText(ExtractFileExt(Path), ['.pas', '.dpr', '.dpk']) then
      pRun.Check(pStore, Path, pStore.FindSymbolsByFile(Path));
  end;
end;

{ '' or why the run cannot start }
function WrongUse(const pArgs: TArgs; const pProject: string): string;
begin
  Result:= '';
  if WritingFlag(pArgs) <> '' then
    Result:= Format(WRITES_NOTHING, [WritingFlag(pArgs)])
  else if (pArgs.QName = '') and (pArgs.DocUnit = '') and (pArgs.ProjectPath = '') then
    Result:= '--check-examples needs --qname, --unit or --project'
  else if not TFile.Exists(pArgs.DbPath) then
    Result:= 'no index at ' + pArgs.DbPath
  else if Hindrance(pProject) <> '' then
    Result:= 'the examples are not checked: ' + Hindrance(pProject);
end;

function DoCheckExamples(const pArgs: TArgs; const pProject: string): Integer;
begin
  var Why:= WrongUse(pArgs, pProject);
  if Why <> '' then
    Exit(Usage(Why));
  var Ok: Boolean;
  var Store:= OpenReadOnlyStore(pArgs.DbPath, Ok);
  if not Ok then
    Exit(EXIT_FOUND);
  var Run:= TExampleRun.Create(pArgs, pProject);
  try
    var Error:= CheckScope(pArgs, Store, Run, Result);
    if Error <> '' then
    begin
      Writeln(ErrOutput, 'document: ' + Error);
      Exit;
    end;
    if pArgs.AsJson then
      PrintJson(Run.Report)
    else
      PrintText(Run.Report);
    Result:= if (Length(Run.Report.Findings) > 0) or (Length(Run.Report.NotChecked) > 0) then EXIT_FOUND else 0;
  finally
    Run.Free;
  end;
end;

end.