unit DLT.Doc2.Since;

/// <summary>The --since flag adds a since date from git history; without the flag, or without git, no since line appears.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_since.ps1 (11 checks -> 11 tests). Category doc2. Spawns the real git (git init, add, commit with an explicit identity) in the scratch folders.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_since.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2SinceTest = class
  strict private
    FWork: string;
    FWork2: string;
    FWork3: string;
    FRc1: Integer;
    FRcOff: Integer;
    FRcNoGit: Integer;
    FBlock: string;
    FBlockOff: string;
    FBlockNoGit: string;
    FMd5Before: string;
    FMd5After: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>apply #1 (--since, git present): exit 0.</summary>
    [Test] procedure Apply1ExitsZero;
    /// <summary>DoIt declaration and doc comment found.</summary>
    [Test] procedure DoItBlockFound;
    /// <summary>DoIt has a managed facts block.</summary>
    [Test] procedure DoItManagedBlock;
    /// <summary>DoIt has a since line with a date shape.</summary>
    [Test] procedure DoItSinceDate;
    /// <summary>Idempotent: the file is byte-identical on a second --since run.</summary>
    [Test] procedure IdempotentSecondRun;
    /// <summary>apply (no --since): exit 0.</summary>
    [Test] procedure NoFlagExitsZero;
    /// <summary>DoIt (no --since) still has the managed block.</summary>
    [Test] procedure NoFlagKeepsBlock;
    /// <summary>DoIt (no --since) has NO since line.</summary>
    [Test] procedure NoFlagNoSince;
    /// <summary>apply (--since, git ABSENT): exit 0 (no crash).</summary>
    [Test] procedure NoGitExitsZero;
    /// <summary>DoIt (git absent) still has the managed block.</summary>
    [Test] procedure NoGitKeepsBlock;
    /// <summary>DoIt (git absent) has NO since line (silent degradation).</summary>
    [Test] procedure NoGitNoSince;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Doc2.Util,  // dl:unit DLT.Doc2.Util accepted
  DLT.WorkDir,
  DLT.Process;

procedure GitCommit(const pDir: string; const pDate: string);
begin
  TDLProcess.Run('git.exe', ['init', '-q'], pDir);
  TDLProcess.Run('git.exe', ['add', 'since.pas'], pDir);
  if pDate = '' then
    TDLProcess.Run('git.exe', ['-c', 'user.name=drag-lint test', '-c', 'user.email=test@drag-lint.local', '-c', 'commit.gpgsign=false', 'commit', '-q', '-m', 'fixture'], pDir)
  else
    TDLProcess.Run('git.exe', ['-c', 'user.name=drag-lint test', '-c', 'user.email=test@drag-lint.local', '-c', 'commit.gpgsign=false', 'commit', '-q', '-m', 'fixture', '--date=' + pDate], pDir);
end;

function DoItBlock(const pFile: string): string;
begin
  Result:= TD2.BlockAbove(TFile.ReadAllLines(pFile), '^\s*procedure DoIt;');
end;

procedure TDLD2SinceTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2since', ['tests\autodoc\fixtures\docsince\since.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'since.pas');
  var Db: string:= TPath.Combine(FWork, 'docsince.sqlite');
  GitCommit(Src, '2020-01-15T12:00:00');
  TFX.Index(Src, Db, FWork);
  FRc1:= TFX.Document(['document', '--unit', Target, '--db', Db, '--apply', '--since', '--base-dir', Src], FWork).ExitCode;
  FBlock:= DoItBlock(Target);
  FMd5Before:= TD2.Md5(Target);
  TFX.Index(Src, Db, FWork);
  TFX.Document(['document', '--unit', Target, '--db', Db, '--apply', '--since', '--base-dir', Src], FWork);
  FMd5After:= TD2.Md5(Target);

  var SrcOff: string;
  FWork2:= TFX.Stage('d2sinceoff', ['tests\autodoc\fixtures\docsince\since.pas'], SrcOff);
  var TargetOff: string:= TPath.Combine(SrcOff, 'since.pas');
  var DbOff: string:= TPath.Combine(FWork2, 'docsince_off.sqlite');
  GitCommit(SrcOff, '');
  TFX.Index(SrcOff, DbOff, FWork2);
  FRcOff:= TFX.Document(['document', '--unit', TargetOff, '--db', DbOff, '--apply', '--base-dir', SrcOff], FWork2).ExitCode;
  FBlockOff:= DoItBlock(TargetOff);

  var SrcNg: string;
  FWork3:= TFX.Stage('d2sincenogit', ['tests\autodoc\fixtures\docsince\since.pas'], SrcNg);
  var TargetNg: string:= TPath.Combine(SrcNg, 'since.pas');
  var DbNg: string:= TPath.Combine(FWork3, 'docsince_nogit.sqlite');
  TFX.Index(SrcNg, DbNg, FWork3);
  FRcNoGit:= TFX.Document(['document', '--unit', TargetNg, '--db', DbNg, '--apply', '--since', '--base-dir', SrcNg], FWork3).ExitCode;
  FBlockNoGit:= DoItBlock(TargetNg);
end;

procedure TDLD2SinceTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  TDLWorkDir.Drop(FWork2);
  TDLWorkDir.Drop(FWork3);
end;

procedure TDLD2SinceTest.Apply1ExitsZero;
begin
  Assert.AreEqual(0, FRc1, 'document exit');
end;

procedure TDLD2SinceTest.DoItBlockFound;
begin
  Assert.AreNotEqual('', FBlock, 'no block above DoIt');
end;

procedure TDLD2SinceTest.DoItManagedBlock;
begin
  Assert.IsTrue(FBlock.Contains(AUTO_BEGIN), TD2.Flat(FBlock));
end;

procedure TDLD2SinceTest.DoItSinceDate;
begin
  Assert.IsTrue(TRegEx.IsMatch(FBlock, '<since>\d{4}-\d{2}-\d{2}</since>'), TD2.Flat(FBlock));
end;

procedure TDLD2SinceTest.IdempotentSecondRun;
begin
  Assert.AreEqual(FMd5Before, FMd5After, 'md5 changed');
end;

procedure TDLD2SinceTest.NoFlagExitsZero;
begin
  Assert.AreEqual(0, FRcOff, 'document exit');
end;

procedure TDLD2SinceTest.NoFlagKeepsBlock;
begin
  Assert.IsTrue(FBlockOff.Contains(AUTO_BEGIN), TD2.Flat(FBlockOff));
end;

procedure TDLD2SinceTest.NoFlagNoSince;
begin
  Assert.IsFalse(FBlockOff.Contains('<since>'), TD2.Flat(FBlockOff));
end;

procedure TDLD2SinceTest.NoGitExitsZero;
begin
  Assert.AreEqual(0, FRcNoGit, 'document exit');
end;

procedure TDLD2SinceTest.NoGitKeepsBlock;
begin
  Assert.IsTrue(FBlockNoGit.Contains(AUTO_BEGIN), TD2.Flat(FBlockNoGit));
end;

procedure TDLD2SinceTest.NoGitNoSince;
begin
  Assert.IsFalse(FBlockNoGit.Contains('<since>'), TD2.Flat(FBlockNoGit));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2SinceTest);

end.
