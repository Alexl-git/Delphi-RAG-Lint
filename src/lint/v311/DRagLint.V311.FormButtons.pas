unit DRagLint.V311.FormButtons;

{ drag-lint 2.11, rules from public UI guidelines: what a button of a dialog stands for. The properties Default, Cancel and ModalResult of a
  TBitBtn come from its Kind and are then not in the form file (Vcl.Buttons, TBitBtn.SetKind). }

interface

uses
  DRagLint.Visual.Model;

type
  /// <summary>What a button of a dialog stands for, in the order Windows puts such buttons in a row.</summary>
  /// <remarks>bmOther: a button with another text. bmNone: no button, or one without a text that is known.</remarks>
  TButtonMeaning = (bmNone, bmOther, bmOk, bmYes, bmNo, bmCancel, bmClose, bmApply, bmHelp);

/// <summary>Is it a button that takes part in Enter and Esc, shown to the user?</summary>
/// <param name="pObj">An object of a form.</param>
/// <returns>False for speed buttons, tool buttons and hidden buttons.</returns>
function IsDialogButton(const pObj: TVisualObject): Boolean;

/// <summary>Does Enter press the button when no other button has the focus?</summary>
/// <param name="pObj">An object of a form, of any class.</param>
/// <returns>True for Default = True and for a Kind that sets it.</returns>
function IsDefaultButton(const pObj: TVisualObject): Boolean;

/// <summary>Does Esc press the button?</summary>
/// <param name="pObj">An object of a form, of any class.</param>
/// <returns>True for Cancel = True and for a Kind that sets it. ModalResult = mrCancel alone does nothing.</returns>
function IsCancelButton(const pObj: TVisualObject): Boolean;

/// <summary>What the button stands for: by its text, else by its Kind, else by its modal result.</summary>
/// <param name="pObj">A button.</param>
/// <param name="pCaption">Its text, see CaptionOf.</param>
/// <returns>The meaning.</returns>
function MeaningOf(const pObj: TVisualObject; const pCaption: string): TButtonMeaning;

/// <summary>What the user takes the button for: by its text or its Kind, not by its modal result.</summary>
/// <param name="pObj">A button.</param>
/// <param name="pCaption">Its text, see CaptionOf.</param>
/// <returns>bmOther for a text that is none of the usual ones.</returns>
function MeaningByText(const pObj: TVisualObject; const pCaption: string): TButtonMeaning;

/// <summary>`btnClose ("Close")`: the name of a button and what stands on it.</summary>
/// <param name="pForm">The form.</param>
/// <param name="pObj">A button of it.</param>
/// <returns>The name alone when no text is known; the word Windows shows for a Kind.</returns>
function ButtonName(const pForm: TVisualForm; const pObj: TVisualObject): string;

/// <summary>The text of a control, its own or that of its action.</summary>
/// <param name="pForm">The form.</param>
/// <param name="pObj">An object of it.</param>
/// <param name="pCaption">The text with its ampersand; '' when there is none.</param>
/// <returns>False when the action is not in the form.</returns>
function CaptionOf(const pForm: TVisualForm; const pObj: TVisualObject; out pCaption: string): Boolean;

/// <summary>The hint of a control, its own or that of its action.</summary>
/// <param name="pForm">The form.</param>
/// <param name="pObj">An object of it.</param>
/// <param name="pHint">The hint; '' when there is none.</param>
/// <returns>False when the action is not in the form.</returns>
function HintOf(const pForm: TVisualForm; const pObj: TVisualObject; out pHint: string): Boolean;

/// <summary>A text without its ampersand, dots at the end and blanks around.</summary>
/// <param name="pCaption">The text as stored.</param>
/// <returns>The words the user reads.</returns>
function PlainCaption(const pCaption: string): string;

