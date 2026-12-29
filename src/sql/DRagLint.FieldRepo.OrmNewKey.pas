unit DRagLint.FieldRepo.OrmNewKey;

/// <summary>2.12 lane ORM312: the client Save of a new row (--new-key-reply). The client sends a key of 0, the server draws the key and
/// answers with it, the client puts it into the object. Here are the places outside the regions: they are inserted into a unit, new or
/// existing, only where its text is the generated one.</summary>
/// <remarks>Text in, text out; no file is read or written.</remarks>

interface

uses
  DRagLint.FieldRepo.OrmUses;  // dl:unit DRagLint.FieldRepo.OrmUses accepted -- the resolver type and the mark of a file question belong together

const
  /// <summary>The region of a _CLIENT unit that takes the key of the reply. A unit that has it accepts a key of 0 in region CL-SAVE.</summary>
  ORM_NEW_KEY_REGION = 'CL-NEWKEY';

type
  /// <summary>The unit uMicClientDataService of a project, for --new-key-reply.</summary>
  TOrmNewKeyBase = record
    /// <summary>False: there is none.</summary>
    Found: Boolean;
    /// <summary>The file.</summary>
    FileName: string;
    /// <summary>The unit with the two methods; '' = it has them, or Problem says why not.</summary>
    NewText: string;
    /// <summary>Why the client units that derive from it cannot override the methods; '' = they can.</summary>
    Problem: string;
  end;

/// <summary>Gives a _CLIENT unit with its own Save the empty region CL-NEWKEY behind the check of the reply.</summary>
/// <param name="pText">The unit.</param>
/// <param name="pNewText">The unit with the region; pText when the result is not ''.</param>
/// <returns>'' or why Save is not the generated one.</returns>
function OrmAddNewKeyRegion(const pText: string; out pNewText: string): string;

/// <summary>Gives a _CLIENT unit on TMicClientDataService the methods SaveKeyError and TakeNewKey with the empty regions CL-SAVE and CL-NEWKEY.
/// </summary>
/// <param name="pText">The unit.</param>
/// <param name="pNewText">The unit with the methods; pText when the result is not ''.</param>
/// <returns>'' or what is missing in the unit.</returns>
function OrmAddNewKeyMethods(const pText: string; out pNewText: string): string;

/// <summary>Gives uMicClientDataService the two methods a client unit overrides, and the Save that calls them.</summary>
/// <param name="pText">The unit.</param>
/// <param name="pNewText">The unit with both; pText when it has them already or when the result is not ''.</param>
/// <returns>'' or what is not as generated.</returns>
/// <remarks>A unit that overrides neither method saves as before.</remarks>
function OrmAddNewKeyBase(const pText: string; out pNewText: string): string;

/// <summary>Finds uMicClientDataService and makes its new text.</summary>
/// <param name="pUnit">The name of the unit.</param>
/// <param name="pDirs">The folders of the run; the folder above each one counts too.</param>
/// <param name="pResolver">The index; nil = none. A unit only it knows is read and not changed.</param>
/// <returns>What there is; nothing is written.</returns>
function OrmNewKeyBase(const pUnit: string; const pDirs: TArray<string>; const pResolver: TOrmUnitResolver): TOrmNewKeyBase;

/// <summary>True when Save of a _SERVER unit draws the number of a key column.</summary>
/// <param name="pText">The unit.</param>
/// <param name="pColumn">The name of the property.</param>
/// <returns>False: the row would be stored with the key 0.</returns>
function OrmServerDrawsKey(const pText, pColumn: string): Boolean;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.OrmStreamForm;

const
  LINE_END = #13#10;

{ the lines pInsert in front of position pAt }
function InsertAt(const pText: string; pAt: Integer; const pInsert: TArray<string>): string;
begin
  Result:= Copy(pText, 1, pAt - 1) + string.Join(LINE_END, pInsert) + LINE_END + Copy(pText, pAt, MaxInt);
end;

function OrmAddNewKeyRegion(const pText: string; out pNewText: string): string;
const
  PAT_SAVE = '(?ims)^[ \t]*function[ \t]+\w+_CLIENT\.Save\s*\(.*?(?=^[ \t]*(?:function|procedure|constructor|destructor)\b|^end\.)';
  { groups: 1 the header, 2 the answer }
  PAT_SEND = '(?i)\bExecuteCommand\s*\(\s*cmdSave\s*,\s*\w+\s*,\s*(\w+)\s*,\s*(\w+)\s*\)';
  PAT_CHECK = '(?i)\bif\s+TCommandID\s*\(\s*%s\s*\.\s*CommandID\s*\)\s*<>\s*rspOK\s+then\b';
  PAT_STORED = '(?im)^[ \t]*\w+\s*\.\s*Modified\s*:=\s*False\s*;';
  PAT_REGION = '(?im)^([ \t]*)\{\$REGION\s+''(DB-RAD|DLFR)\s+CL-SAVE\b';
