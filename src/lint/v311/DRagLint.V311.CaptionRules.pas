unit DRagLint.V311.CaptionRules;

{ drag-lint 2.11, rules from public UI guidelines, texts and keys of commands: dfm-ellipsis-dots, dfm-command-no-ellipsis,
  dfm-caption-punctuation, dfm-shortcut-alt-letter, dfm-shortcut-known-key, dfm-menu-too-long, dfm-menu-too-deep, dfm-hint-too-long,
  dfm-radio-count.

  Sources: https://learn.microsoft.com/en-us/windows/win32/uxguide/cmd-menus, .../text-ui, .../inter-keyboard, .../ctrl-radio-buttons,
  .../ctrl-tooltips-and-infotips. }

interface

uses
  DRagLint.V311.DialogRules,
  DRagLint.V311.FormCode,
  DRagLint.Visual.Model;

const
  /// <summary>Rule id: two or four dots.</summary>
  RULE_DOTS = 'dfm-ellipsis-dots';
  /// <summary>Rule id: a command asks for a file and does not say so.</summary>
  RULE_NO_ELLIPSIS = 'dfm-command-no-ellipsis';
  /// <summary>Rule id: a full stop or colon on a button, tab or menu item.</summary>
  RULE_PUNCTUATION = 'dfm-caption-punctuation';
  /// <summary>Rule id: a shortcut that belongs to the menus.</summary>
  RULE_ALT_LETTER = 'dfm-shortcut-alt-letter';
  /// <summary>Rule id: Ctrl+C does something else.</summary>
  RULE_KNOWN_KEY = 'dfm-shortcut-known-key';
  /// <summary>Rule id: a menu with too many items.</summary>
  RULE_MENU_LONG = 'dfm-menu-too-long';
  /// <summary>Rule id: a menu with too many levels.</summary>
  RULE_MENU_DEEP = 'dfm-menu-too-deep';
  /// <summary>Rule id: a hint nobody reads.</summary>
  RULE_HINT_LONG = 'dfm-hint-too-long';
  /// <summary>Rule id: one option, or more than fit.</summary>
  RULE_RADIO_COUNT = 'dfm-radio-count';

type
  /// <summary>The checks of captions, hints, shortcuts and menus.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TCaptionRules = class
  strict private
    FCode: TFormCode; { not owned }
    FReport: TUiReport;
    procedure CheckCommand(const pForm: TVisualForm; const pObj: TVisualObject; const pWants: TUiWanted);
    procedure CheckShortCut(const pForm: TVisualForm; const pObj: TVisualObject; const pWants: TUiWanted);
    procedure CheckMenu(const pForm: TVisualForm; const pMenu: TVisualObject; const pWants: TUiWanted);
    procedure CheckHint(const pForm: TVisualForm; const pObj: TVisualObject);
    procedure CheckRadios(const pForm: TVisualForm; const pObj: TVisualObject);
    function AsksForFile(const pForm: TVisualForm; const pObj: TVisualObject; out pDialog: string): Boolean;
    function StringsOf(const pObj: TVisualObject; const pProp: string): Integer;
  public
    /// <summary>Makes the checks.</summary>
    /// <param name="pCode">The code of the project; not owned.</param>
    /// <param name="pReport">Takes the findings.</param>
    constructor Create(const pCode: TFormCode; const pReport: TUiReport);
    /// <summary>Checks one form or data module.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pWants">Which rules to run.</param>
    procedure CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  DRagLint.V154.DFM.Support;

const
  { the modifier bits of a TShortCut }
  scShift = $2000;
  scCtrl = $4000;
  scAlt = $8000;
  KEY_MASK = $FF;
  MOST_ON_BAR = 10;
  MOST_IN_MENU = 25;
  MOST_LEVELS = 3;
  MOST_WORDS = 25;
  MOST_OPTIONS = 7;
  SHORT_WORD = 4;
  SHOWN_CHARS = 60;
  SEPARATOR = '-';

type
  TKnownKey = record
    Key: Char;
    What, Words: string;
  end;

