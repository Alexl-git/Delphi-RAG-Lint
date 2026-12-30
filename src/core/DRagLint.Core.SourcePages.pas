unit DRagLint.Core.SourcePages;

/// <summary>The code pages that somebody DECLARED: by a setting, in the project file, in the options file of an old project, or, once a
/// project is indexed, in its index.</summary>
/// <remarks>TSourcePage.OfFile (DRagLint.Core.Encoding) asks here for a file without a byte order mark and with bytes above 127. A run
/// that indexes answers by its own rule alone. Every other process answers from the indexes it has open, then from the hook that reads the
/// project. Who reads the project files is DRagLint.Project.SourcePages. Safe on several threads.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>What decided the page of a file.</summary>
  TSourcePageOrigin = (
    /// <summary>A byte order mark.</summary>
    spoBom,
    /// <summary>No byte above 127: every page reads it alike.</summary>
    spoAscii,
    /// <summary>The setting source.codePageFiles.</summary>
    spoFileSetting,
    /// <summary>The bytes are valid UTF-8.</summary>
    spoUtf8,
    /// <summary>A CODEPAGE directive of Free Pascal in the file. Delphi refuses it (E1030).</summary>
    spoDirective,
    /// <summary>The setting source.codePage or the option --codepage.</summary>
    spoSetting,
    /// <summary>DCC_CodePage of the .dproj, or --codepage in its DCC_AdditionalSwitches.</summary>
    spoProject,
    /// <summary>--codepage in the .cfg of a project without a .dproj.</summary>
    spoCfg,
    /// <summary>A binary form or document: its bytes are no text.</summary>
    spoBinary,
    /// <summary>Nothing decided it.</summary>
    spoDefault);

  /// <summary>The words of files.cp_source, and of every answer that names an origin.</summary>
  TSourcePageOriginHelper = record helper for TSourcePageOrigin
    /// <summary>The word of the index.</summary>
    /// <returns>For example 'dproj'.</returns>
    function Word: string;
    /// <summary>What a person has to look at.</summary>
    /// <returns>For example 'DCC_CodePage of the .dproj'.</returns>
    function Place: string;
    /// <summary>The origin of a word.</summary>
    /// <param name="pWord">As Word gives it.</param>
    /// <returns>spoDefault for an unknown word.</returns>
    class function OfWord(const pWord: string): TSourcePageOrigin; static;
    /// <summary>True when a person said it: not a mark, not the bytes, not the default.</summary>
    /// <returns>True for spoFileSetting, spoDirective, spoSetting, spoProject, spoCfg.</returns>
    function IsDeclared: Boolean;
  end;

  /// <summary>One entry of source.codePageFiles.</summary>
  TPageMask = record
    /// <summary>A mask of the path below the project folder; without a folder in it, of the file name.</summary>
    Mask: string;
    /// <summary>The page of the files.</summary>
    Page: Integer;
  end;

  /// <summary>A declared page and who declared it.</summary>
  TDeclaredPage = record
    /// <summary>0 = nobody declared one.</summary>
    Page: Integer;
    /// <summary>spoDefault when Page = 0.</summary>
    Origin: TSourcePageOrigin;
    /// <summary>TPageRule.OldForms of the project.</summary>
    OldForms: Boolean;
  end;

  /// <summary>What one project declares about its files.</summary>
  TPageRule = record
    /// <summary>The project folder; masks count from it, and an index speaks for the files below it.</summary>
    Root: string;
    /// <summary>The page of the ANSI files; 0 = not declared.</summary>
    Page: Integer;
    /// <summary>Where Page stands: spoSetting, spoProject or spoCfg.</summary>
    Origin: TSourcePageOrigin;
    /// <summary>The files with a page of their own, the first match wins.</summary>
    Masks: TArray<TPageMask>;
    /// <summary>The project is of Delphi 2007 or older: #128 to #255 in a text form is a byte of the page there, since Delphi 2009 it is the
    /// character of that number.</summary>
    OldForms: Boolean;
    /// <summary>True when it says anything.</summary>
    /// <returns>True when Page or Masks is set.</returns>
    function IsDeclared: Boolean;
    /// <summary>The page of one file by Masks.</summary>
    /// <param name="pPath">The full path.</param>
    /// <returns>0 = no mask fits.</returns>
    function MaskPage(const pPath: string): Integer;
    /// <summary>What the rule says about one file.</summary>
    /// <param name="pPath">The full path.</param>
    /// <returns>The page of a mask, else Page; Page = 0 when the rule is silent.</returns>
    function DeclaredFor(const pPath: string): TDeclaredPage;
    /// <summary>The rule as one line of JSON, as the index keeps it under SOURCE_PAGES_META_KEY.</summary>
    /// <returns>'' for a rule that says nothing.</returns>
    function AsText: string;
    /// <summary>Reads what AsText wrote.</summary>
    /// <param name="pText">The line.</param>
    /// <returns>An empty rule for '' and for text that is no rule.</returns>
    class function OfText(const pText: string): TPageRule; static;
  end;

  /// <summary>One file and its page, as an index has it.</summary>
  TFilePage = record
    /// <summary>The full path.</summary>
    Path: string;
    /// <summary>files.code_page: 0 = ASCII.</summary>
    Page: Integer;
    /// <summary>files.cp_source.</summary>
    Origin: TSourcePageOrigin;
    /// <summary>files.cp_lossy: some bytes are none of the page.</summary>
    Lossy: Boolean;
    /// <summary>files.cp_hint, for spoDefault: PageHint of DRagLint.Core.PageHint.</summary>
    Hint: Integer;
  end;

  /// <summary>Gives the rule of the project a folder belongs to.</summary>
  /// <param name="pFolder">A full path.</param>
  /// <returns>An empty rule when there is none.</returns>
  TFolderRuleFunc = reference to function(const pFolder: string): TPageRule;

  /// <summary>Everything declared that this process knows.</summary>
  TSourcePages = class abstract
  public
    /// <summary>From now on this process answers by one rule only: it indexes.</summary>
    /// <param name="pRule">The rule; an empty one means nothing is declared.</param>
    class procedure BeginRun(const pRule: TPageRule); static;
    /// <summary>The end of BeginRun.</summary>
    class procedure EndRun; static;
    /// <summary>The rule of the run.</summary>
    /// <returns>An empty rule outside a run.</returns>
    class function RunRule: TPageRule; static;
    /// <summary>Takes what an index knows. A second call for the same index replaces the first.</summary>
    /// <param name="pIndex">The path of the index.</param>
    /// <param name="pRule">The rule it was made with.</param>
    /// <param name="pFiles">Its files with a declared page.</param>
    class procedure SetIndex(const pIndex: string; const pRule: TPageRule; const pFiles: TArray<TFilePage>); static;
    /// <summary>The rule this process answers by for the files of an index.</summary>
    /// <param name="pIndex">The path given to SetIndex.</param>
    /// <returns>TPageRule.AsText; '' when the index declares nothing. Another text in the index means it was made anew since.</returns>
    class function RuleTextOf(const pIndex: string): string; static;
    /// <summary>What is declared for a file.</summary>
    /// <param name="pPath">The full path; '' gives none.</param>
    /// <returns>Page = 0 when nothing is.</returns>
    class function DeclaredFor(const pPath: string): TDeclaredPage; static;
    /// <summary>Sets who reads the project of a file that no open index knows; asked once a folder.</summary>
    /// <param name="pHook">nil = nobody.</param>
    class procedure SetFolderHook(const pHook: TFolderRuleFunc); static;
    /// <summary>Forgets indexes, run and folders. For tests.</summary>
    class procedure Clear; static;
  end;

