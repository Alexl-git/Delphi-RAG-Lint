unit DLT.Area.T210psf15;  // dl:ok unit-used-by-no-unit@d722 -- REVIEWED 2026-12-21 PSF15: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t210psf15": DLTester twins of the plugin test programs run by tests\plugin runners that had no twin (2.1 PS filler lane PSF15). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>Each runner compiled a console test program with dcc64; its plugin unit links into DLTester1 (DLTester1.dpr lists it from src\delphi-plugin; none needs ToolsAPI / designide), so the program's checks run in-process, one DUnitX test per check.</remarks>

interface

implementation

uses
  DLT.T210psf15.BookmarksCore;

end.