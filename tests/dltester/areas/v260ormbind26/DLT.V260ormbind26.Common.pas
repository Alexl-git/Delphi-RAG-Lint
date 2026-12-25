unit DLT.V260ormbind26.Common;

/// <summary>Shared helper of the areas v260ormbind26, v260ormdur26 and v260orminst26: a scratch repository seeded from a
/// fixture script, the generator runs over it, and dcc64 of a fixture program against the generated units.</summary>
/// <remarks>The engine is TT3.Exe (DLTESTER_ENGINE_EXE). The ORM base units are read from the project folder the 2.5 ORM
/// areas use; dcu and exe go to a work folder.</remarks>

interface

uses
  System.SysUtils, DLT.Process, DLT.T2c4.Common;

const
  /// <summary>The areas folder, relative to the repository root.</summary>
  BIND_AREAS = 'tests\dltester\areas\';
  /// <summary>The option under test.</summary>
  OPT_BIND = '--domain-bind';
  /// <summary>Longest part of an engine log a message shows.</summary>
  MSG_LEN = 700;

type
  /// <summary>Raised when an engine step of a fixture setup fails.</summary>
  EOrmBind26Setup = class(Exception);

  /// <summary>One scratch folder: repository r.dlrepo, units below &lt;dir&gt;\orm, \srv and \cli.</summary>
  /// <remarks>Owns the scratch folder; Destroy deletes it.</remarks>
  TBindRig = class
  strict private
    FFx: TC4Fx;
  public
    /// <summary>The scratch repository file.</summary>
    /// <returns>Its full path.</returns>
    function Repo: string;
    /// <summary>Creates the folder, copies the area's fixture files and seeds r.dlrepo from pScript.</summary>
    /// <param name="pTag">Name of the scratch folder.</param>
    /// <param name="pArea">Area whose fixture folder is copied.</param>
    /// <param name="pScript">DDL file in that fixture folder.</param>
    /// <exception cref="EOrmBind26Setup">repo init or repo seed-fb failed.</exception>
    constructor Create(const pTag, pArea, pScript: string);
    /// <summary>Deletes the scratch folder.</summary>
    destructor Destroy; override;
    /// <summary>gen-orm and gen-dataservice of every table into pDir, both with pExtra appended.</summary>
    /// <param name="pDir">Output folder below the scratch folder.</param>
    /// <param name="pExtra">Switches appended to the command line.</param>
    /// <exception cref="EOrmBind26Setup">A run ended with an exit code other than 0.</exception>
    procedure Generate(const pDir: string; const pExtra: TArray<string>);
    /// <summary>update-orm over pDir with pExtra appended; the caller judges the exit code.</summary>
    /// <param name="pDir">Folder generated before.</param>
    /// <param name="pExtra">Switches appended to the command line.</param>
    /// <returns>Exit code and output of the run.</returns>
    function Update(const pDir: string; const pExtra: TArray<string>): TDLProcResult;
    /// <summary>Any engine run on r.dlrepo: `repo pSub --repo r.dlrepo pExtra`.</summary>
    /// <param name="pSub">Sub-verb of repo.</param>
    /// <param name="pExtra">Switches appended to the command line.</param>
    /// <returns>Exit code and output of the run.</returns>
    function Verb(const pSub: string; const pExtra: TArray<string>): TDLProcResult;
    /// <summary>Runs repo &lt;pSub&gt; on another repository file.</summary>
    /// <param name="pRepo">The repository file.</param>
    /// <param name="pSub">Sub-verb of repo.</param>
    /// <param name="pExtra">Switches appended to the command line.</param>
    /// <returns>Exit code and output of the run.</returns>
    function VerbOn(const pRepo, pSub: string; const pExtra: TArray<string>): TDLProcResult;
    /// <summary>Text of a file of the scratch folder.</summary>
    /// <param name="pName">Name relative to the scratch folder.</param>
    /// <returns>The text.</returns>
    function Text(const pName: string): string;
    /// <summary>Full path of a file of the scratch folder.</summary>
    /// <param name="pName">Name relative to the scratch folder.</param>
    /// <returns>The full path.</returns>
    function P(const pName: string): string;
    /// <summary>dcc64 of fixture program pProgram (copied as .dpr.txt) against the units of pDir, then runs it with a
    /// private embedded Firebird 4 in the folder fb beside the exe.</summary>
    /// <param name="pDir">Folder of the generated units.</param>
    /// <param name="pProgram">Name of the fixture program, without extension.</param>
    /// <returns>'' when it compiled and ended with exit code 0, else what went wrong.</returns>
    function CompileAndRun(const pDir, pProgram: string): string;
    /// <summary>The scratch folder, for direct file access.</summary>
    property Fx: TC4Fx read FFx;
  end;

implementation

uses
  System.IOUtils, System.Win.Registry, Winapi.Windows, DLT.Paths, DLT.T3s1.Common, DLT.T4e.Dcc, DLT.WorkDir;

const
  BDS_DIR = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';  // dl:ok hardcoded-absolute-path@d71b -- REVIEWED 2026-12-23 v260 ORMDESIGN26: the installed Delphi, as in DLT.V250ormbindts25.Bind; a run fails naming it when absent
  ORM_BASE_DIR = 'C:\Projects\DB\ORM3\COMMON';  // dl:ok hardcoded-absolute-path@cdd4 -- REVIEWED 2026-12-23 v260 ORMDESIGN26: the ORM base units, read only, as in DLT.V250ormbindts25.Bind
  LIB_KEY = 'Software\Embarcadero\BDS\37.0\Library\Win64';
  REPO_FILE = 'r.dlrepo';
  DCC_TIMEOUT_MS = 600000;

