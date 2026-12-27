unit DLT.V290Assert.Window;

/// <summary>2.9: a failed check in the C code of the parser DLLs opens no window in a console program.</summary>
/// <remarks>Category v290assert. Before, lint of 30000 nested anonymous methods opened the "Assertion failed!" window of the C runtime and waited for a click.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The error mode of the C runtime that the parser DLLs use.</summary>
  [TestFixture]
  [Category('v290assert')]
  TDLV290AssertWindowTest = class
  public
    /// <summary>The runtime writes to stderr: this program starts the parser unit as the engine does.</summary>
    [Test] procedure CRuntime_WritesToStderr_NoWindow;
  end;

implementation

uses
  Winapi.Windows,
  TreeSitter;

procedure TDLV290AssertWindowTest.CRuntime_WritesToStderr_NoWindow;
const
  REPORT_ERRMODE = 3; { _set_error_mode answers the present mode }
  OUT_TO_STDERR  = 1;
type
  TSetCrtErrorMode = function(AMode: Integer): Integer; cdecl;
begin
  Assert.IsTrue(TTSParser <> nil, 'this program links the parser unit, as the engine does');
  var Mode: TSetCrtErrorMode:= GetProcAddress(GetModuleHandle('ucrtbase.dll'), '_set_error_mode');
  Assert.IsTrue(Assigned(Mode), '_set_error_mode of the runtime the parser DLLs use');
  Assert.AreEqual(OUT_TO_STDERR, Mode(REPORT_ERRMODE));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290AssertWindowTest);

end.
