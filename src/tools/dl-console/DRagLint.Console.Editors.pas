unit DRagLint.Console.Editors;

/// <summary>The editors the DL Console can open a source line in, ready to choose on the Settings page.</summary>
/// <remarks>Each entry is a command line for DRagLint.Console.OpenAt. An editor is offered when its program is installed.</remarks>

interface

type
  /// <summary>One editor.</summary>
  TDLEditor = record
    /// <summary>The name in the list.</summary>
    Name: string;
    /// <summary>The command line with {file}, {line} or {fileurl}; '' = the program Windows opens the file with.</summary>
    Command: string;
  end;

/// <summary>The editors found on this machine.</summary>
/// <param name="pEngine">Full path of drag-lint.exe: drag-lint-open.exe, the way into RAD Studio, is looked for beside it.</param>
/// <returns>First the Windows default, then every editor whose program exists.</returns>
function InstalledEditors(const pEngine: string): TArray<TDLEditor>;

implementation

uses
  System.IOUtils,
  System.SysUtils;

const
  { VS Code: -g file:line, https://code.visualstudio.com/docs/configure/command-line . Code.exe itself, not code.cmd: a batch file would
    show a console window. Notepad++: -n<line>, https://npp-user-manual.org/docs/command-prompt . }
  VSCODE_ARGS = ' -g "{file}:{line}"';
  NOTEPAD_ARGS = ' -n{line} "{file}"';
  RADSTUDIO_ARGS = ' "draglint://open?file={fileurl}&line={line}"';

function InstalledEditors(const pEngine: string): TArray<TDLEditor>;
var
  Editors: TArray<TDLEditor>;

  procedure Offer(const pName, pArgs: string; const pPrograms: array of string);
  var
    Exe: string;
    Editor: TDLEditor;
  begin
    for Exe in pPrograms do
      if TFile.Exists(Exe) then
      begin
        Editor.Name := pName;
        Editor.Command := '"' + Exe + '"' + pArgs;
        Editors := Editors + [Editor];
        Exit;
      end;
  end;

var
  ProgramFiles, ProgramFiles86: string;
  Standard: TDLEditor;
begin
  Standard.Name := 'Windows default (no line)';
  Standard.Command := '';
  Editors := [Standard];
  ProgramFiles := GetEnvironmentVariable('ProgramFiles');
  ProgramFiles86 := GetEnvironmentVariable('ProgramFiles(x86)');
  Offer('Visual Studio Code', VSCODE_ARGS, [GetEnvironmentVariable('LOCALAPPDATA') + '\Programs\Microsoft VS Code\Code.exe',
    ProgramFiles + '\Microsoft VS Code\Code.exe']);
  Offer('RAD Studio with the drag-lint plugin', RADSTUDIO_ARGS, [ExtractFilePath(pEngine) + 'drag-lint-open.exe',
    ExtractFilePath(ParamStr(0)) + 'drag-lint-open.exe']);
  Offer('Notepad++', NOTEPAD_ARGS, [ProgramFiles + '\Notepad++\notepad++.exe', ProgramFiles86 + '\Notepad++\notepad++.exe']);
  Result := Editors;
end;

end.