procedure Need(const pRun: TDLProcResult; const pWhat: string);
begin
  if pRun.ExitCode <> 0 then
    raise EOrmBind26Setup.CreateFmt('%s: exit %d: %s', [pWhat, pRun.ExitCode, Copy(pRun.Both, 1, MSG_LEN)]);
end;

function TBindRig.Repo: string;
begin
  Result:= P(REPO_FILE);
end;

constructor TBindRig.Create(const pTag, pArea, pScript: string);
begin
  inherited Create;
  FFx:= TC4Fx.Create(pTag);
  FFx.CopyFixture(BIND_AREAS + pArea + '\fixture');
  TFile.Copy(TDLPaths.Repo(BIND_AREAS + 'v260ormbind26\fixture\uBindFx.pas.txt'), P('uBindFx.pas.txt'), True);
  Need(Verb('init', []), 'repo init');
  Need(Verb('seed-fb', ['--ddl', P(pScript), '--apply']), 'repo seed-fb');
end;

destructor TBindRig.Destroy;
begin
  FFx.Free;
  inherited Destroy;
end;

procedure TBindRig.Generate(const pDir: string; const pExtra: TArray<string>);
begin
  for var Sub: string in ['orm', 'srv', 'cli'] do
    TDirectory.CreateDirectory(P(pDir + '\' + Sub));
  var Common: TArray<string>:= ['--code-dir', P(pDir + '\orm'), '--apply', '--no-backup', '--no-manifest'];
  Need(Verb('gen-orm', Common + pExtra), 'gen-orm ' + pDir);
  Need(Verb('gen-dataservice', Common + ['--server-dir', P(pDir + '\srv'), '--client-dir', P(pDir + '\cli')] + pExtra),
    'gen-dataservice ' + pDir);
end;

function TBindRig.Update(const pDir: string; const pExtra: TArray<string>): TDLProcResult;
begin
  Result:= Verb('update-orm', ['--code-dir', P(pDir + '\orm'), '--server-dir', P(pDir + '\srv'), '--no-backup',
    '--no-manifest'] + pExtra);
end;

function TBindRig.Verb(const pSub: string; const pExtra: TArray<string>): TDLProcResult;
begin
  Result:= VerbOn(Repo, pSub, pExtra);
end;

function TBindRig.VerbOn(const pRepo, pSub: string; const pExtra: TArray<string>): TDLProcResult;
begin
  var Args: TArray<string>:= ['repo', pSub, '--repo', pRepo];
  Result:= TT3.Go(FFx, Args + pExtra);
end;

function TBindRig.Text(const pName: string): string;
begin
  Result:= FFx.Text(pName);
end;

function TBindRig.P(const pName: string): string;
begin
  Result:= FFx.P(pName);
end;

function LibraryPath: string;
var
  Reg: TRegistry;
begin
  Result:= '';
  Reg:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly(LIB_KEY) then
      Result:= Reg.ReadString('Search Path');
  finally
    Reg.Free;
  end;
  Result:= Result.Replace('$(BDSLIB)', BDS_DIR + '\lib').Replace('$(BDS)', BDS_DIR).Replace('$(Platform)', 'Win64');
end;

function ErrorLines(const pText: string): string;
begin
  var Found: TArray<string>:= [];
  for var L: string in pText.Split([#10]) do
    if L.Contains('Error') or L.Contains('Fatal') then
      Found:= Found + [L.Trim];
  Result:= Copy(string.Join(' | ', Found), 1, MSG_LEN);
end;

function TBindRig.CompileAndRun(const pDir, pProgram: string): string;
begin
  if not TFile.Exists(BDS_DIR + '\bin\dcc64.exe') then
    Exit('environment: no compiler in ' + BDS_DIR);
  if not TFile.Exists(ORM_BASE_DIR + '\uMicObjectBase.pas') then
    Exit('environment: no ORM base units in ' + ORM_BASE_DIR);
  var Work: string:= TDLWorkDir.New('v260ormbind');
  try
    TFile.Copy(P(pProgram + '.dpr.txt'), TPath.Combine(Work, pProgram + '.dpr'));
    TFile.Copy(P('uBindFx.pas.txt'), TPath.Combine(Work, 'uBindFx.pas'));
    { the work folder (uBindFx) and the generated units come before the ORM base folder }
    var Search: string:= Work + ';' + P(pDir + '\orm') + ';' + P(pDir + '\srv') + ';' + ORM_BASE_DIR + ';' + LibraryPath +
      ';' + BDS_DIR + '\lib\Win64\release';
    var R: TDLProcResult:= TDLProcess.Run(BDS_DIR + '\bin\dcc64.exe', ['-Q', '-CC', '-E' + Work, '-NU' + Work,
      '-NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml', '-U' + Search, '-I' + Search, '-R' + BDS_DIR + '\lib\Win64\release',
      TPath.Combine(Work, pProgram + '.dpr')], Work, DCC_TIMEOUT_MS);
    if (R.ExitCode <> 0) or R.TimedOut then
      Exit('dcc64 exit ' + IntToStr(R.ExitCode) + ': ' + ErrorLines(R.Both));
    if TT4eDcc.FirebirdEmbed(TPath.Combine(Work, 'fb')) = '' then
      Exit('environment: no Firebird 4 installed');
    R:= TDLProcess.Run(TPath.Combine(Work, pProgram + '.exe'), [], Work);
    Result:= if R.ExitCode = 0 then '' else pProgram + ' exit ' + IntToStr(R.ExitCode) + ': ' + Copy(R.Both, 1, MSG_LEN);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

end.
