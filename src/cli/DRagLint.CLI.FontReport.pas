unit DRagLint.CLI.FontReport;

{ drag-lint 2.7 -- lane FONTS27: the `font-report` verb. Finds the files of a project or folder, reads them with
  DRagLint.Report.Fonts and writes text, JSON or a page. Read-only, needs no index. Parses its own flags like `sbom`:
  DRagLint.CLI.ParseArgs returns before its flag loop for this verb. The accepted flags are in ONE table named
  FONT_REPORT_FLAG_NAMES, which the docs-sync guard (check 9) reads. }

interface

uses
  DRagLint.Report.Fonts; // dl:unit DRagLint.Report.Fonts accepted -- the verb writes the model of that unit; the one const names its place kinds

type
  /// <summary>The flags `font-report` accepts.</summary>
  TFontReportFlag = (frfProject, frfRoot, frfJson, frfHtml, frfOutput, frfPlaces, frfHelp, frfOutputEncoding, frfAllowedFonts);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table as the verb's accepted-flag set.</summary>
  FONT_REPORT_FLAG_NAMES: array[TFontReportFlag] of string = ('--project', '--root', '--json', '--html', '--output', '--places',
    '--help', '--output-encoding', '--allowed-fonts');

/// <summary>Runs the `font-report` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = report written, also when a file could not be read (it is named in the report); 1 = the output file cannot be
/// written; 2 = usage error; 3 = unknown flag.</returns>
function RunFontReportVerb: Integer;

/// <summary>The fonts of one project.</summary>
/// <param name="pProject">An existing .dproj, .dpr or .dpk. A .dpr needs no .dproj.</param>
/// <returns>The report over the project's own units, the units they use from its folders and search path, and the .dfm beside
/// each unit. Library units are left out.</returns>
/// <remarks>A project file that cannot be read raises the exception of the reader.</remarks>
function ReadProjectFonts(const pProject: string): TFontReport;

/// <summary>The files a font verb reads: the project's own code and the .dfm beside each unit, or every Delphi file below a folder.</summary>
/// <param name="pProject">An existing project file, or ''.</param>
/// <param name="pRoot">The folder when pProject is ''.</param>
/// <returns>Full paths; a file can be in the list twice.</returns>
function FontSourceFiles(const pProject, pRoot: string): TArray<string>;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.DirWalk,
  System.SysUtils
, System.IOUtils
, System.StrUtils
, System.JSON
, DRagLint.Core.CliError // dl:unit DRagLint.Core.CliError accepted -- the verb reports an unknown flag with the shared cli_err_unknown_flag text every verb uses; the other CliError consts are other verbs' errors
, DRagLint.Core.JsonFile { JsonDocText }
, DRagLint.CLI.HelpText
, DRagLint.Index.Closure
, DRagLint.Project.TargetStudio
, DRagLint.Report.FontMeter // dl:unit DRagLint.Report.FontMeter accepted -- the resolution is declared with the meter
, DRagLint.Report.FontSizesUsed // dl:unit DRagLint.Report.FontSizesUsed accepted -- the screens the letters are measured for
, DRagLint.Report.FontsHtml
, DRagLint.Report.FontsInstalled
  ;

const
  VERB_NAME = 'font-report';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  JSON_INDENT = 2;
  SCHEMA = 'font-report/1';
  USAGE_LINE = 'usage: drag-lint font-report (--project <x.dproj|x.dpr|x.dpk> | --root <folder>) [--places] [--json | --html] [--output <file>] [--allowed-fonts <file>]';
  FONT_VALUE_FLAGS = [frfProject, frfRoot, frfOutput, frfOutputEncoding, frfAllowedFonts];
  CODE_EXTENSIONS: array[0..3] of string = ('.pas', '.dpr', '.dpk', '.inc');
  FORM_EXTENSION = '.dfm';
  PROJECT_EXTENSIONS: array[0..2] of string = ('.dproj', '.dpr', '.dpk');
  { the copies RAD Studio keeps beside the sources }
  COPY_FOLDERS: array[0..1] of string = ('__history', '__recovery');
  KIND_NAMES: array[TFontPlaceKind] of string = ('named', 'computed', 'copied', 'no-name');
  NOT_SET = '-';
  THOUSAND = 1000;

