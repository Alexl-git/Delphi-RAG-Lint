unit DRagLint.Project.LegacyOptions;

/// <summary>The project options of a Delphi 1 to 7 program, which has no .dproj: the .cfg and the .dof beside its .dpr / .dpk, and
/// the dcc32.cfg files the compiler reads as well.</summary>
/// <remarks>
/// WHO READS WHAT. The old IDE keeps its options in the .dof and writes the .cfg anew from it at every save; dcc32 reads the .cfg and
/// never the .dof (Delphi 6 help, "dcc32.cfg": the folder of the compiler, the current folder, then the .cfg of the project;
/// www.dummzeuch.de/delphi/dzprepbuild; measured with dcc32 37.0 on 28 December 2026, area v312d5path). So the .cfg wins. A folder that
/// only the .dof names is searched after those of the .cfg: the IDE finds a unit there, and dcc32 alone would not compile without it.
/// MEASURED: a second -U adds to the first and comes after it; the folders of the project's .cfg go before those of dcc32.cfg; -U is
/// for units only and -I for include files only; a value in quotes may hold blanks, one without ends at the first; defines are divided by
/// a semicolon or a comma; an alias replaces the name even where a unit of that name exists; dcc32 expands no $(NAME), the IDE does.
/// Not thread-safe by need, no state. Nothing here raises: a file that cannot be read counts as absent.
/// </remarks>

interface

uses
  System.Generics.Collections;

type
  /// <summary>One folder of a path list.</summary>
  TLegacyFolder = record
    /// <summary>As the options file has it, without quotes.</summary>
    Written: string;
    /// <summary>The full path; '' when a $(NAME) in it is not known on this PC.</summary>
    Path: string;
    /// <summary>The name of the options file, e.g. 'App.cfg'.</summary>
    Source: string;
    /// <summary>True for a folder of Delphi itself: library code, never the project's own.</summary>
    OfDelphi: Boolean;
    /// <summary>True when Path is a folder on this PC.</summary>
    Exists: Boolean;
  end;

  /// <summary>What the options files of one program say.</summary>
  TLegacyOptions = record
    /// <summary>The .dpr / .dpk; '' when the file is none or has a .dproj, and then everything else is empty too.</summary>
    ProgramFile: string;
    /// <summary>The names of the files read, the one that wins first; nil when there is none.</summary>
    Files: TArray<string>;
    /// <summary>-U / SearchPath: where units are searched, in order, each folder once.</summary>
    UnitFolders: TArray<TLegacyFolder>;
    /// <summary>-I / SearchPath: where include files are searched.</summary>
    IncludeFolders: TArray<TLegacyFolder>;
    /// <summary>-O / SearchPath: where .obj files are searched.</summary>
    ObjectFolders: TArray<TLegacyFolder>;
    /// <summary>-R / SearchPath: where .res files are searched.</summary>
    ResourceFolders: TArray<TLegacyFolder>;
    /// <summary>-D / Conditionals, in lower case, each once, names without a value.</summary>
    Defines: TArray<string>;
    /// <summary>-A / UnitAliases: the name written in lower case, and the unit that is meant.</summary>
    Aliases: TArray<TPair<string, string>>;
    /// <summary>-E / OutputDir as written; '' = beside the program.</summary>
    OutputFolder: string;
    /// <summary>--codepage: of the .cfg; 0 = not there.</summary>
    CodePage: Integer;
    /// <summary>What a reader has to know: which file was used, what differs, which folders do not exist. The first line names the files.</summary>
    Notes: TArray<string>;
    /// <summary>The unit an alias stands for.</summary>
    /// <param name="pUnitName">The name in a uses clause.</param>
    /// <returns>The unit meant, or pUnitName when it is no alias.</returns>
    function AliasTarget(const pUnitName: string): string;
    /// <summary>The folders the program's own units can come from: they exist and are not Delphi's.</summary>
    /// <returns>Full paths in search order, without the program's own folder.</returns>
    function UnitPaths: TArray<string>;
    /// <summary>The same for include files: -I first, then the unit folders.</summary>
    /// <returns>Full paths in search order.</returns>
    /// <remarks>dcc32 does not search -U for them. A file found only there is still the one the author means, as for a .dproj.</remarks>
    function IncludePaths: TArray<string>;
  end;

