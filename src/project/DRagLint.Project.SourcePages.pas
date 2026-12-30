unit DRagLint.Project.SourcePages;

/// <summary>Reads what a project says about the code page of its sources: the settings source.codePage and source.codePageFiles,
/// DCC_CodePage of the .dproj, and --codepage in the .cfg of a program without one.</summary>
/// <remarks>The result is a TPageRule; TSourcePages (DRagLint.Core.SourcePages) keeps it and TSourcePage.OfFile answers by it.</remarks>

interface

uses
  DRagLint.Core.SourcePages,
  DRagLint.Project.Settings,
  System.SysUtils;

type
  /// <summary>A code page that no source file can be declared in.</summary>
  /// <remarks>Message names the place, the value and what is possible; it is meant to be printed as it is.</remarks>
  EPageNotAccepted = class(ESettingsError);

/// <summary>What a project declares.</summary>
/// <param name="pAnchor">The folder with _D-RAG\drag-lint-project.json; '' = no settings.</param>
/// <param name="pProjectFile">The .dproj, .dpr or .dpk; '' = only the settings count.</param>
/// <param name="pPlatform">The platform of the build, for DCC_CodePage.</param>
/// <param name="pConfig">The configuration of the build, for DCC_CodePage.</param>
/// <param name="pOption">The value of --codepage: a number or 'system'; '' = not given. It goes before source.codePage.</param>
/// <returns>The rule; empty when nothing is declared. 'system' becomes the number it means on this PC.</returns>
/// <exception cref="EPageNotAccepted">The option or a setting names a page that is not accepted.</exception>
/// <exception cref="ESettingsError">The settings file cannot be read.</exception>
/// <remarks>A DCC_CodePage or --codepage: of a project file that is not accepted counts as not set.</remarks>
function ReadPageRule(const pAnchor, pProjectFile, pPlatform, pConfig, pOption: string): TPageRule;

type
  /// <summary>What the project of this command declares.</summary>
  /// <param name="pFolder">The folder of the file asked about.</param>
  /// <returns>The rule.</returns>
  TProjectRuleFunc = reference to function(const pFolder: string): TPageRule;

/// <summary>From now on a file that no open index knows is answered from the project of the command, without one from the settings of the folder
/// it is in.</summary>
/// <param name="pProject">Reads the project; nil = the command names none.</param>
/// <remarks>Settings that cannot be read count as none: the command that uses them reports that.</remarks>
procedure AnswerFromFolders(const pProject: TProjectRuleFunc = nil);

implementation

uses
  DRagLint.Core.Encoding,
  DRagLint.Preprocess.Profile,
  DRagLint.Project.LegacyOptions,
  System.IOUtils,
  System.JSON;

const
  EXT_PROJECT = '.dproj';

{ The number a person wrote for a page; pPlace is named when it is none. }
function PageOf(const pText, pPlace: string): Integer;
begin
  Result:= if SameText(pText, CODE_PAGE_SYSTEM) then TSourcePage.Machine.CodePage else StrToIntDef(pText, 0);
  if not TSourcePage.IsAccepted(Result) then
    raise EPageNotAccepted.CreateFmt('%s: ''%s'' is no code page that source files can be in. Give a number such as 1251, 1250, 932 or 65001, or %s',
      [pPlace, pText, CODE_PAGE_SYSTEM]);
end;

{ A JSON value as a person reads it: 1251 and "1251" alike. }
function PlainValue(const pJson: string): string;
begin
  var Value: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Result:= if Value = nil then '' else Trim(Value.Value);
  finally
    Value.Free;
  end;
end;

