unit DRagLint.V290.DprForms;

{ Two rules for a .dpr or .dpk. The IDE marks the unit of a form, frame or data module twice: with the name of the form in braces
  behind the file name in the uses clause, and with a Form element in the .dproj. A merge or an
  edit by hand loses the mark, or keeps it when the form is gone. The compiler ignores both places and says nothing.
    form-unit-not-marked        -- the unit has a form file and links it, and a mark is missing. Programs only: the lists of many
                                   packages are written by generators that never set the marks, and so is a .dproj without a
                                   single mark beside a program file that marks several forms, or the only one it has
    form-mark-without-form-file -- there is a mark, and no form file stands beside the unit
  unit-not-in-dpr compares which units the two files list; form-autocreate-and-manual compares CreateForm with the code. Neither
  looks at the marks. Both rules report on the line of the unit in the program file. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a project lists the unit of a form as a plain unit.</summary>
  RULE_FORM_NOT_MARKED = 'form-unit-not-marked';
  /// <summary>Rule id: a project marks a unit as the unit of a form, and there is no form file.</summary>
  RULE_MARK_WITHOUT_FORM = 'form-mark-without-form-file';

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless; class methods only.</remarks>
  TV290DprForms = class
  public
    /// <summary>Declares the two rules, both ON.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Compares the form marks of a program or package file, and of the .dproj beside it, with the form files.</summary>
    /// <param name="ACtx">The file being linted; needs no index.</param>
    /// <returns>At most one finding per unit; nil for every file that is no .dpr or .dpk. A unit whose source file is not found is
    /// passed over.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.Classes
  , System.StrUtils
  , System.IOUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Core.Encoding
  ;

const
  CATEGORY    = 'project-wide';
  SEV_HINT    = 'hint';
  EXT_DPROJ   = '.dproj';
  PROGRAM_EXTS: array[0..1] of string = ('.dpr', '.dpk');
  LINKED_EXTS : array[0..1] of string = ('.dfm', '.fmx');
  FORM_EXTS   : array[0..4] of string = ('.dfm', '.fmx', '.xfm', '.nfm', '.lfm');
  // {OrderForm}, {OrderFrame: TFrame}; no sentence and no directive
  RX_MARK     = '^\{\s*[A-Za-z_]\w*\s*(?::\s*\w+\s*)?\}$';
  // {Query: CoClass} is the mark of an automation object, which has no form file
  RX_OTHER    = ':\s*[^T\s]';
  RX_LINK     = '\{\$R(?:ESOURCE)?\s+[^}]*\.(?:dfm|fmx)\b';
  RX_ROOT     = '^\s*(?:object|inherited)\s+(\w+)\s*:\s*\w+';
  RX_MEMBER   = '<DCCReference\s+Include="([^"]+)"\s*(?:/>|>(.*?)</DCCReference>)';
  RX_FORM_ELEMENT = '<Form>\s*[\w&]'; { a name; the IDE also writes a comment or directive behind the file name there: <Form>$ENDIF</Form> }
  WORD_USES   = 'uses';
  WORD_CONTAINS = 'contains';
  WORD_IN     = 'in';
  MSG_NOT_MARKED = '%s has a form file, but %s it as a plain unit, without the name of the form. %s';
  MSG_NO_FORM    = '%s is marked as the unit of a form in %s, but no form file stands beside %s. %s';

type
  { One entry of the uses clause: name, file and form mark. }
  TListedUnit = record
    Name, FilePath, Mark: string;
    Line, Col: Integer;
  end;

  { Reads the uses / contains clause of a program file, comments included. }
  TProgramReader = class
  strict private
    FText: string;
    FAt, FLine, FLineStart: Integer;
    FMark: TRegEx;
    procedure Skip(ACount: Integer);
    function Token: string;
  public
    constructor Create(const AText: string);
    function Units(const AFolder: string): TArray<TListedUnit>;
  end;

constructor TProgramReader.Create(const AText: string);
begin
  inherited Create;
  FText:= AText;
  FAt:= 1;
  FLine:= 1;
  FMark:= TRegEx.Create(RX_MARK);
end;

procedure TProgramReader.Skip(ACount: Integer);
begin
  for var I: Integer:= 1 to ACount do
  begin
    if (FAt <= Length(FText)) and (FText[FAt] = #10) then
    begin
      Inc(FLine);
      FLineStart:= FAt;
    end;
    Inc(FAt);
  end;
end;

{ The next word, string, brace comment or single character, not yet passed over; '' at the end. Blanks and the other comments are. }
function TProgramReader.Token: string;
begin
  while FAt <= Length(FText) do
  begin
    var LEnd: Integer:= FAt;
    var LTwo: string:= Copy(FText, FAt, 2);
    if FText[FAt] <= ' ' then
    begin
      Skip(1);
      Continue;
    end;
    if LTwo = '//' then LEnd:= Pos(#10, FText, FAt)
    else if LTwo = '(*' then
    begin
      LEnd:= Pos('*)', FText, FAt);
      if LEnd > 0 then Inc(LEnd);
    end
    else if FText[FAt] = '{' then LEnd:= Pos('}', FText, FAt)
    else if FText[FAt] = '''' then LEnd:= Pos('''', FText, FAt + 1)
    else if (IsNameStart(FText[FAt]) or (FText[FAt] = '&')) then
      while (LEnd < Length(FText)) and (IsNameChar(FText[LEnd + 1]) or (FText[LEnd + 1] = '.')) do Inc(LEnd);
    if LEnd <= 0 then LEnd:= Length(FText);
    var LText: string:= Copy(FText, FAt, LEnd - FAt + 1);
    if (LTwo <> '//') and (LTwo <> '(*') then Exit(LText);
    Skip(Length(LText));
  end;
  Result:= '';
end;

function TProgramReader.Units(const AFolder: string): TArray<TListedUnit>;
var
  LUnit: TListedUnit;
begin
  Result:= nil;
  var LToken: string:= Token;
  while (LToken <> '') and not MatchText(LToken, [WORD_USES, WORD_CONTAINS]) do
  begin
    Skip(Length(LToken));
    LToken:= Token;
  end;
  LUnit:= Default(TListedUnit);
  while (LToken <> '') and (LToken <> ';') do
  begin
    Skip(Length(LToken));
    LToken:= Token;
    if (LToken = ',') or (LToken = ';') then
    begin
      { a mark behind the comma belongs to nobody the IDE would accept, but the author meant this unit: leave it alone }
      if LUnit.FilePath <> '' then Result:= Result + [LUnit];
      LUnit:= Default(TListedUnit);
    end
    else if LToken.StartsWith('''') then
    begin
      var LFile: string:= LToken.Trim(['''']);
      if (LUnit.Name <> '') and TPath.HasValidPathChars(LFile, False) then LUnit.FilePath:= TPath.Combine(AFolder, LFile);
    end
    else if LToken.StartsWith('{') then
    begin
      if (LUnit.FilePath <> '') and FMark.IsMatch(LToken) then LUnit.Mark:= LToken;
    end
    else if (LUnit.Name = '') and not SameText(LToken, WORD_IN) then
    begin
      LUnit.Name:= LToken;
      LUnit.Line:= FLine;
      LUnit.Col:= FAt - FLineStart;
    end;
  end;
end;

function ReadText(const APath: string): string;
begin
  Result:= '';
  if not TFile.Exists(APath) then Exit;
  try
    Result:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(TSourceFile.ReadAllBytes(APath), APath));
  except
    on E: EStreamError do Result:= '';     { a file another program holds open proves nothing }
    on E: EInOutError do Result:= '';
  end;
end;

{ The units the .dproj lists, lower-case full path -> it carries a Form element. }
function ReadMembers(const ADproj: string): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  var LForm: TRegEx:= TRegEx.Create(RX_FORM_ELEMENT, [roIgnoreCase]);
  for var LMatch: TMatch in TRegEx.Matches(ReadText(ADproj), RX_MEMBER, [roIgnoreCase, roSingleLine]) do
  begin
    var LFile: string:= TPath.Combine(ExtractFilePath(ADproj), LMatch.Groups[1].Value);
    if TPath.HasValidPathChars(LFile, False) then
      Result.AddOrSetValue(ExpandFileName(LFile).ToLower, (LMatch.Groups.Count > 2) and LForm.IsMatch(LMatch.Groups[2].Value));
  end;
end;

{ The form file beside a unit; '' when there is none. }
function FormFileOf(const AUnitFile: string; const AExts: array of string): string;
begin
  Result:= '';
  for var LExt: string in AExts do
    if TFile.Exists(ChangeFileExt(AUnitFile, LExt)) then Exit(ChangeFileExt(AUnitFile, LExt));
end;

{ What to do about a missing mark. }
function AdviceFor(const AFormFile: string; AInProgram, AInProject: Boolean): string;
const
  MARK_BOTH = 'Remove the unit from the project and add it again, or write {%s} behind the file name and the Form element into the .dproj';
  MARK_LINE = 'Write {%s} behind the file name';
  MARK_ITEM = 'The program file has the mark: put <Form>%s</Form> into the DCCReference of the .dproj, or remove the unit from the project and add it again';
begin
  var LRoot: TMatch:= TRegEx.Match(ReadText(AFormFile), RX_ROOT, [roIgnoreCase]);
  var LName: string:= if LRoot.Success then LRoot.Groups[1].Value else 'name of the form';
  Result:= Format(if AInProgram and AInProject then MARK_BOTH else if AInProgram then MARK_LINE else MARK_ITEM, [LName]);
end;

{ How the message names the place or places: the program file, the .dproj, or both. }
function PlacesText(const AProgram: string; AInProgram, AInProject: Boolean; const ABoth, AOne: string): string;
begin
  var LProgram: string:= ExtractFileName(AProgram);
  var LProject: string:= ChangeFileExt(LProgram, EXT_DPROJ);
  Result:= if AInProgram and AInProject then LProgram + ' and ' + LProject + ABoth else (if AInProgram then LProgram else LProject) + AOne;
end;

class procedure TV290DprForms.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_FORM_NOT_MARKED, CATEGORY, SEV_HINT, 'Program lists the unit of a form, frame or data module without ' +
    'the name of the form ({OrderForm}) or, in the .dproj, without its Form element', True));
  ADecls.Add(V151Rule(RULE_MARK_WITHOUT_FORM, CATEGORY, SEV_HINT, 'Program, package or .dproj marks a unit as the unit of a form, but there is ' +
    'no form file beside it', True));
end;

{ 2.17: a .dproj that marks no form at all, although the program file marks several of the units it lists or the only form unit it lists, comes from a
  generator that never writes the marks; one that lost a mark has the others left. A program with one form whose .dproj really lost that mark is passed over
  too: the two cannot be told apart, and on the code bases the rule was measured on all of them were generated. }
function NeverMarksForms(const AUnits: TArray<TListedUnit>; const AMembers: TDictionary<string, Boolean>): Boolean;
const
  SEVERAL = 2;
begin
  if AMembers.ContainsValue(True) then Exit(False);
  var LForms: Integer:= 0;
  var LMarked: Integer:= 0;
  for var LUnit: TListedUnit in AUnits do
  begin
    var LFile: string:= ExpandFileName(LUnit.FilePath);
    if FormFileOf(LFile, LINKED_EXTS) = '' then Continue;
    Inc(LForms);
    if (LUnit.Mark <> '') and AMembers.ContainsKey(LFile.ToLower) then Inc(LMarked);
  end;
  Result:= (LMarked >= SEVERAL) or ((LMarked = 1) and (LForms = 1));
end;

class function TV290DprForms.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Asked(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

  function At(const AUnit: TListedUnit; const ARule, AMessage: string): TLintFinding;
  begin
    Result:= Default(TLintFinding);
    Result.RuleId:= ARule;
    Result.FileId:= ACtx.FileId;
    Result.FilePath:= ACtx.Path;
    Result.Severity:= SEV_HINT;
    Result.Message:= AMessage;
    Result.StartLine:= AUnit.Line;
    Result.StartCol:= AUnit.Col;
    Result.EndLine:= AUnit.Line;
    Result.EndCol:= AUnit.Col + Length(AUnit.Name);
  end;

var
  LHasForm: Boolean;
begin
  Result:= nil;
  if not MatchText(ExtractFileExt(ACtx.Path), PROGRAM_EXTS) then Exit;
  var LUnmarked: Boolean:= Asked(RULE_FORM_NOT_MARKED) and SameText(ExtractFileExt(ACtx.Path), PROGRAM_EXTS[0]);
  var LNoForm: Boolean:= Asked(RULE_MARK_WITHOUT_FORM);
  if not (LUnmarked or LNoForm) then Exit;
  var LMembers: TDictionary<string, Boolean>:= ReadMembers(ChangeFileExt(ACtx.Path, EXT_DPROJ));
  var LReader: TProgramReader:= TProgramReader.Create(ReadText(ACtx.Path));
  var LLink: TRegEx:= TRegEx.Create(RX_LINK, [roIgnoreCase]);
  var LOther: TRegEx:= TRegEx.Create(RX_OTHER, [roIgnoreCase]);
  try
    var LUnits: TArray<TListedUnit>:= LReader.Units(ExtractFilePath(ACtx.Path));
    var LGenerated: Boolean:= LUnmarked and NeverMarksForms(LUnits, LMembers);
    for var LUnit: TListedUnit in LUnits do
    begin
      var LFile: string:= ExpandFileName(LUnit.FilePath);
      if not TFile.Exists(LFile) then Continue;
      var LListed: Boolean:= LMembers.TryGetValue(LFile.ToLower, LHasForm);
      var LFormFile: string:= FormFileOf(LFile, LINKED_EXTS);
      if LFormFile <> '' then
      begin
        var LInProgram: Boolean:= LUnit.Mark = '';
        var LInProject: Boolean:= LListed and not LHasForm and not LGenerated;
        if LUnmarked and (LInProgram or LInProject) and LLink.IsMatch(ReadText(LFile)) then
          Result:= Result + [At(LUnit, RULE_FORM_NOT_MARKED, Format(MSG_NOT_MARKED, [LUnit.Name,
            PlacesText(ACtx.Path, LInProgram, LInProject, ' list', ' lists'), AdviceFor(LFormFile, LInProgram, LInProject)]))];
      end
      else if LNoForm and (FormFileOf(LFile, FORM_EXTS) = '') and not LOther.IsMatch(LUnit.Mark) then
      begin
        var LInMembers: Boolean:= LListed and LHasForm;
        if (LUnit.Mark = '') and not LInMembers then Continue;
        Result:= Result + [At(LUnit, RULE_MARK_WITHOUT_FORM, Format(MSG_NO_FORM, [LUnit.Name,
          PlacesText(ACtx.Path, LUnit.Mark <> '', LInMembers, '', ''), ExtractFileName(LFile),
          'Remove the mark, or bring the form file back']))];
      end;
    end;
  finally
    LReader.Free;
    LMembers.Free;
  end;
end;

end.