const
  /// <summary>The key of schema_meta that holds TPageRule.AsText of the last complete run.</summary>
  SOURCE_PAGES_META_KEY = 'source_pages';

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  System.Masks,
  System.SyncObjs;

type
  TIndexPages = class
    Index: string;
    Rule : TPageRule;
    Files: TDictionary<string, TDeclaredPage>;
    constructor Create;
    destructor Destroy; override;
  end;

const
  WORDS: array[TSourcePageOrigin] of string = ('bom', 'ascii', 'file-setting', 'utf8', 'directive', 'setting', 'dproj', 'cfg', 'binary', 'default');
  PLACES: array[TSourcePageOrigin] of string = ('the byte order mark', 'no byte above 127', 'the setting source.codePageFiles', 'valid UTF-8',
    'the CODEPAGE directive in the file', 'the setting source.codePage or --codepage', 'DCC_CodePage of the .dproj', '--codepage of the .cfg',
    'a binary file', 'nothing: the default');
  DECLARED_ORIGINS = [spoFileSetting, spoDirective, spoSetting, spoProject, spoCfg];
  KEY_PAGE   = 'page';
  KEY_SOURCE = 'source';
  KEY_ROOT   = 'root';
  KEY_FILES  = 'files';
  KEY_FORMS  = 'oldForms';

var
  GLock      : TCriticalSection;
  GRunning   : Boolean;
  GRun       : TPageRule;
  GIndexes   : TObjectList<TIndexPages>;
  GFolders   : TDictionary<string, TPageRule>;
  GFolderHook: TFolderRuleFunc;

