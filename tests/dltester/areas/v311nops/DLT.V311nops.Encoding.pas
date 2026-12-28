unit DLT.V311nops.Encoding;

/// <summary>The bytes of the source files of this repository, and the proof that every one of these checks can fail.</summary>
/// <remarks>Took the place of tests\autotest\run_encoding_guard.ps1. Before a commit, one line:
/// tests\battery.bat run --run DLT.V311nops.Encoding</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.V311nops.Bytes;

type
  /// <summary>This repository.</summary>
  [TestFixture]
  [Category('v311nops')]
  TV311EncodingRepoTest = class
  strict private
    FGuard: TByteGuard;
  public
    /// <summary>Reads the tree once.</summary>
    [SetupFixture]
    procedure Scan;
    /// <summary>Frees the answers.</summary>
    [TearDownFixture]
    procedure Done;
    /// <summary>One check on the tree this tester belongs to.</summary>
    /// <param name="pId">Name of the check.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311EncodingRepoCheck(const pId: string);
  end;

  /// <summary>A small tree with one fault at a time: each check fails there, and only for its own fault.</summary>
  [TestFixture]
  [Category('v311nops')]
  TV311EncodingControlTest = class
  strict private
    FWork: string;
    procedure Bytes(const pName: string; const pText: string);
    function Failed(const pRoot: string = ''): string;
  public
    /// <summary>Makes the clean tree.</summary>
    [Setup]
    procedure Make;
    /// <summary>Removes it.</summary>
    [TearDown]
    procedure Remove;
    /// <summary>The clean tree passes; a file with one fault fails exactly the check of that fault.</summary>
    [Test]
    procedure EachByteFaultIsFound;
    /// <summary>A fault in a file git does not know is a warning; once git knows it, a failure, with and without a backslash at the end of the root.</summary>
    [Test]
    procedure UnknownFileIsAWarning;
    /// <summary>Without .gitattributes, with an extension nobody scans, and without one that is scanned.</summary>
    [Test]
    procedure AttributesAreChecked;
    /// <summary>A folder nobody looks at, a tree without sources, and a missing fixture of the exemption list.</summary>
    [Test]
    procedure FoldersAreChecked;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  CLEAN = 'unit Good;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  BAD = 'tests\Bad.pas';

procedure TV311EncodingRepoTest.Scan;
begin
  FGuard:= TByteGuard.Create(TDLPaths.RepoRoot);
  if FGuard.Warnings <> '' then System.Writeln('Not in git yet, repair before git add: ', FGuard.Warnings);
end;

procedure TV311EncodingRepoTest.Done;
begin
  FreeAndNil(FGuard);
end;

procedure TV311EncodingRepoTest.V311EncodingRepoCheck(const pId: string);
begin
  var C: TByteCheck:= FGuard.Find(pId);
  Assert.IsTrue(C.Ok, pId + ': ' + C.Detail);
end;

procedure TV311EncodingControlTest.Bytes(const pName, pText: string);
begin
  var Path: string:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(ExtractFilePath(Path));
  TFile.WriteAllBytes(Path, TEncoding.GetEncoding(28591).GetBytes(pText)); // one byte per character
end;

function TV311EncodingControlTest.Failed(const pRoot: string): string;
begin
  var G: TByteGuard:= TByteGuard.Create(if pRoot = '' then FWork else pRoot);
  try
    Result:= G.Failed;
  finally
    G.Free;
  end;
end;