type
  { The parsed command line of one run. }
  TFontReportArgs = record
    Project: string;
    Root: string;
    OutFile: string;
    AllowedFile: string;
    AsJson: Boolean;
    AsHtml: Boolean;
    Places: Boolean;
    ShowHelp: Boolean;
  end;

function Usage(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', pWhy);
  Writeln(ErrOutput, '       ', USAGE_LINE);
  Flush(ErrOutput);
  Result:= EXIT_USAGE;
end;

function FlagOf(const pTok: string; out pFlag: TFontReportFlag): Boolean;
begin
  for var F:= Low(TFontReportFlag) to High(TFontReportFlag) do
    if pTok = FONT_REPORT_FLAG_NAMES[F] then
    begin
      pFlag:= F;
      Exit(True);
    end;
  pFlag:= frfHelp;
  Result:= MatchStr(pTok, ['-h', '/?']);
end;

{ False with pError (and pBadFlag for an unknown flag) set. }
function ParseArgs(out pArgs: TFontReportArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TFontReportArgs);
  pError:= '';
  pBadFlag:= '';
  var I:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var Tok:= ParamStr(I);
    var Flag: TFontReportFlag;
    if not FlagOf(Tok, Flag) then
    begin
      pBadFlag:= Tok;
      pError:= 'Unknown argument: ' + Tok;
      Exit(False);
    end;
    var Value:= '';
    if Flag in FONT_VALUE_FLAGS then
    begin
      Inc(I);
      Value:= ParamStr(I);
      if (Value = '') or Value.StartsWith('--') then
      begin
        pError:= Tok + ' needs a value';
        Exit(False);
      end;
    end;
    case Flag of
      frfProject: pArgs.Project:= ExpandFileName(Value);
      frfRoot: pArgs.Root:= ExcludeTrailingPathDelimiter(ExpandFileName(Value));
      frfOutput: pArgs.OutFile:= ExpandFileName(Value);
      frfAllowedFonts: pArgs.AllowedFile:= ExpandFileName(Value);
      frfJson: pArgs.AsJson:= True;
      frfHtml: pArgs.AsHtml:= True;
      frfPlaces: pArgs.Places:= True;
      frfHelp: pArgs.ShowHelp:= True;
      frfOutputEncoding: ; { consumed by Run before the dispatch; accepted so it is not "unknown" }
    end;
    Inc(I);
  end;
  Result:= True;
end;

{ '' when the flags fit together and name something that exists. }
function ArgsProblem(const pArgs: TFontReportArgs): string;
begin
  Result:= '';
  if (pArgs.Project = '') = (pArgs.Root = '') then
    Result:= 'give --project <project file> or --root <folder>, one of them'
  else if pArgs.AsJson and pArgs.AsHtml then
    Result:= '--json and --html exclude each other'
  else if (pArgs.Project <> '') and not MatchText(ExtractFileExt(pArgs.Project), PROJECT_EXTENSIONS) then
    Result:= '--project takes a .dproj, .dpr or .dpk: ' + pArgs.Project
  else if (pArgs.Project <> '') and not FileExists(pArgs.Project) then
    Result:= 'project file not found: ' + pArgs.Project
  else if (pArgs.Root <> '') and not DirectoryExists(pArgs.Root) then
    Result:= 'folder not found: ' + pArgs.Root
end;

{ ---------- the files ---------- }

function ProjectFiles(const pProject: string): TArray<string>;
begin
  { MEMBERSHIP roots, as lint-all --project: the project's own code, not the libraries it is built with }
  var LibRoots: TArray<string>;
  var Paths:= ResolveTargetStudio(pProject).OpenResolver;
  try
    LibRoots:= Paths.MembershipLibraryRoots;
  finally
    Paths.Free;
  end;
  var Closure:= TClosureResolver.Create(LibRoots);
  try
    Result:= Closure.Resolve(pProject, []).Files;
  finally
    Closure.Free;
  end;
  { the closure leaves the program file itself out }
  for var Ext in PROJECT_EXTENSIONS do
    if not SameText(Ext, '.dproj') and FileExists(ChangeFileExt(pProject, Ext)) then
      Result:= Result + [ChangeFileExt(pProject, Ext)];
  for var Path in Copy(Result) do
    if SameText(ExtractFileExt(Path), '.pas') and FileExists(ChangeFileExt(Path, FORM_EXTENSION)) then
      Result:= Result + [ChangeFileExt(Path, FORM_EXTENSION)];
end;

{ The Delphi files below a folder. Hidden folders (.git, .hg) and the copies RAD Studio keeps are left out. }
function FolderFiles(const pRoot: string): TArray<string>;
begin
  Result:= TDirectory.GetFiles(pRoot, '*', TSearchOption.soAllDirectories,
    function(const pPath: string; const pEntry: TSearchRec): Boolean
    begin
      var Ext:= ExtractFileExt(pEntry.Name);
      Result:= MatchText(Ext, CODE_EXTENSIONS) or SameText(Ext, FORM_EXTENSION);
      if Result then
        for var Folder in pPath.Substring(pRoot.Length).Split([PathDelim]) do
          if Folder.StartsWith('.') or MatchText(Folder, COPY_FOLDERS) then
            Exit(False);
    end);
end;

function FontSourceFiles(const pProject, pRoot: string): TArray<string>;
begin
  Result:= if pProject <> '' then ProjectFiles(pProject) else FolderFiles(pRoot);
end;

function ReadProjectFonts(const pProject: string): TFontReport;
begin
  Result:= ReadFontReport(pProject, ProjectFiles(pProject), InstalledFontLookup());
end;

{ ---------- the output ---------- }

function PlaceJson(const pPlace: TFontPlace): TJSONObject;
begin
  Result:= TJSONObject.Create;
  if pPlace.Kind = fpkNamed then
    Result.AddPair('font', pPlace.Font)
  else
    Result.AddPair('reason', KIND_NAMES[pPlace.Kind]);
  Result.AddPair('unit', pPlace.UnitName).AddPair('form', pPlace.Form).AddPair('component', pPlace.Component).AddPair('property', pPlace.Prop);
  Result.AddPair('size', pPlace.Size).AddPair('style', pPlace.Style).AddPair('charset', pPlace.Charset);
  if pPlace.Text <> '' then
    Result.AddPair('text', pPlace.Text);
  Result.AddPair('source', FONT_SOURCE_NAMES[pPlace.Source]).AddPair('file', pPlace.FilePath).AddPair('line', TJSONNumber.Create(pPlace.Line));
end;

function PlacesJson(const pReport: TFontReport; const pKinds: array of TFontPlaceKind): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Place in pReport.Places do
    for var Kind in pKinds do
      if Place.Kind = Kind then
        Result.AddElement(PlaceJson(Place));
end;

function TextsJson(const pTexts: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Text in pTexts do
    Result.Add(Text);
end;

function FontJson(const pFont: TFontRow): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('name', pFont.Name).AddPair('units', TJSONNumber.Create(pFont.Units)).AddPair('places', TJSONNumber.Create(Length(pFont.PlaceNos)));
  Result.AddPair('origin', pFont.OriginKey).AddPair('origin_text', pFont.Origin);
  Result.AddPair('installed', TJSONBool.Create(pFont.Installed)).AddPair('substitute', pFont.Substitute).AddPair('drawn_with', pFont.DrawnWith);
  Result.AddPair('with_every_windows', TJSONBool.Create(ComesWithWindows(pFont)));
  Result.AddPair('alike', TextsJson(pFont.Alike)).AddPair('one_place', TJSONBool.Create(Length(pFont.PlaceNos) = 1));
  var Sizes:= TJSONArray.Create;
  Result.AddPair('sizes', Sizes);
  for var Row in pFont.Sizes do
    Sizes.AddElement(TJSONObject.Create.AddPair('size', Row.Size).AddPair('style', Row.Style).AddPair('places', TJSONNumber.Create(Row.Places)));
end;

function LettersJson(const pReport: TFontReport): TJSONArray;
const
  NUMBERS: array[TFontNumbers] of string = ('none', 'measured', 'table');
begin
  Result:= TJSONArray.Create;
  var Meter:= TFontMeter.Create;
  try
    for var Use in FontSizesUsed(pReport, Meter) do
    begin
      var Heights:= TJSONObject.Create;
      for var I:= Low(FONT_SCREENS) to High(FONT_SCREENS) do
        Heights.AddPair(FONT_SCREENS[I].ToString, TJSONNumber.Create(Use.SmallLetters[I]));
      Result.AddElement(TJSONObject.Create.AddPair('font', Use.Font).AddPair('points', TJSONNumber.Create(Use.Points)).AddPair('places', TJSONNumber.Create(Use.Places))
        .AddPair('numbers', NUMBERS[Use.Letters.Numbers]).AddPair('small_letters', Heights).AddPair('capitals', TJSONNumber.Create(Use.Letters.Capital))
        .AddPair('stroke', TJSONNumber.Create(Use.Stroke)).AddPair('line', TJSONNumber.Create(Use.Letters.Line)).AddPair('inner_leading', TJSONNumber.Create(Use.Letters.InnerLeading))
        .AddPair('sample_width', TJSONNumber.Create(Round(Use.Traits.SampleWidth * PixelsOfPoints(Use.Points, FONT_STANDARD_PIXELS) / THOUSAND)))
        .AddPair('unsmoothed_to', TJSONNumber.Create(Use.Traits.UnsmoothedTo)).AddPair('better', TJSONNumber.Create(Use.Better)).AddPair('remark', Use.Remark));
    end;
  finally
    Meter.Free;
  end;
end;

function UnitJson(const pUnit: TFontUnitRow): TJSONObject;
begin
  Result:= TJSONObject.Create.AddPair('unit', pUnit.UnitName).AddPair('path', pUnit.BasePath);
  var Uses_:= TJSONArray.Create;
  Result.AddPair('fonts', Uses_);
  for var Use in pUnit.Fonts do
    Uses_.AddElement(TJSONObject.Create.AddPair('name', Use.Name).AddPair('places', TJSONNumber.Create(Use.Places)));
end;

function ReportJson(const pReport: TFontReport): string;
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA).AddPair('source', pReport.Source);
    var Summary:= TJSONObject.Create;
    Root.AddPair('summary', Summary);
    Summary.AddPair('units_read', TJSONNumber.Create(pReport.UnitsRead)).AddPair('forms_read', TJSONNumber.Create(pReport.FormsRead));
    Summary.AddPair('binary_forms', TJSONNumber.Create(pReport.BinaryForms)).AddPair('fonts', TJSONNumber.Create(Length(pReport.Fonts)));
    Summary.AddPair('places', TJSONNumber.Create(pReport.CountOf(fpkNamed))).AddPair('units', TJSONNumber.Create(Length(pReport.Units)));
    Summary.AddPair('computed', TJSONNumber.Create(pReport.CountOf(fpkComputed))).AddPair('copied', TJSONNumber.Create(pReport.CountOf(fpkCopied)));
    Summary.AddPair('without_name', TJSONNumber.Create(pReport.CountOf(fpkNoName)));
    var Fonts:= TJSONArray.Create;
    Root.AddPair('fonts', Fonts);
    for var Font in pReport.Fonts do
      Fonts.AddElement(FontJson(Font));
    Root.AddPair('letters', LettersJson(pReport));
    var Units:= TJSONArray.Create;
    Root.AddPair('by_unit', Units);
    for var Row in pReport.Units do
      Units.AddElement(UnitJson(Row));
    Root.AddPair('places', PlacesJson(pReport, [fpkNamed]));
    Root.AddPair('not_known', PlacesJson(pReport, [fpkComputed, fpkCopied]));
    Root.AddPair('without_name', PlacesJson(pReport, [fpkNoName]));
    Root.AddPair('problems', TextsJson(pReport.Problems));
    Result:= JsonDocText(Root, JSON_INDENT);
  finally
    Root.Free;
  end;
end;

function PlaceLine(const pPlace: TFontPlace): string;
begin
  Result:= Format('    %s:%d  %s.%s', [pPlace.FilePath, pPlace.Line, pPlace.Component, pPlace.Prop]);
  if pPlace.Size <> '' then
    Result:= Result + '  ' + pPlace.Size;
  if pPlace.Style <> '' then
    Result:= Result + '  ' + pPlace.Style;
  if pPlace.Text <> '' then
    Result:= Result + '  := ' + pPlace.Text;
end;

function FontMarks(const pFont: TFontRow): string;
begin
  Result:= '';
  if not pFont.Installed then
    Result:= if pFont.Substitute <> '' then '  [not installed here, Windows shows ' + pFont.Substitute + ']'
      else '  [not installed here' + (if pFont.DrawnWith = '' then '' else ', Windows draws ' + pFont.DrawnWith) + ']';
  if Length(pFont.Alike) > 0 then
    Result:= Result + '  [same as ' + string.Join(', ', pFont.Alike) + ' but for case or spaces]';
  if Length(pFont.PlaceNos) = 1 then
    Result:= Result + '  [one place only]';
end;

function SizesLine(const pFont: TFontRow): string;
begin
  Result:= '';
  for var Row in pFont.Sizes do
    Result:= Result + Format('%s%s %s x%d', [if Result = '' then '' else ', ', if Row.Size = '' then NOT_SET else Row.Size,  // dl:ok concat-in-loop@2389 -- 2026-12-24 FONTS27: the few sizes of one font
      if Row.Style = '' then NOT_SET else Row.Style, Row.Places]);
end;

{ The height of the letters in each size, and the fonts others may not have. }
procedure AddLetters(const pReport: TFontReport; const pText: TStringBuilder);
begin
  pText.AppendLine.AppendLine('letters (height of the small letters in pixels at 96, 120, 144 and 192 dpi; Tahoma 8 has 6 at 96)');
  var Meter:= TFontMeter.Create;
  try
    for var Use in FontSizesUsed(pReport, Meter) do
      if Use.Letters.Numbers = fnNone then
        pText.AppendFormat('  %s %d: %s', [Use.Font, Use.Points, Use.Remark]).AppendLine
      else
        pText.AppendFormat('  %s %d: %d %d %d %d%s%s', [Use.Font, Use.Points, Use.SmallLetters[0], Use.SmallLetters[1], Use.SmallLetters[2], Use.SmallLetters[3],
          if Use.Remark = '' then '' else '  [' + Use.Remark + ']', if (Use.Letters.Numbers = fnTable) and not Use.Traits.Bitmap then '  [from the table: not on this PC]' else ''])
          .AppendLine;
  finally
    Meter.Free;
  end;
  pText.AppendLine.AppendLine('fonts your colleagues need (they do not come with every Windows)');
  for var Font in pReport.Fonts do
    if not ComesWithWindows(Font) then
      pText.AppendFormat('  %s: %s; on this PC: %s; %d unit(s), %d place(s)', [Font.Name, Font.Origin, if Font.Installed then 'yes' else 'no', Font.Units, Length(Font.PlaceNos)])
        .AppendLine;
end;

function ReportText(const pReport: TFontReport; pPlaces: Boolean): string;
begin
  var SB:= TStringBuilder.Create;
  try
    SB.AppendFormat('%s: %s', [VERB_NAME, pReport.Source]).AppendLine;
    SB.AppendFormat('read: %d code file(s), %d form(s), %d of them binary', [pReport.UnitsRead, pReport.FormsRead, pReport.BinaryForms]).AppendLine;
    SB.AppendFormat('fonts: %d   places: %d   units: %d', [Length(pReport.Fonts), pReport.CountOf(fpkNamed), Length(pReport.Units)]).AppendLine;
    SB.AppendLine('(only places that set a font are counted; a control that takes the font of its parent or ancestor form is not one)').AppendLine;
    SB.AppendLine(' units places  font                              comes from').AppendLine;
    for var Font in pReport.Fonts do
    begin
      SB.AppendFormat('%6d %6d  %-32s  %s%s', [Font.Units, Length(Font.PlaceNos), Font.Name, Font.Origin, FontMarks(Font)]).AppendLine;
      SB.Append(' ', 15).Append('size style: ').AppendLine(SizesLine(Font));  { 15: the two number columns above }
      if pPlaces then
        for var No in Font.PlaceNos do
          SB.AppendLine(PlaceLine(pReport.Places[No]));
    end;
    AddLetters(pReport, SB);
    SB.AppendLine.AppendLine('by unit');
    for var Row in pReport.Units do
    begin
      var Names:= '';
      for var Use in Row.Fonts do
        Names:= Names + Format('%s%s (%d)', [if Names = '' then '' else ', ', Use.Name, Use.Places]);  // dl:ok concat-in-loop@0637 -- 2026-12-24 FONTS27: the few fonts of one unit
      SB.AppendFormat('  %s: %s', [Row.UnitName, Names]).AppendLine;
    end;
    SB.AppendLine.AppendFormat('not known: %d computed, %d copied from another font, %d without a name (it comes from the ancestor form)',
      [pReport.CountOf(fpkComputed), pReport.CountOf(fpkCopied), pReport.CountOf(fpkNoName)]).AppendLine;
    for var Place in pReport.Places do
      if Place.Kind <> fpkNamed then
        SB.AppendLine(PlaceLine(Place) + '  [' + KIND_NAMES[Place.Kind] + ']');
    for var Problem in pReport.Problems do
      SB.AppendLine('could not be read: ' + Problem);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ Writes the list of agreed fonts once. A settings file that is there is the user's: it is not changed, the text to add is shown. }
procedure WriteAllowedFonts(const pReport: TFontReport; const pFile: string);
begin
  var Text:= AllowedFontsJson(pReport);
  if FileExists(pFile) then
  begin
    Writeln(ErrOutput, Format('%s: %s is there and was not changed. Add this to it:', [VERB_NAME, pFile]));
    Writeln(ErrOutput, Text);
    Exit;
  end;
  CreateFolderOf(pFile);
  TFile.WriteAllBytes(pFile, TEncoding.UTF8.GetBytes(Text));
  Writeln(ErrOutput, Format('%s: list of fonts written: %s', [VERB_NAME, pFile]));
end;

function Execute(const pArgs: TFontReportArgs): Integer;
begin
  Result:= EXIT_OK;
  try
    var Report:= if pArgs.Project <> '' then ReadProjectFonts(pArgs.Project)
      else ReadFontReport(pArgs.Root, FolderFiles(pArgs.Root), InstalledFontLookup());
    var Text:= if pArgs.AsJson then ReportJson(Report) + sLineBreak else if pArgs.AsHtml then FontReportHtml(Report)
      else ReportText(Report, pArgs.Places);
    if pArgs.AllowedFile <> '' then
      WriteAllowedFonts(Report, pArgs.AllowedFile);
    if pArgs.OutFile = '' then
      Write(Text)
    else
    begin
      CreateFolderOf(pArgs.OutFile);
      TFile.WriteAllBytes(pArgs.OutFile, TEncoding.UTF8.GetBytes(Text));
      Writeln(Format('%s: %d font(s) in %d place(s), %d not known -> %s', [VERB_NAME, Length(Report.Fonts), Report.CountOf(fpkNamed),
        Length(Report.Places) - Report.CountOf(fpkNamed), pArgs.OutFile]));
    end;
    for var Problem in Report.Problems do
      Writeln(ErrOutput, 'WARNING: ', VERB_NAME, ': could not be read: ', Problem);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', E.Message);
      Result:= EXIT_FAIL;
    end;
  end;
  Flush(ErrOutput);
end;

function RunFontReportVerb: Integer;
var
  Args: TFontReportArgs;
  Error, BadFlag: string;
begin
  if not ParseArgs(Args, Error, BadFlag) then
  begin
    if BadFlag = '' then
      Exit(Usage(Error));
    WriteCliError(CLI_ERR_UNKNOWN_FLAG, Error, CommandLineWantsJson, 'flag', BadFlag);
    Exit(EXIT_UNKNOWN_FLAG);
  end;
  if Args.ShowHelp then
  begin
    WriteVerbHelp(VERB_NAME);
    Exit(EXIT_OK);
  end;
  Error:= ArgsProblem(Args);
  Result:= if Error <> '' then Usage(Error) else Execute(Args);
end;

end.