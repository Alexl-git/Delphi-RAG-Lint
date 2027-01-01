unit DRagLint.CLI.LooseFix;

{ MSG312: repairs in a file that neither a project nor an index knows. No project build can prove them, so each unit is compiled by
  itself, before and after. Where that is not possible, only repairs that cannot break a build are written. The text of
  "nobody compiled this" is here too: every command that changes files without a build says it in the same words. }

interface

uses
  DRagLint.Refactor.TextEdit;

type
  /// <summary>A repair that is not written, and why.</summary>
  THeldFix = record
    /// <summary>The owner key of the repair (TTextEdit.Owner).</summary>
    Owner: string;
    /// <summary>The possible_reason: REASON_NOT_COMPILED or REASON_DOES_NOT_COMPILE.</summary>
    Reason: string;
  end;

  /// <summary>How to look at the files.</summary>
  TLooseOptions = record
    /// <summary>--no-compile-gate: write everything, compile nothing.</summary>
    Unbuilt: Boolean;
    /// <summary>--platform, or '' for Win64.</summary>
    Platform: string;
    /// <summary>--rsvars, or '' for the installed RAD Studio.</summary>
    RsVars: string;
  end;

  /// <summary>A file that is written without a build.</summary>
  TUnbuiltFile = record
    /// <summary>The file.</summary>
    Path: string;
    /// <summary>Why nothing was compiled.</summary>
    Why: string;
  end;

  /// <summary>What may be written, and what to say about it.</summary>
  TLooseCheck = record
    /// <summary>The edits to write.</summary>
    Edits: TArray<TTextEdit>;
    /// <summary>The repairs that stay out.</summary>
    Held: TArray<THeldFix>;
    /// <summary>What to say before the write: compiled, refused or held.</summary>
    Lines: TArray<string>;
    /// <summary>The files that are written unbuilt.</summary>
    Unbuilt: TArray<TUnbuiltFile>;
    /// <summary>True when a unit that compiled does not compile with its repairs: nothing is written to it.</summary>
    Failed: Boolean;
    /// <summary>The reason a repair is held for.</summary>
    /// <param name="pOwner">The owner key of the repair.</param>
    /// <returns>'' when it is not held.</returns>
    function ReasonOf(const pOwner: string): string;
    /// <summary>What to say about the unbuilt files once they are written.</summary>
    /// <param name="pBackup">True when the run keeps backups.</param>
    /// <returns>One NotCompiledLine for each file, with the name the backup really has.</returns>
    /// <remarks>Call it after the write: before it no backup is there, and the write may still be refused.</remarks>
    function WrittenLines(pBackup: Boolean): TArray<string>;
  end;

const
  /// <summary>possible_reason: no compiler looked at the file, and the repair changes code.</summary>
  REASON_NOT_COMPILED = 'not-compiled';
  /// <summary>possible_reason: the unit compiled before the repairs of this run and not with them.</summary>
  REASON_DOES_NOT_COMPILE = 'does-not-compile';

/// <summary>Compiles every unit of the edits by itself, before and after, and keeps the edits that may be written.</summary>
/// <param name="pEdits">The edits of the run; a file is one group, whatever the case of its name.</param>
/// <param name="pOptions">How to look at the files.</param>
/// <returns>The edits to write, the repairs held back and the lines to show.</returns>
/// <remarks>Writes nothing to the files themselves; the trial copy is in the temp folder and is removed. A missing compiler is
/// no error: that is the case "not compiled".</remarks>
function CheckLooseFiles(const pEdits: TArray<TTextEdit>; const pOptions: TLooseOptions): TLooseCheck;

/// <summary>The line every command prints that changed files without a build.</summary>
/// <param name="pWhy">Why nothing was compiled, e.g. 'no project known'.</param>
/// <param name="pBackups">The backup files; none gives 'no backup'.</param>
/// <returns>'not compiled: WHY; backup: FILE', with the number of files when there are several.</returns>
function NotCompiledLine(const pWhy: string; const pBackups: TArray<string>): string; overload;

/// <summary>The same line for a command that never builds.</summary>
/// <param name="pBackups">The backup files; none gives 'no backup'.</param>
/// <returns>The line; its reason tells the user to build the project now.</returns>
function NotCompiledLine(const pBackups: TArray<string>): string; overload;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DRagLint.Core.BackupFile { NewestBackup },
  DRagLint.Core.CodeTokens,
  DRagLint.Core.DirWalk,
  DRagLint.Core.Model,
  DRagLint.Core.StudioEnv,
  DRagLint.CLI.Support;

const
  NO_PROJECT   = 'no project known';
  TRIAL_FOLDER = 'draglint_loosefix_';

