unit DRagLint.Lint.IndexRuleTrust;

/// <summary>Which rules that came with a project may run on this machine.</summary>
/// <remarks>The folder _D-RAG\rules can come with a project somebody else wrote. Its queries run only after the user has allowed
/// them (`drag-lint rule-allow`, DL Console). The answer is kept per user in %LOCALAPPDATA%\drag-lint\own-rules-allowed, one
/// small file per folder, never in the project: a project cannot allow itself. It names each rule by the hash of its content, so a
/// rule that is added or changed later, for example by a pull, is asked for again. A copy of the project in another folder is
/// another project. An answer of drag-lint 2.11 and older holds no hashes and counts as none.</remarks>

interface

uses
  DRagLint.Lint.IndexRuleFile;

type
  /// <summary>What the user has said about one folder of rules.</summary>
  TIndexRuleAnswer = record
    /// <summary>The hashes of the rules that may run; nil = the user has allowed none.</summary>
    Digests: TArray<string>;
    /// <summary>May this rule run?</summary>
    /// <param name="pRule">A rule as TIndexRuleFile read it.</param>
    /// <returns>True when exactly this content was allowed. A file that could not be read runs nothing: beside allowed rules it counts
    /// as covered, so that the run names its fault.</returns>
    function Covers(const pRule: TIndexRule): Boolean;
    /// <summary>May all these rules run?</summary>
    /// <param name="pRules">The rules.</param>
    /// <returns>True when each of them is covered, also when there is none.</returns>
    function CoversAll(const pRules: TArray<TIndexRule>): Boolean;
  end;

  /// <summary>The rules of your own that the user has allowed.</summary>
  TIndexRuleTrust = class
  public
    /// <summary>Reads the answer for a folder.</summary>
    /// <param name="pRulesFolder">The folder _D-RAG\rules of a project; '' = none.</param>
    /// <returns>The answer; one without hashes when there is none or it cannot be read.</returns>
    class function AnswerFor(const pRulesFolder: string): TIndexRuleAnswer; static;
    /// <summary>Allows rules with the content they were read with. What was allowed before stays allowed.</summary>
    /// <param name="pRulesFolder">The folder _D-RAG\rules of a project.</param>
    /// <param name="pRules">The rules.</param>
    /// <exception cref="EInOutError">The answer cannot be stored.</exception>
    class procedure Allow(const pRulesFolder: string; const pRules: TArray<TIndexRule>); static;
    /// <summary>Takes the permission for the whole folder back. Repeating it changes nothing.</summary>
    /// <param name="pRulesFolder">The folder _D-RAG\rules of a project.</param>
    /// <remarks>An answer that cannot be removed raises the exception of TFile.Delete.</remarks>
    class procedure Revoke(const pRulesFolder: string); static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  DRagLint.Core.ContextDefaults,
  DRagLint.Core.DirWalk;

const
  ALLOWED_FOLDER = 'own-rules-allowed';
  DIGEST_MARK    = 'sha256 '; { a line of the answer: this mark, the hash, a blank, the file name for people }

function TIndexRuleAnswer.Covers(const pRule: TIndexRule): Boolean;
begin
  Result:= if pRule.Digest = '' then Digests <> nil else MatchText(pRule.Digest, Digests);
end;

function TIndexRuleAnswer.CoversAll(const pRules: TArray<TIndexRule>): Boolean;
begin
  for var Rule: TIndexRule in pRules do
    if not Covers(Rule) then Exit(False);
  Result:= True;
end;

{ The folder as it is compared: full path, lower case, no closing backslash. }
function PlainFolder(const pFolder: string): string;
begin
  Result:= LowerCase(ExcludeTrailingPathDelimiter(TPath.GetFullPath(pFolder)));
end;

{ The file with the answer for a folder; '' = there is no place for it. }
function AnswerFile(const pFolder: string): string;
begin
  Result:= DragLintLocalDataDir;
  if Result <> '' then
    Result:= TPath.Combine(TPath.Combine(Result, ALLOWED_FOLDER), THashSHA2.GetHashString(PlainFolder(pFolder)) + '.txt');
end;

{ The lines of an answer that name a rule. }
function RuleLines(const pAnswerFile: string): TArray<string>;
begin
  Result:= nil;
  if (pAnswerFile = '') or not TFile.Exists(pAnswerFile) then Exit;
  try
    for var Line: string in TFile.ReadAllLines(pAnswerFile, TEncoding.UTF8) do
      if Line.StartsWith(DIGEST_MARK) then Result:= Result + [Line];
  except
    on E: EInOutError do Result:= nil;  { what cannot be read allows nothing }
    on E: EStreamError do Result:= nil;
  end;
end;

class function TIndexRuleTrust.AnswerFor(const pRulesFolder: string): TIndexRuleAnswer;
begin
  Result:= Default(TIndexRuleAnswer);
  if pRulesFolder = '' then Exit;
  for var Line: string in RuleLines(AnswerFile(pRulesFolder)) do
    Result.Digests:= Result.Digests + [Line.Substring(Length(DIGEST_MARK)).Split([' '])[0]];
end;

class procedure TIndexRuleTrust.Allow(const pRulesFolder: string; const pRules: TArray<TIndexRule>);
begin
  var Known: TIndexRuleAnswer:= AnswerFor(pRulesFolder);
  var Answer: string:= AnswerFile(pRulesFolder);
  if Answer = '' then raise EInOutError.Create('LOCALAPPDATA is not set: the answer has no place');
  var Lines: TArray<string>:= RuleLines(Answer);
  for var Rule: TIndexRule in pRules do
    if (Rule.Digest <> '') and not Known.Covers(Rule) then
      Lines:= Lines + [DIGEST_MARK + Rule.Digest + ' ' + TPath.GetFileName(Rule.FileName)];
  CreateFolderOf(Answer);
  TFile.WriteAllLines(Answer, [PlainFolder(pRulesFolder)] + Lines, TEncoding.UTF8); { the first line is for people; the name of the file decides }
end;

class procedure TIndexRuleTrust.Revoke(const pRulesFolder: string);
begin
  var Answer: string:= AnswerFile(pRulesFolder);
  if (Answer <> '') and TFile.Exists(Answer) then TFile.Delete(Answer);
end;

end.
