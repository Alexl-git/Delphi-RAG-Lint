unit DragLint.Plugin.CommandSearch;

/// <summary>The command search shared by the IDE plugin and the DL Console: the command catalogue (verbs and IDE
/// menu items from console-commands.json), the matcher (substring, word start, initials, wildcard) and the search
/// that returns ranked direct hits plus group hits as a tree.</summary>
/// <remarks>No VCL, no OTA, no I/O except LoadCatalog: pure functions, thread-safe. Design:
/// docs\superpowers\specs\2026-12-21-command-search-design.md.</remarks>

interface

type
  /// <summary>What a catalogue row runs: a CLI verb (console) or an IDE menu item.</summary>
  TDLCmdKind = (ckVerb, ckMenu);

  /// <summary>One command of the catalogue.</summary>
  TDLCatalogCommand = record
    /// <summary>Verb or menu item.</summary>
    Kind: TDLCmdKind;
    /// <summary>What the user reads: the menu leaf without '&amp;' and a trailing '...', or the verb words.</summary>
    Caption: string;
    /// <summary>The full menu path ('drag-lint &gt; Refactor &gt; Rename Symbol...') or the verb words.</summary>
    Path: string;
    /// <summary>The menu path without its leaf ('drag-lint &gt; Refactor'); empty for a verb.</summary>
    Menu: string;
    /// <summary>The registry group's title.</summary>
    Group: string;
    /// <summary>The registry group's id.</summary>
    GroupId: string;
    /// <summary>The registry entry id.</summary>
    Entry: string;
    /// <summary>The entry's one-line summary.</summary>
    About: string;
  end;

  /// <summary>One direct hit: a catalogue index and its score.</summary>
  TDLCommandHit = record
    /// <summary>Index into the catalogue searched.</summary>
    Index: Integer;
    /// <summary>Match score, higher is better; always &gt; 0.</summary>
    Score: Integer;
  end;

  /// <summary>One matched group and every catalogue row in it, in catalogue order.</summary>
  TDLGroupHit = record
    /// <summary>The group's name as shown: a registry group title or a menu path ('drag-lint &gt; Refactor').</summary>
    Name: string;
    /// <summary>True for a menu level, False for a registry group.</summary>
    IsMenu: Boolean;
    /// <summary>Match score of the group's name.</summary>
    Score: Integer;
    /// <summary>Indexes into the catalogue searched.</summary>
    Items: TArray<Integer>;
  end;

  /// <summary>What a search returns.</summary>
  TDLSearchResult = record
    /// <summary>Matched groups, best first (score descending, then name).</summary>
    Groups: TArray<TDLGroupHit>;
    /// <summary>Matched rows, best first (score descending, then caption, then catalogue order).</summary>
    Hits: TArray<TDLCommandHit>;
  end;

const
  /// <summary>Score of an exact (case-insensitive) match.</summary>
  SCORE_EXACT = 1000;
  /// <summary>Score of a prefix match.</summary>
  SCORE_PREFIX = 800;
  /// <summary>Score of a match at the start of a word.</summary>
  SCORE_WORD = 700;
  /// <summary>Score of a substring match.</summary>
  SCORE_SUBSTRING = 600;
  /// <summary>Score of an initials match: rs for Rename Symbol.</summary>
  SCORE_INITIALS = 500;
  /// <summary>Score of a wildcard match: star is any run, question mark is one character.</summary>
  SCORE_WILDCARD = 400;
  /// <summary>Taken off a score when the row matched on its Path, not its Caption.</summary>
  PATH_PENALTY = 200;

/// <summary>Scores pPattern against pText.</summary>
/// <param name="pPattern">What the user typed. Trimmed; case-insensitive. A '*' or '?' makes it a glob with an
/// implicit '*' at both ends, and no other rule is tried.</param>
/// <param name="pText">The caption or path to test.</param>
/// <returns>0 when nothing matches, else the best of SCORE_EXACT .. SCORE_WILDCARD.</returns>
function MatchScore(const pPattern, pText: string): Integer;  // dl:ok unused-public-symbol@2d61 -- public for the DLTester twin DLT.V210n49.CommandSearch (tests\dltester\areas\v210n49)

/// <summary>The initials of pText: the first letter of every word, lower case.</summary>
/// <param name="pText">Any text. Words split on every non-letter/digit and on a lower-to-upper camel step.</param>
/// <returns>'qfc' for 'query find-callers'; 'fc' for 'FindCallers'; '' for ''.</returns>
function Initials(const pText: string): string;  // dl:ok unused-public-symbol@5b4b -- public for the DLTester twin DLT.V210n49.CommandSearch (tests\dltester\areas\v210n49)

