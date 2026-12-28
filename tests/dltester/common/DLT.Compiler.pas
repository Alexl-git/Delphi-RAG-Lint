unit DLT.Compiler;

/// <summary>The one place that says which Delphi compiler a batch of the test battery starts.</summary>
/// <remarks>RAD Studio has every compiler twice: bin\dcc64.exe is a 32-bit program, bin64\dcc64.exe the same version as a 64-bit program.
/// rsvars.bat puts bin first. The 32-bit one has no execution level in its manifest, so Windows virtualises its file access, and for each file it
/// looks for in a folder that has a copy in the user's VirtualStore the process System keeps two folder handles until the next restart: thousands
/// for one large build.</remarks>

interface

const
  /// <summary>The rsvars.bat of the RAD Studio the battery builds with.</summary>
  STUDIO_RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@8e3d -- REVIEWED 2026-12-28 TESTS311: the one Studio path of the battery's compiler start
  /// <summary>The folder of the 64-bit compilers of that RAD Studio; it has dcc32.exe too.</summary>
  STUDIO_BIN64 = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin64\';  // dl:ok hardcoded-absolute-path@1111 -- REVIEWED 2026-12-28 TESTS311: the one Studio path of the battery's compiler start
  /// <summary>The compiler for Win64, for a test that starts it without a batch.</summary>
  STUDIO_DCC64 = STUDIO_BIN64 + 'dcc64.exe';

/// <summary>The lines a batch starts with before it calls dcc32, dcc64 or msbuild.</summary>
/// <returns>`call rsvars.bat`, then bin64 at the front of PATH and the same choice for msbuild where that Studio has a compiler in bin64; lines
/// parted by CR LF, no line end behind the last.</returns>
function StudioCall: string;

implementation

function StudioCall: string;
const
  WHERE_THERE = 'if exist "%BDS%\bin64\dcc64.exe" ';
begin
  Result:= 'call "' + STUDIO_RSVARS + '" >NUL'#13#10 + WHERE_THERE + 'set "PATH=%BDS%\bin64;%PATH%"'#13#10 + WHERE_THERE + 'set "DCC_PreferredToolArchitecture=x64"';
end;

end.
