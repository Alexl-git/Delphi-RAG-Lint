unit DRagLint.Core.EngineDlls;

/// <summary>The DLLs beside the program: loaded before the first use, and one that cannot be used is named in a sentence.</summary>
/// <remarks>The imports of tree-sitter.dll and of the two grammars are delayed. With plain imports Windows loads them before the first
/// line of the program runs, and shows a box of its own ("Bad Image", "Entry Point Not Found") that waits for the user when one of them is
/// damaged, missing or built for the other bitness; a server or a build step without a screen then stands still for ever.</remarks>

interface

const
  /// <summary>Exit code of drag-lint.exe when one of its DLLs cannot be used.</summary>
  EXIT_DLL_UNUSABLE = 10;

/// <summary>Tells Windows to answer a load that fails with an error code instead of a box that waits for the user.</summary>
/// <remarks>For the whole process and for every program it starts. The initialization of this unit calls it, except inside a package: the
/// error mode of RAD Studio is not ours. Safe to call again.</remarks>
procedure QuietSystemBoxes;

/// <summary>Loads the DLLs the engine needs from its own folder and says what is wrong with the first one that cannot be used.</summary>
/// <returns>'' when all of them can be used; else what is wrong and what to do, as one text for the user.</returns>
/// <remarks>Checked are the delayed imports of the program itself, each with every routine it takes from there, and sqlite3.dll. A DLL that is
/// not in the folder of the program is looked for as Windows does it (PATH). The DLLs stay loaded. Call it before the first thread starts.</remarks>
function UnusableDllText: string;

/// <summary>What is wrong with a DLL file, in words: missing, for the other bitness, damaged, or in need of another DLL.</summary>
/// <param name="pFile">Full path of the DLL.</param>
/// <param name="pError">What GetLastError said when it was loaded.</param>
/// <returns>The rest of a sentence that begins with the file name, such as 'is missing.'.</returns>
function DllFaultText(const pFile: string; pError: Cardinal): string;

implementation

uses
  Winapi.Windows
  , System.Classes
  , System.SysUtils
  ;

const
  SQLITE_DLL     = 'sqlite3.dll';
  OUR_DLL_PREFIX = 'tree-sitter';
  RVA_BASED      = 1; { delayimp.h: dlattrRva, the addresses count from the start of the module }
  OWN_BITS       = SizeOf(Pointer) * 8;

type
  { delayimp.h / winnt.h: IMAGE_DELAYLOAD_DESCRIPTOR; not in Winapi.Windows }
  TDelayImport = record
    Attributes  : DWORD;
    DllName     : DWORD;
    ModuleHandle: DWORD;
    Addresses   : DWORD;
    Names       : DWORD;
    BoundTable  : DWORD;
    UnloadTable : DWORD;
    TimeStamp   : DWORD;
  end;
  PDelayImport = ^TDelayImport;

procedure QuietSystemBoxes;
begin
  SetErrorMode(SetErrorMode(SEM_FAILCRITICALERRORS) or SEM_FAILCRITICALERRORS or SEM_NOOPENFILEERRORBOX);
end;

{ The machine a DLL was built for: 32, 64, or 0 when the file has no header of a Windows program. }
function BitsOfFile(const pFile: string): Integer;
var
  Dos  : TImageDosHeader;
  Magic: DWORD;
  Head : TImageFileHeader;
begin
  Result:= 0;
  try
    var Stream: TFileStream:= TFileStream.Create(pFile, fmOpenRead or fmShareDenyNone);
    try
      if (Stream.Read(Dos, SizeOf(Dos)) <> SizeOf(Dos)) or (Dos.e_magic <> IMAGE_DOS_SIGNATURE) then Exit;
      Stream.Position:= Dos._lfanew;
      if (Stream.Read(Magic, SizeOf(Magic)) <> SizeOf(Magic)) or (Magic <> IMAGE_NT_SIGNATURE) or (Stream.Read(Head, SizeOf(Head)) <> SizeOf(Head)) then Exit;
      case Head.Machine of
        IMAGE_FILE_MACHINE_I386 : Result:= 32;
        IMAGE_FILE_MACHINE_AMD64: Result:= 64;
      end;
    finally
      Stream.Free;
    end;
  except
    on E: EStreamError do Result:= 0; { it cannot be read: the caller tells the error of the load }
  end;