procedure TV311EncodingControlTest.Make;
begin
  FWork:= TDLWorkDir.New('v311bytes');
  TFile.Copy(TDLPaths.Repo('.gitattributes'), TPath.Combine(FWork, '.gitattributes'));
  for var I: Integer:= 0 to High(EXEMPT_FILES) do
  begin
    var Target: string:= TPath.Combine(FWork, EXEMPT_FILES[I, 0].Replace('/', '\'));
    TDirectory.CreateDirectory(ExtractFilePath(Target));
    TFile.Copy(TDLPaths.Repo(EXEMPT_FILES[I, 0].Replace('/', '\')), Target);
  end;
  Bytes('tests\Good.pas', CLEAN);
end;

procedure TV311EncodingControlTest.Remove;
begin
  { git writes its objects read only }
  if TDirectory.Exists(TPath.Combine(FWork, '.git')) then
    for var F: string in TDirectory.GetFiles(TPath.Combine(FWork, '.git'), '*', TSearchOption.soAllDirectories) do TFile.SetAttributes(F, []);
  TDirectory.Delete(FWork, True);
end;

procedure TV311EncodingControlTest.EachByteFaultIsFound;
begin
  Assert.AreEqual('', Failed, 'the clean tree');
  Bytes(BAD, 'unit Bad;'#10'end.'#13#10);
  Assert.AreEqual(CHECK_LF, Failed, 'LF without CR');
  Bytes(BAD, 'unit Bad;'#13#10'var a: Integer;'#13'var b: Integer;'#13#10'end.'#13#10);
  Assert.AreEqual(CHECK_CR, Failed, 'CR inside a line');
  Bytes(BAD, 'unit Bad;'#13#10'end.'#13#10#13);
  Assert.AreEqual(CHECK_CR, Failed, 'CR as the last byte');
  Bytes(BAD, 'unit Bad;'#13#10#12'end.'#13#10);
  Assert.AreEqual(CHECK_CONTROL, Failed, 'form feed');
  Bytes(BAD, #$EF#$BB#$BF + CLEAN);
  Assert.AreEqual(CHECK_MARK, Failed, 'UTF-8 mark');
  Bytes(BAD, 'unit Bad; { '#$C3#$A4' }'#13#10'end.'#13#10);
  Assert.AreEqual(CHECK_HIGH, Failed, 'letter above 127');
  Bytes(BAD, #$FF#$FE'a'#0);
  Assert.AreEqual(CHECK_CONTROL + ' | ' + CHECK_MARK, Failed, 'UTF-16');
end;

procedure TV311EncodingControlTest.UnknownFileIsAWarning;
begin
  var Git: string:= FileSearch('git.exe', GetEnvironmentVariable('PATH'));
  TDLProcess.Run(Git, ['-C', FWork, 'init', '-q']);
  TDLProcess.Run(Git, ['-C', FWork, '-c', 'core.safecrlf=false', 'add', '-A']);
  Bytes(BAD, 'unit Bad;'#10'end.'#10);
  Assert.AreEqual('', Failed, 'a file git does not know');
  var G: TByteGuard:= TByteGuard.Create(FWork);
  try
    Assert.AreEqual('tests/Bad.pas', G.Warnings);
  finally
    G.Free;
  end;
  TDLProcess.Run(Git, ['-C', FWork, '-c', 'core.autocrlf=false', '-c', 'core.safecrlf=false', 'add', '-A']);
  Assert.AreEqual(CHECK_LF, Failed, 'a file git knows');
  Assert.AreEqual(CHECK_LF, Failed(FWork + '\'), 'the root with a backslash');
end;

procedure TV311EncodingControlTest.AttributesAreChecked;
begin
  var Path: string:= TPath.Combine(FWork, '.gitattributes');
  var Text: string:= TFile.ReadAllText(Path);
  TFile.WriteAllText(Path, Text + #13#10'*.xyz text eol=crlf'#13#10, TEncoding.ASCII);
  Assert.AreEqual(CHECK_ACCOUNTED, Failed, 'an extension nobody scans');
  TFile.WriteAllText(Path, Text.Replace('*.pas', '*.pasx'), TEncoding.ASCII);
  Assert.Contains(Failed, Format(CHECK_EXT, ['.pas']), 'an extension that is not declared any more');
  TFile.Delete(Path);
  var Gone: string:= Failed;
  Assert.Contains(Gone, CHECK_ATTRIBUTES);
  Assert.Contains(Gone, CHECK_DECLARED);
  for var Name: string in TByteGuard.Names do
    if Name.StartsWith('.gitattributes still') then Assert.Contains(Gone, Name);
end;

procedure TV311EncodingControlTest.FoldersAreChecked;
begin
  Bytes('elsewhere\Lost.pas', CLEAN);
  Assert.AreEqual(CHECK_COVERED, Failed, 'a folder nobody looks at');
  TDirectory.Delete(TPath.Combine(FWork, 'elsewhere'), True);
  TFile.Delete(TPath.Combine(FWork, EXEMPT_FILES[0, 0].Replace('/', '\')));
  Assert.AreEqual(CHECK_EXEMPT, Failed, 'an exemption without its file');
  TDirectory.Delete(TPath.Combine(FWork, 'tests'), True);
  Assert.AreEqual(string.Join(' | ', [CHECK_EXEMPT, CHECK_SCANNED, CHECK_FOLDERS]), Failed, 'a tree without sources');
end;

initialization
  TC4Registry.Add('V311EncodingRepoCheck', TByteGuard.Names);
  TDUnitX.RegisterTestFixture(TV311EncodingRepoTest);
  TDUnitX.RegisterTestFixture(TV311EncodingControlTest);

end.