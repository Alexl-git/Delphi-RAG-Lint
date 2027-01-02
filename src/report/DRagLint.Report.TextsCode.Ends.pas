unit DRagLint.Report.TextsCode.Ends;

{ drag-lint 2.17, translation helper, lane TRANSB317: where a text of the code ends up. A text is shown when it is given to a message, a
  caption, an exception and so on; it is a key, a file name or a log line when it is given to something that shows nothing. A text can take
  a way first: a constant, a variable, a parameter, the result of a function. TTextWays keeps these ways and follows them. }

interface

uses
  System.Generics.Collections;

type
  /// <summary>Gives the names one name means.</summary>
  /// <param name="pName">The name.</param>
  /// <returns>One or more names.</returns>
  TFindNames = reference to function(const pName: string): TArray<string>;

  /// <summary>What is known about the end of a text.</summary>
  TTextEndKind = (
    /// <summary>Nothing is known.</summary>
    teUnknown,
    /// <summary>The user sees it.</summary>
    teShown,
    /// <summary>The user does not see it.</summary>
    teHidden,
    /// <summary>It goes into something with a name; TTextWays knows more when all files are read.</summary>
    teNamed);

  /// <summary>Where a text goes.</summary>
  TTextEnd = record
    /// <summary>What is known.</summary>
    Kind: TTextEndKind;
    /// <summary>Shown: what shows it (`message`, `exception`, `Caption`). Hidden: why it is no text of the user. Named: why it is
    /// none when nothing is known about the names; '' = then nothing is known.</summary>
    Why: string;
    /// <summary>The names it goes into, see TTextWays.</summary>
    Names: TArray<string>;
    /// <summary>Shown: over how many names Solve came to it; 0 = it is shown at its own place.</summary>
    Steps: Integer;
    /// <summary>The class of an exception; '' = none.</summary>
    ExceptionClass: string;
    /// <summary>All of it in one text: two ends with the same one are the same end.</summary>
    /// <returns>The text.</returns>
    function Key: string;
    /// <summary>The same end with other names.</summary>
    /// <param name="pFind">Gives the names one name means.</param>
    /// <returns>The end.</returns>
    function Renamed(const pFind: TFindNames): TTextEnd;
    /// <summary>An end nothing is known about.</summary>
    /// <returns>The end.</returns>
    class function Unknown: TTextEnd; static;
    /// <summary>An end the user sees.</summary>
    /// <param name="pWhy">What shows it.</param>
    /// <returns>The end.</returns>
    class function Shown(const pWhy: string): TTextEnd; static;
    /// <summary>An end the user does not see.</summary>
    /// <param name="pWhy">The reason, a few words.</param>
    /// <returns>The end.</returns>
    class function Hidden(const pWhy: string): TTextEnd; static;
    /// <summary>A way that goes on.</summary>
    /// <param name="pNames">The names it goes into, lower case.</param>
    /// <returns>The end; Unknown without names.</returns>
    class function Named(const pNames: TArray<string>): TTextEnd; static;
  end;

  /// <summary>The ways of the texts through constants, variables, parameters and functions of all files.</summary>
  /// <remarks>Not thread-safe. Names are lower case.</remarks>
  TTextWays = class
  strict private
    FWays: TObjectDictionary<string, TList<Integer>>; { the numbers of the ends of a name in FEnds, each once }
    FEnds: TList<TTextEnd>;
    FEndNumbers: TDictionary<string, Integer>; { by TTextEnd.Key }
    FNameNumbers: TDictionary<string, Integer>;
    FPairs: TDictionary<Int64, Boolean>; { the name and the end of every way }
    FShown: TDictionary<string, TTextEnd>;
    FParents: TDictionary<string, string>;
    FSecrets: TDictionary<string, Boolean>; { names that are given to something that holds a password, before Rename }
    FDoubts: TDictionary<string, Boolean>; { names a password can have, but nobody knows for certain }
    FLoose: TList<TPair<string, TTextEnd>>; { ways a text can take, which say nothing else about it }
    function HiddenEnd(const pName: string; pSeen: TDictionary<string, Boolean>; out pWhy: string): Boolean;
    function ShownBy(const pEnd: TTextEnd; out pShown: TTextEnd): Boolean;
    function IsForDevelopers(const pClass: string): Boolean;
    function NumberOf(const pEnd: TTextEnd): Integer;
    procedure AddNumbers(const pName: string; const pEnds: TArray<Integer>);
    function EndsToSecret: TArray<Boolean>;
    procedure FollowDoubts(const pWhy: string);
  public
    /// <summary>Creates it without any ways.</summary>
    constructor Create;
    /// <summary>Frees the ways.</summary>
    destructor Destroy; override;
    /// <summary>What has the name pName goes to pEnd at one place.</summary>
    /// <param name="pName">The name.</param>
    /// <param name="pEnd">Where it goes there.</param>
    procedure Add(const pName: string; const pEnd: TTextEnd);
    /// <summary>Notes the ancestor of a class; it decides for whom an exception is.</summary>
    /// <param name="pClass">The class.</param>
    /// <param name="pParent">Its ancestor.</param>
    procedure AddClass(const pClass, pParent: string);
    /// <summary>What has this name is given to something that holds a password. When Rename finds one thing that is meant for certain, it gets the
    /// end pWhy of Rename; else the name is a doubt, see CanComeToSecret.</summary>
    /// <param name="pName">The name.</param>
    procedure AddSecret(const pName: string);
    /// <summary>What has the name pName can go to pEnd, for example through a list. It counts for CanComeToSecret only.</summary>
    /// <param name="pName">The name.</param>
    /// <param name="pEnd">Where it can go.</param>
    procedure AddLoose(const pName: string; const pEnd: TTextEnd);
    /// <summary>Replaces every name by the names it means. Call it once, after the last Add and before Solve.</summary>
    /// <param name="pFind">Gives the names.</param>
    /// <param name="pWhy">The reason of the hidden end that holds passwords.</param>
    procedure Rename(const pFind: TFindNames; const pWhy: string);
    /// <summary>Can a text come to a password at all, over any way, also over a name nobody can place?</summary>
    /// <param name="pEnd">Where it goes first, after Rename.</param>
    /// <returns>True = a person has to look at it.</returns>
    function CanComeToSecret(const pEnd: TTextEnd): Boolean;
    /// <summary>Follows the ways. Call it once, after the last Add and before the first Final.</summary>
    procedure Solve;
    /// <summary>Is a text used as pWhy at one place at least?</summary>
    /// <param name="pEnd">Where it goes first.</param>
    /// <param name="pWhy">The reason of a hidden end.</param>
    /// <returns>True = one of the names it goes into has such an end directly.</returns>
    function IsHiddenOnce(const pEnd: TTextEnd; const pWhy: string): Boolean;
    /// <summary>Does a text come to such a hidden end over the names it goes into, one after the other?</summary>
    /// <param name="pEnd">Where it goes first.</param>
    /// <param name="pWhy">The reason of a hidden end.</param>
    /// <param name="pSteps">Over how many names at most.</param>
    /// <returns>True = one way ends there.</returns>
    function ComesTo(const pEnd: TTextEnd; const pWhy: string; pSteps: Integer): Boolean;
    /// <summary>The last end of a text.</summary>
    /// <param name="pEnd">Where it goes first.</param>
    /// <returns>Shown when one way shows it, Hidden when every way is hidden, else Unknown.</returns>
    function Final(const pEnd: TTextEnd): TTextEnd;
  end;