/// <summary>Reads the options of a program that has no .dproj.</summary>
/// <param name="pProgramFile">A .dpr or .dpk.</param>
/// <returns>The options; Default(TLegacyOptions) for another file type, and for a program with a .dproj beside it: that owns the build.</returns>
/// <remarks>Reads up to four small files and asks for each folder once. Never raises.</remarks>
function ReadLegacyOptions(const pProgramFile: string): TLegacyOptions;

/// <summary>The page that --codepage names among the switches of a compiler command line.</summary>
/// <param name="pSwitches">A line of a .cfg, or DCC_AdditionalSwitches of a .dproj.</param>
/// <returns>The number; 0 when the switch is not there or names no number. As in the compiler the last one wins, with ':' or '='.</returns>
function CodePageOfSwitches(const pSwitches: string): Integer;

/// <summary>The unit aliases of a .dproj: every DCC_UnitAlias of the file, then those Delphi's own build files add for Windows.</summary>
/// <param name="pContent">The text of the .dproj.</param>
/// <returns>Name in lower case and the unit meant, in the order of the file. A name of the file replaces the one Delphi adds. A name
/// that two configurations give different units occurs once per unit: which one counts is not known here.</returns>
/// <remarks>Conditions are not evaluated. An entry with a $(NAME) is left out.</remarks>
function DprojUnitAliases(const pContent: string): TArray<TPair<string, string>>;

/// <summary>The unit aliases of the project of a program or package file, as the index stores them.</summary>
/// <param name="pProgramFile">A .dpr or .dpk.</param>
/// <param name="pAliases">'name=unit' in lower case: from the .dproj beside it, else from the .cfg and .dof; nil without one.</param>
/// <returns>False when the program or its .dproj cannot be read now: nothing is known then, and pAliases is nil.</returns>
function ReadProjectAliases(const pProgramFile: string; out pAliases: TArray<string>): Boolean;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  System.Win.Registry,
  Winapi.Windows,
  DRagLint.Core.Encoding;

const
  COMPILER_CFG   = 'dcc32.cfg';
  MACRO_DELPHI   = 'DELPHI';
  MACRO_OPEN     = '$(';
  LIST_END       = ';';
  DOF_DIRS       = 'directories';
  DOF_COMPILER   = 'compiler';
  DOF_VERSION    = 'fileversion';
  BORLAND_KEY    = '\Software\Borland\Delphi\';
  CODEPAGE_SWITCH = '--codepage';
  { CodeGear.Common.Targets of Delphi 13: property UnitAliases, appended to the DCC_UnitAlias of every project }
  DELPHI_ALIASES = 'Generics.Collections=System.Generics.Collections;Generics.Defaults=System.Generics.Defaults;' +
    'WinTypes=Winapi.Windows;WinProcs=Winapi.Windows;DbiTypes=BDE;DbiProcs=BDE;DbiErrs=BDE';

type
  { What one file says, in its own words. }
  TOptionTexts = record
    FileName: string;
    Units, Includes, Objects, Resources, Defines, Aliases: TArray<string>; { one entry per item of a list }
    OutputFolder: string;
    CodePage: Integer;
    Version: string; { [FileVersion] Version= of a .dof: '7.0' }
  end;

{ The lines of a file, trimmed; nil when it is absent or cannot be read. }
function LinesOf(const pFile: string): TArray<string>;
begin
  Result:= nil;
  if not TFile.Exists(pFile) then Exit;
  try
    Result:= TSourceFile.ReadAllLines(pFile);
  except
    on Exception do Result:= nil; // dl:ok catch-all-not-handled@b89c -- REVIEWED 2026-12-28 D5PATH312: never raises by contract; an unreadable options file counts as absent
  end;
  for var I: Integer:= 0 to High(Result) do Result[I]:= Trim(Result[I]);
end;

{ The items of a list without quotes and blanks, empty ones left out. }
function ItemsOf(const pList: string; const pDividers: TArray<Char>): TArray<string>;
begin
  Result:= nil;
  for var Item: string in pList.Replace('"', '').Split(pDividers) do
    if Trim(Item) <> '' then Result:= Result + [Trim(Item)];
end;

