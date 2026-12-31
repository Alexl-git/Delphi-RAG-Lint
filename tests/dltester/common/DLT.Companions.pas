unit DLT.Companions;

/// <summary>Which DLLs a test program can load. The tester is a 64-bit program; the engine it judges (--exe) may be the 32-bit one, whose sqlite3.dll and tree-sitter DLLs are x86.</summary>
/// <remarks>Until 2.14 every check that read an index with the sqlite3.dll beside the engine failed on the 32-bit engine (454 of its 1,094 red checks in 2.13) and so said nothing about it.
/// For a 64-bit engine all answers are as before: the DLLs beside the engine.</remarks>

interface

const
  /// <summary>The folder with the 32-bit client and engine below a private Firebird (DLT.FbScratch makes both when the engine under test is the 32-bit one).</summary>
  FB_X86 = 'x86';

type
  /// <summary>FIREBIRD and PATH as they were before TDLCompanions.EnterChild.</summary>
  TDLChildEnv = record
    /// <summary>True when something was changed.</summary>
    Changed: Boolean;
    /// <summary>The old value of FIREBIRD.</summary>
    Firebird: string;
    /// <summary>The old value of PATH.</summary>
    Path: string;
  end;

  /// <summary>Static helpers for the companions of the engine and of the test programs.</summary>
  TDLCompanions = class
  public
    /// <summary>True when pFile is a 32-bit (x86) program or DLL.</summary>
    /// <param name="pFile">Full path.</param>
    /// <returns>False for every other machine type, and for a file that is missing or no Windows program.</returns>
    class function Is32Bit(const pFile: string): Boolean;
    /// <summary>True when the engine under test is the 32-bit one.</summary>
    /// <returns>Judged by its file, not by its name.</returns>
    class function EngineIs32Bit: Boolean;
    /// <summary>The folder whose sqlite3.dll and tree-sitter DLLs a 64-bit program can load.</summary>
    /// <param name="pEngine">The engine whose companions are wanted; '' = the engine under test.</param>
    /// <returns>The folder of a 64-bit engine; for a 32-bit one that of the tester, where the build stages the 64-bit set.</returns>
    class function Folder64(const pEngine: string = ''): string;
    /// <summary>The sqlite3.dll the tester itself, or a 64-bit test program, can load.</summary>
    /// <param name="pEngine">As Folder64.</param>
    /// <returns>Full path; existence is not checked.</returns>
    class function Sqlite64(const pEngine: string = ''): string;
    /// <summary>Gives a 32-bit child the 32-bit half of the private Firebird: FIREBIRD names its x86 folder and PATH begins with it. Any other child gets what the test set.
    /// While FIREBIRD names a private Firebird, this waits for the Firebird turn of the PC first (2.17).</summary>
    /// <param name="pExe">The program that is about to be started.</param>
    /// <returns>For LeaveChild, right after the start.</returns>
    /// <exception cref="EDLFbTurn">The turn did not come within its limit.</exception>
    /// <remarks>One root cannot serve both: Firebird loads plugins\engine13.dll from it, and a program can load only the DLL of its own width.
    /// A test starts the 32-bit engine and the 64-bit isql in turn, so the choice is made at each start and not in the tests.</remarks>
    class function EnterChild(const pExe: string): TDLChildEnv;
    /// <summary>Puts FIREBIRD and PATH back.</summary>
    /// <param name="pEnv">What EnterChild returned.</param>
    class procedure LeaveChild(const pEnv: TDLChildEnv);
    /// <summary>Copies a file that another part of the battery may hold for a moment.</summary>
    /// <param name="pSource">The file.</param>
    /// <param name="pTarget">Full path of the copy; an existing file is replaced.</param>
    /// <param name="pWaitMs">How long to try again while Windows says "being used by another process".</param>
    /// <remarks>A held target that already has the same bytes is as good as copied: a test program that still runs has its DLL loaded.</remarks>
    /// <exception cref="EOSError">Still held when the time is over, or any other failure, that one at once. The text names both files and the reason.</exception>
    class procedure CopyShared(const pSource, pTarget: string; pWaitMs: Cardinal = 30_000);
    /// <summary>The product version of the source tree under test.</summary>
    /// <returns>DRAGLINT_VERSION as src\core\DRagLint.Core.Model.pas has it.</returns>
    /// <exception cref="EInvalidOpException">The constant is not found.</exception>
    class function ProductVersion: string;
    /// <summary>True when a built program of the tree is of the tree's product version.</summary>
    /// <param name="pExe">A program that prints its version for --version.</param>
    /// <returns>False for a missing file, another version, or a program too old to know --version.</returns>
    /// <remarks>A program that was built before a version change stays where it is; whoever uses it unasked judges the product of last week.</remarks>
    class function IsOfThisVersion(const pExe: string): Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.SyncObjs,
  System.RegularExpressions,
  DLT.FbTurn,
  DLT.Paths,
  DLT.Process;

const
  SQLITE = 'sqlite3.dll';
  FIREBIRD = 'FIREBIRD';
  ENGINE_DLL = 'plugins\engine13.dll';
  RETRY_MS = 100;
  VERSION_MS = 60_000;
  VERSION_SOURCE = 'src\core\DRagLint.Core.Model.pas';

type
  { the start of an MS-DOS header, and of the PE header it points to }
  TPeStart = packed record
    Signature: Cardinal;
    Machine: Word;
  end;

