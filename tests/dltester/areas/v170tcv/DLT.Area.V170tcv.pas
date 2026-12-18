unit DLT.Area.V170tcv;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-18 TESTCONVV: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "V170tcv": DLTester twins written by lane TESTCONVV (1.70.1) for PowerShell runners that had none: recv_program_block, output_file_encoding, v167_HOSTFIX_optional_columns, v167_REAL167_case_rename, v166_GH30. Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>Every twin is check for check with its runner; every engine call is a spawned or hosted engine on a scratch folder, no twin touches a real DB.</remarks>

interface

implementation

uses
  DLT.V170tcv.RecvProgramBlock,
  DLT.V170tcv.OutputFileEncoding,
  DLT.V170tcv.V167HostfixOptionalColumns,
  DLT.V170tcv.V167Real167CaseRename,
  DLT.V170tcv.V166Gh30;

end.
