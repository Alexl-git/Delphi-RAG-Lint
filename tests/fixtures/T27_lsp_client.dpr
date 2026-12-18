program T27_lsp_client;
{$APPTYPE CONSOLE}
uses
  System.SysUtils, System.JSON,
  DragLint.Plugin.LspClient;
var
  Client: TDragLintLspClient;
  Resp: TJSONValue;
begin
  Client := TDragLintLspClient.Create;
  try
    // 1.70.1 DOCFIX: the engine named by EXE (run_doctests_v021.ps1 -Exe / DRAGLINT_EXE) wins; the tree's
    // dll-win64 copy is only the fallback -- a worktree has none, and the spawn failed there.
    var Exe: string:= GetEnvironmentVariable('EXE');
    if Exe = '' then Exe:= ExtractFilePath(ParamStr(0)) + '..\..\third_party\dll-win64\drag-lint.exe';
    if not Client.Start(Exe) then
    begin
      Writeln('FAIL: could not spawn ' + Exe);
      Halt(1);
    end;
    if not Client.Initialize then
    begin
      Writeln('FAIL: initialize did not respond');
      Halt(1);
    end;
    Resp := Client.Request('shutdown', nil, 2000);
    if Resp = nil then
    begin
      Writeln('FAIL: shutdown timed out');
      Halt(1);
    end;
    Resp.Free;
    Client.Notify('exit', nil);
    Client.Stop;
    Writeln('OK');
  finally
    Client.Free;
  end;
end.