constructor TIndexPages.Create;
begin
  inherited Create;
  Files:= TDictionary<string, TDeclaredPage>.Create;
end;

destructor TIndexPages.Destroy;
begin
  Files.Free;
  inherited;
end;

function TSourcePageOriginHelper.Word: string;
begin
  Result:= WORDS[Self];
end;

function TSourcePageOriginHelper.Place: string;
begin
  Result:= PLACES[Self];
end;

class function TSourcePageOriginHelper.OfWord(const pWord: string): TSourcePageOrigin;
begin
  for var Origin: TSourcePageOrigin:= Low(TSourcePageOrigin) to High(TSourcePageOrigin) do
    if WORDS[Origin] = pWord then Exit(Origin);
  Result:= spoDefault;
end;

function TSourcePageOriginHelper.IsDeclared: Boolean;
begin
  Result:= Self in DECLARED_ORIGINS;
end;

{ The path below pRoot, '' when it is not below it. }
function Below(const pPath, pRoot: string): string;
begin
  Result:= '';
  if pRoot = '' then Exit;
  var Folder: string:= IncludeTrailingPathDelimiter(pRoot);
  if pPath.StartsWith(Folder, True) then Result:= pPath.Substring(Folder.Length);
end;

function TPageRule.IsDeclared: Boolean;
begin
  Result:= (Page <> 0) or (Masks <> nil);
end;

