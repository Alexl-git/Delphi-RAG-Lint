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
function MatchScore(const pPattern, pText: string): Integer;

/// <summary>The initials of pText: the first letter of every word, lower case.</summary>
/// <param name="pText">Any text. Words split on every non-letter/digit and on a lower-to-upper camel step.</param>
/// <returns>'qfc' for 'query find-callers'; 'fc' for 'FindCallers'; '' for ''.</returns>
function Initials(const pText: string): string;

/// <summary>The caption a menu leaf is shown with: '&amp;' removed and a trailing '...' dropped.</summary>
/// <param name="pLeaf">The last level of a menu path.</param>
/// <returns>The cleaned leaf, trimmed.</returns>
function CleanCaption(const pLeaf: string): string;

/// <summary>Reads the catalogue from the text of console-commands.json: verbs[] and the optional menus[].</summary>
/// <param name="pJson">The file's text.</param>
/// <returns>Verbs first, then menu items, each in file order; a row without verb / path is skipped; text that is
/// not a JSON object gives an empty array. Never raises.</returns>
function ParseCatalogJson(const pJson: string): TArray<TDLCatalogCommand>;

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
  lPrev, lCur: Char;
begin
  if pI = 0 then
    Exit(True);
  lPrev := pText.Chars[pI - 1];
  lCur := pText.Chars[pI];
  Result := (not IsWordChar(lPrev)) or (lPrev.IsLower and lCur.IsUpper);
end;

function Initials(const pText: string): string;
var
  lSb: TStringBuilder;
begin
  lSb := TStringBuilder.Create;
  try
    for var lI := 0 to pText.Length - 1 do
      if IsWordChar(pText.Chars[lI]) and IsWordStart(pText, lI) then
        lSb.Append(pText.Chars[lI].ToLower);
    Result := lSb.ToString;
  finally
    lSb.Free;
  end;
end;

{ Glob over lower-case text: '*' any run (also empty), '?' exactly one char. Iterative with one backtrack point. }
function GlobMatch(const pGlob, pText: string): Boolean;
var
  lG, lT, lStarG, lStarT: Integer;
begin
  lG := 0;
  lT := 0;
  lStarG := -1;
  lStarT := 0;
  while lT < pText.Length do
  begin
    if (lG < pGlob.Length) and ((pGlob.Chars[lG] = '?') or (pGlob.Chars[lG] = pText.Chars[lT])) then
    begin
      Inc(lG);
      Inc(lT);
    end
    else if (lG < pGlob.Length) and (pGlob.Chars[lG] = '*') then
    begin
      lStarG := lG;
      lStarT := lT;
      Inc(lG);
    end
    else if lStarG >= 0 then
    begin
      lG := lStarG + 1;
      Inc(lStarT);
      lT := lStarT;
    end
    else
      Exit(False);
  end;
  while (lG < pGlob.Length) and (pGlob.Chars[lG] = '*') do
    Inc(lG);
  Result := lG = pGlob.Length;
end;

function IsInitialsPattern(const pPattern: string): Boolean;
begin
  for var lC in pPattern do
    if not IsWordChar(lC) then
      Exit(False);
  Result := pPattern <> '';
end;

function MatchScore(const pPattern, pText: string): Integer;
var
  lPat, lText, lLow: string;
  lAt: Integer;
  lFound: Boolean;
begin
  lPat := pPattern.Trim.ToLower;
  if lPat = '' then
    Exit(0);
  lText := pText.Replace('&', '').Trim;
  lLow := lText.ToLower;
  if lPat.IndexOfAny(['*', '?']) >= 0 then
    Exit(if GlobMatch('*' + lPat + '*', lLow) then SCORE_WILDCARD else 0);
  if lLow = lPat then
    Exit(SCORE_EXACT);
  if lLow.StartsWith(lPat) then
    Exit(SCORE_PREFIX);
  lFound := False;
  lAt := lLow.IndexOf(lPat);
  while lAt >= 0 do
  begin
    lFound := True;
    if IsWordStart(lText, lAt) then
      Exit(SCORE_WORD);
    lAt := lLow.IndexOf(lPat, lAt + 1);
  end;
  if lFound then
    Exit(SCORE_SUBSTRING);
  if IsInitialsPattern(lPat) and Initials(lText).Contains(lPat) then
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
  lValue: TJSONValue;
begin
  lValue := pObj.GetValue(pKey);
  Result := (if lValue is TJSONString then TJSONString(lValue).Value else '');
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
  lArr: TJSONValue;
  lCmd: TDLCatalogCommand;
begin
  lArr := pRoot.GetValue(KEY_VERBS);
  if lArr is not TJSONArray then
    Exit;
  for var lItem in TJSONArray(lArr) do
  begin
    if lItem is not TJSONObject then
      Continue;
    lCmd := Default(TDLCatalogCommand);
    lCmd.Kind := ckVerb;
    lCmd.Path := StrOf(TJSONObject(lItem), 'verb').Trim;
    if lCmd.Path = '' then
      Continue;
    lCmd.Caption := lCmd.Path;
    FillCommon(TJSONObject(lItem), lCmd);
    pList.Add(lCmd);
  end;
end;

procedure AddMenus(const pRoot: TJSONObject; const pList: TList<TDLCatalogCommand>);
var
  lArr: TJSONValue;
  lCmd: TDLCatalogCommand;
  lParts: TArray<string>;
