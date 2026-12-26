unit DRagLint.Lint.IndexRuleTrust;

/// <summary>Which projects may run their own rules on this machine.</summary>
/// <remarks>The folder _D-RAG\rules can come with a project somebody else wrote. Its queries run only after the user has allowed
/// that folder once (`drag-lint rule-allow`, DL Console). The answer is kept per user in
/// %LOCALAPPDATA%\drag-lint\own-rules-allowed, one small file per folder, never in the project: a project cannot allow itself.
/// A copy of the project in another folder is another project.</remarks>

interface

type
  /// <summary>The folders with rules of your own that the user has allowed.</summary>
  TIndexRuleTrust = class
  public
    /// <summary>May the rules of this folder run?</summary>
    /// <param name="pRulesFolder">The folder _D-RAG\rules of a project.</param>
    /// <returns>True when the user has allowed it; False also when the answer cannot be read.</returns>
    class function IsAllowed(const pRulesFolder: string): Boolean; static;
    /// <summary>Allows the folder, or takes that back. Repeating it changes nothing.</summary>
    /// <param name="pRulesFolder">The folder _D-RAG\rules of a project.</param>
    /// <param name="pAllowed">True = its rules may run.</param>
    /// <exception cref="EInOutError">The answer cannot be stored.</exception>
    class procedure SetAllowed(const pRulesFolder: string; pAllowed: Boolean); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  DRagLint.Core.ContextDefaults;

const
  ALLOWED_FOLDER = 'own-rules-allowed';

{ The folder as it is compared: full path, lower case, no closing backslash. }
function PlainFolder(const pFolder: string): string;
begin
  Result:= LowerCase(ExcludeTrailingPathDelimiter(TPath.GetFullPath(pFolder)));
end;

{ The file that says yes to a folder; '' = there is no place for it. }
function AnswerFile(const pFolder: string): string;
begin
  Result:= DragLintLocalDataDir;
  if Result <> '' then
    Result:= TPath.Combine(TPath.Combine(Result, ALLOWED_FOLDER), THashSHA2.GetHashString(PlainFolder(pFolder)) + '.txt');
end;

class function TIndexRuleTrust.IsAllowed(const pRulesFolder: string): Boolean;
begin
  if pRulesFolder = '' then Exit(False);
  var Answer: string:= AnswerFile(pRulesFolder);
  Result:= (Answer <> '') and TFile.Exists(Answer);
end;

class procedure TIndexRuleTrust.SetAllowed(const pRulesFolder: string; pAllowed: Boolean);
begin
  if IsAllowed(pRulesFolder) = pAllowed then Exit;
  var Answer: string:= AnswerFile(pRulesFolder);
  if Answer = '' then raise EInOutError.Create('LOCALAPPDATA is not set: the answer has no place');
  if pAllowed then
  begin
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Answer));
    TFile.WriteAllText(Answer, PlainFolder(pRulesFolder), TEncoding.UTF8); { the text is for people; the name decides }
  end
  else TFile.Delete(Answer);
end;

end.