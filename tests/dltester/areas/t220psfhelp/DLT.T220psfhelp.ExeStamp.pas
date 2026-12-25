unit DLT.T220psfhelp.ExeStamp;

/// <summary>Whether an engine exe was built from the sources on disk: by content, with the stamp build\stamp-engine-sources.ps1 writes beside it.</summary>
/// <remarks>A file time says when a file was written here. In a checkout made after the build every source is newer than the engine, and the freshness
/// guard was red there although nothing had changed. The tests run the script on a scratch tree. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The build stamp of an exe.</summary>
  TExeStamp = class
  public
    /// <summary>Why an exe is not the build of these sources.</summary>
    /// <param name="pExe">The exe; it must exist.</param>
    /// <param name="pRepo">Root the paths in the stamp start from.</param>
    /// <param name="pFiles">All source files, absolute; a file may stand there twice, the search paths of a project are nested.</param>
    /// <returns>'' when it is their build. With a stamp of this very exe the contents decide, and the changed, new or removed file is named. Without one
    /// (no stamp, or that of another exe) the file times decide: a source newer than the exe is named.</returns>
    /// <remarks>Line ends do not count: CR is left out of the hash.</remarks>
    class function StaleWhy(const pExe, pRepo: string; const pFiles: TArray<string>): string; static;
  end;

  /// <summary>Tests of TExeStamp with the stamps the build script writes.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpExeStampTest = class
  strict private
    FRoot: string;
    FExe: string;
    FUnit: string;
    function Files: TArray<string>;
    procedure Stamp;
    function Why: string;
  public
    /// <summary>A scratch repo: src\cli with a project, one unit in it and one in a folder of its search path, and an exe.</summary>
    [Setup] procedure Setup;
    /// <summary>A stamped exe is fresh although every source is newer than it, also with other line ends. Control: without the stamp the same tree is stale.</summary>
    [Test] procedure NewerFileTimeIsNoChange;
    /// <summary>A changed source is named although it is OLDER than the exe; a new and a removed one are named too.</summary>
    [Test] procedure ChangedContentIsNamed;
    /// <summary>A stamp that belongs to another exe proves nothing: the file times decide.</summary>
    [Test] procedure StampOfAnotherExeIsIgnored;
    /// <summary>A fresh checkout has no output folder: the script makes it instead of stopping the build.</summary>
    [Test] procedure MissingOutputFolderIsMade;
    /// <summary>build_draglint_win64.bat takes the stamp before and after the compile and carries it to third_party\dll-win64.</summary>
    [Test] procedure EngineBuildWritesTheStamp;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  System.Hash,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  STAMP_EXT = '.sources';
  EXE_MARK = 'exe';
  SCRIPT = 'build\stamp-engine-sources.ps1';
  SCRIPT_LIMIT_MS = 120_000;
  TAB = #9;

function HashOf(const pBytes: TBytes): string;
begin
  var H: THashSHA2:= THashSHA2.Create;
  if Length(pBytes) > 0 then H.Update(pBytes);
  Result:= H.HashAsString;
end;

function SourceHash(const pFile: string): string;
const
  CR = 13;
begin
  var B: TBytes:= TFile.ReadAllBytes(pFile);
  var N: Integer:= 0;
  for var I: Integer:= 0 to High(B) do
    if B[I] <> CR then
    begin
      B[N]:= B[I];
      Inc(N);
    end;
  SetLength(B, N);
  Result:= HashOf(B);
end;

{ The stamp of pExe as path -> hash; nil when there is none or it was written for another exe. The caller frees the result. }
function ReadStamp(const pExe: string): TDictionary<string, string>;
begin
  Result:= nil;
  if not TFile.Exists(pExe + STAMP_EXT) then Exit;
  var Lines: TArray<string>:= TFile.ReadAllLines(pExe + STAMP_EXT, TEncoding.UTF8);
  if (Length(Lines) = 0) or not SameText(Lines[0], EXE_MARK + TAB + HashOf(TFile.ReadAllBytes(pExe))) then Exit;
  Result:= TDictionary<string, string>.Create;
  for var I: Integer:= 1 to High(Lines) do
  begin
    var Cells: TArray<string>:= Lines[I].Split([TAB]);
    if Length(Cells) = 2 then Result.AddOrSetValue(Cells[1].ToLower, Cells[0]);
  end;
end;

function NewerThan(const pExe: string; const pFiles: TArray<string>): string;
begin
  Result:= '';
  var Newest: TDateTime:= TFile.GetLastWriteTime(pExe);
  for var F: string in pFiles do
  begin
    var Written: TDateTime:= TFile.GetLastWriteTime(F);
    if Written <= Newest then Continue;
    Newest:= Written;
    Result:= 'newer source, and no build stamp of this exe: ' + F;
  end;
end;

class function TExeStamp.StaleWhy(const pExe, pRepo: string; const pFiles: TArray<string>): string;
begin
  var Built: TDictionary<string, string>:= ReadStamp(pExe);
  if not Assigned(Built) then Exit(NewerThan(pExe, pFiles));
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var F: string in pFiles do
    begin
      var Rel: string:= ExtractRelativePath(IncludeTrailingPathDelimiter(pRepo), F).ToLower;
      if not Seen.TryAdd(Rel, True) then Continue;
      var Was: string;
      if not Built.TryGetValue(Rel, Was) then Exit('a source that was not there when it was built: ' + Rel);
      if not SameText(Was, SourceHash(F)) then Exit('a source changed after it was built: ' + Rel);
      Built.Remove(Rel);
    end;
    Result:= '';
    for var Gone: string in Built.Keys do Exit('a source it was built from is gone: ' + Gone);
  finally
    Seen.Free;
    Built.Free;
  end;
