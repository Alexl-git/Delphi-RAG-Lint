unit DRagLint.V311.CaptionRules;

{ drag-lint 2.11, rules from public UI guidelines, texts and keys of commands: dfm-ellipsis-dots, dfm-command-no-ellipsis,
  dfm-shortcut-alt-letter, dfm-shortcut-known-key, dfm-hint-too-long, dfm-radio-count.

  Sources: https://learn.microsoft.com/en-us/windows/win32/uxguide/cmd-menus, .../text-ui, .../inter-keyboard, .../ctrl-radio-buttons,
  .../ctrl-tooltips-and-infotips. That a shortcut runs before the control with the focus sees the key was read in Vcl.Controls
  (TWinControl.CNKeyDown) and Vcl.Forms (TCustomForm.IsShortCut), that a hint is hidden after 2.5 seconds in Vcl.Forms (DefHintHidePause). }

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
  /// <summary>Rule id: a shortcut that belongs to the menus.</summary>
  RULE_ALT_LETTER = 'dfm-shortcut-alt-letter';
  /// <summary>Rule id: Ctrl+C does something else.</summary>
  RULE_KNOWN_KEY = 'dfm-shortcut-known-key';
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
    { the program sets how long hints stay }
    FHintsStay: Boolean;
    procedure CheckCommand(const pForm: TVisualForm; const pObj: TVisualObject; const pWants: TUiWanted);
    procedure CheckShortCut(const pForm: TVisualForm; const pObj: TVisualObject; const pWants: TUiWanted);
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
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.V154.DFM.Support;

const
  { the modifier bits of a TShortCut }
  scShift = $2000;
  scCtrl = $4000;
  scAlt = $8000;
  KEY_MASK = $FF;
  MOST_WORDS = 25;
  MOST_OPTIONS = 7;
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
  if not FCode.Index.Ready then
    Exit;
  var Query:= FCode.Index.Open('SELECT 1 FROM refs WHERE name_text = ''HintHidePause'' COLLATE NOCASE LIMIT 1', []);
  try
    FHintsStay:= not Query.Eof;
  finally
    Query.Free;
  end;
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
  var Hints:= pWants(RULE_HINT_LONG) and not FHintsStay;
  var Radios:= pWants(RULE_RADIO_COUNT);
  for var Obj in pForm.Objects do
  begin
    if not SameText(Obj.Path, pForm.Path) then
      Continue;
    CheckCommand(pForm, Obj, pWants);
    CheckShortCut(pForm, Obj, pWants);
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
  if pWants(RULE_DOTS) and TRegEx.IsMatch(Caption, '[A-Za-z]\s*(?:\.\.|\.{4})$') then
  begin
    FReport(RULE_DOTS, pForm, pObj.Line, Format('%s ("%s") ends in %d dots: an ellipsis has three.',
      [pObj.Key, Short(Caption), Length(Caption) - Length(Caption.TrimRight(['.']))]));
    Exit;
  end;
  var Dialog: string;
  var IsPlain:= (pObj.Children.Count = 0) and TRegEx.IsMatch(Caption, '[A-Za-z]{2}') and not TRegEx.IsMatch(Caption, '[.\x{2026}]\z');
  if IsCommand and IsPlain and pWants(RULE_NO_ELLIPSIS) and not FCode.Sets(pForm, pObj, ['caption']) and AsksForFile(pForm, pObj, Dialog) then
    FReport(RULE_NO_ELLIPSIS, pForm, pObj.Line, Format('%s ("%s") starts with %s, where the user can still cancel: "%s..." says so.',
      [pObj.Key, Short(Caption), Dialog, Short(Caption)]));
end;

{ Does the handler of a command do nothing before it asks with a dialog component? }
function TCaptionRules.AsksForFile(const pForm: TVisualForm; const pObj: TVisualObject; out pDialog: string): Boolean;
const
  SQL_HANDLER = 'SELECT f.path, s.impl_start_line, s.impl_end_line FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'JOIN symbols c ON c.id = s.parent_id WHERE s.name = :p0 COLLATE NOCASE AND c.name = :p1 COLLATE NOCASE AND s.impl_start_line > 0';
  { from the first begin of the routine, so that a dialog in a branch does not count }
  ASKS = '^(?:(?!\bbegin\b).)*\bbegin\s+(?:if\s+)?(?:\(?\s*not\s+)?\(?\s*(\w+)\s*\.\s*Execute\b';