/// <summary>The caption a menu leaf is shown with: '&amp;' removed and a trailing '...' dropped.</summary>
/// <param name="pLeaf">The last level of a menu path.</param>
/// <returns>The cleaned leaf, trimmed.</returns>
function CleanCaption(const pLeaf: string): string;  // dl:ok unused-public-symbol@b69a -- public for the DLTester twin DLT.V210n49.CommandSearch (tests\dltester\areas\v210n49)

/// <summary>Reads the catalogue from the text of console-commands.json: verbs[] and the optional menus[].</summary>
/// <param name="pJson">The file's text.</param>
/// <returns>Verbs first, then menu items, each in file order; a row without verb / path is skipped; text that is
/// not a JSON object gives an empty array. Never raises.</returns>
function ParseCatalogJson(const pJson: string): TArray<TDLCatalogCommand>;  // dl:ok unused-public-symbol@adc4 -- public for the DLTester twin DLT.V210n49.CommandSearch (tests\dltester\areas\v210n49)

/// <summary>Reads the catalogue from a console-commands.json file.</summary>
/// <param name="pFile">The file; a missing or unreadable file gives an empty array.</param>
/// <returns>As ParseCatalogJson. Never raises.</returns>
function LoadCatalog(const pFile: string): TArray<TDLCatalogCommand>;

/// <summary>Searches the catalogue.</summary>
/// <param name="pCommands">The catalogue.</param>
/// <param name="pPattern">What the user typed; empty (after trim) gives an empty result.</param>
/// <returns>Direct hits ranked, and every group (registry group or menu level) whose name matched, with ALL its rows.
/// A row may appear both as a hit and inside a group.</returns>
function SearchCommands(const pCommands: TArray<TDLCatalogCommand>; const pPattern: string): TDLSearchResult;

implementation

uses
  System.Character,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.SysUtils;

const
  KEY_VERBS = 'verbs';
  KEY_MENUS = 'menus';
  MENU_SEP = '>';
  MENU_JOIN = ' > ';
  ELLIPSIS = '...';

function IsWordChar(const pC: Char): Boolean;
begin
  Result := pC.IsLetterOrDigit;
end;

{ True when position pI (0-based) of pText starts a word: text start, after a non-word char, or a lower-to-upper step. }
function IsWordStart(const pText: string; const pI: Integer): Boolean;
var
  LPrev, LCur: Char;
begin
  if pI = 0 then
    Exit(True);
  LPrev := pText.Chars[pI - 1];
  LCur := pText.Chars[pI];
  Result := (not IsWordChar(LPrev)) or (LPrev.IsLower and LCur.IsUpper);
end;

function Initials(const pText: string): string;
var
  LSb: TStringBuilder;
begin
  LSb := TStringBuilder.Create;
  try
    for var lI := 0 to pText.Length - 1 do
      if IsWordChar(pText.Chars[lI]) and IsWordStart(pText, lI) then
        LSb.Append(pText.Chars[lI].ToLower);
    Result := LSb.ToString;
  finally
    LSb.Free;
  end;
end;

{ Glob over lower-case text: '*' any run (also empty), '?' exactly one char. Iterative with one backtrack point. }
function GlobMatch(const pGlob, pText: string): Boolean;
var
  LG, LT, LStarG, LStarT: Integer;
begin
  LG := 0;
  LT := 0;
  LStarG := -1;
  LStarT := 0;
  while LT < pText.Length do
  begin
    if (LG < pGlob.Length) and ((pGlob.Chars[LG] = '?') or (pGlob.Chars[LG] = pText.Chars[LT])) then
    begin
      Inc(LG);
      Inc(LT);
    end
    else if (LG < pGlob.Length) and (pGlob.Chars[LG] = '*') then
    begin
      LStarG := LG;
      LStarT := LT;
      Inc(LG);
    end
    else if LStarG >= 0 then
    begin
      LG := LStarG + 1;
      Inc(LStarT);
      LT := LStarT;
    end
    else
      Exit(False);
  end;
  while (LG < pGlob.Length) and (pGlob.Chars[LG] = '*') do
    Inc(LG);
  Result := LG = pGlob.Length;
end;

function IsInitialsPattern(const pPattern: string): Boolean;
begin
  for var lC in pPattern do
    if not IsWordChar(lC) then
      Exit(False);
  Result := pPattern <> '';
end;

function MatchScore(const pPattern, pText: string): Integer;  // dl:ok too-many-exit-points@d700 -- measured 7 Exits (max 5); guard clauses, each refusal exits with its own result in one scoring routine
var
  LPat, LText, LLow: string;
  LAt: Integer;
  LFound: Boolean;