type
  { One file of the run. }
  TLooseFile = class
  strict private
    FEdits: TArray<TTextEdit>;
    FState: TTextEditFileResult;
    FFolder: string;
    function EditsOf(const pOwner: string): TArray<TTextEdit>;
    function TrialPath(const pFile: string): string;
    procedure PutTrial(const pText: string);
    procedure PutForms;
  public
    constructor Create(const pEdits: TArray<TTextEdit>);
    destructor Destroy; override;
    { The first error, '' = compiled before and after. pBefore = the error is an old one. }
    function CompileBoth(const pPlatform: string; out pBefore: Boolean): string;
    { The edits that change no code; the owners of the others go to pHeld. }
    function OnlyHarmless(var pHeld: TArray<THeldFix>): TArray<TTextEdit>;
    function Owners: TArray<string>;
    property Edits: TArray<TTextEdit> read FEdits;
    property State: TTextEditFileResult read FState;
  end;

function TLooseCheck.ReasonOf(const pOwner: string): string;
begin
  Result:= '';
  for var Fix: THeldFix in Held do
    if SameText(Fix.Owner, pOwner) then Exit(Fix.Reason);
end;

function TLooseCheck.WrittenLines(pBackup: Boolean): TArray<string>;
begin
  Result:= nil;
  for var One: TUnbuiltFile in Unbuilt do
  begin
    var Backup: string:= if pBackup then NewestBackup(One.Path) else '';
    Result:= Result + [NotCompiledLine(One.Why, if Backup = '' then nil else [Backup])];
  end;
end;

function UnbuiltFile(const pPath, pWhy: string): TUnbuiltFile;
begin
  Result.Path:= pPath;
  Result.Why := pWhy;
end;

function HeldFix(const pOwner, pReason: string): THeldFix;
begin
  Result.Owner:= pOwner;
  Result.Reason:= pReason;
end;

function NotCompiledLine(const pBackups: TArray<string>): string;
begin
  Result:= NotCompiledLine('this command builds nothing, build the project now', pBackups);
end;

function NotCompiledLine(const pWhy: string; const pBackups: TArray<string>): string;
begin
  Result:= 'not compiled: ' + pWhy + '; ';
  if pBackups = nil then Exit(Result + 'no backup');
  Result:= Result + 'backup: ' + pBackups[0];
  if Length(pBackups) > 1 then Result:= Result + Format(' and %d more', [Length(pBackups) - 1]);
end;

{ The first error of a compile of the copy in pFolder, '' when it went through. }
function ErrorOf(const pUnit, pFolder, pPlatform: string): string;
begin
  Result:= '';
  var Answer:= CompileUnitInContext(pUnit, '', pPlatform, pFolder);
  for var Finding: TCompilerFinding in Answer.Findings do
    if SameText(Finding.Severity, 'Error') or SameText(Finding.Severity, 'Fatal') then
      Exit(Format('%s(%d) %s: %s', [ExtractFileName(Finding.RawPath), Finding.LineNo, Finding.Code, Finding.Message.TrimRight(['.', ' '])]));
  if Answer.ExitCode <> 0 then Result:= 'the compiler ended with code ' + IntToStr(Answer.ExitCode);
end;

{ '' when the compiler is there. }
function CompilerProblem(const pRsVars: string): string;
var
  Root, Why: string;
begin
  if pRsVars <> '' then
    Exit(if TFile.Exists(pRsVars) then '' else 'there is no compiler, ' + pRsVars + ' is missing');
  Result:= if TStudioEnv.TryRoot(Root, Why) and TFile.Exists(TStudioEnv.RsvarsBat) then '' else 'there is no compiler';
end;

constructor TLooseFile.Create(const pEdits: TArray<TTextEdit>);
var
  Skipped: Integer;
begin
  inherited Create;
  FEdits:= pEdits;
  FState:= TTextEditApplier.ApplyInMemory(pEdits, True, Skipped)[0];
  FFolder:= TPath.Combine(TPath.GetTempPath, TRIAL_FOLDER + TPath.GetGUIDFileName(False));
end;

destructor TLooseFile.Destroy;
begin
  if TDirectory.Exists(FFolder) then TDirectory.Delete(FFolder, True);
  inherited;
end;

function TLooseFile.Owners: TArray<string>;
begin
  Result:= nil;
  for var Edit: TTextEdit in FEdits do
    if not TArray.Contains<string>(Result, Edit.Owner) then Result:= Result + [Edit.Owner];
end;

function TLooseFile.EditsOf(const pOwner: string): TArray<TTextEdit>;
begin
  Result:= nil;
  for var Edit: TTextEdit in FEdits do
    if Edit.Owner = pOwner then Result:= Result + [Edit];
end;

