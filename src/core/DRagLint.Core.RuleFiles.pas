unit DRagLint.Core.RuleFiles;

{ 2.10: where a data file of the rules folder is read from. Every reader asks here, so --rules-dir moves all of them:
  before, only the .scm rules, the labels and the house profiles came from the given folder. }

interface

/// <summary>Names the folder of --rules-dir for this run.</summary>
/// <param name="pFolder">The folder as given; '' = the folder rules beside the engine.</param>
/// <remarks>Call it once per command, before any rule runs.</remarks>
procedure UseRulesFolder(const pFolder: string);

/// <summary>The path of one data file of the rules folder.</summary>
/// <param name="pName">The file name without a folder, such as visual-classes.json.</param>
/// <param name="pFolder">A folder that goes before the one of UseRulesFolder; '' = that one.</param>
/// <returns>The file in the given folder. When it is not there, the one beside the engine; when that is missing too, the path in the given
/// folder, so the caller reports the missing file as before.</returns>
/// <remarks>The first time a file is taken from beside the engine instead, stderr says so. Thread-safe.</remarks>
function RuleDataFile(const pName: string; const pFolder: string = ''): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.SyncObjs,
  System.StrUtils;

var
  GFolder: string;
  GNoted : TArray<string>; { the files the note was written for }
  GLock  : TCriticalSection;

procedure UseRulesFolder(const pFolder: string);
begin
  GLock.Enter;
  try
    GFolder:= pFolder;
    GNoted:= nil;
  finally
    GLock.Leave;
  end;
end;

procedure NoteOnce(const pName, pFolder, pUsed: string);
begin
  GLock.Enter;
  try
    if MatchText(pName, GNoted) then Exit;
    GNoted:= GNoted + [pName];
    Writeln(ErrOutput, Format('drag-lint: note: %s is not in %s; %s is used', [pName, ExcludeTrailingPathDelimiter(pFolder), pUsed]));
  finally
    GLock.Leave;
  end;
end;

function RuleDataFile(const pName, pFolder: string): string;
begin
  var Beside: string:= TPath.Combine(ExtractFilePath(ParamStr(0)) + 'rules', pName);
  var Folder: string:= if pFolder <> '' then pFolder else GFolder;
  if Folder = '' then Exit(Beside);
  Result:= TPath.Combine(Folder, pName);
  if TFile.Exists(Result) or SameText(ExpandFileName(Result), ExpandFileName(Beside)) or not TFile.Exists(Beside) then Exit;
  NoteOnce(pName, Folder, Beside);
  Result:= Beside;
end;

initialization
  GLock:= TCriticalSection.Create;

finalization
  GLock.Free;

end.