begin
  LPat := pPattern.Trim.ToLower;
  if LPat = '' then
    Exit(0);
  LText := pText.Replace('&', '').Trim;
  LLow := LText.ToLower;
  if LPat.IndexOfAny(['*', '?']) >= 0 then
    Exit(if GlobMatch('*' + LPat + '*', LLow) then SCORE_WILDCARD else 0);
  if LLow = LPat then
    Exit(SCORE_EXACT);
  if LLow.StartsWith(LPat) then
    Exit(SCORE_PREFIX);
  LFound := False;
  LAt := LLow.IndexOf(LPat);
  while LAt >= 0 do
  begin
    LFound := True;
    if IsWordStart(LText, LAt) then
      Exit(SCORE_WORD);
    LAt := LLow.IndexOf(LPat, LAt + 1);
  end;
  if LFound then
    Exit(SCORE_SUBSTRING);
  if IsInitialsPattern(LPat) and Initials(LText).Contains(LPat) then
    Exit(SCORE_INITIALS);
  Result := 0;
end;

function CleanCaption(const pLeaf: string): string;
begin
  Result := pLeaf.Replace('&', '').Trim;
  if Result.EndsWith(ELLIPSIS) then
    Result := Result.Substring(0, Result.Length - ELLIPSIS.Length).Trim;
end;

function StrOf(const pObj: TJSONObject; const pKey: string): string;
var
  LValue: TJSONValue;
begin
  LValue := pObj.GetValue(pKey);
  Result := (if LValue is TJSONString then TJSONString(LValue).Value else '');
end;

procedure FillCommon(const pObj: TJSONObject; var pCmd: TDLCatalogCommand);
begin
  pCmd.Group := StrOf(pObj, 'group');
  pCmd.GroupId := StrOf(pObj, 'groupId');
  pCmd.Entry := StrOf(pObj, 'entry');
  pCmd.About := StrOf(pObj, 'about');
end;

procedure AddVerbs(const pRoot: TJSONObject; const pList: TList<TDLCatalogCommand>);
var
  LArr: TJSONValue;
  LCmd: TDLCatalogCommand;
begin
  LArr := pRoot.GetValue(KEY_VERBS);
  if LArr is not TJSONArray then
    Exit;
  for var lItem in TJSONArray(LArr) do
  begin
    if lItem is not TJSONObject then
      Continue;
    LCmd := Default(TDLCatalogCommand);
    LCmd.Kind := ckVerb;
    LCmd.Path := StrOf(TJSONObject(lItem), 'verb').Trim;
    if LCmd.Path = '' then
      Continue;
    LCmd.Caption := LCmd.Path;
    FillCommon(TJSONObject(lItem), LCmd);
    pList.Add(LCmd);
  end;
end;

procedure AddMenus(const pRoot: TJSONObject; const pList: TList<TDLCatalogCommand>);
var
  LArr: TJSONValue;
  LCmd: TDLCatalogCommand;
  LParts: TArray<string>;
begin
  LArr := pRoot.GetValue(KEY_MENUS);
  if LArr is not TJSONArray then
    Exit;
  for var lItem in TJSONArray(LArr) do
  begin
    if lItem is not TJSONObject then
      Continue;
    LCmd := Default(TDLCatalogCommand);
    LCmd.Kind := ckMenu;
    LCmd.Path := StrOf(TJSONObject(lItem), 'path').Trim;
    if LCmd.Path = '' then
      Continue;
    LParts := LCmd.Path.Split([MENU_SEP]);
    for var lI := 0 to High(LParts) do
      LParts[lI] := LParts[lI].Trim;
    LCmd.Caption := CleanCaption(LParts[High(LParts)]);
    LCmd.Menu := string.Join(MENU_JOIN, LParts, 0, High(LParts));
    FillCommon(TJSONObject(lItem), LCmd);
    pList.Add(LCmd);
  end;
end;

function ParseCatalogJson(const pJson: string): TArray<TDLCatalogCommand>;
var
  LRoot: TJSONValue;
  LList: TList<TDLCatalogCommand>;
begin
  Result := nil;
  LRoot := TJSONObject.ParseJSONValue(pJson);
  if LRoot = nil then
    Exit;
  LList := TList<TDLCatalogCommand>.Create;
  try
    if LRoot is TJSONObject then
    begin
      AddVerbs(TJSONObject(LRoot), LList);
      AddMenus(TJSONObject(LRoot), LList);
    end;
    Result := LList.ToArray;
  finally
    LList.Free;
    LRoot.Free;
  end;
