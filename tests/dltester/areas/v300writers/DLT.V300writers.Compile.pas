unit DLT.V300writers.Compile;

/// <summary>2.10 R5: which units of a folder compile. The compiler is called without a project: a unit that needs more than the RTL,
/// the VCL and its folder does not compile before, and then nothing is asked of it after.</summary>

interface

uses
  System.SysUtils,
  System.Generics.Collections;

/// <summary>Compiles every .pas and .dpr of a folder with dcc64.</summary>
/// <param name="pDir">The folder.</param>
/// <returns>File name in small letters = first error line, for each one that does not compile. The caller frees it.</returns>
function BrokenUnits(const pDir: string): TDictionary<string, string>;

/// <summary>True when the compiler is installed.</summary>
function CompilerThere: Boolean;

/// <summary>One turn at the compiler: one for this process, and one of the slots all test programs of the machine share.</summary>
/// <param name="pWork">What runs a compiler, itself or through the engine.</param>
/// <remarks>Tests elsewhere wait until few compilers run: twelve threads with a compiler each would hold them up.</remarks>
procedure WithCompiler(const pWork: TProc);

implementation

uses
  System.StrUtils,
  System.SyncObjs,
  System.IOUtils,
  Winapi.Windows,
  DLT.T4e.Dcc,
  DLT.Process;

const
  BIN = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\dcc64.exe'; // dl:ok hardcoded-absolute-path@c40d -- the tool chain of the repository, as in its build scripts
  SPACES = '-NSSystem;Winapi;System.Win;Data;Vcl;FireDAC;Xml';
  LIMIT_MS = 120000;

var
  GTurn: TCriticalSection;

procedure WithCompiler(const pWork: TProc);
begin
  GTurn.Enter;
  try
    var Slot: IT4eSlot:= TT4eDcc.Slot;
    pWork();
    Slot:= nil;
  finally
    GTurn.Leave;
  end;
end;

function CompilerThere: Boolean;
begin
  Result:= TFile.Exists(BIN);
end;

procedure CompileAll(const pDir: string; pBroken: TDictionary<string, string>);
begin
  var Out: string:= pDir + '-dcu' + IntToStr(GetCurrentThreadId);
  TDirectory.CreateDirectory(Out);
  try
    for var F: string in TDirectory.GetFiles(pDir) do
    begin
      if not MatchText(ExtractFileExt(F), ['.pas', '.dpr']) then Continue;
      var R: TDLProcResult:= TDLProcess.Run(BIN, ['-Q', '-B', '-W-', '-H-', SPACES, '-U' + pDir, '-N0' + Out, '-E' + Out, F], pDir, LIMIT_MS, True);
      if R.ExitCode = 0 then Continue;
      var Said: string:= 'exit ' + IntToStr(R.ExitCode);
      for var Line: string in R.StdOut.Split([#10]) do
        if ContainsText(Line, 'error') or ContainsText(Line, 'fatal') then
        begin
          Said:= Line.Trim;
          Break;
        end;
      pBroken.Add(LowerCase(ExtractFileName(F)), Said);
    end;
  finally
    TDirectory.Delete(Out, True);
  end;
end;

function BrokenUnits(const pDir: string): TDictionary<string, string>;
begin
  var Broken: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    WithCompiler(procedure begin CompileAll(pDir, Broken); end);
  except
    Broken.Free;
    raise;
  end;
  Result:= Broken;
end;

initialization
  GTurn:= TCriticalSection.Create;

finalization
  GTurn.Free;

end.