begin
  lArr := pRoot.GetValue(KEY_MENUS);
  if lArr is not TJSONArray then
    Exit;
  for var lItem in TJSONArray(lArr) do
  begin
    if lItem is not TJSONObject then
      Continue;
    lCmd := Default(TDLCatalogCommand);
    lCmd.Kind := ckMenu;
    lCmd.Path := StrOf(TJSONObject(lItem), 'path').Trim;
    if lCmd.Path = '' then
      Continue;
    lParts := lCmd.Path.Split([MENU_SEP]);
    for var lI := 0 to High(lParts) do
      lParts[lI] := lParts[lI].Trim;
    lCmd.Caption := CleanCaption(lParts[High(lParts)]);
    lCmd.Menu := string.Join(MENU_JOIN, lParts, 0, High(lParts));
    FillCommon(TJSONObject(lItem), lCmd);
    pList.Add(lCmd);
  end;
end;

function ParseCatalogJson(const pJson: string): TArray<TDLCatalogCommand>;
var
  lRoot: TJSONValue;
  lList: TList<TDLCatalogCommand>;
begin
  Result := nil;
  lRoot := TJSONObject.ParseJSONValue(pJson);
  if lRoot = nil then
    Exit;
  lList := TList<TDLCatalogCommand>.Create;
  try
    if lRoot is TJSONObject then
    begin
      AddVerbs(TJSONObject(lRoot), lList);
      AddMenus(TJSONObject(lRoot), lList);
    end;
    Result := lList.ToArray;
  finally
    lList.Free;
    lRoot.Free;
  end;
end;

function LoadCatalog(const pFile: string): TArray<TDLCatalogCommand>;
var
  lText: string;
begin
  if not TFile.Exists(pFile) then
    Exit(nil);
  try
    lText := TFile.ReadAllText(pFile, TEncoding.UTF8);
  except
    on EInOutError do
      Exit(nil);
    on EEncodingError do
      Exit(nil);
  end;
  Result := ParseCatalogJson(lText);
end;

{ The last level of a menu path, cleaned: what a menu group is matched on. }
function MenuLeaf(const pMenu: string): string;
var
  lAt: Integer;
begin
  lAt := pMenu.LastIndexOf(MENU_SEP);
  Result := CleanCaption(pMenu.Substring(lAt + 1));
end;

procedure AddGroupItem(const pIndex: TDictionary<string, Integer>; const pGroups: TList<TDLGroupHit>;
  const pName: string; const pIsMenu: Boolean; const pItem: Integer);
var
  lAt: Integer;
  lHit: TDLGroupHit;
begin
  if pName = '' then
    Exit;
  if not pIndex.TryGetValue((if pIsMenu then 'M:' else 'G:') + pName, lAt) then
  begin
    lHit := Default(TDLGroupHit);
    lHit.Name := pName;
    lHit.IsMenu := pIsMenu;
    lAt := pGroups.Add(lHit);
    pIndex.Add((if pIsMenu then 'M:' else 'G:') + pName, lAt);
  end;
  lHit := pGroups[lAt];
  lHit.Items := lHit.Items + [pItem];
  pGroups[lAt] := lHit;
end;

function CollectGroups(const pCommands: TArray<TDLCatalogCommand>; const pPattern: string): TArray<TDLGroupHit>;
var
  lIndex: TDictionary<string, Integer>;
  lAll, lHits: TList<TDLGroupHit>;
  lHit: TDLGroupHit;
begin
  lIndex := TDictionary<string, Integer>.Create;
  lAll := TList<TDLGroupHit>.Create;
  lHits := TList<TDLGroupHit>.Create;
  try
    for var lI := 0 to High(pCommands) do
    begin
      AddGroupItem(lIndex, lAll, pCommands[lI].Group, False, lI);
      AddGroupItem(lIndex, lAll, pCommands[lI].Menu, True, lI);
    end;
    for lHit in lAll do
    begin
      var lScored := lHit;
      lScored.Score := MatchScore(pPattern, (if lHit.IsMenu then MenuLeaf(lHit.Name) else lHit.Name));
      if lScored.Score > 0 then
        lHits.Add(lScored);
    end;
    lHits.Sort(TComparer<TDLGroupHit>.Construct(
      function(const pLeft, pRight: TDLGroupHit): Integer
      begin
        Result := CompareValue(pRight.Score, pLeft.Score);
        if Result = 0 then
          Result := CompareText(pLeft.Name, pRight.Name);
      end));
    Result := lHits.ToArray;
  finally
    lHits.Free;
    lAll.Free;
    lIndex.Free;
  end;
end;

function SearchCommands(const pCommands: TArray<TDLCatalogCommand>; const pPattern: string): TDLSearchResult;
var
  lPat: string;
  lHits: TList<TDLCommandHit>;
  lHit: TDLCommandHit;
  lCommands: TArray<TDLCatalogCommand>;
begin
  Result := Default(TDLSearchResult);
  lPat := pPattern.Trim;
  if lPat = '' then
    Exit;
  lHits := TList<TDLCommandHit>.Create;
  try
    for var lI := 0 to High(pCommands) do
    begin
      lHit.Index := lI;
      lHit.Score := MatchScore(lPat, pCommands[lI].Caption);
      if (lHit.Score = 0) and (pCommands[lI].Path <> pCommands[lI].Caption) then
        lHit.Score := Max(0, MatchScore(lPat, pCommands[lI].Path) - PATH_PENALTY);
      if lHit.Score > 0 then
        lHits.Add(lHit);
    end;
    lCommands := pCommands;
    lHits.Sort(TComparer<TDLCommandHit>.Construct(
      function(const pLeft, pRight: TDLCommandHit): Integer
      begin
        Result := CompareValue(pRight.Score, pLeft.Score);
        if Result = 0 then
          Result := CompareText(lCommands[pLeft.Index].Caption, lCommands[pRight.Index].Caption);
        if Result = 0 then
          Result := CompareValue(pLeft.Index, pRight.Index);
      end));
    Result.Hits := lHits.ToArray;
  finally
    lHits.Free;
  end;
  Result.Groups := CollectGroups(pCommands, lPat);
end;

end.
