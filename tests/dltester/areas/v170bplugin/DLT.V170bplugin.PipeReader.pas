unit DLT.V170bplugin.PipeReader;

/// <summary>PLUGINIO (1.70): the plugin's engine-call pipe reader. (1) The Structure panel's fetch reads the child
/// through the shared bounded runner (ProcRun.RunCaptureStdout), not an unbounded ReadFile, so a hung engine is killed
/// and reported. (2) The runner decodes the child's bytes as UTF-8 ONCE, so non-ASCII text survives and a sequence
/// split across pipe reads is not broken.</summary>
/// <remarks>The reader is linked in-process; the fake child is cmd.exe / powershell.exe. Category v170bplugin.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Pipe reader behaviour.</summary>
  [TestFixture]
  [Category('v170bplugin')]
  TDLV170bPipeReaderTest = class
  public
    /// <summary>A large UTF-8 file with 2-, 3- and 4-byte characters comes back intact.</summary>
    [Test] procedure Utf8SurvivesChunking;
    /// <summary>A child that never ends is killed at the stall budget and the run reports the timeout.</summary>
    [Test] procedure AHungChildIsKilledAtTheBudget;
    /// <summary>The Structure panel fetch goes through RunCaptureStdout and owns no ReadFile.</summary>
    [Test] procedure StructureFetchUsesTheBoundedRunner;
    /// <summary>The streaming runner (AOnChunk path) hands each line over as UTF-8 text, also when a multibyte character straddles a 4 KB pipe boundary, and for the unterminated last line.</summary>
    [Test] procedure StreamingDecodesUtf8AcrossChunks;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  System.Classes,
  DLT.Paths,
  DragLint.Plugin.ProcRun;

procedure TDLV170bPipeReaderTest.Utf8SurvivesChunking;
begin
  var Unit1: string:= 'a' + Char($00E9) + Char($4E2D) + Char($D83D) + Char($DE00) + #13#10;
  var Text: string:= '';
  for var I:= 1 to 20000 do Text:= Text + Unit1;
  var F: string:= TPath.Combine(TDLWorkDir.New('plugio'), 'utf8-' + IntToStr(GetCurrentProcessId) + '.txt');
  TFile.WriteAllText(F, Text, TUTF8Encoding.Create(False));
  try
    var Output: string;
    var Code: Integer:= RunCaptureStdout('cmd.exe /c type "' + F + '"', Output, 20000);
    Assert.AreEqual(0, Code);
    Assert.AreEqual(Length(Text), Length(Output), 'decoded length');
    Assert.IsTrue(Text = Output, 'decoded text differs');
  finally
    TFile.Delete(F);
  end;
end;

procedure TDLV170bPipeReaderTest.AHungChildIsKilledAtTheBudget;
begin
  var Output: string;
  var Started: UInt64:= GetTickCount64;
  var Code: Integer:= RunCaptureStdout('waitfor.exe /t 60 DLTV170bNeverSignalled', Output, 1500);  // a quiet child that waits 60 s (P5: twins spawn no PowerShell)
  Assert.AreEqual(PROCRUN_TIMED_OUT_EXIT_CODE, Code);
  Assert.IsTrue(GetTickCount64 - Started < 30000, 'returned long after the budget');
end;

procedure TDLV170bPipeReaderTest.StructureFetchUsesTheBoundedRunner;
begin
  var Src: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.StructureCache.pas'), TEncoding.ANSI);
  Assert.IsTrue(Src.Contains('RunCaptureStdout('), 'the fetch uses the bounded runner');
  Assert.IsFalse(Src.Contains('ReadFile('), 'no unbounded pipe read is left in the unit');
end;

procedure TDLV170bPipeReaderTest.StreamingDecodesUtf8AcrossChunks;
begin
  { 4094 ASCII bytes, then a 3-byte character starting at byte 4095: it straddles the 4096-byte pipe boundary. }
  var Wide: string:= Char($4E2D) + Char($00E9) + Char($D83D) + Char($DE00) + 'z';
  var Line1: string:= StringOfChar('a', 4094) + Wide;
  var Line2: string:= 'b' + Wide;
  var F: string:= TPath.Combine(TDLWorkDir.New('plugio'), 'stream-' + IntToStr(GetCurrentProcessId) + '.txt');
  TFile.WriteAllText(F, Line1 + #13#10 + Line2 + #13#10 + Wide, TUTF8Encoding.Create(False));
  try
    var Lines: TStringList:= TStringList.Create;
    try
      var Code: Integer:= 0;
      var Ok: Boolean:= RunCaptureStreaming('cmd.exe /c type "' + F + '"',
        procedure(ALine: string) begin Lines.Add(ALine) end, Code, 20000);
      Assert.IsTrue(Ok, 'run started');
      Assert.AreEqual(0, Code);
      Assert.AreEqual(3, Lines.Count, 'line count');
      Assert.IsTrue(Lines[0] = Line1, 'line 1 (straddles the 4 KB boundary) differs');
      Assert.IsTrue(Lines[1] = Line2, 'line 2 differs');
      Assert.IsTrue(Lines[2] = Wide, 'unterminated last line differs');
    finally
      Lines.Free;
    end;
  finally
    TFile.Delete(F);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bPipeReaderTest);

end.
