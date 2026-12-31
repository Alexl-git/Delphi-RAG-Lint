unit DRagLint.V316.UnseenText;

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model;

type
  /// <summary>Takes back findings that say "nobody uses this" about a name that stands in text the rule did not read: a file taken in with
  /// an include directive, or a branch of a conditional that this build leaves out.</summary>
  /// <remarks>Rules: unused-parameter, write-only-local, overwrite-before-read, method-could-be-static, empty-procedure-body (the text of the
  /// routine counts); unused-global, unused-private-member (the text of the unit); unused-public-symbol and unused-global for a name of the
  /// interface section (every file of the index that names the unit; a routine that "is only referenced within its own unit": every other file). A finding
  /// whose name does not stand there is kept, so an include file alone silences nothing, except for method-could-be-static and
  /// empty-procedure-body: they speak of the whole body. An include file that is not found can name anything, but not one in front of the
  /// interface section: that is a file of defines.</remarks>
  TUnseenText = class
  public
    /// <summary>Filters the findings of a lint run.</summary>
    /// <param name="AStore">The index, for unused-public-symbol; nil = that rule is left alone.</param>
    /// <param name="AFindings">The findings.</param>
    /// <returns>AFindings without the ones the unread text disproves, in the same order.</returns>
    /// <remarks>Reads a file only when one of these rules reports in it.</remarks>
    class function Keep(const AStore: ISymbolStore; const AFindings: TArray<TLintFinding>): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.Math,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  DRagLint.Core.Encoding,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Lint.Autofix,
  DRagLint.Lint.DirectiveNames,
  DRagLint.Refactor.UnreadText,
  DRagLint.Storage.SQLite;

const
  RULE_PUBLIC = 'unused-public-symbol';
  RULE_GLOBAL = 'unused-global';
  { parts of the two messages }
  IN_INTERFACE = '(interface section)';
  OWN_UNIT_ONLY = 'only referenced within its own unit';
  { the name is looked for in the routine of the finding }
  ROUTINE_RULES: array [0..2] of string = ('unused-parameter', 'write-only-local', 'overwrite-before-read');
  { the finding speaks of the whole body }
  BODY_RULES: array [0..1] of string = ('method-could-be-static', 'empty-procedure-body');
  UNIT_RULES: array [0..1] of string = (RULE_GLOBAL, 'unused-private-member');

type
  { The unread text of one source file. }
  TUnseenFile = class
  strict private
    FPath  : string;
    FLines : TStringList;
    FHidden: THiddenNames;
    FHasAny: Boolean; { a directive that can hide text stands in the file }
    FHead  : Integer; { line of the word interface; 0 = none }
    function LeftOut(AFirst, ALast: Integer): string;
  public
    constructor Create(const APath: string);
    destructor Destroy; override;
    function Disproves(const AFinding: TLintFinding): Boolean;
    function NameIn(const AFinding: TLintFinding): string;
  end;

constructor TUnseenFile.Create(const APath: string);
begin
  inherited Create;
  FPath := APath;
  FLines:= TStringList.Create;
  if not FileExists(APath) then Exit;
  FLines.Text:= TSourceFile.ReadAllText(APath, TSourcePage.Machine);
  FHasAny:= TRegEx.IsMatch(FLines.Text, '(\{|\(\*)\$(if|i\s|include)', [roIgnoreCase]);
  if not FHasAny then Exit;
  FHidden:= THiddenNames.OfFile(APath);
  var Head: TRegEx:= TRegEx.Create('^\s*interface\b', [roIgnoreCase]);
  for var I: Integer:= 0 to FLines.Count - 1 do
    if Head.IsMatch(FLines[I]) then
    begin
      FHead:= I + 1;
      Break;
    end;
end;

destructor TUnseenFile.Destroy;
begin
  FLines.Free;
  inherited Destroy;
end;