begin
  pNewText:= pText;
  var Code: string:= CodeOnly(pText);
  var Save: TMatch:= TRegEx.Match(Code, PAT_SAVE);
  if not Save.Success then
    Exit('the unit has no Save');
  var Region: TMatch:= TRegEx.Match(Copy(pText, Save.Index, Save.Length), PAT_REGION);
  var Sent: TMatchCollection:= TRegEx.Matches(Save.Value, PAT_SEND);
  var Stored: TMatchCollection:= TRegEx.Matches(Save.Value, PAT_STORED);
  if not Region.Success or (Sent.Count <> 1) or (Stored.Count <> 1) or not SameText(Sent[0].Groups[2].Value, 'RspPayload') then
    Exit('Save is not the generated one');
  var Checked: TMatch:= TRegEx.Match(Save.Value, Format(PAT_CHECK, [Sent[0].Groups[1].Value]));
  if not Checked.Success or (Checked.Index < Sent[0].Index) or (Stored[0].Index < Checked.Index) then
    Exit('Save is not the generated one');
  Result:= '';
  var Indent: string:= Region.Groups[1].Value;
  var Name: string:= Region.Groups[2].Value + ' ' + ORM_NEW_KEY_REGION;
  pNewText:= InsertAt(pText, Save.Index + Stored[0].Index - 1, [Indent + '{$REGION ''' + Name + '''}', Indent + '{$ENDREGION ''' + Name + '''}', '']);
end;

function OrmAddNewKeyMethods(const pText: string; out pNewText: string): string;
const
  { groups: 1 the parameter with its type, 2 the type }
  PAT_DECLARED = '(?im)^[ \t]*function[ \t]+KeyText\s*\(\s*const\s+(\w+\s*:\s*(\w+))\s*\)\s*:\s*string\s*;\s*override\s*;[ \t]*\r?\n';
  PAT_BODY = '(?ims)^function[ \t]+(\w+)\.KeyText\s*\(.*?^end;[ \t]*\r?\n(?:[ \t]*\r?\n)?';
begin
  pNewText:= pText;
  var Code: string:= CodeOnly(pText);
  var Declared: TMatch:= TRegEx.Match(Code, PAT_DECLARED);
  var Body: TMatch:= TRegEx.Match(Code, PAT_BODY);
  if not Declared.Success or not Body.Success then
    Exit('the unit has no KeyText');
  if TRegEx.IsMatch(Code, '(?i)\b(?:SaveKeyError|TakeNewKey)\b') then
    Exit('SaveKeyError or TakeNewKey is written by hand');
  Result:= '';
  var Param: string:= Declared.Groups[1].Value;
  var Owner: string:= Body.Groups[1].Value;
  { the later place first, so the other position stays right }
  pNewText:= InsertAt(pText, Body.Index + Body.Length, [
    Format('function %s.SaveKeyError(const %s): string;', [Owner, Param]),
    'begin',
    '{$REGION ''DB-RAD CL-SAVE''}',
    '{$ENDREGION ''DB-RAD CL-SAVE''}',
    'end;',
    '',
    Format('procedure %s.TakeNewKey(const %s; pKey: Int64);', [Owner, Param]),
    'begin',
    '{$REGION ''DB-RAD ' + ORM_NEW_KEY_REGION + '''}',
    '{$ENDREGION ''DB-RAD ' + ORM_NEW_KEY_REGION + '''}',
    'end;',
    '']);
  pNewText:= InsertAt(pNewText, Declared.Index + Declared.Length, [
    Format('    function SaveKeyError(const %s): string; override;', [Param]),
    Format('    procedure TakeNewKey(const %s; pKey: Int64); override;', [Param])]);
end;

function OrmAddNewKeyBase(const pText: string; out pNewText: string): string;
const
  BASE_CLASS = 'TMicClientDataService<I>.';
  DECLARED = '    function KeyText(const pObj: I): string; virtual; abstract;' + LINE_END;
  PRIVATE_DECLARED = '    function ObjectPayload(const pObj: I; out pPayload: TBytes): Boolean;' + LINE_END;
  { the bodies the new ones go in front of, so that they stand in the order of the class }
  LOG_HEAD = 'procedure ' + BASE_CLASS + 'Log(pType: TMessageType; const pMsg: string);' + LINE_END;
  NEXT_HEAD = 'function ' + BASE_CLASS + 'RequestNextID(const pGenName: string): Int64;' + LINE_END;
  OLD_CHECK = '  var What: string:= FTableId + ''.Save'';' + LINE_END + '  var Error: string:= KeyError(pObj);' + LINE_END;
  OLD_RESULT = '  else if Send(cmdSave, Payload, What, Reply, Data) then' + LINE_END + '  begin' + LINE_END + '    Result:= Reply = rspOK;' + LINE_END +
    '    if Result then' + LINE_END;
begin
  pNewText:= pText;
  Result:= '';
  if TRegEx.IsMatch(CodeOnly(pText), '(?i)\bprocedure\s+TakeNewKey\b') then
    Exit;
  for var Part: string in [DECLARED, PRIVATE_DECLARED, LOG_HEAD, NEXT_HEAD, OLD_CHECK, OLD_RESULT] do
    if TRegEx.Matches(pText, TRegEx.Escape(Part)).Count <> 1 then
      Exit('its class or its Save is not the generated one');
  pNewText:= pText.Replace(DECLARED, DECLARED + string.Join(LINE_END, [
    '    /// <summary>The first key column of pObj Save cannot do without (region CL-SAVE). A key the server draws may be 0.</summary>',
    '    /// <param name="pObj">The object.</param>',
    '    /// <returns>As KeyError, which it is unless the unit overrides it.</returns>',
    '    function SaveKeyError(const pObj: I): string; virtual;',
    '    /// <summary>Puts the key the server has drawn into pObj (region CL-NEWKEY).</summary>',
    '    /// <param name="pObj">The object, a new row.</param>',
    '    /// <param name="pKey">The key of the reply.</param>',
    '    procedure TakeNewKey(const pObj: I; pKey: Int64); virtual;', '']));
  pNewText:= pNewText.Replace(NEXT_HEAD, string.Join(LINE_END, [
    'function ' + BASE_CLASS + 'SaveKeyError(const pObj: I): string;',
    'begin',
    '  Result:= KeyError(pObj);',
    'end;',
    '',
    'procedure ' + BASE_CLASS + 'TakeNewKey(const pObj: I; pKey: Int64);',
    'begin',
    '  { a unit whose key the server does not draw never gets here }',
    'end;',
    '', '']) + NEXT_HEAD);
  pNewText:= pNewText.Replace(PRIVATE_DECLARED, PRIVATE_DECLARED +
    '    function NewKeyTaken(const pObj: I; const pData: TBytes; const pWhat: string): Boolean;' + LINE_END);
  pNewText:= pNewText.Replace(LOG_HEAD, string.Join(LINE_END, [
    'function ' + BASE_CLASS + 'NewKeyTaken(const pObj: I; const pData: TBytes; const pWhat: string): Boolean;',
    'var',
    '  Key: Int64;',
    'begin',
    '  Key:= 0;',
    '  if Length(pData) = SizeOf(Key) then',
    '    Move(pData[0], Key, SizeOf(Key));',
    '  Result:= Key > 0;',
    '  if Result then',
    '    TakeNewKey(pObj, Key)',
    '  else',
    '    Log(mtError, pWhat + '': the row is stored, but the server did not send its key (it is older than this client); do not save it again'');',
    'end;',
    '', '']) + LOG_HEAD);
  pNewText:= pNewText.Replace(OLD_CHECK, OLD_CHECK.Replace('KeyError(', 'SaveKeyError('));
  pNewText:= pNewText.Replace(OLD_RESULT, OLD_RESULT.Replace('    if Result then', '    if Result and (KeyError(pObj) <> '''') and not NewKeyTaken(pObj, Data, What) then' + LINE_END +
    '      Exit(False);' + LINE_END + '    if Result then'));