/// <summary>Where the argument of a call goes, by the name of the routine.</summary>
/// <param name="pCallee">What is called, as written: `Application.MessageBox`.</param>
/// <param name="pArg">0-based position of the argument.</param>
/// <param name="pFirstArg">The text of the first argument, as written.</param>
/// <returns>Named with the parameter of the routine when the name says nothing.</returns>
/// <remarks>Pure. PassesOn is asked first.</remarks>
function EndOfArgument(const pCallee: string; pArg: Integer; const pFirstArg: string): TTextEnd;

/// <summary>Does the result of a call hold the text of this argument (Format, IfThen, Trim)?</summary>
/// <param name="pCallee">What is called, as written.</param>
/// <param name="pArg">0-based position of the argument.</param>
/// <returns>True = the text goes where the result of the call goes.</returns>
/// <remarks>Pure.</remarks>
function PassesOn(const pCallee: string; pArg: Integer): Boolean;

/// <summary>Where a text goes that is assigned.</summary>
/// <param name="pTarget">The left side as written, without an index: `Label1.Caption`.</param>
/// <param name="pNames">The names of the target when it says nothing itself.</param>
/// <returns>The end.</returns>
/// <remarks>Pure.</remarks>
function EndOfTarget(const pTarget: string; const pNames: TArray<string>): TTextEnd;

/// <summary>The last part of a dotted name.</summary>
/// <param name="pName">The name.</param>
/// <returns>The part behind the last dot.</returns>
/// <remarks>Pure.</remarks>
function LastPart(const pName: string): string;

/// <summary>The name under which a parameter of a routine is kept in TTextWays.</summary>
/// <param name="pRoutine">The routine, with or without its class.</param>
/// <param name="pArg">0-based position.</param>
/// <returns>The name, lower case.</returns>
/// <remarks>Pure.</remarks>
function ParamName(const pRoutine: string; pArg: Integer): string;

/// <summary>The name of what a var or out parameter gives back to the caller.</summary>
/// <param name="pParam">The name from ParamName.</param>
/// <returns>The name.</returns>
/// <remarks>Pure.</remarks>
function BackName(const pParam: string): string;

/// <summary>Is this a name that many classes have, so that it says nothing without the class?</summary>
/// <param name="pName">The name without its class.</param>
/// <returns>True for Create, Add, Name, Value ...</returns>
/// <remarks>Pure.</remarks>
function IsCommonName(const pName: string): Boolean;

const
  /// <summary>Reason: a key of a list, a section or value of a settings file.</summary>
  WHY_KEY = 'key or setting';
  /// <summary>Reason: the text is only compared with another one.</summary>
  WHY_COMPARED = 'compared, not shown';
  /// <summary>Reason: the name of a field, table or parameter.</summary>
  WHY_FIELD = 'name of a field or parameter';
  /// <summary>Reason: a file, folder or address.</summary>
  WHY_FILE = 'file or address';
  /// <summary>Reason: the name of a component, class, function.</summary>
  WHY_NAME = 'name in the program';
  /// <summary>What shows the filter of a file dialog. The Filter of a dataset has the same name and no |.</summary>
  SHOWN_FILTER = 'Filter';

/// <summary>Replaces each name by the names it means.</summary>
/// <param name="pNames">The names.</param>
/// <param name="pFind">Gives the names one name means.</param>
/// <returns>Each name once.</returns>
function RenamedAll(const pNames: TArray<string>; const pFind: TFindNames): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  DRagLint.Core.NameRegEx,
  DRagLint.Report.TextsCode.Owners;

const
  WHY_LOG = 'log line';
  WHY_DEVELOPER = 'for developers';
  WHY_TEST = 'test code';
  WHY_STREAM = 'written to a file';
  WHY_SQL = 'SQL';
  WHY_FORMAT = 'format of a number or date';
  WHY_MEASURED = 'only measured';
  WHY_FONT = 'font';
  SHOWN_MESSAGE = 'message';
  SHOWN_EXCEPTION = 'exception';
  SHOWN_LIST = 'list';
  SHOWN_DRAWN = 'drawn text';
  SHOWN_CONSOLE = 'console';

  { Names that show their text: ShowMessage, dxMessageDlg, Application.MessageBox, ShowErrorFmt, ErrorBox, AskYesNo }
  DIALOG_NAMES = '(?i)^(?!Get|Send|Post|Peek|Log)(\w*(ShowMessage|ShowMsg|MessageDlg|MessageBox|MsgBox|MsgDlg|InputBox|InputQuery|TaskDialog|InputCombo)\w*' +
    '|Show(Error|Warning|Info|Hint|Balloon|Exception|Alert|Toast|Notification|Question|Status)\w*' +
    '|(Confirm|Warn|Ask|Question|Notify|Alert)(User|YesNo\w*|Dlg|Box|Msg|Message)?' +
    '|\w*(Error|Warning|Info|Confirm|Confirmation|Question)(Box|Dlg|Dialog|Msg|Message)|PasswordQuery)$';

  { TIniFile, TRegistry and everything that is made like them }
  READ_WRITE_NAMES = '(?i)^(Read|Write)(Boolean|String|Integer|Bool|Float|Date|DateTime|Time|Section|Sections|SectionValues|BinaryStream|Int64|Currency|BinaryData|Color|Font|Stream)$';