var
  GChildLock: TCriticalSection;

class function TDLCompanions.Is32Bit(const pFile: string): Boolean;
var
  Dos: TImageDosHeader;
  Pe: TPeStart;
begin
  Result:= False;
  if not TFile.Exists(pFile) then Exit;
  var F: TFileStream:= TFileStream.Create(pFile, fmOpenRead or fmShareDenyNone);
  try
    if (F.Read(Dos, SizeOf(Dos)) <> SizeOf(Dos)) or (Dos.e_magic <> IMAGE_DOS_SIGNATURE) then Exit;
    F.Position:= Dos._lfanew;
    Result:= (F.Read(Pe, SizeOf(Pe)) = SizeOf(Pe)) and (Pe.Signature = IMAGE_NT_SIGNATURE) and (Pe.Machine = IMAGE_FILE_MACHINE_I386);
  finally
    F.Free;
  end;
end;

class function TDLCompanions.EngineIs32Bit: Boolean;
begin
  Result:= Is32Bit(TDLPaths.EngineExe);
end;

class function TDLCompanions.Folder64(const pEngine: string): string;
begin
  var Exe: string:= if pEngine = '' then TDLPaths.EngineExe else pEngine;
  Result:= if Is32Bit(Exe) then TDLPaths.ExeDir else ExtractFileDir(Exe);
end;

class function TDLCompanions.Sqlite64(const pEngine: string): string;
begin
  Result:= TPath.Combine(Folder64(pEngine), SQLITE);
end;

class function TDLCompanions.EnterChild(const pExe: string): TDLChildEnv;
begin
  { TDLFbScratch.Embed took the turn, but the end of a fixture gives it back, and the next fixture may use the same copy }
  if TFile.Exists(TPath.Combine(GetEnvironmentVariable(FIREBIRD), ENGINE_DLL)) then TDLFbTurn.Take;
  { two test threads may start an engine at once; the environment is one for the process }
  GChildLock.Enter;
  Result:= Default(TDLChildEnv);
  Result.Firebird:= GetEnvironmentVariable(FIREBIRD);
  var Half: string:= TPath.Combine(Result.Firebird, FB_X86);
  if (Result.Firebird = '') or not TFile.Exists(TPath.Combine(Half, ENGINE_DLL)) or not Is32Bit(pExe) then Exit;
  Result.Changed:= True;
  Result.Path:= GetEnvironmentVariable('PATH');
  SetEnvironmentVariable(FIREBIRD, PChar(Half));
  SetEnvironmentVariable('PATH', PChar(Half + ';' + Result.Path));
end;

class procedure TDLCompanions.LeaveChild(const pEnv: TDLChildEnv);
begin
  if pEnv.Changed then
  begin
    SetEnvironmentVariable(FIREBIRD, PChar(pEnv.Firebird));
    SetEnvironmentVariable('PATH', PChar(pEnv.Path));
  end;
  GChildLock.Leave;
end;

{ False when one of them cannot be read now. }
function SameBytes(const pA, pB: string): Boolean;
begin
  Result:= False;
  if not TFile.Exists(pB) then Exit;
  try
    var A: TBytesStream:= TBytesStream.Create;
    var B: TBytesStream:= TBytesStream.Create;
    try
      A.LoadFromFile(pA);
      B.LoadFromFile(pB);
      Result:= (A.Size = B.Size) and CompareMem(A.Memory, B.Memory, A.Size);
    finally
      A.Free;
      B.Free;
    end;
  except
    on E: EStreamError do Result:= False;
  end;
end;

class procedure TDLCompanions.CopyShared(const pSource, pTarget: string; pWaitMs: Cardinal);
begin
  var Since: UInt64:= GetTickCount64;
  while not CopyFile(PChar(pSource), PChar(pTarget), False) do
  begin
    var Code: Cardinal:= GetLastError;
    if (Code = ERROR_SHARING_VIOLATION) and SameBytes(pSource, pTarget) then Exit;
    if (Code <> ERROR_SHARING_VIOLATION) or (GetTickCount64 - Since >= pWaitMs) then
      raise EOSError.CreateFmt('cannot copy %s to %s: %s (tried for %d ms)', [pSource, pTarget, SysErrorMessage(Code), GetTickCount64 - Since]);
    Sleep(RETRY_MS);
  end;
end;

class function TDLCompanions.ProductVersion: string;
begin
  var M: TMatch:= TRegEx.Match(TFile.ReadAllText(TDLPaths.Repo(VERSION_SOURCE)), 'DRAGLINT_VERSION\s*=\s*''([^'']+)''');
  if not M.Success then raise EInvalidOpException.Create('no DRAGLINT_VERSION in ' + VERSION_SOURCE);
  Result:= M.Groups[1].Value;
end;

class function TDLCompanions.IsOfThisVersion(const pExe: string): Boolean;
begin
  if not TFile.Exists(pExe) then Exit(False);
  var R: TDLProcResult:= TDLProcess.Run(pExe, ['--version'], '', VERSION_MS);
  Result:= (R.ExitCode = 0) and TRegEx.IsMatch(R.StdOut, '(?<![\w.])' + TRegEx.Escape(ProductVersion) + '(?![\w.-])');
end;

initialization
  GChildLock:= TCriticalSection.Create;

finalization
  GChildLock.Free;

end.