{ The options of one .cfg line: divided by blanks outside quotes. A line may hold several, and a comment line begins with a semicolon. }
function OptionsOfLine(const pLine: string): TArray<string>;
begin
  Result:= nil;
  if pLine.StartsWith(LIST_END) then Exit;
  var Start: Integer:= 1;
  var Quoted: Boolean:= False;
  for var I: Integer:= 1 to Length(pLine) + 1 do
    if (I > Length(pLine)) or (CharInSet(pLine[I], [' ', #9]) and not Quoted) then
    begin
      if I > Start then Result:= Result + [Copy(pLine, Start, I - Start)];
      Start:= I + 1;
    end
    else if pLine[I] = '"' then Quoted:= not Quoted;
end;

function CodePageOfSwitches(const pSwitches: string): Integer;
begin
  Result:= 0;
  for var Option: string in OptionsOfLine(pSwitches) do
  begin
    var Parts: TArray<string>:= Option.Replace('"', '').Split([':', '='], 2);
    if (Length(Parts) = 2) and SameText(Parts[0], CODEPAGE_SWITCH) then Result:= StrToIntDef(Parts[1], Result);
  end;
end;

function ReadCfg(const pFile: string): TOptionTexts;
begin
  Result:= Default(TOptionTexts);
  Result.FileName:= ExtractFileName(pFile);
  for var Line: string in LinesOf(pFile) do
  begin
    var Page: Integer:= CodePageOfSwitches(Line);
    if Page <> 0 then Result.CodePage:= Page;
    for var Option: string in OptionsOfLine(Line) do
    begin
      if (Length(Option) < 3) or not CharInSet(Option[1], ['-', '/']) then Continue; // dl:ok magic-literal@e860 -- REVIEWED 2026-12-28 D5PATH312: a sign, a letter and at least one character of value
      var Value: string:= Option.Substring(2);
      case UpCase(Option[2]) of
        'U': Result.Units:= Result.Units + ItemsOf(Value, [LIST_END]);
        'I': Result.Includes:= Result.Includes + ItemsOf(Value, [LIST_END]);
        'O': Result.Objects:= Result.Objects + ItemsOf(Value, [LIST_END]);
        'R': Result.Resources:= Result.Resources + ItemsOf(Value, [LIST_END]);
        'D': Result.Defines:= Result.Defines + ItemsOf(Value, [LIST_END, ',']);
        'A': Result.Aliases:= Result.Aliases + ItemsOf(Value, [LIST_END]);
        'E': Result.OutputFolder:= Value.Replace('"', '');
      end;
    end;
  end;
end;

{ The .dof knows one search path; the IDE hands it to -U, -I, -O and -R alike. }
function ReadDof(const pFile: string): TOptionTexts;
begin
  Result:= Default(TOptionTexts);
  Result.FileName:= ExtractFileName(pFile);
  var Section: string:= '';
  for var Line: string in LinesOf(pFile) do
  begin
    if Line.StartsWith('[') then
    begin
      Section:= LowerCase(Line.Trim(['[', ']']));
      Continue;
    end;
    var Sign: Integer:= Line.IndexOf('=');
    if Sign <= 0 then Continue;
    var Key: string:= Section + '.' + LowerCase(Trim(Line.Substring(0, Sign)));
    var Value: string:= Line.Substring(Sign + 1);
    if Key = DOF_DIRS + '.searchpath' then Result.Units:= ItemsOf(Value, [LIST_END])
    else if Key = DOF_DIRS + '.conditionals' then Result.Defines:= ItemsOf(Value, [LIST_END, ','])
    else if Key = DOF_DIRS + '.outputdir' then Result.OutputFolder:= Trim(Value)
    else if Key = DOF_COMPILER + '.unitaliases' then Result.Aliases:= ItemsOf(Value, [LIST_END])
    else if Key = DOF_VERSION + '.version' then Result.Version:= Trim(Value);
  end;
  Result.Includes := Result.Units;
  Result.Objects  := Result.Units;
  Result.Resources:= Result.Units;
end;

{ The folder of an installed Delphi 2 to 7, '' when it is not on this PC. }
function DelphiRoot(const pVersion: string): string;
begin
  Result:= '';
  if pVersion = '' then Exit;
  var Reg: TRegistry:= TRegistry.Create(KEY_READ or KEY_WOW64_32KEY);
  try
    for var Root: HKEY in [HKEY_CURRENT_USER, HKEY_LOCAL_MACHINE] do
    begin
      Reg.RootKey:= Root;
      if not Reg.OpenKeyReadOnly(BORLAND_KEY + pVersion) then Continue;
      if Reg.ValueExists('RootDir') then Result:= Reg.ReadString('RootDir');
      Reg.CloseKey;
      if Result <> '' then Exit(ExcludeTrailingPathDelimiter(Result));
    end;
  finally
    Reg.Free;
  end;
end;

{ pText with every $(NAME) replaced: $(DELPHI) by the folder of Delphi, another name by the environment variable. False when one is not known. }
function ExpandNames(const pText, pDelphiRoot: string; out pExpanded: string): Boolean;
begin
  pExpanded:= pText;
  var From: Integer:= Pos(MACRO_OPEN, pExpanded);
  while From > 0 do
  begin
    var Close: Integer:= Pos(')', pExpanded, From);
    if Close = 0 then Exit(False);
    var Name: string:= Copy(pExpanded, From + Length(MACRO_OPEN), Close - From - Length(MACRO_OPEN));
    var Value: string:= if SameText(Name, MACRO_DELPHI) and (pDelphiRoot <> '') then pDelphiRoot else GetEnvironmentVariable(Name);
    if (Value = '') or Value.Contains(MACRO_OPEN) then Exit(False);
    pExpanded:= Copy(pExpanded, 1, From - 1) + Value + Copy(pExpanded, Close + 1, MaxInt);
    From:= Pos(MACRO_OPEN, pExpanded);
  end;
  Result:= True;
end;

{ One written folder. A relative one counts from the program's folder, where the IDE compiles and dcc32 is started. }
function FolderOf(const pWritten, pSource, pBase, pDelphiRoot: string): TLegacyFolder;
begin
  Result:= Default(TLegacyFolder);
  Result.Written := pWritten;
  Result.Source  := pSource;
  Result.OfDelphi:= StartsText(MACRO_OPEN + MACRO_DELPHI + ')', pWritten);
  var Full: string;
  if not ExpandNames(pWritten, pDelphiRoot, Full) then Exit;
  try
    if not TPath.IsPathRooted(Full) then Full:= TPath.Combine(pBase, Full);
    Result.Path:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(Full));
    Result.Exists:= TDirectory.Exists(Result.Path);
  except
    on Exception do Result.Exists:= False; // dl:ok catch-all-not-handled@d740 -- REVIEWED 2026-12-28 D5PATH312: characters no path can hold; it is reported as a folder that does not exist
  end;
  if pDelphiRoot <> '' then
    Result.OfDelphi:= StartsText(IncludeTrailingPathDelimiter(pDelphiRoot), IncludeTrailingPathDelimiter(Result.Path));
end;

{ Adds the folders of one list that pList does not have yet. }
procedure AddFolders(var pList: TArray<TLegacyFolder>; const pItems: TArray<string>; const pSource, pBase, pDelphiRoot: string);
begin
  for var Item: string in pItems do
  begin
    var Folder: TLegacyFolder:= FolderOf(Item, pSource, pBase, pDelphiRoot);
    var Known: Boolean:= False;
    for var Have: TLegacyFolder in pList do
      Known:= Known or SameText(if Folder.Path <> '' then Folder.Path else Folder.Written, if Folder.Path <> '' then Have.Path else Have.Written);
    if not Known then pList:= pList + [Folder];
  end;
end;

{ The symbol names of -D / Conditionals items: lower case, without a value, each once. }
procedure AddDefines(var pList: TArray<string>; const pItems: TArray<string>);
begin
  for var Item: string in pItems do
  begin
    var Name: string:= LowerCase(Trim(Item.Split(['='])[0]));
    if (Name <> '') and not MatchStr(Name, pList) then pList:= pList + [Name];
  end;
end;

{ 'WinTypes=Windows' items; the first file that names an alias decides. }
procedure AddAliases(var pOptions: TLegacyOptions; const pItems: TArray<string>);
begin
  for var Item: string in pItems do
  begin
    var Sign: Integer:= Item.IndexOf('=');
    if Sign <= 0 then Continue;
    var Name: string:= Trim(Item.Substring(0, Sign));
    if pOptions.AliasTarget(Name) = Name then
      pOptions.Aliases:= pOptions.Aliases + [TPair<string, string>.Create(LowerCase(Name), Trim(Item.Substring(Sign + 1)))];
  end;
end;

{ The names, or '(none)'. }
function Named(const pNames: TArray<string>): string;
begin
  Result:= if pNames = nil then '(none)' else string.Join(';', pNames);
end;

function SameSet(const pLeft, pRight: TArray<string>): Boolean;
begin
  Result:= Length(pLeft) = Length(pRight);
  for var Name: string in pLeft do Result:= Result and MatchStr(Name, pRight);
end;

{ Fills pOptions.Notes. pDof is the losing .dof, FileName '' when there is no .cfg to lose against. }
procedure WriteNotes(var pOptions: TLegacyOptions; const pDof: TOptionTexts);
begin
  var ProgramName: string:= ExtractFileName(pOptions.ProgramFile);
  if pOptions.Files = nil then
  begin
    pOptions.Notes:= [Format('Project options: none. %s has no .dproj, .cfg or .dof, so units are searched in its own folder and where "in" says.', [ProgramName])];
    Exit;
  end;
  var Defines: string:= if pOptions.Defines = nil then '' else ', defines ' + string.Join(';', pOptions.Defines);
  pOptions.Notes:= [Format('Project options: %s (%s has no .dproj): %d search folder(s)%s', [string.Join(', then ', pOptions.Files), ProgramName,
    Length(pOptions.UnitPaths), Defines])];
  var Seen: TArray<string>:= nil;
  for var Folder: TLegacyFolder in pOptions.UnitFolders + pOptions.IncludeFolders + pOptions.ObjectFolders + pOptions.ResourceFolders do
  begin
    if Folder.Exists or Folder.OfDelphi or MatchText(Folder.Written, Seen) then Continue;
    Seen:= Seen + [Folder.Written];
    if Folder.Path = '' then
      pOptions.Notes:= pOptions.Notes + [Format('WARN: search folder left out: %s (%s): a $(NAME) in it is not known on this PC', [Folder.Written, Folder.Source])]
    else
      pOptions.Notes:= pOptions.Notes + [Format('WARN: search folder does not exist: %s (%s), that is %s', [Folder.Written, Folder.Source, Folder.Path])];
  end;
  if pDof.FileName = '' then Exit;
  var OnlyDof: TArray<string>:= nil;
  for var Folder: TLegacyFolder in pOptions.UnitFolders do
    if (Folder.Source = pDof.FileName) and not Folder.OfDelphi then OnlyDof:= OnlyDof + [Folder.Written];
  if OnlyDof <> nil then
    pOptions.Notes:= pOptions.Notes + [Format('NOTE: only %s names %s: searched last (dcc32 reads %s, the old IDE %0:s)',
      [pDof.FileName, string.Join(';', OnlyDof), pOptions.Files[0]])];
  var DofDefines: TArray<string>:= nil;
  AddDefines(DofDefines, pDof.Defines);
  if not SameSet(DofDefines, pOptions.Defines) then
    pOptions.Notes:= pOptions.Notes + [Format('NOTE: the defines differ: %s in use, %s says %s', [Named(pOptions.Defines), pDof.FileName, Named(DofDefines)])];
end;

function ReadLegacyOptions(const pProgramFile: string): TLegacyOptions;
begin
  Result:= Default(TLegacyOptions);
  if not MatchText(ExtractFileExt(pProgramFile), ['.dpr', '.dpk']) or TFile.Exists(ChangeFileExt(pProgramFile, '.dproj')) then Exit;
  Result.ProgramFile:= ExpandFileName(pProgramFile);
  var Base: string:= ExtractFileDir(Result.ProgramFile);
  var Cfg: string:= ChangeFileExt(Result.ProgramFile, '.cfg');
  var Dof: string:= ChangeFileExt(Result.ProgramFile, '.dof');
  var HasCfg: Boolean:= TFile.Exists(Cfg);
  var HasDof: Boolean:= TFile.Exists(Dof);
  var DofTexts: TOptionTexts:= if HasDof then ReadDof(Dof) else Default(TOptionTexts);
  var Root: string:= DelphiRoot(DofTexts.Version);

  var Sources: TArray<TOptionTexts>:= nil;
  if HasCfg then Sources:= [ReadCfg(Cfg)];
  { dcc32 reads the dcc32.cfg of the current folder and that beside itself; the IDE neither. Without a .cfg they still help dcc32. }
  for var Folder: string in [Base, if Root = '' then '' else TPath.Combine(Root, 'bin')] do
    if (Folder <> '') and TFile.Exists(TPath.Combine(Folder, COMPILER_CFG)) and not SameText(ExtractFileName(Cfg), COMPILER_CFG) then
      Sources:= Sources + [ReadCfg(TPath.Combine(Folder, COMPILER_CFG))];
  if HasDof then Sources:= Sources + [DofTexts];

  for var Source: TOptionTexts in Sources do
  begin
    if not MatchText(Source.FileName, Result.Files) then Result.Files:= Result.Files + [Source.FileName];
    AddFolders(Result.UnitFolders, Source.Units, Source.FileName, Base, Root);
    AddFolders(Result.IncludeFolders, Source.Includes, Source.FileName, Base, Root);
    AddFolders(Result.ObjectFolders, Source.Objects, Source.FileName, Base, Root);
    AddFolders(Result.ResourceFolders, Source.Resources, Source.FileName, Base, Root);
    AddAliases(Result, Source.Aliases);
    if Result.OutputFolder = '' then Result.OutputFolder:= Source.OutputFolder;
    if Result.CodePage = 0 then Result.CodePage:= Source.CodePage;
    { Defines choose code, so two lists are never mixed: with a .cfg the .dof has no say. }
    if not (HasCfg and HasDof and (Source.FileName = DofTexts.FileName)) then AddDefines(Result.Defines, Source.Defines);
  end;
  WriteNotes(Result, if HasCfg then DofTexts else Default(TOptionTexts));
end;

function DprojUnitAliases(const pContent: string): TArray<TPair<string, string>>;
var
  Found: TArray<TPair<string, string>>;

  function Has(const pName, pTarget: string): Boolean;
  begin
    Result:= False;
    for var Alias: TPair<string, string> in Found do
      Result:= Result or ((Alias.Key = pName) and ((pTarget = '') or SameText(Alias.Value, pTarget)));
  end;

  procedure Take(const pList: string; pIsDelphis: Boolean);
  begin
    for var Item: string in ItemsOf(pList, [LIST_END]) do
    begin
      var Sign: Integer:= Item.IndexOf('=');
      if (Sign <= 0) or Item.Contains(MACRO_OPEN) then Continue;
      var Name: string:= LowerCase(Trim(Item.Substring(0, Sign)));
      var Target: string:= Trim(Item.Substring(Sign + 1));
      if (Target <> '') and not Has(Name, if pIsDelphis then '' else Target) then
        Found:= Found + [TPair<string, string>.Create(Name, Target)];
    end;
  end;

begin
  Found:= nil;
  if pContent.Contains('DCC_UnitAlias') then // a library has thousands of projects without one
    for var Setting: TMatch in TRegEx.Matches(pContent, '<DCC_UnitAlias\b[^>]*>([^<]*)</DCC_UnitAlias>', [roIgnoreCase]) do
      Take(Setting.Groups[1].Value, False);
  Take(DELPHI_ALIASES, True);
  Result:= Found;
end;

function ReadProjectAliases(const pProgramFile: string; out pAliases: TArray<string>): Boolean;
begin
  pAliases:= nil;
  if not TFile.Exists(pProgramFile) then Exit(False);
  var Pairs: TArray<TPair<string, string>>:= nil;
  var Dproj: string:= ChangeFileExt(pProgramFile, '.dproj');
  if TFile.Exists(Dproj) then
    try
      Pairs:= DprojUnitAliases(TSourceFile.ReadAllText(Dproj));
    except
      on Exception do Exit(False); // dl:ok catch-all-not-handled -- REVIEWED 2026-12-29 INDEX313UQ: a .dproj another program holds; the caller keeps what it knows
    end
  else
    Pairs:= ReadLegacyOptions(pProgramFile).Aliases;
  for var Alias: TPair<string, string> in Pairs do pAliases:= pAliases + [Alias.Key + '=' + LowerCase(Alias.Value)];
  Result:= True;
end;

{ TLegacyOptions }

function TLegacyOptions.AliasTarget(const pUnitName: string): string;
begin
  Result:= pUnitName;
  for var Alias: TPair<string, string> in Aliases do
    if SameText(Alias.Key, pUnitName) then Exit(Alias.Value);
end;

function PathsOf(const pFolders: TArray<TLegacyFolder>; const pHave: TArray<string>): TArray<string>;
begin
  Result:= pHave;
  for var Folder: TLegacyFolder in pFolders do
    if Folder.Exists and not Folder.OfDelphi and not MatchText(Folder.Path, Result) then Result:= Result + [Folder.Path];
end;

function TLegacyOptions.UnitPaths: TArray<string>;
begin
  Result:= PathsOf(UnitFolders, nil);
end;

function TLegacyOptions.IncludePaths: TArray<string>;
begin
  Result:= PathsOf(UnitFolders, PathsOf(IncludeFolders, nil));
end;

end.