/// <summary>Is it a text for something that cannot be taken back: Delete, Discard, Overwrite ...</summary>
/// <param name="pText">A text without ampersand.</param>
/// <returns>True when it starts with such a word; English and German.</returns>
function IsDestructive(const pText: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx;

const
  { by TBitBtn.SetKind }
  KINDS_WITH_DEFAULT: array[0..1] of string = ('bkOK', 'bkYes');
  KINDS_WITH_CANCEL: array[0..1] of string = ('bkCancel', 'bkNo');
  SHARP_S = #$00DF;
  U_UMLAUT = #$00FC;
  O_UMLAUT = #$00F6;
  WORDS_OK: array[0..2] of string = ('ok', 'o.k', 'okay');
  WORDS_YES: array[0..2] of string = ('yes', 'ja', 'oui');
  WORDS_NO: array[0..2] of string = ('no', 'nein', 'non');
  WORDS_CANCEL: array[0..3] of string = ('cancel', 'abbrechen', 'abbruch', 'annuler');
  WORDS_CLOSE: array[0..5] of string = ('close', 'exit', 'schlie' + SHARP_S + 'en', 'schliessen', 'beenden', 'fermer');
  WORDS_APPLY: array[0..2] of string = ('apply', U_UMLAUT + 'bernehmen', 'appliquer');
  WORDS_HELP: array[0..2] of string = ('help', 'hilfe', 'aide');
  DESTRUCTIVE = '^(?:delete|remove|discard|overwrite|erase|purge|wipe|drop|uninstall|format (?:disk|drive)|don''?t save|clear all|' +
    'l' + O_UMLAUT + 'schen|loeschen|entfernen|verwerfen|' + U_UMLAUT + 'berschreiben|nicht speichern)\b';

function IsDialogButton(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Facts.Role = vrButton) and (pObj.Shown = vsShown) and
    ((pObj.Facts.Publishes('Cancel') = vaYes) or ((pObj.Facts.Publishes('Cancel') = vaNotKnown) and pObj.Has('ModalResult')));
end;

function IsDefaultButton(const pObj: TVisualObject): Boolean;
begin
  Result:= SameText(pObj.Text('Default'), 'True') or MatchText(pObj.Text('Kind'), KINDS_WITH_DEFAULT);
end;

function IsCancelButton(const pObj: TVisualObject): Boolean;
begin
  Result:= SameText(pObj.Text('Cancel'), 'True') or MatchText(pObj.Text('Kind'), KINDS_WITH_CANCEL);
end;

function PlainCaption(const pCaption: string): string;
begin
  Result:= pCaption.Replace('&&', #0).Replace('&', '').Replace(#0, '&').Trim;
  while Result.EndsWith('.') or Result.EndsWith('!') or Result.EndsWith(' ') do
    SetLength(Result, Length(Result) - 1);
end;

{ The object an action name of a control means: in the same frame, or in the form. }
function ActionOf(const pForm: TVisualForm; const pObj: TVisualObject): TVisualObject;
begin
  var Name:= pObj.Text('Action');
  Result:= pForm.Find(pObj.Key.Substring(0, pObj.Key.LastIndexOf('.') + 1) + Name);
  if Result = nil then
    Result:= pForm.Find(Name);
end;

function TextOrAction(const pForm: TVisualForm; const pObj: TVisualObject; const pProp: string; out pText: string): Boolean;
begin
  pText:= pObj.Text(pProp);
  Result:= True;
  if pObj.Has(pProp) or (pObj.Text('Action') = '') then
    Exit;
  var Action:= ActionOf(pForm, pObj);
  Result:= Action <> nil;
  if Result then
    pText:= Action.Text(pProp);
end;

function CaptionOf(const pForm: TVisualForm; const pObj: TVisualObject; out pCaption: string): Boolean;
begin
  Result:= TextOrAction(pForm, pObj, 'Caption', pCaption);
end;

function HintOf(const pForm: TVisualForm; const pObj: TVisualObject; out pHint: string): Boolean;
begin
  Result:= TextOrAction(pForm, pObj, 'Hint', pHint);
end;

type
  TByName = record
    Name: string;
    Meaning: TButtonMeaning;
  end;

function MeaningByText(const pObj: TVisualObject; const pCaption: string): TButtonMeaning;  // dl:ok too-many-exit-points@5a76 -- REVIEWED 2026-12-27 UIRULES311: a table of words, one line and one Exit per meaning
const
  BY_KIND: array[0..5] of TByName = ((Name: 'bkOK'; Meaning: bmOk), (Name: 'bkYes'; Meaning: bmYes), (Name: 'bkNo'; Meaning: bmNo),
    (Name: 'bkCancel'; Meaning: bmCancel), (Name: 'bkClose'; Meaning: bmClose), (Name: 'bkHelp'; Meaning: bmHelp));
begin
  var Text:= PlainCaption(pCaption).ToLower;
  if MatchStr(Text, WORDS_OK) then Exit(bmOk);
  if MatchStr(Text, WORDS_YES) then Exit(bmYes);
  if MatchStr(Text, WORDS_NO) then Exit(bmNo);
  if MatchStr(Text, WORDS_CANCEL) then Exit(bmCancel);
  if MatchStr(Text, WORDS_CLOSE) then Exit(bmClose);
  if MatchStr(Text, WORDS_APPLY) then Exit(bmApply);
  if MatchStr(Text, WORDS_HELP) then Exit(bmHelp);
  if Text <> '' then
    Exit(bmOther);
  for var Row in BY_KIND do
    if SameText(Row.Name, pObj.Text('Kind')) then
      Exit(Row.Meaning);
  Result:= bmNone;
end;

function ButtonName(const pForm: TVisualForm; const pObj: TVisualObject): string;
const
  WORDS: array[TButtonMeaning] of string = ('', '', 'OK', 'Yes', 'No', 'Cancel', 'Close', 'Apply', 'Help');
begin
  var Caption: string;
  if not CaptionOf(pForm, pObj, Caption) or (Caption = '') then
    Caption:= WORDS[MeaningByText(pObj, '')];
  Result:= if Caption = '' then pObj.Key else Format('%s ("%s")', [pObj.Key, Caption.Replace('&', '')]);
end;

function MeaningOf(const pObj: TVisualObject; const pCaption: string): TButtonMeaning;
const
  BY_RESULT: array[0..11] of TByName = ((Name: '1'; Meaning: bmOk), (Name: 'mrOk'; Meaning: bmOk), (Name: '2'; Meaning: bmCancel),
    (Name: 'mrCancel'; Meaning: bmCancel), (Name: '6'; Meaning: bmYes), (Name: 'mrYes'; Meaning: bmYes), (Name: '7'; Meaning: bmNo),
    (Name: 'mrNo'; Meaning: bmNo), (Name: '8'; Meaning: bmClose), (Name: 'mrClose'; Meaning: bmClose), (Name: '9'; Meaning: bmHelp),
    (Name: 'mrHelp'; Meaning: bmHelp));
begin
  Result:= MeaningByText(pObj, pCaption);
  if Result in [bmNone, bmOther] then
    for var Row in BY_RESULT do
      if SameText(Row.Name, pObj.Text('ModalResult')) then
        Exit(Row.Meaning);
end;

function IsDestructive(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText.Trim, DESTRUCTIVE, [roIgnoreCase]);
end;

end.
