unit DLT.V270ormbin27.Common;

/// <summary>2.7 lane ORMBIN27: compiles a fixture program against generated units and runs it on a private embedded Firebird 4.</summary>

interface

uses
  DLT.T2c4.Common;

const
  /// <summary>Bits of the Win32 compiler.</summary>
  WIN32_BITS = 32;
  /// <summary>Bits of the Win64 compiler.</summary>
  WIN64_BITS = 64;

/// <summary>Compiles a program of the scratch folder.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pBits">WIN32_BITS or WIN64_BITS.</param>
/// <param name="pProgram">The program without extension.</param>
/// <param name="pUnits">The unit search path.</param>
/// <param name="pOut">The output folder below the scratch folder.</param>
/// <returns>'' = compiled, else the error lines.</returns>
function CompileProgram(pFx: TC4Fx; pBits: Integer; const pProgram, pUnits, pOut: string): string;

/// <summary>Runs a compiled program; the test fails unless its exit code is 0.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pOut">The folder of the program below the scratch folder.</param>
/// <param name="pProgram">The program without extension.</param>
/// <param name="pArgs">Its arguments.</param>
/// <returns>The start of its output.</returns>
function StartProgram(pFx: TC4Fx; const pOut, pProgram: string; const pArgs: TArray<string>): string;

/// <summary>Runs a compiled program with the arguments fbclient.dll, a new database file, the schema file.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pOut">The folder of the program below the scratch folder.</param>
/// <param name="pProgram">The program without extension.</param>
/// <param name="pSchema">The schema file below the scratch folder.</param>
/// <returns>Its output; the test ends as passed with a SKIP line where no Firebird 4 is installed.</returns>
function StartOnFirebird(pFx: TC4Fx; const pOut, pProgram, pSchema: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T4e.Dcc;

const
  BDS_BIN = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\';
  MSG_LEN = 1500;
  RUN_TIMEOUT_MS = 120000;
  BUILD_TIMEOUT_MS = 600000;

function CompileProgram(pFx: TC4Fx; pBits: Integer; const pProgram, pUnits, pOut: string): string;
begin
  var Exe: string:= Format('%sdcc%d.exe', [BDS_BIN, pBits]);
  Assert.IsTrue(TFile.Exists(Exe), 'environment: no compiler ' + Exe);
  TDirectory.CreateDirectory(pFx.P(pOut));
  var Held: IT4eSlot:= TT4eDcc.Slot; // dl:ok write-only-local@8871 -- REVIEWED 2026-12-24 v270 ORMBIN27: the reference is the held gate slot
  var R: TDLProcResult:= TDLProcess.Run(Exe, ['-Q', '-B', '-CC', '-NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml', '-U' + pUnits,
    '-NU' + pFx.P(pOut), '-E' + pFx.P(pOut), pProgram + '.dpr'], pFx.Work, BUILD_TIMEOUT_MS);
  Held:= nil;
  Result:= '';
  if R.ExitCode <> 0 then
    for var M: TMatch in TRegEx.Matches(R.Both, '(?m)^.*(?:Error|Fatal):.*$') do
      Result:= Result + M.Value.Trim + ' | ';
  if (R.ExitCode <> 0) and (Result = '') then
    Result:= Copy(R.Both, 1, MSG_LEN);
end;

function StartProgram(pFx: TC4Fx; const pOut, pProgram: string; const pArgs: TArray<string>): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(pFx.P(pOut + '\' + pProgram + '.exe'), pArgs, pFx.Work, RUN_TIMEOUT_MS);
  Result:= Copy(R.Both, 1, MSG_LEN);
  Assert.AreEqual(0, R.ExitCode, Result);
end;

function StartOnFirebird(pFx: TC4Fx; const pOut, pProgram, pSchema: string): string;
begin
  var Embed: string:= TT4eDcc.FirebirdEmbed(pFx.P('fb'));
  if Embed = '' then
    Assert.Pass('SKIP: no Firebird 4 installed');
  var SavedFb: string:= GetEnvironmentVariable('FIREBIRD');
  SetEnvironmentVariable('FIREBIRD', PChar(Embed));
  try
    Result:= StartProgram(pFx, pOut, pProgram, [TPath.Combine(Embed, 'fbclient.dll'), pFx.P(pProgram + '.fdb'), pFx.P(pSchema)]);
  finally
    SetEnvironmentVariable('FIREBIRD', if SavedFb = '' then nil else PChar(SavedFb));
  end;
end;

end.