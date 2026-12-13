unit ProcessBareExeName;

// Fixture of rule process-bare-exe-name: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

procedure Launch(pCmd: PChar);
begin
  WinExec('notepad.exe', 0);  {FIRE}
  ShellExecute(0, 'open', 'tool.exe', nil, nil, 1);  {FIRE}
  CreateProcess(nil, 'tool.exe /x', nil, nil, False, 0, nil, nil, SI, PI);  {FIRE}
  CreateProcess('tool2.exe', nil, nil, nil, False, 0, nil, nil, SI, PI);  {FIRE}
  WinExec('C:\Windows\notepad.exe', 0);
  ShellExecute(0, 'open', 'C:\Tools\tool.exe', nil, nil, 1);
  CreateProcess(nil, 'C:\Tools\tool.exe /x', nil, nil, False, 0, nil, nil, SI, PI);
  CreateProcess(nil, pCmd, nil, nil, False, 0, nil, nil, SI, PI);
end;

end.