begin
  Result:= False;
  pDialog:= '';
  var Handler:= pObj.Text(if IsAction(pObj) then 'OnExecute' else 'OnClick');
  if Handler = '' then
    Exit;
  var Query:= FCode.Index.Open(SQL_HANDLER, [Handler, pForm.Root.ClsName]);
  try
    { several forms of an index can have the same class name: the handler is in the unit of this form or of an ancestor }
    while not Query.Eof and not MatchText(Query.Fields[0].AsString, FCode.UnitsOf(pForm)) do
      Query.Next;
    if Query.Eof then
      Exit;
    var Match:= TRegEx.Match(FCode.Index.TextOf(Query.Fields[0].AsString).CodeOf(Query.Fields[1].AsInteger, Query.Fields[2].AsInteger), ASKS, [roIgnoreCase, roSingleLine]);
    if not Match.Success then
      Exit;
    pDialog:= Match.Groups[1].Value;
  finally
    Query.Free;
  end;
  var Dialog:= pForm.Find(pDialog);
  Result:= (Dialog <> nil) and TRegEx.IsMatch(Dialog.ClsName, '(?:Open|Save|Colou?r|Font|Print|Printer|Page|File|Folder|Directory|Picture)\w*(?:Dialog|Dlg)$', [roIgnoreCase]);
end;

{ Do the control and the command do the same: one caption, one action or one handler? }
function IsSameCommand(const pObj, pCommand: TVisualObject): Boolean;
begin
  var Handler:= pObj.Text('OnClick');
  Result:= SameText(Short(pObj.Text('Caption')), Short(pCommand.Text('Caption'))) or SameText(pObj.Text('Action'), pCommand.ObjName) or
    ((Handler <> '') and SameText(Handler, pCommand.Text(if IsAction(pCommand) then 'OnExecute' else 'OnClick')));
end;

{ The control or menu of the menu bar whose caption underlines the letter and that does something else; '' when there is none. }
function UnderlinedFor(const pForm: TVisualForm; const pCommand: TVisualObject; pLetter: Char): string;
begin
  Result:= '';
  for var Obj in pForm.Objects do
  begin
    var OnBar: Boolean:= IsMenuItem(Obj) and (Obj.Parent <> nil) and SameText(Obj.Parent.ClsName, 'TMainMenu');
    var IsSeen: Boolean:= (OnBar or (Obj.Shown = vsShown)) and not IsHidden(Obj);
    if IsSeen and (Obj <> pCommand) and ContainsText(Obj.Text('Caption').Replace('&&', ''), '&' + pLetter) and not IsSameCommand(Obj, pCommand) then
      Exit(Format('%s ("%s")', [Obj.Key, Short(Obj.Text('Caption'))]));
  end;
end;

{ Has another command of the form the same shortcut? }
function HasTwin(const pForm: TVisualForm; const pCommand: TVisualObject): Boolean;
begin
  Result:= False;
  for var Obj in pForm.Objects do
    if (Obj <> pCommand) and SameText(Obj.Text('ShortCut'), pCommand.Text('ShortCut')) and not SameText(Obj.Text('Action'), pCommand.ObjName) then
      Exit(True);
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
  begin
    var Other:= UnderlinedFor(pForm, pObj, Letter);
    if Other <> '' then
      FReport(RULE_ALT_LETTER, pForm, pObj.Line, Format('%s has the shortcut %s, so %s cannot be reached with its underlined letter.', [pObj.Key, ShortCutName(Key), Other]));
  end;
  { two commands with one key: dfm-conflicting-shortcut reports them }
  if (Modifiers <> scCtrl) or not pWants(RULE_KNOWN_KEY) or not TRegEx.IsMatch(Caption, '[A-Za-z]{3}') or HasTwin(pForm, pObj) then
    Exit;
  for var Known in KNOWN_KEYS do
    if (Known.Key = Letter) and not TRegEx.IsMatch(Caption.Replace('&', '') + ' ' + pObj.ObjName + ' ' + pObj.ClsName, Known.Words, [roIgnoreCase]) then
      FReport(RULE_KNOWN_KEY, pForm, pObj.Line, Format('%s ("%s") has the shortcut %s, which means %s in other programs.', [pObj.Key, Short(Caption), ShortCutName(Key), Known.What]));
end;

procedure TCaptionRules.CheckHint(const pForm: TVisualForm; const pObj: TVisualObject);
begin
  { a hint that is switched off: dfm-hint-inactive reports it }
  if SameText(pObj.Text('ShowHint'), 'False') then
    Exit;
  var Hint:= pObj.Text('Hint');
  var Bar:= Hint.IndexOf('|');
  if Bar >= 0 then
    Hint:= Hint.Substring(0, Bar);
  var Count:= TRegEx.Matches(Hint, '\S+').Count;
  if Count > MOST_WORDS then
    FReport(RULE_HINT_LONG, pForm, pObj.Line, Format('The hint of %s has %d words ("%s"), and the VCL hides a hint after 2.5 seconds.', [pObj.Key, Count, Short(Hint)]));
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