function TUnseenFile.NameIn(const AFinding: TLintFinding): string;
begin
  if SameText(AFinding.RuleId, RULE_PUBLIC) then
  begin
    { "Exported routine X has no references": the finding stands at the word procedure }
    var Named: TMatch:= TRegEx.Match(AFinding.Message, '^Exported \w+ ([\w.]+) ');
    if Named.Success then Exit(Named.Groups[1].Value.Substring(Named.Groups[1].Value.LastIndexOf('.') + 1));
  end;
  Result:= NameOfFinding(AFinding, FLines);
end;

{ The code of the branches that are not built, without comments and texts. }
function TUnseenFile.LeftOut(AFirst, ALast: Integer): string;
begin
  Result:= TRegEx.Replace(TAstParseCache.InactiveText(FPath, AFirst, ALast), '//[^\n]*|''[^''\n]*''|\{[^}]*\}|\(\*.*?\*\)', ' ', [roSingleLine]);
end;

function TUnseenFile.Disproves(const AFinding: TLintFinding): Boolean;
begin
  if not FHasAny then Exit(False);
  var First: Integer:= 1;
  var Last: Integer:= FLines.Count;
  var IsUnit: Boolean:= MatchText(AFinding.RuleId, UNIT_RULES);
  if not IsUnit and not RoutineRows(FPath, AFinding.StartLine, First, Last) then Exit(False);
  if FHidden.UnreadIn(Max(First, FHead), Last) <> '' then Exit(True);
  if MatchText(AFinding.RuleId, BODY_RULES) then
  begin
    for var Hidden: THiddenName in FHidden.Names do
      if (Hidden.Line >= First) and (Hidden.Line <= Last) then Exit(True);
    Exit(TRegEx.IsMatch(LeftOut(First, Last), '[A-Za-z_]'));
  end;
  var Name: string:= NameIn(AFinding);
  Result:= (Name <> '') and (FHidden.Has(Name, First, Last) or
    TRegEx.IsMatch(LeftOut(First, Last), '\b' + TRegEx.Escape(Name) + '\b', [roIgnoreCase]));
end;

class function TUnseenText.Keep(const AStore: ISymbolStore; const AFindings: TArray<TLintFinding>): TArray<TLintFinding>;
begin
  var Files: TObjectDictionary<string, TUnseenFile>:= TObjectDictionary<string, TUnseenFile>.Create([doOwnsValues]);
  var Kept: TList<TLintFinding>:= TList<TLintFinding>.Create;
  var Project: TUnreadText:= nil;
  try
    for var Finding: TLintFinding in AFindings do
    begin
      var IsPublic: Boolean:= (AStore is TSQLiteSymbolStore) and (SameText(Finding.RuleId, RULE_PUBLIC) or
        SameText(Finding.RuleId, RULE_GLOBAL) and Finding.Message.Contains(IN_INTERFACE));
      var IsMine: Boolean:= IsPublic or MatchText(Finding.RuleId, ROUTINE_RULES) or MatchText(Finding.RuleId, BODY_RULES) or
        MatchText(Finding.RuleId, UNIT_RULES);
      if not IsMine or (Finding.FilePath = '') then
      begin
        Kept.Add(Finding);
        Continue;
      end;
      var Source: TUnseenFile;
      if not Files.TryGetValue(LowerCase(Finding.FilePath), Source) then
      begin
        Source:= TUnseenFile.Create(Finding.FilePath);
        Files.Add(LowerCase(Finding.FilePath), Source);
      end;
      if not IsPublic then
      begin
        if not Source.Disproves(Finding) then Kept.Add(Finding);
        Continue;
      end;
      if Project = nil then Project:= TUnreadText.Create((AStore as TSQLiteSymbolStore).GetConnection);
      var OwnFile: string:= if Finding.Message.Contains(OWN_UNIT_ONLY) then Finding.FilePath else '';
      if Project.InProject(Source.NameIn(Finding), umUse, OwnFile, Finding.FilePath) = '' then Kept.Add(Finding);
    end;
    Result:= Kept.ToArray;
  finally
    Project.Free;
    Kept.Free;
    Files.Free;
  end;
end;

end.
