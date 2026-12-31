unit DRagLint.V316.UnseenText;

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model;

type
  /// <summary>Takes back findings that say "nobody uses this" about a name that stands in text the rule did not read: a file taken in with
  /// an include directive, or a branch of a conditional that this build leaves out.</summary>
  /// <remarks>Rules: unused-parameter, write-only-local, overwrite-before-read, method-could-be-static, empty-procedure-body (the text of the
  /// routine counts; for overwrite-before-read only its include files, the rule reads the branches itself); unused-global, unused-private-member (the text of the unit); unused-public-symbol and unused-global for a name of the
  /// interface section (every file of the index that names the unit; a routine that "is only referenced within its own unit": every other file). A finding
  /// whose name does not stand there is kept, so an include file alone silences nothing, except for method-could-be-static and
  /// empty-procedure-body: they speak of the whole body. method-could-be-static stays when the unread part names nothing that the read part of
  /// the routine does not name too. An include file that is not found can name anything, but not one in front of the
  /// first declaration of the unit: that is a file of defines. A name in the condition of a directive is no use for write-only-local and
  /// overwrite-before-read: no value is read there.</remarks>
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
  DRagLint.Core.NameRegEx, { TRegEx = TNameRegEx: letters of every alphabet }
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Lint.Autofix,
  DRagLint.Lint.DirectiveNames,
  DRagLint.Refactor.UnreadText,
  DRagLint.Storage.SQLite;

const
  RULE_PUBLIC = 'unused-public-symbol';
  RULE_GLOBAL = 'unused-global';
  RULE_STATIC = 'method-could-be-static';
  RULE_STORE = 'overwrite-before-read';
  { parts of the two messages }
  IN_INTERFACE = '(interface section)';
  OWN_UNIT_ONLY = 'only referenced within its own unit';
  { the name is looked for in the routine of the finding }
  ROUTINE_RULES: array [0..2] of string = ('unused-parameter', 'write-only-local', RULE_STORE);
  VALUE_RULES: array [0..1] of string = ('write-only-local', RULE_STORE);
  { the finding speaks of the whole body }
  BODY_RULES: array [0..1] of string = (RULE_STATIC, 'empty-procedure-body');
  UNIT_RULES: array [0..1] of string = (RULE_GLOBAL, 'unused-private-member');
  NO_CODE = '//[^\n]*|''[^''\n]*''|\{[^}]*\}|\(\*.*?\*\)'; { comments and texts }
  { words that name nothing of a class; Self and inherited are not among them }
  PLAIN_WORDS: array [0..53] of string = ('and', 'array', 'as', 'asm', 'begin', 'case', 'const', 'div', 'do', 'downto', 'else', 'end', 'except', 'finally', 'for', 'if',
    'in', 'is', 'mod', 'nil', 'not', 'of', 'or', 'raise', 'repeat', 'shl', 'shr', 'then', 'to', 'try', 'until', 'var', 'while', 'xor', 'on', 'true', 'false', 'result',
    'exit', 'break', 'continue', 'inc', 'dec', 'initialize', 'finalize', 'fillchar', 'move', 'length', 'setlength', 'high', 'low', 'ord', 'sizeof', 'assigned');

type
  { The unread text of one source file. }
  TUnseenFile = class
  strict private
    FPath  : string;
    FLines : TStringList;
    FHidden: THiddenNames;
    FHasAny: Boolean; { a directive that can hide text stands in the file }
    FHead  : Integer; { line of the first uses clause or declaration; 0 = none }
    function LeftOut(AFirst, ALast: Integer): string;
    function NamesNothingNew(AFirst, ALast: Integer): Boolean;
    class function IsUsedIn(const ACode, AName: string): Boolean; static;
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
  var Head: TRegEx:= TRegEx.Create('^\s*(uses|type|const|var|threadvar|resourcestring|procedure|function|implementation|begin)\b', [roIgnoreCase]);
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
  Result:= TRegEx.Replace(TAstParseCache.InactiveText(FPath, AFirst, ALast), NO_CODE, ' ', [roSingleLine]);
