unit DRagLint.V280.FontRules;

{ Fonts a form or code names that a PC may not have. Windows then shows another font, and texts are wider, narrower or cut off.

  font-needs-windows-11: new in Windows 11. font-needs-office: listed for Office only. font-is-optional-in-windows: part of an optional
  feature of Windows. font-not-from-windows: in none of these lists. All OFF: which of them matters depends on the PCs of the users.

  The names come from DRagLint.Report.Fonts (text and binary forms, code, constants), their origin from DRagLint.Report.FontOrigin. Per
  file, with and without an index; the index adds constants of other units and font checks anywhere in the project. In a form one
  finding per font, on its first place, with the number of the others: a form cannot hold a review comment. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  , DRagLint.Report.Fonts
  ;

const
  /// <summary>Rule id: a font that is new in Windows 11.</summary>
  RULE_FONT_WINDOWS_11 = 'font-needs-windows-11';
  /// <summary>Rule id: a font Microsoft lists for Office only.</summary>
  RULE_FONT_OFFICE = 'font-needs-office';
  /// <summary>Rule id: a font of an optional feature of Windows.</summary>
  RULE_FONT_OPTIONAL = 'font-is-optional-in-windows';
  /// <summary>Rule id: a font in no list of Windows or Office.</summary>
  RULE_FONT_UNLISTED = 'font-not-from-windows';

type
  /// <summary>The four rules about font names.</summary>
  /// <remarks>Called only by DRagLint.V151.Dispatch. Reads files and the index; changes nothing.</remarks>
  TV280FontRules = class
  public
    /// <summary>Declares the rules.</summary>
    /// <param name="ADecls">List the declarations are added to.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks one code file and the form beside it.</summary>
    /// <param name="ACtx">The file and its run.</param>
    /// <returns>The findings. Silent for a font the project allows, and for one the code asks Windows for first.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

/// <summary>The places that set a font in a code file and the form beside it.</summary>
/// <param name="ACtx">The file and its run; its index adds the units that declare the constants of a font name.</param>
/// <param name="AOwn">The code file and its form: only their places belong to the file.</param>
/// <param name="ARead">Every file that was read.</param>
/// <returns>The places of all files that were read.</returns>
function FontPlacesOf(const ACtx: TV151FileCtx; out AOwn, ARead: TArray<string>): TArray<TFontPlace>;

/// <summary>Is the font set in a sheet or document of Office?</summary>
/// <param name="APlace">The place.</param>
/// <returns>True for code that names Range, Cells, ActiveSheet, ActiveDocument or Selection.</returns>
function IsInOffice(const APlace: TFontPlace): Boolean;

implementation

uses
  DRagLint.Lint.InReach,
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Core.Encoding
  , DRagLint.Core.Interfaces
  , DRagLint.Report.FontCode // dl:unit DRagLint.Report.FontCode accepted -- the token reader that finds font checks
  , DRagLint.Report.FontOrigin
  , DRagLint.V280.FontSettings
  ;

const
  RULES: array[0..3] of string = (RULE_FONT_WINDOWS_11, RULE_FONT_OFFICE, RULE_FONT_OPTIONAL, RULE_FONT_UNLISTED);
  SEV_WARNING = 'warning';
  SEV_INFO = 'info';
  EXT_FORM = '.dfm';
  MOST_CONSTANT_UNITS = 8;
  { the lists have the English names; MS Gothic also has a Japanese one }
  NOT_ENGLISH = '[^\x20-\x7E]';
  { names whose use in a unit can be a font check }
  CHECK_NAMES: TArray<string> = ['fonts', 'fontexists', 'fontexist', 'isfontinstalled', 'fontinstalled', 'fontisinstalled',
    'isfontavailable', 'fontavailable', 'fontisavailable'];
  ELSE_SHOWN = 'Other developers and customers may not have it: Windows then shows another font, and texts can be wider or cut off.';
  REPAIR = ' Check Screen.Fonts first, or choose another font: drag-lint font-replace changes it in the whole project.';
  MSG_WINDOWS_11 = 'Font ''%s'' is new in Windows 11; Microsoft does not list it for Windows 10. ' + ELSE_SHOWN + REPAIR +
    ' If all PCs have Windows 11: "lowest_windows": 11.';
  MSG_OFFICE = 'Font ''%s'' comes with Office, not with Windows. ' + ELSE_SHOWN + REPAIR + ' If all PCs have it: "office_installed": true.';
  MSG_CLOUD = 'Font ''%s'' is a cloud font of Office: Office downloads it for its own programs when it is needed; Windows does not have it. ' +
    ELSE_SHOWN + REPAIR + ' If all PCs have it: "office_installed": true.';
  MSG_OPTIONAL = 'Font ''%s'' is in the optional Windows feature ''%s'', which a PC has only for some languages. ' + ELSE_SHOWN + REPAIR;
  MSG_UNLISTED = 'Font ''%s'' is in no list of Windows 10, Windows 11 or Office fonts: the font of another maker, an own one, or a typing ' +
    'error. ' + ELSE_SHOWN + ' If your setup installs it, add it to "allowed_fonts"; if not, drag-lint font-replace changes it.';
  MSG_MICROSOFT = 'Font ''%s'' is in Microsoft''s font library, but in no list of Windows 10, Windows 11 or Office fonts. ' + ELSE_SHOWN + REPAIR;
  MSG_MORE = ' (%d more place(s) in this form)';

type
  { The fonts any unit of an index checks, kept for one run. }
  TCheckedCache = record
    Generation: Integer;
    Store: Pointer;
    Names: TArray<string>;
  end;

var
  GChecked: TCheckedCache;

class procedure TV280FontRules.Catalog(const ADecls: TList<TV151RuleDecl>);
const
  CATEGORY = 'platform';
begin
  ADecls.Add(V151Rule(RULE_FONT_WINDOWS_11, CATEGORY, SEV_WARNING, 'A form or code names a font that is new in Windows 11 (Segoe UI ' +
    'Variable, Segoe Fluent Icons, Cascadia Code): on Windows 10 another font is shown and the layout changes', False));
  ADecls.Add(V151Rule(RULE_FONT_OFFICE, CATEGORY, SEV_WARNING, 'A form or code names a font that comes with Office or is one of its cloud ' +
    'fonts (Aptos, Garamond, Century Gothic): on a PC without Office another font is shown', False));
  ADecls.Add(V151Rule(RULE_FONT_OPTIONAL, CATEGORY, SEV_INFO, 'A form or code names a font of an optional Windows feature (Meiryo, ' +
    'David, Arial Nova): a PC has it only for some languages', False));
  ADecls.Add(V151Rule(RULE_FONT_UNLISTED, CATEGORY, SEV_INFO, 'A form or code names a font that is in no list of Windows 10, Windows 11 ' +
    'or Office fonts: another maker''s font, an own one or a typing error', False));
end;

{ Then Office is there, and the list of Windows fonts does not count. }
function IsInOffice(const APlace: TFontPlace): Boolean;
begin
  Result:= (APlace.Source = fsoCode) and TRegEx.IsMatch(APlace.Component, '(?i)\b(Range|Cells|ActiveSheet|ActiveDocument|Selection)\b(?!\s*:)');
end;

{ The rule for a font and its message; '' when the font is no finding. }
function RuleFor(const AFont: string; const ASettings: TFontSettings; out AMessage: string): string;
begin
  Result:= '';
  AMessage:= '';
  if (AFont.Trim = '') or ASettings.Allows(AFont) then Exit;
  var LFact: TFontFact;
  FindFont(AFont, LFact);
  case LFact.Origin of
    foWindows11:
      if not ASettings.OnlyWindows11 then
      begin
        Result:= RULE_FONT_WINDOWS_11;
        AMessage:= Format(MSG_WINDOWS_11, [AFont]);
      end;
    foOffice:
      if not ASettings.HasOffice then
      begin
        Result:= RULE_FONT_OFFICE;
        AMessage:= Format(if LFact.Cloud then MSG_CLOUD else MSG_OFFICE, [AFont]);
      end;
    foOptional:
      if not (ASettings.HasOffice and LFact.InOffice) then
      begin
        Result:= RULE_FONT_OPTIONAL;
        AMessage:= Format(MSG_OPTIONAL, [AFont, LFact.Feature]);
      end;
    foMicrosoft, foUnlisted:
      if not TRegEx.IsMatch(AFont, NOT_ENGLISH) then
      begin
        Result:= RULE_FONT_UNLISTED;
        AMessage:= Format(if LFact.Origin = foMicrosoft then MSG_MICROSOFT else MSG_UNLISTED, [AFont]);
      end;
    foWindows10, foSystem: ; // every PC has them
  end;
end;

{ The files that declare the constants a computed name of the unit AFileId is made of. }
function ConstantFiles(const AStore: ISymbolStore; AFileId: Int64; const APlaces: TArray<TFontPlace>): TArray<string>;
begin
  Result:= nil;
  var LWords: TRegEx:= TRegEx.Create('[A-Za-z_]\w*');
  for var LPlace: TFontPlace in APlaces do
  begin
    if (LPlace.Kind <> fpkComputed) or LPlace.Text.Contains('(') then Continue;
    for var LWord: TMatch in LWords.Matches(LPlace.Text) do
      for var LSymbol: TSymbol in InReach(AStore, AFileId, AStore.FindSymbolsByNameAnyCase(LWord.Value)) do
      begin
        var LPath: string:= AStore.GetFilePath(LSymbol.FileId);
        if (LSymbol.Kind = skConstDecl) and (Length(Result) < MOST_CONSTANT_UNITS) and not MatchText(LPath, Result) then Result:= Result + [LPath];
      end;
  end;
end;

{ The fonts the given code files check. A constant is found in any of them. }
function ChecksOf(const APaths: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var LUnits: TObjectList<TFontCodeUnit>:= TObjectList<TFontCodeUnit>.Create;
  var LConstants: TFontConstants:= TFontConstants.Create(LUnits);
  try
    for var LPath: string in APaths do
      if FileExists(LPath) and not SameText(ExtractFileExt(LPath), EXT_FORM) then LUnits.Add(TFontCodeUnit.Create(LPath, ReadSourceFileText(LPath)));
    for var LUnit: TFontCodeUnit in LUnits do Result:= Result + LUnit.CheckedFonts(LConstants);
  finally
    LConstants.Free;
    LUnits.Free;
  end;
end;

{ The fonts any unit of the project checks by name. Read once per run. }
function ProjectChecks(const AStore: ISymbolStore): TArray<string>;
begin
  if (GChecked.Generation = V151RunGeneration) and (GChecked.Store = Pointer(AStore)) then Exit(GChecked.Names);
  var LPaths: TArray<string>:= nil;
  for var LRef: TReference in AStore.FindRefsNamingInFiles(AStore.GetAllFileIds, CHECK_NAMES) do
  begin
    var LPath: string:= AStore.GetFilePath(LRef.FileId);
    if not MatchText(LPath, LPaths) then LPaths:= LPaths + [LPath];
  end;
  Result:= ChecksOf(LPaths);
  GChecked.Generation:= V151RunGeneration;
  GChecked.Store:= Pointer(AStore);
  GChecked.Names:= Result;
end;

function FontPlacesOf(const ACtx: TV151FileCtx; out AOwn, ARead: TArray<string>): TArray<TFontPlace>;
begin
  AOwn:= [ACtx.Path];
  if (ACtx.DfmPath <> '') and not SameText(ACtx.DfmPath, ACtx.Path) then AOwn:= AOwn + [ACtx.DfmPath];
  ARead:= AOwn;
  Result:= ReadFontReport('', AOwn, nil).Places;
  if ACtx.Store = nil then Exit;
  var LMore: TArray<string>:= ConstantFiles(ACtx.Store, ACtx.FileId, Result);
  if LMore = nil then Exit;
  ARead:= AOwn + LMore;
  Result:= ReadFontReport('', ARead, nil).Places;
end;

function FindingAt(const APlace: TFontPlace; const ARule, AMessage: string): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId:= ARule;
  Result.Severity:= if MatchStr(ARule, [RULE_FONT_WINDOWS_11, RULE_FONT_OFFICE]) then SEV_WARNING else SEV_INFO;
  Result.FilePath:= APlace.FilePath;
  Result.StartLine:= APlace.Line;
  Result.StartCol:= 1;
  Result.EndLine:= APlace.Line;
  Result.EndCol:= 1;
  Result.Message:= AMessage;
end;

class function TV280FontRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Wanted(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  var LAny: Boolean:= False;
  for var LRule: string in RULES do LAny:= LAny or Wanted(LRule);
  if not LAny then Exit;
  var LOwn, LRead: TArray<string>;
  var LPlaces: TArray<TFontPlace>:= FontPlacesOf(ACtx, LOwn, LRead);
  if LPlaces = nil then Exit;
  var LSettings: TFontSettings:= TFontSettings.Read(ACtx.Cfg);
  var LChecked: TArray<string>:= ChecksOf(LRead);
  if ACtx.Store <> nil then LChecked:= LChecked + ProjectChecks(ACtx.Store);
  var LOwnCheck: Boolean:= MatchStr(CHECKS_OWN_FONT, ChecksOf([ACtx.Path]));  // the unit looks whether the font of its form is there
  var LInForm: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var LMoreOf: TDictionary<Integer, Integer>:= TDictionary<Integer, Integer>.Create;
  try
    for var LPlace: TFontPlace in LPlaces do
    begin
      if (LPlace.Kind <> fpkNamed) or not MatchText(LPlace.FilePath, LOwn) then Continue;
      var LMessage: string;
      var LRule: string:= RuleFor(LPlace.Font, LSettings, LMessage);
      if (LRule = '') or not Wanted(LRule) or MatchText(LPlace.Font, LChecked) or ((LRule = RULE_FONT_OFFICE) and IsInOffice(LPlace)) then Continue;
      if LPlace.Source <> fsoCode then
      begin
        if LOwnCheck then Continue;
        var LFirst: Integer;
        if LInForm.TryGetValue(LowerCase(LPlace.Font), LFirst) then
        begin
          LMoreOf[LFirst]:= LMoreOf[LFirst] + 1;
          Continue;
        end;
        LInForm.Add(LowerCase(LPlace.Font), Length(Result));
        LMoreOf.Add(Length(Result), 0);
      end;
      Result:= Result + [FindingAt(LPlace, LRule, LMessage)];
    end;
    for var LPair: TPair<Integer, Integer> in LMoreOf do
      if LPair.Value > 0 then Result[LPair.Key].Message:= Result[LPair.Key].Message + Format(MSG_MORE, [LPair.Value]);
  finally
    LMoreOf.Free;
    LInForm.Free;
  end;
end;

end.
