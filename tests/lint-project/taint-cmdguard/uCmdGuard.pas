unit uCmdGuard;

{ 1.68 FP168-MISC-B FP151-5 fixture (owner ruling OQ10: FileExists is NOT a sanitizer for CWE-78,
  but a command sink whose tainted program path is guarded by FileExists / DirectoryExists is a HINT,
  not an error).
  Shape from ORM3 CLIENT uOcrProcessRunner.pas: `if not FileExists(AExe) then Exit;` then the
  command line built from AExe reaches CreateProcess. Lines tagged GUARDED must carry a
  taint-command-injection finding at severity hint; lines tagged UNGUARDED must carry one at its
  normal severity (error): the positive controls. }

interface

type
  TRunner = class
  public
    procedure RunGuarded(const AExe, AArgs: string);
    procedure RunGuardedDirect(const AExe: string);
    procedure RunUnguarded(const AExe, AArgs: string);
    procedure RunOtherGuard(const AExe, ACfg: string);
    procedure RunDirGuard(const ADir: string);
    procedure Go;
  end;

implementation

procedure TRunner.RunGuarded(const AExe, AArgs: string);
var
  CmdLine: string;
begin
  if not FileExists(AExe) then Exit;
  CmdLine := '"' + AExe + '" ' + AArgs;
  CreateProcess(nil, PChar(CmdLine), nil, nil, False, 0, nil, nil, SI, PI); // GUARDED via the command-line local
end;

procedure TRunner.RunGuardedDirect(const AExe: string);
begin
  if FileExists(AExe) then
    ShellExecute(0, 'open', PChar(AExe), nil, nil, 1); // GUARDED the guarded name is the sink argument
end;

procedure TRunner.RunUnguarded(const AExe, AArgs: string);
var
  CmdLine: string;
begin
  CmdLine := '"' + AExe + '" ' + AArgs;
  CreateProcess(nil, PChar(CmdLine), nil, nil, False, 0, nil, nil, SI, PI); // UNGUARDED positive control
end;

procedure TRunner.RunOtherGuard(const AExe, ACfg: string);
begin
  if not FileExists(ACfg) then Exit;
  ShellExecute(0, 'open', PChar(AExe), nil, nil, 1); // UNGUARDED FileExists on a different value is no guard
end;

procedure TRunner.RunDirGuard(const ADir: string);
begin
  if TDirectory.Exists(ADir) then
    ShellExecute(0, 'open', PChar(ADir), nil, nil, 1); // GUARDED a directory-existence test counts too
end;

procedure TRunner.Go;
begin
  RunGuarded(GetEnvironmentVariable('OCR_EXE'), 'x');
  RunGuardedDirect(GetEnvironmentVariable('OCR_EXE'));
  RunUnguarded(GetEnvironmentVariable('OCR_EXE'), 'x');
  RunOtherGuard(GetEnvironmentVariable('OCR_EXE'), 'c.ini');
  RunDirGuard(GetEnvironmentVariable('OCR_DIR'));
end;

end.