program HeldReader;

{$APPTYPE CONSOLE}

{ 2.15 LSPEND315: a session of a data module whose reader thread stands in a read that nobody can call off, until the RTL has freed its memory.
  Exit 0 and no REACHED: the program ended before that, so the thread never took a step in freed memory. REACHED on stdout: it did not.
  Run by DLT.V315lspend.Ends (category v315lspend). }

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  DRagLint.PipeMod.Protocol in '..\..\src\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\src\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\src\pipemod\DRagLint.PipeMod.ModuleMain.pas',
  PipeMod.FakeDriver in 'PipeMod.FakeDriver.pas',
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.Model in '..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.ThreadEnd in '..\..\src\core\DRagLint.Core.ThreadEnd.pas',
  DRagLint.PipeMod.CsvText in '..\..\src\pipemod\DRagLint.PipeMod.CsvText.pas',
  DRagLint.PipeMod.Driver in '..\..\src\pipemod\DRagLint.PipeMod.Driver.pas';

const
  REACHED: AnsiString = 'REACHED';
  STEP_MS = 1000;

type
  { The messages of the host, then a read without an end. }
  THeldStream = class(TMemoryStream)
  public
    function Read(var Buffer; Count: Longint): Longint; override;
  end;

var
  GRelease: THandle;

function THeldStream.Read(var Buffer; Count: Longint): Longint;
begin
  Result:= inherited Read(Buffer, Count);
  if Result = 0 then WaitForSingleObject(GRelease, INFINITE);
end;

{ The RTL calls it last, after the units and the memory manager. }
procedure Release;
begin
  var Written: DWORD;
  WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), PAnsiChar(REACHED)^, Length(REACHED), Written, nil);
  SetEvent(GRelease);
  Sleep(STEP_MS);
end;

begin
  GRelease:= CreateEvent(nil, True, False, nil);
  ExitProcessProc:= Release;
  var Host: THeldStream:= THeldStream.Create;
  var Reply: TMemoryStream:= TMemoryStream.Create;
  var Writer: TPipeModFrameWriter:= TPipeModFrameWriter.Create(Host);
  for var Name: string in [PM_T_HELLO, PM_T_CLOSE] do
  begin
    var Msg:= PmMessage(Name, 1);
    if Name = PM_T_HELLO then
    begin
      Msg.AddPair('protocol', PM_PROTOCOL);
      Msg.AddPair('protocol_min', PM_PROTOCOL_MIN);
    end;
    Writer.WriteControl(Msg);
    Msg.Free;
  end;
  Writer.Free;
  Host.Position:= 0;
  ExitCode:= RunProtocol(FakeDriverFactory(), Host, Reply, nil);
  Reply.Free;
  { Host stays: the thread reads from it }
end.