{ The name alone, also of `C:/x/a.pas`: with the folders in it TPath.Combine would answer the user's own file. }
function TLooseFile.TrialPath(const pFile: string): string;
begin
  Result:= TPath.Combine(FFolder, ExtractFileName(NativePath(pFile)));
end;

procedure TLooseFile.PutTrial(const pText: string);
begin
  CreateFolderIfMissing(FFolder);
  TFile.WriteAllBytes(TrialPath(FState.Path), FState.Fmt.Encode(pText));
end;

{ $R *.dfm is looked for beside the unit that is compiled. }
procedure TLooseFile.PutForms;
const
  FORM_FILES: array[0..1] of string = ('.dfm', '.fmx');
begin
  for var Ending: string in FORM_FILES do
  begin
    var Form: string:= ChangeFileExt(FState.Path, Ending);
    if TFile.Exists(Form) then TFile.Copy(Form, TrialPath(Form), True);
  end;
end;

function TLooseFile.CompileBoth(const pPlatform: string; out pBefore: Boolean): string;
begin
  pBefore:= True;
  PutTrial(FState.OldText);
  PutForms;
  Result:= ErrorOf(FState.Path, FFolder, pPlatform);
  if Result <> '' then Exit;
  pBefore:= False;
  PutTrial(FState.NewText);
  Result:= ErrorOf(FState.Path, FFolder, pPlatform);
end;

function TLooseFile.OnlyHarmless(var pHeld: TArray<THeldFix>): TArray<TTextEdit>;
begin
  Result:= nil;
  for var Owner: string in Owners do
  begin
    var Mine: TArray<TTextEdit>:= EditsOf(Owner);
    if SameCode(FState.OldText, TTextEditApplier.ApplyToText(FState.Path, FState.OldText, Mine)) then Result:= Result + Mine
    else pHeld:= pHeld + [HeldFix(Owner, REASON_NOT_COMPILED)];
  end;
end;

{ The unit compiled before and does not with the repairs. }
procedure Refuse(const pFile: TLooseFile; const pError: string; var pCheck: TLooseCheck);
begin
  pCheck.Failed:= True;
  pCheck.Lines:= pCheck.Lines + [Format('REFUSED (%s): %s compiles now and does not with the repairs: %s. Nothing was written to it.',
    [REASON_DOES_NOT_COMPILE, ExtractFileName(pFile.State.Path), pError])];
  for var Owner: string in pFile.Owners do
    pCheck.Held:= pCheck.Held + [HeldFix(Owner, REASON_DOES_NOT_COMPILE)];
end;

{ Looks at one file and adds what it found to pCheck. }
procedure CheckFile(const pFile: TLooseFile; const pOptions: TLooseOptions; var pCheck: TLooseCheck);
begin
  var Path: string:= pFile.State.Path;
  var UnitName: string:= ExtractFileName(Path);

  if pOptions.Unbuilt then
  begin
    pCheck.Edits:= pCheck.Edits + pFile.Edits;
    pCheck.Unbuilt:= pCheck.Unbuilt + [UnbuiltFile(Path, NO_PROJECT + ' (--no-compile-gate)')];
    Exit;
  end;
  var Why: string:= if SameText(ExtractFileExt(Path), '.pas') then CompilerProblem(pOptions.RsVars) else 'only a unit can be compiled by itself';
  if Why = '' then
  begin
    var Before: Boolean;
    var Error: string:= pFile.CompileBoth(pOptions.Platform, Before);
    if Error = '' then
    begin
      pCheck.Edits:= pCheck.Edits + pFile.Edits;
      pCheck.Lines:= pCheck.Lines + [Format('compiled by itself before and after: %s; no project was built, %s', [UnitName, NO_PROJECT])];
      Exit;
    end;
    if not Before then
    begin
      Refuse(pFile, Error, pCheck);
      Exit;
    end;
    Why:= 'the unit does not compile by itself: ' + Error;
  end;
  var HeldBefore: Integer:= Length(pCheck.Held);
  var Harmless: TArray<TTextEdit>:= pFile.OnlyHarmless(pCheck.Held);
  pCheck.Edits:= pCheck.Edits + Harmless;
  if Harmless <> nil then pCheck.Unbuilt:= pCheck.Unbuilt + [UnbuiltFile(Path, NO_PROJECT)];
  if Length(pCheck.Held) > HeldBefore then
    pCheck.Lines:= pCheck.Lines + [Format('repairs that change code were not written to %s: %s, and %s. Give --project <X.dproj>, or --no-compile-gate to write them unbuilt.',
      [UnitName, NO_PROJECT, Why])];
end;

function CheckLooseFiles(const pEdits: TArray<TTextEdit>; const pOptions: TLooseOptions): TLooseCheck;
begin
  Result:= Default(TLooseCheck);
  var Order: TArray<string>:= nil;
  var Groups: TDictionary<string, TArray<TTextEdit>>:= TDictionary<string, TArray<TTextEdit>>.Create;
  try
    for var Edit: TTextEdit in pEdits do
    begin
      var Key: string:= LowerCase(Edit.FilePath);
      var Group: TArray<TTextEdit>;
      if not Groups.TryGetValue(Key, Group) then Order:= Order + [Key];
      Groups.AddOrSetValue(Key, Group + [Edit]);
    end;
    for var Key: string in Order do
    begin
      var OneFile: TLooseFile:= TLooseFile.Create(Groups[Key]);
      try
        CheckFile(OneFile, pOptions, Result);
      finally
        OneFile.Free;
      end;
    end;
  finally
    Groups.Free;
  end;
end;

end.
