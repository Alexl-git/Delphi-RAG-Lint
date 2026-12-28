unit DLT.V311orm.Common;

/// <summary>2.11 lane ORM311: repositories seeded from the scripts of the area, and the units generated from them.</summary>

interface

uses
  DLT.Process, DLT.T2c4.Common;

const
  /// <summary>The fixture folder of the area, relative to the repository root.</summary>
  FIXTURE_311 = 'tests\dltester\areas\v311orm\fixture\';
  /// <summary>Longest part of an engine output a message shows.</summary>
  SHOWN_LEN = 1500;

type
  /// <summary>One scratch folder with repositories and generated units.</summary>
  /// <remarks>Owns the scratch folder; Destroy deletes it.</remarks>
  TOrmRig = class
  strict private
    FFx: TC4Fx;
  public
    /// <summary>Creates the folder and copies the fixture files; a program loses its .txt.</summary>
    /// <param name="pTag">Name part of the folder.</param>
    /// <param name="pFixture">The fixture folder, relative to the repository root.</param>
    constructor Create(const pTag: string; const pFixture: string = FIXTURE_311);
    /// <summary>Deletes the scratch folder.</summary>
    destructor Destroy; override;
    /// <summary>Runs `repo pArgs --repo pRepo`.</summary>
    /// <param name="pRepo">Repository file in the scratch folder.</param>
    /// <param name="pArgs">The verb and its options.</param>
    /// <param name="pExitCode">The exit code the test demands.</param>
    /// <returns>Exit code and output.</returns>
    function Verb(const pRepo: string; const pArgs: TArray<string>; pExitCode: Integer = 0): TDLProcResult;
    /// <summary>A new repository with the tables of a script.</summary>
    /// <param name="pRepo">Repository file in the scratch folder.</param>
    /// <param name="pScript">Script in the scratch folder.</param>
    procedure NewRepository(const pRepo, pScript: string);
    /// <summary>gen-orm and gen-dataservice into one folder, with the public base units, so in the binary stream form and the current save form.
    /// </summary>
    /// <param name="pRepo">Repository file in the scratch folder.</param>
    /// <param name="pDir">Folder in the scratch folder; it is created.</param>
    /// <param name="pBeginEnd">The value of --begin-end.</param>
    procedure Generate(const pRepo, pDir: string; const pBeginEnd: string = 'off');
    /// <summary>The scratch folder.</summary>
    property Fx: TC4Fx read FFx;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, DUnitX.TestFramework, DLT.Paths, DLT.T3s1.Common, DLT.T4ds1.Common;

constructor TOrmRig.Create(const pTag, pFixture: string);
begin
  inherited Create;
  FFx:= TC4Fx.Create(pTag);
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo(pFixture)) do
    FFx.Put(TPath.GetFileName(FileName).Replace('.txt', ''), TFile.ReadAllText(FileName));
end;

destructor TOrmRig.Destroy;
begin
  FFx.Free;
  inherited Destroy;
end;

function TOrmRig.Verb(const pRepo: string; const pArgs: TArray<string>; pExitCode: Integer): TDLProcResult;
begin
  var Args: TArray<string>:= ['repo'];
  Result:= TT3.Go(FFx, Args + pArgs + ['--repo', FFx.P(pRepo)]);
  Assert.AreEqual(pExitCode, Result.ExitCode, string.Join(' ', pArgs) + ': ' + Copy(Result.Both, 1, SHOWN_LEN));
end;

procedure TOrmRig.NewRepository(const pRepo, pScript: string);
begin
  Verb(pRepo, ['init']);
  Verb(pRepo, ['seed-fb', '--ddl', FFx.P(pScript), '--apply']);
  { a BLOB of a script is a picture or a text; a project names the type of any other one in the repository }
  Assert.AreEqual(0, TT4.Exec(FFx.P(pRepo), 'UPDATE DL_FIELDS_INFO SET VAR_TYPE = ''TABZMemoryStream'' WHERE FIELD_NAME = ''FILE_DATA'''));
end;

procedure TOrmRig.Generate(const pRepo, pDir, pBeginEnd: string);
begin
  TDirectory.CreateDirectory(FFx.P(pDir));
  var Common: TArray<string>:= ['--code-dir', FFx.P(pDir), '--base-units', 'on', '--no-manifest', '--no-backup', '--begin-end', pBeginEnd, '--apply'];
  Verb(pRepo, ['gen-orm'] + Common);
  Verb(pRepo, ['gen-dataservice', '--server-dir', FFx.P(pDir)] + Common);
end;

end.
