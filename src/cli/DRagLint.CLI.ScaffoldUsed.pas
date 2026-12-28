unit DRagLint.CLI.ScaffoldUsed;

{ drag-lint 2.11: `convert-scaffold --only-used`, and the message for a class that is not found. }

interface

uses
  DRagLint.CLI.Common;

/// <summary>Runs `convert-scaffold --only-used`.</summary>
/// <param name="pArgs">CallFrom and RenameTo = the two classes; ProjectPath or the first of DbPaths = the project.</param>
/// <param name="pDepth">How deep the target class is searched.</param>
/// <returns>0 = written, 1 = a class was not found, 2 = there is no project to read, or an index cannot be read.</returns>
/// <remarks>The source class may be in no index when the target is: types are then not compared, and the text says so.</remarks>
function RunUsedScaffold(const pArgs: TArgs; pDepth: Integer): Integer;

/// <summary>The message for a class that no index of a run holds.</summary>
/// <param name="pDbs">The index files of the run; one that does not open is skipped.</param>
/// <param name="pName">The name as given.</param>
/// <param name="pFlag">The flag it was given with.</param>
/// <returns>`class not found: X`, and for each class with this name in a unit one line `use: <flag> <Unit.X>`.</returns>
function NotFoundText(const pDbs: TArray<string>; const pName, pFlag: string): string;

implementation

uses
  System.SysUtils
, System.StrUtils
, DRagLint.Core.Interfaces
, DRagLint.Core.OutputEncoding
, DRagLint.CLI.ComponentReport
, DRagLint.Report.ComponentFit
, DRagLint.Report.ScaffoldUsed
  ;

const
  EXIT_OK = 0;
  EXIT_NO_CLASS = 1;
  EXIT_USAGE = 2;
  FLAG_FROM = '--from';
  FLAG_TO = '--to';

function NotFoundText(const pDbs: TArray<string>; const pName, pFlag: string): string;
begin
  var Stores: TArray<ISymbolStore>:= nil;
  for var Db in pDbs do
  begin
    var Readable:= False;
    var Store: ISymbolStore:= if FileExists(Db) then OpenReadOnlyStore(Db, Readable, True) else nil;
    if Readable then
      Stores:= Stores + [Store];
  end;
  Result:= ClassNotFoundText(Stores, pName, pFlag);
end;

function UnitOf(const pName: string): string;
begin
  Result:= pName.Substring(0, pName.LastIndexOf('.'));
end;

function RunUsedScaffold(const pArgs: TArgs; pDepth: Integer): Integer;
begin
  var Input: TComponentInput;
  var Why:= ReadComponentInput(pArgs.ProjectPath, '', pArgs.DbPaths, '', [pArgs.CallFrom], Input);
  if (Why = '') and (Length(Input.Forms.Forms) = 0) and ((pArgs.ProjectPath = '') or (Input.Code.FilesRead = 0)) then
    Why:= '--only-used needs the project: --project <x.dproj|x.dpr>, or its index as the first --db';
  if (Why = '') and (Length(Input.Stores) = 0) then
    Why:= 'no index holds ' + pArgs.RenameTo + ' (--db <library index>)';
  if Why <> '' then
  begin
    Writeln('ERROR: ', Why);
    Exit(EXIT_USAGE);
  end;
  { a source class in another unit is a wrong name; one in no index at all is a library without an index }
  var Known:= ClassCandidates(Input.Stores, pArgs.CallFrom);
  if (Length(Known) > 0) and not MatchText(pArgs.CallFrom, Known) then
  begin
    Writeln(ClassNotFoundText(Input.Stores, pArgs.CallFrom, FLAG_FROM));
    Exit(EXIT_NO_CLASS);
  end;
  if not MatchText(pArgs.RenameTo, ClassCandidates(Input.Stores, pArgs.RenameTo)) then
  begin
    Writeln(ClassNotFoundText(Input.Stores, pArgs.RenameTo, FLAG_TO));
    Exit(EXIT_NO_CLASS);
  end;
  var Header:= Format('#convert %s -> %s', [pArgs.CallFrom, pArgs.RenameTo]);
  if not SameText(UnitOf(pArgs.RenameTo), UnitOf(pArgs.CallFrom)) then
    Header:= Header + ', ' + UnitOf(pArgs.RenameTo);
  var Lines:= [Header];
  if Length(Known) = 0 then
    Lines:= Lines + ['#note the source class is in no index: types and event parameters are not compared'];
  if Input.ProjectDb = '' then
    Lines:= Lines + ['#note no project index: only the form files were read, not the code'];
  Lines:= Lines + UsedScaffoldLines(Input.Stores, pArgs.CallFrom, pArgs.RenameTo, Input.Forms, Input.Code, pDepth);
  var Text:= string.Join(sLineBreak, Lines) + sLineBreak;
  if pArgs.Output <> '' then
  begin
    WriteOutputFile(pArgs.Output, Text);
    Writeln('Wrote ', pArgs.Output);
  end
  else
    WriteStdoutDocument(Text);
  Result:= EXIT_OK;
end;

end.