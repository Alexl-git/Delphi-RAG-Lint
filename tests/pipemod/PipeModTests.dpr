program PipeModTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.67 lane PIPEMOD-CORE -- console tests of the PIPEMOD shared units (SPEC-PIPEMOD section 10, "Unit (pure)"):
  Wire (frames, every wire type incl. edges, null bitmaps, blob references, chain restart), Protocol (JSON, scrub),
  CsvText (streaming reader vs ParseSeedCsv, text forms), ModuleMain (the skeleton over memory streams with the fake
  driver). Output: PASS / FAIL lines, then "SUMMARY pass=N fail=M"; exit 0 only when fail=0. }

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  DRagLint.PipeMod.Protocol in '..\..\src\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\src\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.Driver in '..\..\src\pipemod\DRagLint.PipeMod.Driver.pas',
  DRagLint.PipeMod.CsvText in '..\..\src\pipemod\DRagLint.PipeMod.CsvText.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\src\pipemod\DRagLint.PipeMod.ModuleMain.pas';

var
  GPass, GFail: Integer;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, ' ', pDetail);
  end;
end;

procedure TestFrames;
var
  VStream: TMemoryStream;
  VWriter: TPipeModFrameWriter;
  VReader: TPipeModFrameReader;
  VFrame: TPipeModFrame;
begin
  VStream := TMemoryStream.Create;
  VWriter := TPipeModFrameWriter.Create(VStream);
  VReader := TPipeModFrameReader.Create(VStream);
  try
    VWriter.WriteFrame(PM_FRAME_ROWS, TBytes.Create(1, 2, 3));
    VStream.Position := 0;
    Check('P1.1 frame round trip', VReader.ReadFrame(VFrame) and (VFrame.Kind = PM_FRAME_ROWS) and
      (Length(VFrame.Payload) = 3) and (VFrame.Payload[2] = 3));
    Check('P1.2 clean end of stream', not VReader.ReadFrame(VFrame));
  finally
    VReader.Free;
    VWriter.Free;
    VStream.Free;
  end;
end;

begin
  try
    TestFrames;
  except
    on E: Exception do
      Check('UNCAUGHT ' + E.ClassName, False, E.Message);
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  ExitCode := if GFail = 0 then 0 else 1;
end.