end;

function DllFaultText(const pFile: string; pError: Cardinal): string;
begin
  if not FileExists(pFile) then Exit('is missing.');
  var Bits: Integer:= BitsOfFile(pFile);
  if (Bits <> 0) and (Bits <> OWN_BITS) then
    Exit(Format('is for %d-bit programs, and this is the %d-bit drag-lint.', [Bits, OWN_BITS]));
  case pError of
    ERROR_MOD_NOT_FOUND : Result:= 'cannot be loaded: another DLL it needs is missing.';
    ERROR_BAD_EXE_FORMAT: Result:= 'is damaged: it is no working DLL.';
  else
    Result:= Format('cannot be loaded: %s (Windows error %d).', [Trim(SysErrorMessage(pError)).TrimRight(['.']), pError]);
  end;
end;

{ From the folder of the program first, by its full path; else where Windows looks. The path that was tried goes to pTried. }
function LoadOwnDll(const pName: string; out pTried: string): HMODULE;
begin
  pTried:= ExtractFilePath(ParamStr(0)) + pName;
  if FileExists(pTried) then Exit(LoadLibrary(PChar(pTried))); // dl:ok handle-leak -- MSG312: loaded on purpose until the process ends; every verb needs it
  Result:= LoadLibrary(PChar(pName)); // dl:ok handle-leak -- MSG312: as above
end;

function Sentence(const pTried, pWhat: string): string;
begin
  Result:= Format('%s %s'#13#10'  File: %s'#13#10'  The program and its DLLs belong together: install or unpack drag-lint again.',
    [ExtractFileName(pTried), pWhat, pTried]);
end;

{ The first routine that the program takes from pModule and that is not there. }
function MissingRoutine(pModule: HMODULE; const pImport: TDelayImport; pBase: NativeUInt): string;
begin
  Result:= '';
  var Entry: PNativeUInt:= PNativeUInt(pBase + pImport.Names);
  while Entry^ <> 0 do
  begin
    if NativeInt(Entry^) > 0 then { the highest bit marks an import by number; ours all go by name }
    begin
      var Name: PAnsiChar:= PAnsiChar(pBase + Entry^ + SizeOf(Word) { the hint before the name });
      if GetProcAddress(pModule, Name) = nil then Exit(string(AnsiString(Name)));
    end;
    Inc(Entry);
  end;
end;

{ The delayed imports of this program; nil when it has none. }
function FirstDelayImport(out pBase: NativeUInt): PDelayImport;
begin
  pBase:= GetModuleHandle(nil);
  var Nt: PImageNtHeaders:= PImageNtHeaders(pBase + NativeUInt(PImageDosHeader(pBase)._lfanew));
  var Place: DWORD:= Nt.OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_DELAY_IMPORT].VirtualAddress;
  Result:= if Place = 0 then nil else PDelayImport(pBase + Place);
end;

function UnusableDllText: string;
var
  Base : NativeUInt;
  Tried: string;
begin
  QuietSystemBoxes;
  var Import: PDelayImport:= FirstDelayImport(Base);
  if Import <> nil then
    while Import.DllName <> 0 do
    begin
      if Import.Attributes and RVA_BASED <> 0 then
      begin
        var Name: string:= string(AnsiString(PAnsiChar(Base + Import.DllName)));
        if Name.StartsWith(OUR_DLL_PREFIX, True) then
        begin
          if ExtractFileExt(Name) = '' then Name:= Name + '.dll';
          var Module: HMODULE:= LoadOwnDll(Name, Tried);
          if Module = 0 then Exit(Sentence(Tried, DllFaultText(Tried, GetLastError)));
          var Lacks: string:= MissingRoutine(Module, Import^, Base);
          if Lacks <> '' then Exit(Sentence(Tried, 'is of another version: it has no routine ' + Lacks + '.'));
        end;
      end;
      Inc(Import);
    end;
  if LoadOwnDll(SQLITE_DLL, Tried) = 0 then Exit(Sentence(Tried, DllFaultText(Tried, GetLastError)));
  Result:= '';
end;

initialization
  if not ModuleIsPackage then QuietSystemBoxes;

end.