end;

procedure TDLT220psfhelpExeStampTest.Setup;
begin
  FRoot:= TDLTemp.NewTestDir('ExeStamp', 'tree');
  TDLTemp.EnsureDir(TPath.Combine(FRoot, 'src\cli\Win64'));
  TDLTemp.EnsureDir(TPath.Combine(FRoot, 'src\core'));
  FExe:= TPath.Combine(FRoot, 'src\cli\Win64\drag-lint.exe');
  FUnit:= TPath.Combine(FRoot, 'src\core\U.pas');
  TFile.WriteAllText(FExe, 'the engine', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FRoot, 'src\cli\drag-lint.dproj'), '<DCC_UnitSearchPath>$(X);..\core</DCC_UnitSearchPath>', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FRoot, 'src\cli\M.pas'), 'unit M;'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(FUnit, 'unit U;'#13#10'end.'#13#10, TEncoding.ASCII);
end;

function TDLT220psfhelpExeStampTest.Files: TArray<string>;
begin
  Result:= TDirectory.GetFiles(TPath.Combine(FRoot, 'src'), '*.pas', TSearchOption.soAllDirectories) + [TPath.Combine(FRoot, 'src\cli\drag-lint.dproj')];
  if TFile.Exists(FUnit) then Result:= Result + [FUnit]; { twice, as nested search paths give it }
end;

procedure TDLT220psfhelpExeStampTest.Stamp;
begin
  for var Phase: string in ['Before', 'After'] do
  begin
    var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo(SCRIPT), '-Phase', Phase, '-Exe', FExe, '-Root', FRoot], FRoot, SCRIPT_LIMIT_MS);
    Assert.AreEqual(0, R.ExitCode, 'premise: the stamp is written; ' + R.Both);
  end;
end;

function TDLT220psfhelpExeStampTest.Why: string;
begin
  Result:= TExeStamp.StaleWhy(FExe, FRoot, Files);
end;

procedure TDLT220psfhelpExeStampTest.NewerFileTimeIsNoChange;
begin
  Stamp;
  TFile.WriteAllText(FUnit, 'unit U;'#10'end.'#10, TEncoding.ASCII);
  for var F: string in Files do TFile.SetLastWriteTime(F, IncHour(Now, 1));
  Assert.AreEqual('', Why, 'the same sources in a later checkout');
  TFile.Delete(FExe + STAMP_EXT);
  Assert.Contains(Why, 'newer source', 'control: without the stamp only the time is left');
end;

procedure TDLT220psfhelpExeStampTest.ChangedContentIsNamed;
begin
  Stamp;
  var Text: string:= TFile.ReadAllText(FUnit);
  TFile.WriteAllText(FUnit, 'unit U; // edited'#13#10, TEncoding.ASCII);
  TFile.SetLastWriteTime(FUnit, IncDay(Now, -1));
  Assert.AreEqual('a source changed after it was built: src\core\u.pas', Why, 'older than the exe, and still another content');
  TFile.WriteAllText(FUnit, Text, TEncoding.ASCII);
  Assert.AreEqual('', Why, 'control: the old content back');
  var Added: string:= TPath.Combine(FRoot, 'src\core\New.pas');
  TFile.WriteAllText(Added, 'unit New;', TEncoding.ASCII);
  Assert.AreEqual('a source that was not there when it was built: src\core\new.pas', Why);
  TFile.Delete(Added);
  TFile.Delete(FUnit);
  Assert.AreEqual('a source it was built from is gone: src\core\u.pas', Why);
end;

procedure TDLT220psfhelpExeStampTest.StampOfAnotherExeIsIgnored;
begin
  Stamp;
  TFile.WriteAllText(FExe, 'another engine', TEncoding.ASCII);
  Assert.AreEqual('', Why, 'control: the exe is the newest file');
  TFile.SetLastWriteTime(FUnit, IncHour(Now, 1));
  Assert.Contains(Why, 'no build stamp of this exe', 'its stamp would call the same tree fresh');
end;

procedure TDLT220psfhelpExeStampTest.MissingOutputFolderIsMade;
begin
  FExe:= TPath.Combine(FRoot, 'src\cli\Win64\Debug\drag-lint.exe');
  Assert.IsFalse(TDirectory.Exists(TPath.GetDirectoryName(FExe)), 'premise: no output folder');
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo(SCRIPT), '-Phase', 'Before', '-Exe', FExe, '-Root', FRoot], FRoot, SCRIPT_LIMIT_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.IsTrue(TDirectory.Exists(TPath.GetDirectoryName(FExe)), 'the compiler finds its output folder');
end;

procedure TDLT220psfhelpExeStampTest.EngineBuildWritesTheStamp;
begin
  var Bat: string:= TFile.ReadAllText(TDLPaths.Repo('build\build_draglint_win64.bat'));
  var Before: Integer:= Bat.IndexOf('stamp-engine-sources.ps1" -Phase Before');
  var Build: Integer:= Bat.IndexOf('%ELPROP% /v:minimal drag-lint.dproj');
  var After: Integer:= Bat.IndexOf('stamp-engine-sources.ps1" -Phase After');
  var LastChange: Integer:= Bat.IndexOf('"%ECC%" "--el_alter_exe');
  Assert.IsTrue((Before > 0) and (Before < Build), 'the sources are hashed before the compiler reads them');
  Assert.IsTrue((After > Build) and (After > LastChange), 'the exe is hashed after the last step that changes it');
  Assert.Contains(Bat, 'dll-win64\drag-lint.exe.sources"', 'the deployed copy carries the stamp');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT220psfhelpExeStampTest);

end.