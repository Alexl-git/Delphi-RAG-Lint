program FloodServer;

{ Stands as the language server behind lsp --proxy: announces one message of 600 MB and sends it. The relay keeps a message in one buffer, so
  a proxy that may use less memory ends with an error. FLOOD_DONE names a file that is made when the first 200 MB are through.
  It ends when nobody reads it any more. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils;

const
  BLOCK = 1024 * 1024;
  MARK  = 201;
  TOTAL = 600;

begin
  var Head: AnsiString:= AnsiString(Format('Content-Length: %d'#13#10#13#10, [Int64(TOTAL) * BLOCK]));
  var Data: TBytes;
  SetLength(Data, BLOCK);
  var Out_: THandle:= GetStdHandle(STD_OUTPUT_HANDLE);
  var Done: DWORD;
  if not WriteFile(Out_, PAnsiChar(Head)^, Length(Head), Done, nil) then Exit;
  for var I: Integer:= 1 to TOTAL do
  begin
    if I = MARK then CloseHandle(CreateFile(PChar(GetEnvironmentVariable('FLOOD_DONE')), GENERIC_WRITE, FILE_SHARE_READ, nil, CREATE_ALWAYS, 0, 0));
    if not WriteFile(Out_, Data[0], BLOCK, Done, nil) then Break;
  end;
end.