end;

function LoadCatalog(const pFile: string): TArray<TDLCatalogCommand>;
var
  LText: string;
begin
  if not TFile.Exists(pFile) then
    Exit(nil);
  try
    LText := TFile.ReadAllText(pFile, TEncoding.UTF8);
  except
    on EInOutError do
      Exit(nil);
    on EEncodingError do
      Exit(nil);
  end;
  Result := ParseCatalogJson(LText);
end;

{ The last level of a menu path, cleaned: what a menu group is matched on. }
function MenuLeaf(const pMenu: string): string;
var
  LAt: Integer;
begin
  LAt := pMenu.LastIndexOf(MENU_SEP);
  Result := CleanCaption(pMenu.Substring(LAt + 1));
end;

procedure AddGroupItem(const pIndex: TDictionary<string, Integer>; const pGroups: TList<TDLGroupHit>;
  const pName: string; const pIsMenu: Boolean; const pItem: Integer);
var
  LAt: Integer;
  LHit: TDLGroupHit;
begin
  if pName = '' then
    Exit;
  if not pIndex.TryGetValue((if pIsMenu then 'M:' else 'G:') + pName, LAt) then
  begin
    LHit := Default(TDLGroupHit);
    LHit.Name := pName;
    LHit.IsMenu := pIsMenu;
    LAt := pGroups.Add(LHit);
    pIndex.Add((if pIsMenu then 'M:' else 'G:') + pName, LAt);
  end;
  LHit := pGroups[LAt];
  LHit.Items := LHit.Items + [pItem];
  pGroups[LAt] := LHit;
end;

function CollectGroups(const pCommands: TArray<TDLCatalogCommand>; const pPattern: string): TArray<TDLGroupHit>;
var
  LIndex: TDictionary<string, Integer>;
  LAll, LHits: TList<TDLGroupHit>;
  LHit: TDLGroupHit;
begin
  LIndex := TDictionary<string, Integer>.Create;
  LAll := TList<TDLGroupHit>.Create;
  LHits := TList<TDLGroupHit>.Create;
  try
    for var lI := 0 to High(pCommands) do
    begin
      AddGroupItem(LIndex, LAll, pCommands[lI].Group, False, lI);
      AddGroupItem(LIndex, LAll, pCommands[lI].Menu, True, lI);
    end;
    for LHit in LAll do
    begin
      var lScored := LHit;
      lScored.Score := MatchScore(pPattern, (if LHit.IsMenu then MenuLeaf(LHit.Name) else LHit.Name));
      if lScored.Score > 0 then
        LHits.Add(lScored);
    end;
    LHits.Sort(TComparer<TDLGroupHit>.Construct(
      function(const pLeft, pRight: TDLGroupHit): Integer
      begin
        Result := CompareValue(pRight.Score, pLeft.Score);
        if Result = 0 then
          Result := CompareText(pLeft.Name, pRight.Name);
      end));
    Result := LHits.ToArray;
  finally
    LHits.Free;
    LAll.Free;
    LIndex.Free;
  end;
end;

function SearchCommands(const pCommands: TArray<TDLCatalogCommand>; const pPattern: string): TDLSearchResult;
var
  LPat: string;
  LHits: TList<TDLCommandHit>;
  LHit: TDLCommandHit;
  LCommands: TArray<TDLCatalogCommand>;
begin
  Result := Default(TDLSearchResult);
  LPat := pPattern.Trim;
  if LPat = '' then
    Exit;
  LHits := TList<TDLCommandHit>.Create;
  try
    for var lI := 0 to High(pCommands) do
    begin
      LHit.Index := lI;
      LHit.Score := MatchScore(LPat, pCommands[lI].Caption);
      if (LHit.Score = 0) and (pCommands[lI].Path <> pCommands[lI].Caption) then
        LHit.Score := Max(0, MatchScore(LPat, pCommands[lI].Path) - PATH_PENALTY);
      if LHit.Score > 0 then
        LHits.Add(LHit);
    end;
    LCommands := pCommands;
    LHits.Sort(TComparer<TDLCommandHit>.Construct(
      function(const pLeft, pRight: TDLCommandHit): Integer
      begin
        Result := CompareValue(pRight.Score, pLeft.Score);
        if Result = 0 then
          Result := CompareText(LCommands[pLeft.Index].Caption, LCommands[pRight.Index].Caption);
        if Result = 0 then
          Result := CompareValue(pLeft.Index, pRight.Index);
      end));
    Result.Hits := LHits.ToArray;
  finally
    LHits.Free;
  end;
  Result.Groups := CollectGroups(pCommands, LPat);
end;

end.