function TPageRule.MaskPage(const pPath: string): Integer;
begin
  Result:= 0;
  for var Entry: TPageMask in Masks do
  begin
    var Mask: string:= Entry.Mask.Replace('/', '\');
    var Name: string:= if Mask.Contains('\') then Below(pPath, Root) else ExtractFileName(pPath);
    if (Name <> '') and MatchesMask(Name, Mask) then Exit(Entry.Page);
  end;
end;

function TPageRule.AsText: string;
begin
  if not IsDeclared then Exit('');
  var Json: TJSONObject:= TJSONObject.Create;
  try
    Json.AddPair(KEY_PAGE, TJSONNumber.Create(Page));
    Json.AddPair(KEY_SOURCE, Origin.Word);
    Json.AddPair(KEY_ROOT, Root);
    if OldForms then Json.AddPair(KEY_FORMS, TJSONBool.Create(True));
    var Files: TJSONArray:= TJSONArray.Create;
    Json.AddPair(KEY_FILES, Files);
    for var Entry: TPageMask in Masks do Files.Add(TJSONObject.Create.AddPair(Entry.Mask, TJSONNumber.Create(Entry.Page)));
    Result:= Json.ToJSON;
  finally
    Json.Free;
  end;
end;

class function TPageRule.OfText(const pText: string): TPageRule;
begin
  Result:= Default(TPageRule);
  Result.Origin:= spoDefault;
  if pText = '' then Exit;
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  try
    if Json is not TJSONObject then Exit;
    Result.Page  := Json.GetValue<Integer>(KEY_PAGE, 0);
    Result.Origin:= TSourcePageOrigin.OfWord(Json.GetValue<string>(KEY_SOURCE, ''));
    Result.Root  := Json.GetValue<string>(KEY_ROOT, '');
    Result.OldForms:= Json.GetValue<Boolean>(KEY_FORMS, False);
    var Files: TJSONArray:= nil;
    if not Json.TryGetValue<TJSONArray>(KEY_FILES, Files) then Exit;
    for var Item: TJSONValue in Files do
      if (Item is TJSONObject) and (TJSONObject(Item).Count = 1) then
      begin
        var Entry: TPageMask;
        Entry.Mask:= TJSONObject(Item).Pairs[0].JsonString.Value;
        Entry.Page:= StrToIntDef(TJSONObject(Item).Pairs[0].JsonValue.Value, 0);
        if Entry.Page <> 0 then Result.Masks:= Result.Masks + [Entry];
      end;
  finally
    Json.Free;
  end;
end;

function TPageRule.DeclaredFor(const pPath: string): TDeclaredPage;
begin
  Result.Page    := MaskPage(pPath);
  Result.Origin  := spoFileSetting;
  Result.OldForms:= OldForms;
  if Result.Page <> 0 then Exit;
  Result.Page  := Page;
  Result.Origin:= if Page = 0 then spoDefault else Origin;
end;

class procedure TSourcePages.BeginRun(const pRule: TPageRule);
begin
  GLock.Enter;
  try
    GRun    := pRule;
    GRunning:= True;
  finally
    GLock.Leave;
  end;
end;

class procedure TSourcePages.EndRun;
begin
  GLock.Enter;
  try
    GRun    := Default(TPageRule);
    GRunning:= False;
  finally
    GLock.Leave;
  end;
end;

class function TSourcePages.RunRule: TPageRule;
begin
  GLock.Enter;
  try
    Result:= GRun;
  finally
    GLock.Leave;
  end;
end;

class procedure TSourcePages.SetIndex(const pIndex: string; const pRule: TPageRule; const pFiles: TArray<TFilePage>);
begin
  GLock.Enter;
  try
    var At: Integer:= -1;
    for var I: Integer:= 0 to GIndexes.Count - 1 do
      if SameText(GIndexes[I].Index, pIndex) then At:= I;
    if (pFiles = nil) and not pRule.IsDeclared then
    begin
      if At >= 0 then GIndexes.Delete(At);
      Exit;
    end;
    var Pages: TIndexPages:= TIndexPages.Create;
    Pages.Index:= pIndex;
    Pages.Rule := pRule;
    for var F: TFilePage in pFiles do
    begin
      var Declared: TDeclaredPage;
      Declared.Page  := F.Page;
      Declared.Origin:= F.Origin;
      Declared.OldForms:= pRule.OldForms;
      Pages.Files.AddOrSetValue(F.Path.ToLower, Declared);
    end;
    if At >= 0 then GIndexes[At]:= Pages else GIndexes.Add(Pages);
  finally
    GLock.Leave;
  end;
end;

threadvar
  GAsking: Boolean; { this thread is inside the folder hook, which reads files of its own }

{ What the run or an open index says; False = neither knows the file. }
function AnswerOfIndexes(const pPath: string; out pAnswer: TDeclaredPage): Boolean;
begin
  if GRunning then
  begin
    pAnswer:= GRun.DeclaredFor(pPath);
    Exit(True);
  end;
  for var Pages: TIndexPages in GIndexes do
    if Pages.Files.TryGetValue(pPath.ToLower, pAnswer) then Exit(True);
  for var Pages: TIndexPages in GIndexes do
    if Below(pPath, Pages.Rule.Root) <> '' then
    begin
      pAnswer:= Pages.Rule.DeclaredFor(pPath);
      Exit(True);
    end;
  Result:= False;
end;

{ The rule of a folder, asked once. }
function RuleOfFolder(const pFolder: string; const pHook: TFolderRuleFunc): TPageRule;
begin
  GAsking:= True;
  try
    Result:= pHook(pFolder); { reads files, so outside the lock }
  finally
    GAsking:= False;
  end;
  GLock.Enter;
  try
    GFolders.AddOrSetValue(pFolder.ToLower, Result);
  finally
    GLock.Leave;
  end;
end;

class function TSourcePages.RuleTextOf(const pIndex: string): string;
begin
  Result:= '';
  GLock.Enter;
  try
    for var Pages: TIndexPages in GIndexes do
      if SameText(Pages.Index, pIndex) then Exit(Pages.Rule.AsText);
  finally
    GLock.Leave;
  end;
end;

class function TSourcePages.DeclaredFor(const pPath: string): TDeclaredPage;
begin
  Result:= Default(TDeclaredPage);
  Result.Origin:= spoDefault;
  if pPath = '' then Exit;
  var Hook: TFolderRuleFunc;
  var Rule: TPageRule:= Default(TPageRule);
  var Folder: string:= ExtractFileDir(pPath);
  GLock.Enter;
  try
    if AnswerOfIndexes(pPath, Result) then Exit;
    Hook:= GFolderHook;
    if GAsking or GFolders.TryGetValue(Folder.ToLower, Rule) then Hook:= nil;
  finally
    GLock.Leave;
  end;
  if Assigned(Hook) then Rule:= RuleOfFolder(Folder, Hook);
  Result:= Rule.DeclaredFor(pPath);
end;
class procedure TSourcePages.SetFolderHook(const pHook: TFolderRuleFunc);
begin
  GLock.Enter;
  try
    GFolderHook:= pHook;
    GFolders.Clear;
  finally
    GLock.Leave;
  end;
end;

class procedure TSourcePages.Clear;
begin
  EndRun;
  GLock.Enter;
  try
    GIndexes.Clear;
    GFolders.Clear;
  finally
    GLock.Leave;
  end;
end;

initialization
  GLock   := TCriticalSection.Create;
  GIndexes:= TObjectList<TIndexPages>.Create;
  GFolders:= TDictionary<string, TPageRule>.Create;

finalization
  GFolderHook:= nil;
  FreeAndNil(GFolders);
  FreeAndNil(GIndexes);
  FreeAndNil(GLock);

end.