const
  { a caption or name with one of these words does what the key promises; English, German, French, Spanish, Dutch }
  KNOWN_KEYS: array[0..8] of TKnownKey = (
    (Key: 'C'; What: 'Copy'; Words: 'cop|kop|clip'),
    (Key: 'X'; What: 'Cut'; Words: 'cut|ausschn|coup|cort|knip|exit|quit'),
    (Key: 'V'; What: 'Paste'; Words: 'paste|einf|coller|pega|plak'),
    (Key: 'Z'; What: 'Undo'; Words: 'undo|r.ckg|annul|deshac|ongedaan|widerr'),
    (Key: 'A'; What: 'Select all'; Words: 'all|tout|todo|select|mark'),
    (Key: 'S'; What: 'Save'; Words: 'sav|speich|sauv|enreg|guard|opslaan|post|store|export|commit|write'),
    (Key: 'F'; What: 'Find'; Words: 'find|search|such|filter|cherch|rech|busc|zoek|locat|seek|lookup'),
    (Key: 'P'; What: 'Print'; Words: 'print|druck|impri|afdruk|report'),
    (Key: 'O'; What: 'Open'; Words: 'open|.ffn|ouvr|abr|load|import|connect|file'));

constructor TCaptionRules.Create(const pCode: TFormCode; const pReport: TUiReport);
begin
  inherited Create;
  FCode:= pCode;
  FReport:= pReport;
end;