function MasksOf(const pJson: string): TArray<TPageMask>;
begin
  Result:= nil;
  var Value: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if Value is not TJSONObject then raise EPageNotAccepted.CreateFmt('%s: expected {"mask": page}', [CODE_PAGE_FILES_KEY]);
    for var Pair: TJSONPair in TJSONObject(Value) do
    begin
      var Entry: TPageMask;
      Entry.Mask:= Pair.JsonString.Value;
      Entry.Page:= PageOf(Pair.JsonValue.Value, CODE_PAGE_FILES_KEY + ' "' + Entry.Mask + '"');
      Result:= Result + [Entry];
    end;
  finally
    Value.Free;
  end;
end;

{ A .dproj of Delphi 2007: ProjectVersion came with Delphi 2009, as 12.0. A file without both marks says nothing. }
function IsOldProject(const pContent: string): Boolean;
const
  OPEN_VERSION = '<ProjectVersion>';
  FIRST_UNICODE = 12;
  MARK_2007 = '<DCC_DCCCompiler>';
begin
  var At: Integer:= pContent.IndexOf(OPEN_VERSION);
  if At < 0 then Exit(pContent.Contains(MARK_2007));
  var Version: string:= pContent.Substring(At + OPEN_VERSION.Length);
  Result:= StrToIntDef(Version.Substring(0, Version.IndexOfAny(['.', '<'])).Trim, FIRST_UNICODE) < FIRST_UNICODE;
end;

{ The page the project file itself names; 0 = none. }
procedure ReadProjectFile(const pProjectFile, pPlatform, pConfig: string; var pRule: TPageRule);
begin
  var Dproj: string:= ChangeFileExt(pProjectFile, EXT_PROJECT);
  if TFile.Exists(Dproj) then
  begin
    var Content: string:= TSourceFile.TextOrSkip(Dproj);
    pRule.Page    := DprojCodePage(Content, pPlatform, pConfig);
    pRule.Origin  := spoProject;
    pRule.OldForms:= IsOldProject(Content);
  end
  else
  begin
    var Options: TLegacyOptions:= ReadLegacyOptions(pProjectFile);
    pRule.Page    := Options.CodePage;
    pRule.Origin  := spoCfg;
    pRule.OldForms:= Options.Files <> nil; { a .cfg or .dof and no .dproj: Delphi 2006 or older }
  end;
  if not TSourcePage.IsAccepted(pRule.Page) then pRule.Page:= 0;
end;

function ReadPageRule(const pAnchor, pProjectFile, pPlatform, pConfig, pOption: string): TPageRule;
begin
  Result:= Default(TPageRule);
  Result.Root:= if pAnchor <> '' then pAnchor else ExtractFileDir(pProjectFile);
  if pProjectFile <> '' then ReadProjectFile(pProjectFile, pPlatform, pConfig, Result);
  var Written: string:= '';
  if pAnchor <> '' then
  begin
    var Settings: TProjectSettings:= TProjectSettings.Create(pAnchor);
    try
      Written:= PlainValue(Settings.Get(CODE_PAGE_KEY).ValueJson);
      Result.Masks:= MasksOf(Settings.Get(CODE_PAGE_FILES_KEY).ValueJson);
    finally
      Settings.Free;
    end;
  end;
  if (pOption = '') and (Written = '') then Exit;
  Result.Page  := if pOption <> '' then PageOf(pOption, '--codepage') else PageOf(Written, CODE_PAGE_KEY);
  Result.Origin:= spoSetting;
end;

procedure AnswerFromFolders(const pProject: TProjectRuleFunc);
begin
  TSourcePages.SetFolderHook(
    function(const pFolder: string): TPageRule
    begin
      Result:= Default(TPageRule);
      var Anchor: string:= TProjectSettings.ResolveAnchor('', pFolder, '', '');
      if (Anchor = '') and not Assigned(pProject) then Exit;
      try
        Result:= if Assigned(pProject) then pProject(pFolder) else ReadPageRule(Anchor, '', '', '', '');
      except
        on ESettingsError do Result:= Default(TPageRule);
        on ESourceUnreadable do Result:= Default(TPageRule);
      end;
    end);
end;

end.