end;

function OrmNewKeyBase(const pUnit: string; const pDirs: TArray<string>; const pResolver: TOrmUnitResolver): TOrmNewKeyBase;
begin
  Result:= Default(TOrmNewKeyBase);
  Result.FileName:= OrmBaseUnitFile(pUnit, pDirs);
  var Ours: Boolean:= Result.FileName <> '';
  if not Ours and Assigned(pResolver) then
    Result.FileName:= pResolver(ORM_UNIT_FILE_QUERY + pUnit);
  Result.Found:= (Result.FileName <> '') and TFile.Exists(Result.FileName);
  if not Result.Found then
    Exit;
  var Old: string:= AdjustLineBreaks(ReadSourceFileText(Result.FileName), tlbsCRLF);
  if TEncoding.ASCII.GetString(TEncoding.ASCII.GetBytes(Old)) = Old then
  begin
    Result.Problem:= OrmAddNewKeyBase(Old, Result.NewText);
    if Result.Problem <> '' then
      Result.Problem:= Result.FileName + ': ' + Result.Problem
    else if (Result.NewText <> Old) and not Ours then
      Result.Problem:= Result.FileName + ' has no SaveKeyError and is in no folder of this run';
  end
  else
    Result.Problem:= Result.FileName + ' holds a character above 127';
  if (Result.Problem <> '') or (Result.NewText = Old) then
    Result.NewText:= '';
end;

function OrmServerDrawsKey(const pText, pColumn: string): Boolean;
begin
  Result:= TRegEx.IsMatch(CodeOnly(pText), '(?i)\.\s*&?' + TRegEx.Escape(pColumn) + '\s*:=\s*(?:\w+\s*\(\s*)?Next(?:ID|Sequence|Identity)\b');
end;

end.