end;

{ Do the unread parts of a routine use only names that its read part uses too? The rule has judged those: none belongs to the class. }
function TUnseenFile.NamesNothingNew(AFirst, ALast: Integer): Boolean;

  function IsPlain(const AName: string; const AKnown: TStringList): Boolean;
  begin
    Result:= MatchText(AName, PLAIN_WORDS) or (AKnown.IndexOf(AName) >= 0);
  end;

begin
  Result:= False;
  var Read: TStringList:= TStringList.Create(dupIgnore, True, False);
  try
    var Lines: TArray<string>:= TEncoding.UTF8.GetString(TAstParseCache.Get(FPath).Src).Split([#10]);
    var Code: string:= string.Join(#10, Copy(Lines, AFirst - 1, ALast - AFirst + 1));
    for var Word: TMatch in TRegEx.Matches(TRegEx.Replace(Code, NO_CODE, ' ', [roSingleLine]), '(?<![.\w])[A-Za-z_]\w*') do Read.Add(Word.Value);
    for var Hidden: THiddenName in FHidden.Names do
      if InRange(Hidden.Line, AFirst, ALast) and not IsPlain(Hidden.Name, Read) then Exit;
    for var Word: TMatch in TRegEx.Matches(LeftOut(AFirst, ALast), '[A-Za-z_]\w*') do
      if not IsPlain(Word.Value, Read) then Exit;
    Result:= True;
  finally
    Read.Free;
  end;
end;

{ Another declaration of the name, or its own one when that stands in a conditional, is no use. }
class function TUnseenFile.IsUsedIn(const ACode, AName: string): Boolean;
begin
  Result:= False;
  var Word: TRegEx:= TRegEx.Create('\b' + TRegEx.Escape(AName) + '\b', [roIgnoreCase]);
  for var Line: string in ACode.Split([#10]) do
    for var Hit: TMatch in Word.Matches(Line) do
      if TUnreadText.IsMention(Line, AName, umUse, Hit.Index) then Exit(True);
end;

function TUnseenFile.Disproves(const AFinding: TLintFinding): Boolean;

  { write-only-local and overwrite-before-read ask who reads the VALUE: SizeOf(X) in the condition of a directive does not (p312_if) }
  function IsHidden(const AName: string; AFirst, ALast: Integer): Boolean;
  begin
    Result:= if MatchText(AFinding.RuleId, VALUE_RULES) then FHidden.HasInFile(AName, AFirst, ALast) else FHidden.Has(AName, AFirst, ALast);
  end;

begin
  if not FHasAny then Exit(False);
  var First: Integer:= 1;
  var Last: Integer:= FLines.Count;
  var IsUnit: Boolean:= MatchText(AFinding.RuleId, UNIT_RULES);
  if not IsUnit and not RoutineRows(FPath, AFinding.StartLine, First, Last) then Exit(False);
  if FHidden.UnreadIn(Max(First, FHead), Last) <> '' then Exit(True);
  if not MatchText(AFinding.RuleId, BODY_RULES) then
  begin
    var Name: string:= NameIn(AFinding);
    { overwrite-before-read has judged the branches itself, by the place of the store: only a read behind it counts (w52_f) }
    Result:= (Name <> '') and (IsHidden(Name, First, Last) or (not SameText(AFinding.RuleId, RULE_STORE) and IsUsedIn(LeftOut(First, Last), Name)));
  end
  else
  begin
    if SameText(AFinding.RuleId, RULE_STATIC) then Exit(not NamesNothingNew(First, Last));
    for var Hidden: THiddenName in FHidden.Names do
      if InRange(Hidden.Line, First, Last) then Exit(True);
    Result:= TRegEx.IsMatch(LeftOut(First, Last), '[A-Za-z_]');
  end;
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