function LastPart(const pName: string): string;
begin
  Result:= pName.Substring(pName.LastIndexOf('.') + 1);
end;

function ParamName(const pRoutine: string; pArg: Integer): string;
begin
  Result:= Format('a:%s:%d', [LowerCase(pRoutine), pArg]);
end;

function BackName(const pParam: string): string;
begin
  Result:= BACK_MARK + pParam;
end;

function IsCommonName(const pName: string): Boolean;
const
  SHORTEST_NAME = 3;
begin
  Result:= (pName.Length < SHORTEST_NAME) or MatchText(pName, ['Create', 'Add', 'AddObject', 'Insert', 'Append', 'Execute', 'Show', 'ShowModal', 'Init', 'Initialize', 'Open', 'Close',
    'Write', 'Read', 'Save', 'Load', 'Run', 'Get', 'Set', 'Find', 'Exists', 'Contains', 'Delete', 'Remove', 'Clear', 'Update', 'Start', 'Stop', 'Send', 'Call', 'Invoke',
    'Name', 'Text', 'Value', 'Values', 'Item', 'Items', 'Data', 'Str', 'Key', 'Kind', 'Tag', 'Info', 'Line', 'Temp', 'Tmp', 'Code', 'Msg', 'Result', 'Self', 'ToString', 'AsString',
    'Default', 'First', 'Last', 'Next', 'Count', 'Index', 'Description', 'Status', 'State', 'Owner', 'Parent', 'Sender', 'Process', 'Build', 'Parse', 'Register']);
end;

function RenamedAll(const pNames: TArray<string>; const pFind: TFindNames): TArray<string>;
begin
  Result:= nil;
  for var Name in pNames do
    for var Other in pFind(Name) do
      if not MatchStr(Other, Result) then
        Result:= Result + [Other];
end;

{ ---------- TTextEnd ---------- }

function TTextEnd.Renamed(const pFind: TFindNames): TTextEnd;
begin
  Result:= Self;
  Result.Names:= RenamedAll(Names, pFind);
end;

