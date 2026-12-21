unit DragLint.Plugin.ExtractConstSpec;

{ The pure part of the Extract Constant command (2.1 row F06): the engine's plan line -> the proposed name, and
  the TRefactorDialogSpec of the shared refactor dialog. No ToolsAPI, no VCL: linked into DLTester. }

interface

uses
  DragLint.Plugin.RefactorDialogModel;

/// <summary>The constant name the engine proposes in its plan.</summary>
/// <param name="pPlan">The plan run's output (`extract-constant: name &lt;Name&gt; = &lt;literal&gt; (...)`).</param>
/// <returns>The proposed name; '' when the output is not a plan (a refusal or an error text).</returns>
function ExtractConstPlanName(const pPlan: string): string;

/// <summary>The shared refactor dialog's spec for extracting the literal at one position.</summary>
/// <param name="pExe">drag-lint.exe.</param>
/// <param name="pFileName">The unit holding the literal.</param>
/// <param name="pDb">The project index.</param>
/// <param name="pLine">1-based line of the caret.</param>
/// <param name="pCol">1-based column of the caret.</param>
/// <param name="pName">The name shown in the one field (the plan's proposal).</param>
/// <returns>Verb 'lint' with the on-demand extract-constant fix arguments fixed and one required `--name` field.
/// The preview line is that command + `--preview-json`; Apply runs the engine's apply_cmd verbatim.</returns>
function ExtractConstDialogSpec(const pExe, pFileName, pDb: string; pLine, pCol: Integer; const pName: string): TRefactorDialogSpec;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  RULE_ID = 'extract-constant';
  { The engine's plan line: `extract-constant: name <Name> = <literal> (...)`. }
  PLAN_NAME_PATTERN = 'extract-constant: name (\S+) = ';

function ExtractConstPlanName(const pPlan: string): string;
begin
  var M: TMatch:= TRegEx.Match(pPlan, PLAN_NAME_PATTERN);
  Result:= '';
  if M.Success then Result:= M.Groups[1].Value;
end;

function ExtractConstDialogSpec(const pExe, pFileName, pDb: string; pLine, pCol: Integer; const pName: string): TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.What:= 'Extract Constant';
  Result.Title:= 'drag-lint: ' + Result.What;
  Result.ExePath:= pExe;
  Result.Verb:= 'lint';
  Result.FixedArgs:= ['--in', pFileName, '--db', pDb, '--enable', RULE_ID, '--fix', '--fix-rule', RULE_ID,
    '--fix-line', IntToStr(pLine), '--col', IntToStr(pCol)];
  Result.Fields:= [TRefactorField.Edit('Constant name (every occurrence of the literal in the unit is replaced)',
    '--name', pName, True)];
end;

end.