function Short(const pText: string): string;
begin
  Result:= pText.Replace('&', '').Replace(#13, ' ').Replace(#10, ' ');
  if Length(Result) > SHOWN_CHARS then
    Result:= Result.Substring(0, SHOWN_CHARS) + '...';
end;

function IsHidden(const pObj: TVisualObject): Boolean;
begin
  Result:= SameText(pObj.Text('Visible'), 'False');
end;

function IsMenuItem(const pObj: TVisualObject): Boolean;
begin
  Result:= SameText(pObj.ClsName, 'TMenuItem');
end;

function IsAction(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Facts.Role = vrNonVisual) and pObj.ClsName.EndsWith('Action') and pObj.Has('Caption');
end;

procedure TCaptionRules.CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
begin
  var Hints:= pWants(RULE_HINT_LONG);
  var Radios:= pWants(RULE_RADIO_COUNT);
  for var Obj in pForm.Objects do
  begin
    if not SameText(Obj.Path, pForm.Path) then
      Continue;
    CheckCommand(pForm, Obj, pWants);
    CheckShortCut(pForm, Obj, pWants);
    if MatchText(Obj.ClsName, ['TMainMenu', 'TPopupMenu']) then
      CheckMenu(pForm, Obj, pWants);
    if Hints then
      CheckHint(pForm, Obj);
    if Radios then
      CheckRadios(pForm, Obj);
  end;
end;

procedure TCaptionRules.CheckCommand(const pForm: TVisualForm; const pObj: TVisualObject; const pWants: TUiWanted);
begin
  var Caption:= pObj.Text('Caption').TrimRight;
  if (Caption = '') or (Caption = SEPARATOR) or IsHidden(pObj) then
    Exit;
  var IsCommand:= IsMenuItem(pObj) or IsAction(pObj) or (pObj.Facts.Role = vrButton);
  if not (IsCommand or (pObj.Facts.Role in [vrCheck, vrPage])) then
    Exit;
  if pWants(RULE_DOTS) and TRegEx.IsMatch(Caption, '\w\s*(?:\.\.|\.{4,})$') then
  begin
    FReport(RULE_DOTS, pForm, pObj.Line, Format('%s ("%s") ends in %d dots: an ellipsis has three.',
      [pObj.Key, Short(Caption), Length(Caption) - Length(Caption.TrimRight(['.']))]));
    Exit;
  end;
  if pWants(RULE_PUNCTUATION) then
  begin
    var Last:= TRegEx.Match(Caption, '(\w+)\s*([.:])$');
    { `etc.`, `No.`: the word is shortened; a check box may label the edit behind it }
    if Last.Success and ((Last.Groups[2].Value = ':') and (pObj.Facts.Role <> vrCheck) or
      (Last.Groups[2].Value = '.') and (Length(Last.Groups[1].Value) > SHORT_WORD)) then
      FReport(RULE_PUNCTUATION, pForm, pObj.Line, Format('%s ("%s") ends in "%s": the text of a command or tab is a label, not a sentence.',
        [pObj.Key, Short(Caption), Last.Groups[2].Value]));
  end;
  var Dialog: string;
  if IsCommand and pWants(RULE_NO_ELLIPSIS) and not Caption.EndsWith('.') and not Caption.EndsWith(#$2026) and TRegEx.IsMatch(Caption, '[A-Za-z]{2}') and
    (pObj.Children.Count = 0) and not FCode.Sets(pForm, pObj, ['caption']) and AsksForFile(pForm, pObj, Dialog) then
    FReport(RULE_NO_ELLIPSIS, pForm, pObj.Line, Format('%s ("%s") starts with %s, where the user can still cancel: "%s..." says so.',
      [pObj.Key, Short(Caption), Dialog, Short(Caption)]));
end;

{ Does the handler of a command do nothing before it asks with a dialog component? }
function TCaptionRules.AsksForFile(const pForm: TVisualForm; const pObj: TVisualObject; out pDialog: string): Boolean;
const
  SQL_HANDLER = 'SELECT f.path, s.impl_start_line, s.impl_end_line FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'JOIN symbols c ON c.id = s.parent_id WHERE s.name = :p0 COLLATE NOCASE AND c.name = :p1 COLLATE NOCASE AND s.impl_start_line > 0 LIMIT 1';
  ASKS = '\bbegin\s+(?:if\s+)?(?:\(?\s*not\s+)?\(?\s*(\w+)\s*\.\s*Execute\b';
begin
  Result:= False;
  pDialog:= '';
  var Handler:= pObj.Text(if IsAction(pObj) then 'OnExecute' else 'OnClick');
  if Handler = '' then
    Exit;
  var Query:= FCode.Index.Open(SQL_HANDLER, [Handler, pForm.Root.ClsName]);
  try
    if Query.Eof then
      Exit;
    var Match:= TRegEx.Match(FCode.Index.TextOf(Query.Fields[0].AsString).CodeOf(Query.Fields[1].AsInteger, Query.Fields[2].AsInteger), ASKS, [roIgnoreCase]);
    if not Match.Success then
      Exit;
    pDialog:= Match.Groups[1].Value;
  finally
    Query.Free;
  end;
  var Dialog:= pForm.Find(pDialog);
  Result:= (Dialog <> nil) and TRegEx.IsMatch(Dialog.ClsName, 'Dialog$|Dlg$', [roIgnoreCase]);
end;

procedure TCaptionRules.CheckShortCut(const pForm: TVisualForm; const pObj: TVisualObject; const pWants: TUiWanted);
begin
  var Key:= StrToIntDef(pObj.Text('ShortCut'), 0);
  if (Key = 0) or (pObj.Text('Action') <> '') or IsHidden(pObj) then
    Exit;
  var Modifiers:= Key and (scCtrl or scAlt or scShift);
  var Letter:= Char(Key and KEY_MASK);
  var Caption:= pObj.Text('Caption');
  if (Modifiers = scAlt) and CharInSet(Letter, ['0'..'9', 'A'..'Z']) and pWants(RULE_ALT_LETTER) then
    FReport(RULE_ALT_LETTER, pForm, pObj.Line, Format('%s has the shortcut %s: Alt and a letter open a menu or go to a control with that underlined letter.', [pObj.Key, ShortCutName(Key)]));
  if (Modifiers <> scCtrl) or not pWants(RULE_KNOWN_KEY) or not TRegEx.IsMatch(Caption, '[A-Za-z]{3}') then
    Exit;
  for var Known in KNOWN_KEYS do
    if (Known.Key = Letter) and not TRegEx.IsMatch(Caption.Replace('&', '') + ' ' + pObj.ObjName + ' ' + pObj.ClsName, Known.Words, [roIgnoreCase]) then
      FReport(RULE_KNOWN_KEY, pForm, pObj.Line, Format('%s ("%s") has the shortcut %s, which means %s in other programs.', [pObj.Key, Short(Caption), ShortCutName(Key), Known.What]));
end;

{ The levels below an item: 0 without children. }
function DepthOf(const pItem: TVisualObject): Integer;
begin
  Result:= 0;
  for var Child in pItem.Children do
    if IsMenuItem(Child) and not IsHidden(Child) then
    begin
      var Below:= DepthOf(Child) + 1;
      if Below > Result then
        Result:= Below;
    end;
end;

procedure TCaptionRules.CheckMenu(const pForm: TVisualForm; const pMenu: TVisualObject; const pWants: TUiWanted);

  procedure CheckLevel(const pItem: TVisualObject; pMost: Integer; const pWhat: string);
  begin
    var Count:= 0;
    for var Child in pItem.Children do
      if IsMenuItem(Child) and not IsHidden(Child) then
      begin
        if Child.Text('Caption') <> SEPARATOR then
          Inc(Count);
        CheckLevel(Child, MOST_IN_MENU, 'menu');
      end;
    if Count > pMost then
      FReport(RULE_MENU_LONG, pForm, pItem.Line, Format('The %s %s has %d items on one level, more than %d.', [pWhat, pItem.Key, Count, pMost]));
  end;

begin
  var IsMain:= SameText(pMenu.ClsName, 'TMainMenu');
  if pWants(RULE_MENU_LONG) then
    CheckLevel(pMenu, if IsMain then MOST_ON_BAR else MOST_IN_MENU, if IsMain then 'menu bar' else 'popup menu');
  if not pWants(RULE_MENU_DEEP) then
    Exit;
  for var Item in pMenu.Children do
    if IsMain and not IsHidden(Item) and (DepthOf(Item) >= MOST_LEVELS) then
      FReport(RULE_MENU_DEEP, pForm, Item.Line, Format('The menu %s ("%s") has %d levels below the menu bar.', [Item.Key, Short(Item.Text('Caption')), DepthOf(Item)]))
end;

procedure TCaptionRules.CheckHint(const pForm: TVisualForm; const pObj: TVisualObject);
begin
  var Hint:= pObj.Text('Hint');
  var Bar:= Hint.IndexOf('|');
  if Bar >= 0 then
    Hint:= Hint.Substring(0, Bar);
  var Count:= TRegEx.Matches(Hint, '\S+').Count;
  if Count > MOST_WORDS then
    FReport(RULE_HINT_LONG, pForm, pObj.Line, Format('The hint of %s has %d words ("%s"): it disappears before it is read.', [pObj.Key, Count, Short(Hint)]));
end;

{ How many strings a list of strings has in the form file; -1 when the index does not hold it. }
function TCaptionRules.StringsOf(const pObj: TVisualObject; const pProp: string): Integer;
const
  SQL_COUNT = 'SELECT COUNT(*) FROM dfm_properties p JOIN files f ON f.id = p.file_id JOIN dfm_properties c ON c.file_id = p.file_id AND c.parent = p.ordinal ' +
    'WHERE LOWER(f.path) = :p0 AND p.start_line = :p1 AND p.name = :p2 COLLATE NOCASE';
begin
  Result:= -1;
  var Prop: TVisualProp;
  if not pObj.Find(pProp, Prop) then
    Exit;
  var Query:= FCode.Index.Open(SQL_COUNT, [LowerCase(Prop.Path), Prop.Line, pProp]);
  try
    Result:= Query.Fields[0].AsInteger;
  finally
    Query.Free;
  end;
  if Result = 0 then
    Result:= -1;
end;

procedure TCaptionRules.CheckRadios(const pForm: TVisualForm; const pObj: TVisualObject);
begin
  var Count:= -1;
  var First:= pObj;
  if MatchText(pObj.ClsName, ['TRadioGroup', 'TDBRadioGroup']) then
  begin
    if FCode.Sets(pForm, pObj, ['items']) or FCode.HandedOn(pForm, pObj) or FCode.Mentions(pForm, TRegEx.Create('\b' + pObj.ObjName + '\s*\.\s*Items\s*\.\s*(?:Add|Insert|Assign|Clear|Delete|Text|CommaText|Load)', [roIgnoreCase])) then
      Exit;
    Count:= StringsOf(pObj, 'Items.Strings');
  end
  else
  begin
    First:= nil;
    for var Child in pObj.Children do
      if SameText(Child.ClsName, 'TRadioButton') and (Child.Shown = vsShown) and SameText(Child.Path, pForm.Path) then
      begin
        if First = nil then
        begin
          First:= Child;
          Count:= 0;
        end;
        Inc(Count);
      end;
    if (First <> nil) and (Count = 1) and FCode.Sets(pForm, First, ['checked', 'parent', 'visible']) then
      Exit;
  end;
  if (First = nil) or (First.Shown <> vsShown) then
    Exit;
  if Count = 1 then
    FReport(RULE_RADIO_COUNT, pForm, First.Line, Format('%s is the only option: the user cannot take the choice back. A check box can.', [First.Key]))
  else if Count > MOST_OPTIONS then
    FReport(RULE_RADIO_COUNT, pForm, First.Line, Format('%s: %d options as radio buttons; a list takes less room and is read faster.', [First.Key, Count]));
end;

end.