unit DLT.V300writers.Compile;

/// <summary>2.10 R5: which units of a folder compile. The compiler is called without a project: a unit that needs more than the RTL,
/// the VCL and its folder does not compile before, and then nothing is asked of it after.</summary>

interface

uses
  System.Generics.Collections;

/// <summary>Compiles every .pas and .dpr of a folder with dcc64.</summary>
/// <param name="pDir">The folder.</param>
/// <returns>File name in small letters = first error line, for each one that does not compile. The caller frees it.</returns>
function BrokenUnits(const pDir: string): TDictionary<string, string>;

/// <summary>True when the compiler is installed.</summary>
function CompilerThere: Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process;

const
  BIN = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\dcc64.exe'; // dl:ok hardcoded-absolute-path -- the tool chain of the repository, as in its build scripts
  SPACES = '-NSSystem;Winapi;System.Win;Data;Vcl;FireDAC;Xml';
  LIMIT_MS = 120000;

function CompilerThere: Boolean;
begin
  Result:= TFile.Exists(BIN);
end;

function BrokenUnits(const pDir: string): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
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
      Result.Add(LowerCase(ExtractFileName(F)), Said);
    end;
  finally
    TDirectory.Delete(Out, True);
  end;
end;

end.