function TTextEnd.Key: string;
begin
  Result:= string.Join(#1, [Ord(Kind).ToString, Why, ExceptionClass, Steps.ToString, string.Join(#2, Names)]);
end;

class function TTextEnd.Unknown: TTextEnd;
begin
  Result:= Default(TTextEnd);
end;

class function TTextEnd.Shown(const pWhy: string): TTextEnd;
begin
  Result:= Default(TTextEnd);
  Result.Kind:= teShown;
  Result.Why:= pWhy;
end;

class function TTextEnd.Hidden(const pWhy: string): TTextEnd;
begin
  Result:= Default(TTextEnd);
  Result.Kind:= teHidden;
  Result.Why:= pWhy;
end;

class function TTextEnd.Named(const pNames: TArray<string>): TTextEnd;
begin
  Result:= Default(TTextEnd);
  if pNames <> nil then
    Result.Kind:= teNamed;
  Result.Names:= pNames;
end;

{ ---------- names that say what they do ---------- }

function PassesOn(const pCallee: string; pArg: Integer): Boolean;
begin
  var Name:= LastPart(pCallee);
  if MatchText(Name, ['StringReplace', 'AnsiReplaceStr', 'AnsiReplaceText', 'ReplaceStr', 'ReplaceText']) then
    Exit((pArg = 0) or (pArg = 2));
  if SameText(Name, 'Replace') then
    Exit(pArg = 1);
  if MatchText(Name, ['IfThen', 'IIf']) then
    Exit(pArg > 0);
  Result:= MatchText(Name, ['Format', 'WideFormat', 'FmtStr', 'PChar', 'PWideChar', 'PAnsiChar', 'string', 'AnsiString', 'WideString', 'UnicodeString', 'UTF8String', 'RawByteString',
    'ShortString', 'Variant', 'OleVariant', 'Trim', 'TrimLeft', 'TrimRight', 'UpperCase', 'LowerCase', 'AnsiUpperCase', 'AnsiLowerCase', 'ToUpper', 'ToLower', 'WrapText',
    'AdjustLineBreaks', 'UTF8Encode', 'UTF8ToString', 'UTF8Decode', 'StrPas', 'Concat', 'Copy', 'StrNew', 'PadLeft', 'PadRight', 'StripHotkey', 'LoadStr', 'LoadResString', '_',
    'gettext', 'dgettext', 'WideUpperCase', 'StringOfChar', 'DupeString']);
end;

function IsLogger(const pPart: string): Boolean;
begin
  Result:= MatchText(pPart, ['Log', 'CodeSite', 'Tracer', 'EventLog']) or StartsText('Logger', pPart) or EndsText('Logger', pPart) or pPart.EndsWith('Log') or EndsText('CodeSite', pPart);
end;

{ Log, LogError, AddToLog, WriteLog, TraceFmt; Login and Logout are something else }
function IsLogName(const pName: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pName, '^(?i:log|dolog|tolog|trace\w*|debug\w*|dbg\w*|codesite\w*|outputdebugstring\w*)$|^[Ll][Oo][Gg](?![Ii]n|[Oo](ut|n|ff))([A-Z_]\w*)$|[a-z]Log(Msg|Line|Entry|Error|Fmt|Message|Text|String|Event)?$|^LOG_');
end;

function IsProgramNameCall(const pName: string): Boolean;
begin
  Result:= MatchText(pName, ['FindComponent', 'GetProcAddress', 'LoadLibrary', 'SafeLoadLibrary', 'GetModuleHandle', 'CreateOleObject', 'GetActiveOleObject', 'FindClass', 'GetClass',
    'FindWindow', 'FindWindowEx', 'RegisterWindowMessage', 'RegisterClipboardFormat', 'CreateMutex', 'OpenMutex', 'CreateEvent', 'OpenEvent', 'CreateSemaphore', 'CreateFileMapping',
    'OpenFileMapping', 'GetPropInfo', 'GetStrProp', 'SetStrProp', 'GetPropValue', 'SetPropValue', 'GetOrdProp', 'SetOrdProp', 'IsPublishedProp', 'GetObjectProp', 'SetObjectProp',
    'GetEnumValue', 'StringToGUID', 'LoadFromResourceName', 'FindResource', 'LoadBitmap', 'LoadIcon', 'LoadCursor', 'LoadImage', 'NameThreadForDebugging', 'DefineProperty',
    'DefineBinaryProperty', 'GetEnvironmentVariable', 'FindCmdLineSwitch', 'GetMethod', 'GetProperty', 'GetField', 'FindType', 'FindResourceHInfo', 'GetFormatSettings', 'EncodingOf',
    'GetEncoding']);
end;

function IsFieldCall(const pName: string): Boolean;
begin
  Result:= MatchText(pName, ['FieldByName', 'FindField', 'ParamByName', 'FindParam', 'Locate', 'Lookup', 'FieldValues', 'GetFieldNames', 'IndexOfName', 'MacroByName', 'FindMacro', 'CreateParam',
    'GotoKey', 'FieldByCode', 'ColumnByFieldName', 'GetColumnByFieldName', 'ColumnByName', 'BandByName', 'ByName', 'FieldDefByName', 'TableByName', 'FieldNameByAliasName', 'AliasNameByFieldName'])
    or EndsText('ByFieldName', pName);
end;

function IsKeyCall(const pName: string): Boolean;
begin
  Result:= MatchText(pName, ['EraseSection', 'DeleteKey', 'DeleteValue', 'ValueExists', 'SectionExists', 'OpenKey', 'OpenKeyReadOnly', 'KeyExists', 'CreateKey', 'TryGetValue', 'ContainsKey', 'AddPair',
    'GetValue', 'SetValue', 'AddOrSetValue', 'AddParam', 'AddParameter', 'AddField', 'AddHeader', 'SetAttribute', 'GetAttribute', 'HasAttribute', 'AddChild', 'FindNode', 'SelectNodes', 'SelectSingleNode',
    'WriteStartElement', 'WritePropertyName', 'IndexOf', 'Find', 'RegisterComponents', 'RegisterClass', 'RegisterType', 'Resolve', 'Implements', 'QueryInterface', 'WriteElementString', 'WriteAttributeString',
    'RemovePair', 'RemoveHeader', 'FindValue', 'ReadIntValue', 'ReadBoolValue']);
end;

function IsComparison(const pName: string): Boolean;
begin
  Result:= MatchText(pName, ['Pos', 'PosEx', 'AnsiPos', 'SameText', 'SameStr', 'AnsiSameText', 'AnsiSameStr', 'CompareText', 'CompareStr', 'AnsiCompareText', 'AnsiCompareStr', 'MatchText', 'MatchStr',
    'AnsiMatchText', 'AnsiMatchStr', 'IndexText', 'IndexStr', 'AnsiIndexText', 'AnsiIndexStr', 'StartsText', 'StartsStr', 'EndsText', 'EndsStr', 'ContainsText', 'ContainsStr', 'AnsiStartsText',
    'AnsiStartsStr', 'AnsiEndsText', 'AnsiEndsStr', 'AnsiContainsText', 'AnsiContainsStr', 'StartsWith', 'EndsWith', 'Contains', 'LastIndexOf', 'IndexOfAny', 'Split', 'SplitString', 'IsMatch', 'Match',
    'Matches', 'CharInSet', 'IsDelimiter', 'LastDelimiter', 'StrPos', 'StrComp', 'StrIComp', 'StrLComp', 'StrLIComp', 'MatchesMask', 'ExtractStrings', 'Equals', 'CompareTo', 'Ord', 'QuotedStr', 'AnsiQuotedStr',
    'AnsiDequotedStr', 'StrToDate', 'StrToInt', 'StrToFloat', 'StrToDateTime', 'Length', 'WordCount', 'ExtractWord', 'TrimStart', 'TrimEnd', 'Delete', 'StringReplace', 'AnsiReplaceStr', 'AnsiReplaceText',
    'ReplaceStr', 'ReplaceText', 'Replace', 'IfThen']);
end;

function IsFileCall(const pName: string): Boolean;
begin
  Result:= MatchText(pName, ['FileExists', 'DirectoryExists', 'ForceDirectories', 'CreateDir', 'RemoveDir', 'DeleteFile', 'RenameFile', 'CopyFile', 'MoveFile', 'ChangeFileExt', 'ExtractFileName', 'ExtractFilePath',
    'ExtractFileExt', 'AssignFile', 'Assign', 'FileOpen', 'FileCreate', 'CreateFile', 'LoadFromFile', 'SaveToFile', 'FindFirst', 'ShellExecute', 'ShellExecuteEx', 'WinExec', 'CreateProcess', 'Combine',
    'ReadAllText', 'WriteAllText', 'AppendAllText', 'GetFiles', 'IncludeTrailingPathDelimiter', 'IncludeTrailingBackslash', 'ExpandFileName', 'GetTempFileName', 'FileAge', 'HelpJump', 'NavigateTo', 'Navigate',
    'TIniFile.Create', 'ReadAllLines', 'WriteAllLines', 'GetDirectories', 'FileSearch', 'OpenURL']);
end;

{ RegisterTest, CheckEquals, Assert.AreEqual }
function IsTestCall(const pName, pOwner: string): Boolean;
begin
  Result:= SameText(pOwner, 'Assert') or MatchText(pName, ['Check', 'CheckTrue', 'CheckFalse', 'CheckEquals', 'CheckNotEquals', 'CheckNull', 'CheckNotNull', 'CheckSame', 'CheckIs', 'CheckException', 'CheckEqualsString',
    'RegisterTest', 'FailNotEquals', 'FailEquals']);
end;

function HasSqlPart(const pParts: TArray<string>): Boolean;
begin
  Result:= False;
  for var Part in pParts do
    if EndsText('SQL', Part) or StartsText('SQL', Part) or MatchText(Part, ['CommandText', 'ExecuteDirect', 'ExecSQLScalar']) then
      Exit(True);
end;

{ Memo1.Lines.Add, ComboBox1.Items.AddObject, cxGrid.Columns.Add }
function IsListAdd(const pName: string; const pParts: TArray<string>): Boolean;
begin
  Result:= MatchText(pName, ['Add', 'AddObject', 'Insert', 'InsertObject', 'Append', 'AddItem', 'AddStrings', 'AddPair']);
  if not Result then
    Exit;
  Result:= False;
  for var I:= 0 to High(pParts) - 1 do
    if MatchText(pParts[I], ['Items', 'Lines', 'Tabs', 'Panels', 'Buttons', 'RadioItems']) then
      Exit(True);
end;

{ TIniFile.Create('x'), TStringField.Create }
function EndOfCreate(const pClass: string; pArg: Integer): TTextEnd;
begin
  if TRegEx.IsMatch(pClass, '^E[A-Z]|^Exception$|Exception$|^[A-Z]\w*Error$', []) then
  begin
    Result:= TTextEnd.Shown(SHOWN_EXCEPTION);
    Result.ExceptionClass:= LowerCase(pClass);
  end
  else if TRegEx.IsMatch(pClass, '(?i)(IniFile|FileStream|Registry|StreamReader|StreamWriter|Mutex|Event|Semaphore|ResourceStream|FileMapping|ZipFile)$') then
    Result:= TTextEnd.Hidden(WHY_FILE)
  else if TRegEx.IsMatch(pClass, '(?i)(RegEx|Mask)$') then
    Result:= TTextEnd.Hidden('search pattern')
  else
    Result:= TTextEnd.Named([ParamName(pClass + '.create', pArg)]);
end;

{ Writeln(F, 'x') writes to a file, Writeln('x') to the console }
function IsFileVariable(const pFirstArg: string; pArg: Integer): Boolean;
begin
  Result:= (pArg > 0) and TRegEx.IsMatch(pFirstArg, '(?i)^(\w*file|\w?f\d?|fout|tf|txt|t|out|fs|fil)$');
end;

{ Calls that show no text, whatever the project declares; '' = none of them. }
function ReasonOfCall(const pName, pOwner: string; const pParts: TArray<string>): string;
begin
  Result:= '';
  for var I:= 0 to High(pParts) - 1 do
    if IsLogger(pParts[I]) then
      Exit(WHY_LOG);
  if IsLogName(pName) then
    Result:= WHY_LOG
  else if IsTestCall(pName, pOwner) then
    Result:= WHY_TEST
  else if SameText(pName, 'Assert') then
    Result:= WHY_DEVELOPER
  else if HasSqlPart(pParts) then
    Result:= WHY_SQL
  else if IsFieldCall(pName) then
    Result:= WHY_FIELD
  else if MatchText(pName, ['FormatDateTime', 'FormatFloat', 'FormatCurr', 'FormatMaskText', 'DateTimeToString', 'FormatDate']) then
    Result:= WHY_FORMAT
  else if MatchText(pName, ['TextWidth', 'TextHeight', 'TextExtent', 'GetTextExtentPoint32', 'GetTextExtentPoint']) then
    Result:= WHY_MEASURED
  else if MatchText(pName, ['SetFont', 'AddFont', 'ChangeFont']) then
    Result:= WHY_FONT
  else if TRegEx.IsMatch(pName, READ_WRITE_NAMES) then
    Result:= WHY_KEY;
end;

{ What a call shows its text as; '' = its name does not say so. }
function ShownByCall(const pName, pOwner: string; const pParts: TArray<string>): string;
begin
  if IsListAdd(pName, pParts) then
    Result:= SHOWN_LIST
  else if TRegEx.IsMatch(pName, DIALOG_NAMES) then
    Result:= SHOWN_MESSAGE
  else if TRegEx.IsMatch(pName, '(?i)^(TextOut|TextRect|DrawText|ExtTextOut|cxDrawText|cxTextOut|DrawHighlightedText)\w*$') then
    Result:= SHOWN_DRAWN
  else if TRegEx.IsMatch(pName, '^(?i:Raise)\w*$') then
    Result:= SHOWN_EXCEPTION
  else if MatchText(pName, ['Write', 'Writeln']) and (pOwner = '') then
    Result:= SHOWN_CONSOLE
  else
    Result:= '';
end;

{ What such a name mostly means; the project can have a routine of its own with it, and when that one shows its text, it is no key. }
function GuessOfCall(const pName: string): string;
begin
  if MatchText(pName, ['Write', 'WriteLine', 'WriteStr', 'WriteBuffer', 'WriteUTF8', 'WriteLn', 'GetBytes']) then
    Result:= WHY_STREAM
  else if IsKeyCall(pName) then
    Result:= WHY_KEY
  else if IsProgramNameCall(pName) then
    Result:= WHY_NAME
  else if IsFileCall(pName) then
    Result:= WHY_FILE
  else if IsComparison(pName) then
    Result:= WHY_COMPARED
  else
    Result:= '';
end;

function EndOfArgument(const pCallee: string; pArg: Integer; const pFirstArg: string): TTextEnd;
begin
  var Parts:= pCallee.Split(['.']);
  var Name:= LastPart(pCallee);
  var Owner:= if Length(Parts) > 1 then Parts[High(Parts) - 1] else '';
  var Why:= ReasonOfCall(Name, Owner, Parts);
  if Why <> '' then
    Exit(TTextEnd.Hidden(Why));
  if StartsText('Create', Name) and (Owner <> '') then
    Exit(EndOfCreate(Owner, pArg));
  var ShownAs:= ShownByCall(Name, Owner, Parts);
  if ShownAs <> '' then
    Exit(if (ShownAs = SHOWN_CONSOLE) and IsFileVariable(pFirstArg, pArg) then TTextEnd.Hidden(WHY_STREAM) else TTextEnd.Shown(ShownAs));
  Why:= GuessOfCall(Name);
  var Names: TArray<string>:= nil;
  if Owner <> '' then
    Names:= [ParamName(Owner + '.' + Name, pArg)];
  if not IsCommonName(Name) then
    Names:= Names + [ParamName(Name, pArg)];
  Result:= if (Names = nil) and (Why <> '') then TTextEnd.Hidden(Why) else TTextEnd.Named(Names);
  Result.Why:= Why;
end;

{ Properties that show no text; '' = none of them. }
function ReasonOfTarget(const pName: string; const pParts: TArray<string>): string;
begin
  Result:= '';
  if HasSqlPart(pParts) then
    Result:= WHY_SQL
  else if IsLogName(pName) or ContainsText(pName, 'Trace') then
    Result:= WHY_LOG
  else if (Length(pParts) > 1) and SameText(pName, 'Name') and EndsText('Font', pParts[High(pParts) - 1]) or SameText(pName, 'FontName') then
    Result:= WHY_FONT
  else if MatchText(pName, ['DisplayFormat', 'EditFormat', 'EditMask', 'ShortDateFormat', 'LongDateFormat', 'ShortTimeFormat', 'LongTimeFormat', 'DateFormat', 'TimeFormat', 'NumberFormat', 'DecimalSeparator',
    'ThousandSeparator', 'DateSeparator', 'TimeSeparator']) then
    Result:= WHY_FORMAT
  else if MatchText(pName, ['FieldName', 'FieldNames', 'KeyField', 'KeyFields', 'KeyFieldNames', 'ListField', 'ListFieldNames', 'DataField', 'DetailFields', 'MasterFields', 'TableName', 'DatabaseName', 'AliasName', 'IndexName',
    'IndexFieldNames', 'IndexFields', 'StoredProcName', 'GeneratorName', 'Origin', 'UpdateTableName', 'LookupKeyFields', 'LookupResultField', 'PrimaryKey', 'ParamName']) then
    Result:= WHY_FIELD
  else if MatchText(pName, ['FileName', 'DefaultExt', 'InitialDir', 'URL', 'Host', 'HostName', 'Server', 'Path', 'Directory', 'HelpFile', 'LibraryName', 'LibName', 'RootDir', 'WorkingDir']) then
    Result:= WHY_FILE
  else if MatchText(pName, ['ConnectionString', 'ProviderName', 'DriverName', 'DriverID', 'Password', 'UserName', 'User_Name', 'Section', 'IniSection', 'RegistryPath', 'StorageName', 'ContentType', 'CharSet', 'UserAgent',
    'Accept', 'HelpKeyword', 'CommandLine', 'Parameters']) then
    Result:= WHY_KEY
  else if (Length(pParts) > 1) and MatchText(pName, ['Name', 'StyleName', 'SkinName', 'ComponentName', 'LookAndFeel', 'RegistrationName']) then
    Result:= WHY_NAME;
end;

function EndOfTarget(const pTarget: string; const pNames: TArray<string>): TTextEnd;
begin
  var Parts:= pTarget.Split(['.']);
  var Name:= LastPart(pTarget);
  var Why:= ReasonOfTarget(Name, Parts);
  if Why <> '' then
    Exit(TTextEnd.Hidden(Why));
  if SameText(Name, 'Filter') then
    Exit(TTextEnd.Shown(SHOWN_FILTER));
  if MatchText(Name, ['Caption', 'Hint', 'Text', 'DisplayLabel', 'Title', 'TextHint', 'Prompt', 'SubTitle', 'SimpleText', 'BalloonHint', 'BalloonTitle', 'MainInstruction', 'Content', 'ExpandedText', 'FooterText',
    'VerificationText', 'DisplayText', 'ErrorText', 'NullText', 'CustomHint', 'DialogTitle', 'EmptyText', 'HintText', 'LongHint', 'ShortHint', 'HeaderText', 'LabelText', 'CaptionText', 'StatusText', 'ErrorMessage',
    'WarningMessage', 'NoDataText', 'Header', 'Footer', 'GroupCaption', 'DefaultCaption', 'ConfirmText', 'DeletingText', 'NoDataToDisplayInfoText', 'DisplayChecked', 'DisplayUnchecked', 'DisplayGrayed',
    'ApplicationName', 'AppTitle', 'ExpandButtonCaption', 'CollapseButtonCaption', 'DisplayValue', 'Description', 'Cells', 'Items', 'Lines', 'SubItems', 'Tabs', 'PanelText'])
    and (Length(Parts) > 1) or MatchText(Name, ['Caption', 'Hint', 'Title', 'DisplayLabel']) then
    Exit(TTextEnd.Shown(Name));
  Result:= TTextEnd.Named(pNames);
end;

{ ---------- TTextWays ---------- }

constructor TTextWays.Create;
const
  { their message says that the program is wrong, not what the user can do }
  DEVELOPER_CLASSES: array[0..10] of string = ('eargumentexception', 'eargumentnilexception', 'eargumentoutofrangeexception', 'enotimplemented', 'enotsupportedexception', 'einvalidoperation',
    'einvalidopexception', 'eassertionfailed', 'einvalidpointer', 'einvalidcast', 'eabstracterror');
begin
  inherited Create;
  FWays:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  FEnds:= TList<TTextEnd>.Create;
  FEndNumbers:= TDictionary<string, Integer>.Create;
  FNameNumbers:= TDictionary<string, Integer>.Create;
  FPairs:= TDictionary<Int64, Boolean>.Create;
  FShown:= TDictionary<string, TTextEnd>.Create;
  FParents:= TDictionary<string, string>.Create;
  FSecrets:= TDictionary<string, Boolean>.Create;
  FDoubts:= TDictionary<string, Boolean>.Create;
  FLoose:= TList<TPair<string, TTextEnd>>.Create;
  for var Name in DEVELOPER_CLASSES do
    FParents.Add(Name, WHY_DEVELOPER);
end;

destructor TTextWays.Destroy;
begin
  FLoose.Free;
  FDoubts.Free;
  FSecrets.Free;
  FParents.Free;
  FShown.Free;
  FPairs.Free;
  FNameNumbers.Free;
  FEndNumbers.Free;
  FEnds.Free;
  FWays.Free;
  inherited;
end;

{ The same end has one number, at however many places it stands. }
function TTextWays.NumberOf(const pEnd: TTextEnd): Integer;
begin
  var Key:= pEnd.Key;
  if FEndNumbers.TryGetValue(Key, Result) then
    Exit;
  Result:= FEnds.Add(pEnd);
  FEndNumbers.Add(Key, Result);
end;

{ A second way from a name to the same end says nothing new. A name nobody can place means hundreds of names, and each gets all of its ends. }
procedure TTextWays.AddNumbers(const pName: string; const pEnds: TArray<Integer>);
const
  NUMBER_BITS = 32;
var
  Ends: TList<Integer>;
begin
  var Name: Integer;
  if not FNameNumbers.TryGetValue(pName, Name) then
  begin
    Name:= FNameNumbers.Count;
    FNameNumbers.Add(pName, Name);
  end;
  if not FWays.TryGetValue(pName, Ends) then
  begin
    Ends:= TList<Integer>.Create;
    FWays.Add(pName, Ends);
  end;
  for var One in pEnds do
    if FPairs.TryAdd(Int64(Name) shl NUMBER_BITS or One, True) then
      Ends.Add(One);
end;

procedure TTextWays.Add(const pName: string; const pEnd: TTextEnd);
begin
  AddNumbers(pName, [NumberOf(pEnd)]);
end;

procedure TTextWays.AddClass(const pClass, pParent: string);
begin
  if not FParents.ContainsKey(LowerCase(pClass)) then
    FParents.Add(LowerCase(pClass), LowerCase(LastPart(pParent)));
end;

function TTextWays.IsForDevelopers(const pClass: string): Boolean;
const
  MOST_PARENTS = 30; { a class that is its own ancestor in wrong code }
begin
  var Name:= pClass;
  for var I:= 1 to MOST_PARENTS do
  begin
    var Parent: string;
    if not FParents.TryGetValue(Name, Parent) then
      Exit(False);
    if Parent = WHY_DEVELOPER then
      Exit(True);
    Name:= Parent;
  end;
  Result:= False;
end;

function TTextWays.ShownBy(const pEnd: TTextEnd; out pShown: TTextEnd): Boolean;
begin
  pShown:= pEnd;
  if pEnd.Kind = teShown then
    Exit((pEnd.ExceptionClass = '') or not IsForDevelopers(pEnd.ExceptionClass));
  Result:= False;
  if pEnd.Kind = teNamed then
    for var Name in pEnd.Names do
      if FShown.TryGetValue(Name, pShown) then
        Exit(True);
end;

procedure TTextWays.AddSecret(const pName: string);
begin
  FSecrets.AddOrSetValue(pName, True);
end;

procedure TTextWays.AddLoose(const pName: string; const pEnd: TTextEnd);
begin
  FLoose.Add(TPair<string, TTextEnd>.Create(pName, pEnd));
end;

{ A local name, or one IsCertain knows. }
function IsOneThing(const pName: string): Boolean;
begin
  Result:= pName.StartsWith('l:') or IsCertain([pName]);
end;

{ From the passwords back to everything that can come there. A name nobody can place is followed once: behind it lies half of the program. }
procedure TTextWays.FollowDoubts(const pWhy: string);
const
  MOST_ROUNDS = 8;
begin
  for var Way in FWays do
    for var One in Way.Value do
      if (FEnds.List[One].Kind = teHidden) and (FEnds.List[One].Why = pWhy) then
        FDoubts.AddOrSetValue(Way.Key, True);
  var Found:= TList<string>.Create;
  try
    for var Round:= 1 to MOST_ROUNDS do
    begin
      Found.Clear;
      var IsToSecret:= EndsToSecret;
      for var Way in FWays do
        if ((Round = 1) or IsOneThing(Way.Key)) and not FDoubts.ContainsKey(Way.Key) then
          for var One in Way.Value do
            if IsToSecret[One] then
            begin
              Found.Add(Way.Key);
              Break;
            end;
      for var Loose in FLoose do
        if ((Round = 1) or IsOneThing(Loose.Key)) and not FDoubts.ContainsKey(Loose.Key) and CanComeToSecret(Loose.Value) then
          Found.Add(Loose.Key);
      if Found.Count = 0 then
        Break;
      for var Name in Found do
        FDoubts.AddOrSetValue(Name, True);
    end;
  finally
    Found.Free;
  end;
end;

{ CanComeToSecret of each end, asked once for all names that have it. }
function TTextWays.EndsToSecret: TArray<Boolean>;
begin
  SetLength(Result, FEnds.Count);
  for var I:= 0 to FEnds.Count - 1 do
    Result[I]:= CanComeToSecret(FEnds.List[I]);
end;

function TTextWays.CanComeToSecret(const pEnd: TTextEnd): Boolean;
begin
  Result:= False;
  for var Name in pEnd.Names do
    if FDoubts.ContainsKey(Name) then
      Exit(True);
end;

procedure TTextWays.Rename(const pFind: TFindNames; const pWhy: string);
begin
  var Old:= FWays;
  var OldEnds:= FEnds.ToArray;
  FWays:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  FEnds.Clear;
  FEndNumbers.Clear;
  FNameNumbers.Clear;
  FPairs.Clear;
  try
    var NewNumbers: TArray<Integer>:= nil;
    SetLength(NewNumbers, Length(OldEnds));
    for var I:= 0 to High(OldEnds) do
      NewNumbers[I]:= NumberOf(OldEnds[I].Renamed(pFind));
    for var Way in Old do
    begin
      var Ends:= Way.Value.ToArray;
      for var I:= 0 to High(Ends) do
        Ends[I]:= NewNumbers[Ends[I]];
      for var Name in pFind(Way.Key) do
        AddNumbers(Name, Ends);
    end;
  finally
    Old.Free;
  end;
  for var Secret in FSecrets.Keys do
  begin
    var Names:= pFind(Secret);
    var IsKnown:= IsCertain(Names);
    for var Name in Names do
      if IsKnown then
        Add(Name, TTextEnd.Hidden(pWhy))
      else
        FDoubts.AddOrSetValue(Name, True);
  end;
  var Loose:= FLoose.ToArray;
  FLoose.Clear;
  for var One in Loose do
    for var Name in pFind(One.Key) do
      AddLoose(Name, One.Value.Renamed(pFind));
  FollowDoubts(pWhy);
end;

procedure TTextWays.Solve;
var
  Shown: TTextEnd;
begin
  var Steps:= 0;
  var IsShown: TArray<Boolean>:= nil;
  var ShownAs: TArray<TTextEnd>:= nil;
  SetLength(IsShown, FEnds.Count);
  SetLength(ShownAs, FEnds.Count);
  var Found:= TDictionary<string, TTextEnd>.Create;
  try
    repeat
      Inc(Steps);
      Found.Clear;
      for var I:= 0 to FEnds.Count - 1 do { once for all names that have this end; FShown stays as it is in a round }
        if not IsShown[I] then
          IsShown[I]:= ShownBy(FEnds.List[I], ShownAs[I]);
      for var Way in FWays do
        if not FShown.ContainsKey(Way.Key) then
          for var One in Way.Value do
            if IsShown[One] then
            begin
              Shown:= ShownAs[One];
              Shown.Steps:= Steps;
              Found.Add(Way.Key, Shown);
              Break;
            end;
      for var One in Found do { after the round: the steps stay the shortest way }
        FShown.Add(One.Key, One.Value);
    until Found.Count = 0;
  finally
    Found.Free;
  end;
end;

function TTextWays.IsHiddenOnce(const pEnd: TTextEnd; const pWhy: string): Boolean;
var
  Ends: TList<Integer>;
begin
  Result:= False;
  for var Name in pEnd.Names do
    if FWays.TryGetValue(Name, Ends) then
      for var One in Ends do
        if (FEnds.List[One].Kind = teHidden) and (FEnds.List[One].Why = pWhy) then
          Exit(True);
end;

function TTextWays.ComesTo(const pEnd: TTextEnd; const pWhy: string; pSteps: Integer): Boolean;
var
  Ends: TList<Integer>;
begin
  Result:= IsHiddenOnce(pEnd, pWhy);
  if Result or (pSteps <= 1) then
    Exit;
  for var Name in pEnd.Names do
    if FWays.TryGetValue(Name, Ends) then
      for var One in Ends do
        if ComesTo(FEnds.List[One], pWhy, pSteps - 1) then
          Exit(True);
end;

function TTextWays.HiddenEnd(const pName: string; pSeen: TDictionary<string, Boolean>; out pWhy: string): Boolean;
var
  Ends: TList<Integer>;
  Why: string;
begin
  pWhy:= '';
  if pSeen.ContainsKey(pName) then
    Exit(True); { a way back to itself says nothing new }
  pSeen.Add(pName, True);
  if not FWays.TryGetValue(pName, Ends) then
    Exit(False);
  for var Number in Ends do
  begin
    var One:= FEnds.List[Number];
    case One.Kind of
      teHidden: pWhy:= if pWhy = '' then One.Why else pWhy;
      teShown: pWhy:= if pWhy = '' then WHY_DEVELOPER else pWhy;
      teNamed:
        begin
          var Known:= False;
          for var Name in One.Names do
            if FWays.ContainsKey(Name) then
            begin
              if HiddenEnd(Name, pSeen, Why) then
              begin
                Known:= True;
                pWhy:= if pWhy = '' then Why else pWhy;
              end
              else if One.Why = '' then
                Exit(False);
            end;
          if not Known then
            if One.Why = '' then
              Exit(False)
            else
              pWhy:= if pWhy = '' then One.Why else pWhy;
        end;
    else
      Exit(False);
    end;
  end;
  Result:= True;
end;

function TTextWays.Final(const pEnd: TTextEnd): TTextEnd;
var
  Why: string;
begin
  if (pEnd.Kind in [teUnknown, teHidden]) or ShownBy(pEnd, Result) then
    Exit(if pEnd.Kind in [teUnknown, teHidden] then pEnd else Result);
  if pEnd.Kind = teShown then
    Exit(TTextEnd.Hidden('exception ' + WHY_DEVELOPER));
  Result:= if pEnd.Why = '' then TTextEnd.Unknown else TTextEnd.Hidden(pEnd.Why);
  var Seen:= TDictionary<string, Boolean>.Create;
  try
    for var Name in pEnd.Names do
      if FWays.ContainsKey(Name) then
      begin
        if not HiddenEnd(Name, Seen, Why) then
        begin
          if pEnd.Why = '' then
            Exit(TTextEnd.Unknown);
        end
        else if Why <> '' then
          Result:= TTextEnd.Hidden(Why);
      end;
  finally
    Seen.Free;
  end;
end;

end.
