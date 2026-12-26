unit DRagLint.Sql.StoppableFunctions;

/// <summary>instr, replace, trim, ltrim and rtrim of SQLite, in a form that a time limit can stop.</summary>
/// <remarks>The progress handler of SQLite runs between the steps of a query, never inside a function. The five functions here
/// compare every place of one text with a second text, so one call on two long texts takes minutes (trim of 50,000 characters
/// with a set of 50,000: 5 seconds). The ones of this unit give the same answers and ask for the time while they work.</remarks>

interface

uses
  System.SysUtils,
  FireDAC.Phys.SQLiteCli,
  FireDAC.Phys.SQLiteWrapper;

type
  /// <summary>Puts the five functions in place of the built-in ones, on one connection.</summary>
  /// <remarks>It must live as long as the connection runs statements: SQLite calls into it. Not thread-safe.</remarks>
  TStoppableSqlFunctions = class
  private
    type
      { The bytes of one argument: UTF-8, owned by SQLite, valid during the call. }
      TBytesOf = record
        Data: PByte;
        Size: Integer;
      end;
  strict private
    FExpired: TFunc<Boolean>;
    FWork   : Integer; { compared bytes since the clock was read }
    FValueText   : function(pValue: psqlite3_value): PByte; cdecl;
    FValueBlob   : function(pValue: psqlite3_value): PByte; cdecl;
    FValueBytes  : function(pValue: psqlite3_value): Integer; cdecl;
    FValueType   : function(pValue: psqlite3_value): Integer; cdecl;
    FResultText  : procedure(pContext: psqlite3_context; pText: PByte; pSize: Integer; pFree: Pointer); cdecl;
    FResultInt   : procedure(pContext: psqlite3_context; pNumber: Integer); cdecl;
    FResultValue : procedure(pContext: psqlite3_context; pValue: psqlite3_value); cdecl;
    FResultError : procedure(pContext: psqlite3_context; pCode: Integer); cdecl;
    procedure Spend(pBytes: Integer);
    function TextOf(pValue: psqlite3_value; out pText: TBytesOf): Boolean;
    function Find(const pIn, pWhat: TBytesOf; pFrom: Integer): Integer;
    procedure Give(pContext: psqlite3_context; pText: PByte; pSize: Integer);
  private
    FMaxBytes: Integer;
    procedure Instr(pContext: psqlite3_context; pArgs: ppsqlite3_value);
    procedure Replace(pContext: psqlite3_context; pArgs: ppsqlite3_value);
    procedure Trim(pContext: psqlite3_context; pCount: Integer; pArgs: ppsqlite3_value; pLeft, pRight: Boolean);
    procedure Failed(pContext: psqlite3_context; pCode: Integer);
  public
    /// <summary>Installs the functions.</summary>
    /// <param name="pDatabase">The open connection.</param>
    /// <param name="pMaxBytes">The longest value replace may build.</param>
    /// <param name="pExpired">Asked while a function works; True ends the statement with SQLITE_INTERRUPT.</param>
    /// <exception cref="ENotSupportedException">The SQLite library lacks a function this needs; the built-in ones stay, so the caller must not run a foreign text.</exception>
    constructor Create(pDatabase: TSQLiteDatabase; pMaxBytes: Integer; const pExpired: TFunc<Boolean>);
  end;

implementation

uses
  Winapi.Windows;

const
  FIREDAC_INSTR_MIN = 3; { arguments of the forms FireDAC adds }
  FIREDAC_INSTR_MAX = 4;
  WORK_PER_LOOK = 1_000_000; { compared bytes between two looks at the clock: well below a millisecond }
  { UTF-8: a byte 10xxxxxx continues a character }
  CONTINUE_MASK = $C0;
  CONTINUE_BITS = $80;

var
  { the same address in every connection of the process }
  GUserData: function(pContext: psqlite3_context): Pointer; cdecl;

type
  { Ends the work of one call; it never leaves the callbacks. }
  ESqlCallStopped = class(Exception)
    Code: Integer;
    constructor Create(pCode: Integer);
  end;

constructor ESqlCallStopped.Create(pCode: Integer);
begin
  inherited Create('');
  Code:= pCode;
end;

function ArgumentAt(pArgs: ppsqlite3_value; pIndex: Integer): psqlite3_value; inline;
begin
  Inc(pArgs, pIndex);
  Result:= pArgs^;
end;

function Continues(pByte: Byte): Boolean; inline;
begin
  Result:= pByte and CONTINUE_MASK = CONTINUE_BITS;
end;

{ An exception must not run through the C code of SQLite. }
procedure Guarded(pContext: psqlite3_context; const pWork: TProc<TStoppableSqlFunctions>);
begin
  var Functions: TStoppableSqlFunctions:= TStoppableSqlFunctions(GUserData(pContext));
  try
    pWork(Functions);
  except  // dl:ok try-except-swallowed@5704 -- REVIEWED 2026-12-25 QRULE29-B: the error is handed to SQLite as the result of the call; an exception must not run through its C code
    on E: ESqlCallStopped do Functions.Failed(pContext, E.Code);
    on E: EOutOfMemory do Functions.Failed(pContext, SQLITE_NOMEM);
    on E: Exception do Functions.Failed(pContext, SQLITE_ERROR);
  end;
end;

procedure InstrCall(pContext: psqlite3_context; pCount: Integer; pArgs: ppsqlite3_value); cdecl;
begin
  Guarded(pContext, procedure(pFunctions: TStoppableSqlFunctions) begin pFunctions.Instr(pContext, pArgs); end);
end;

procedure ReplaceCall(pContext: psqlite3_context; pCount: Integer; pArgs: ppsqlite3_value); cdecl;
begin
  Guarded(pContext, procedure(pFunctions: TStoppableSqlFunctions) begin pFunctions.Replace(pContext, pArgs); end);
end;

procedure TrimCall(pContext: psqlite3_context; pCount: Integer; pArgs: ppsqlite3_value); cdecl;
begin
  Guarded(pContext, procedure(pFunctions: TStoppableSqlFunctions) begin pFunctions.Trim(pContext, pCount, pArgs, {pLeft=}True, {pRight=}True); end);
end;

procedure LeftTrimCall(pContext: psqlite3_context; pCount: Integer; pArgs: ppsqlite3_value); cdecl;
begin
  Guarded(pContext, procedure(pFunctions: TStoppableSqlFunctions) begin pFunctions.Trim(pContext, pCount, pArgs, {pLeft=}True, {pRight=}False); end);
end;

procedure RightTrimCall(pContext: psqlite3_context; pCount: Integer; pArgs: ppsqlite3_value); cdecl;
begin
  Guarded(pContext, procedure(pFunctions: TStoppableSqlFunctions) begin pFunctions.Trim(pContext, pCount, pArgs, {pLeft=}False, {pRight=}True); end);
end;

constructor TStoppableSqlFunctions.Create(pDatabase: TSQLiteDatabase; pMaxBytes: Integer; const pExpired: TFunc<Boolean>);

  { The names are asked from the library itself: FireDAC binds the UTF-16 forms, and the texts of an index are UTF-8. }
  function Address(const pName: string): Pointer;
  begin
    Result:= GetProcAddress(pDatabase.Lib.hDLL, PChar(pName));
    if Result = nil then raise ENotSupportedException.CreateFmt('the SQLite library has no %s', [pName]);
  end;

type
  TCreateFunction = function(pDb: psqlite3; pName: PAnsiChar; pCount, pEncoding: Integer; pUser: Pointer; pCall: Tsqlite3_func_callback;
    pStep, pFinal: Pointer): Integer; cdecl;
var
  CreateFunction: TCreateFunction;

  procedure Install(const pName: AnsiString; pCount: Integer; pCall: Tsqlite3_func_callback);
  begin
    if CreateFunction(pDatabase.Handle, PAnsiChar(pName), pCount, SQLITE_UTF8 or SQLITE_DETERMINISTIC, Self, pCall, nil, nil) <> SQLITE_OK then
      raise ENotSupportedException.CreateFmt('SQLite does not take the function %s', [string(pName)]);
  end;

begin
  inherited Create;
  FExpired := pExpired;
  FMaxBytes:= pMaxBytes;
  @GUserData   := Address('sqlite3_user_data');
  @FValueText  := Address('sqlite3_value_text');
  @FValueBlob  := Address('sqlite3_value_blob');
  @FValueBytes := Address('sqlite3_value_bytes');
  @FValueType  := Address('sqlite3_value_type');
  @FResultText := Address('sqlite3_result_text');
  @FResultInt  := Address('sqlite3_result_int');
  @FResultValue:= Address('sqlite3_result_value');
  @FResultError:= Address('sqlite3_result_error_code');
  @CreateFunction:= Address('sqlite3_create_function');
  { FireDAC adds an instr with 3 and with 4 arguments of its own, for each encoding, and nothing stops those }
  for var Count: Integer:= FIREDAC_INSTR_MIN to FIREDAC_INSTR_MAX do
    for var Encoding: Integer in [SQLITE_UTF8, SQLITE_UTF16LE, SQLITE_UTF16BE] do
      if CreateFunction(pDatabase.Handle, 'instr', Count, Encoding, nil, nil, nil, nil) <> SQLITE_OK then
        raise ENotSupportedException.Create('SQLite does not take the function instr back');
  Install('instr', 2, InstrCall);
  Install('replace', 3, ReplaceCall);
  for var Count: Integer:= 1 to 2 do
  begin
    Install('trim', Count, TrimCall);
    Install('ltrim', Count, LeftTrimCall);
    Install('rtrim', Count, RightTrimCall);
  end;
end;

procedure TStoppableSqlFunctions.Failed(pContext: psqlite3_context; pCode: Integer);
begin
  FResultError(pContext, pCode);
end;

procedure TStoppableSqlFunctions.Spend(pBytes: Integer);
begin
  Inc(FWork, pBytes);
  if FWork < WORK_PER_LOOK then Exit;
  FWork:= 0;
  if FExpired() then raise ESqlCallStopped.Create(SQLITE_INTERRUPT);
end;

{ False for NULL. sqlite3_value_text must come before sqlite3_value_bytes: it may convert. }
function TStoppableSqlFunctions.TextOf(pValue: psqlite3_value; out pText: TBytesOf): Boolean;
begin
  pText.Data:= FValueText(pValue);
  pText.Size:= FValueBytes(pValue);
  Result:= pText.Data <> nil;
end;

{ The offset of pWhat in pIn at or behind pFrom; -1 = not there. An empty pWhat is at pFrom. }
function TStoppableSqlFunctions.Find(const pIn, pWhat: TBytesOf; pFrom: Integer): Integer;
begin
  if pWhat.Size = 0 then Exit(pFrom);
  for var At: Integer:= pFrom to pIn.Size - pWhat.Size do
    if pIn.Data[At] <> pWhat.Data[0] then Spend(1)
    else
    begin
      Spend(pWhat.Size);
      if CompareMem(pIn.Data + At, pWhat.Data, pWhat.Size) then Exit(At);
    end;
  Result:= -1;
end;

procedure TStoppableSqlFunctions.Give(pContext: psqlite3_context; pText: PByte; pSize: Integer);
const
  EMPTY: Byte = 0;
begin
  if pSize = 0 then FResultText(pContext, @EMPTY, 0, Pointer(-1))
  else FResultText(pContext, pText, pSize, Pointer(-1)); { -1 = SQLITE_TRANSIENT: SQLite makes its copy }
end;

procedure TStoppableSqlFunctions.Instr(pContext: psqlite3_context; pArgs: ppsqlite3_value);
begin
  var Text, What: TBytesOf;
  var First: psqlite3_value:= ArgumentAt(pArgs, 0);
  var Second: psqlite3_value:= ArgumentAt(pArgs, 1);
  if (FValueType(First) = SQLITE_NULL) or (FValueType(Second) = SQLITE_NULL) then Exit; { the answer is NULL }
  var InBytes: Boolean:= (FValueType(First) = SQLITE_BLOB) and (FValueType(Second) = SQLITE_BLOB);
  if InBytes then
  begin
    Text.Data:= FValueBlob(First);
    Text.Size:= FValueBytes(First);
    What.Data:= FValueBlob(Second);
    What.Size:= FValueBytes(Second);
  end
  else if not TextOf(First, Text) or not TextOf(Second, What) then Exit;
  var At: Integer:= Find(Text, What, 0);
  var Place: Integer:= At + 1;
  if not InBytes then
    for var I: Integer:= 0 to At - 1 do
      if Continues(Text.Data[I]) then Dec(Place); { characters, not bytes }
  FResultInt(pContext, Place);
end;

procedure TStoppableSqlFunctions.Replace(pContext: psqlite3_context; pArgs: ppsqlite3_value);
begin
  var Text, What, By: TBytesOf;
  if not TextOf(ArgumentAt(pArgs, 0), Text) or not TextOf(ArgumentAt(pArgs, 1), What) then Exit;
  if What.Size = 0 then
  begin
    FResultValue(pContext, ArgumentAt(pArgs, 0));
    Exit;
  end;
  if not TextOf(ArgumentAt(pArgs, 2), By) then Exit;
  var Built: TBytes:= nil;
  SetLength(Built, Text.Size);
  var Size: Integer:= 0;

  var Add: TProc<PByte, Integer>:= procedure(pData: PByte; pSize: Integer)
    begin
      if pSize = 0 then Exit;
      if Size + pSize > FMaxBytes then raise ESqlCallStopped.Create(SQLITE_TOOBIG);
      if Size + pSize > Length(Built) then SetLength(Built, 2 * (Size + pSize));
      Spend(pSize);
      Move(pData^, Built[Size], pSize);
      Inc(Size, pSize);
    end;

  var From: Integer:= 0;
  repeat
    var At: Integer:= Find(Text, What, From);
    if At < 0 then Break;
    Add(Text.Data + From, At - From);
    Add(By.Data, By.Size);
    From:= At + What.Size;
  until False;
  Add(Text.Data + From, Text.Size - From);
  Give(pContext, PByte(Built), Size);
end;

procedure TStoppableSqlFunctions.Trim(pContext: psqlite3_context; pCount: Integer; pArgs: ppsqlite3_value; pLeft, pRight: Boolean);
const
  BLANK: Byte = Ord(' ');
begin
  var Text, Chars: TBytesOf;
  if not TextOf(ArgumentAt(pArgs, 0), Text) then Exit;
  if pCount > 1 then
  begin
    if not TextOf(ArgumentAt(pArgs, 1), Chars) then Exit;
  end
  else
  begin
    Chars.Data:= @BLANK;
    Chars.Size:= 1;
  end;

  { the size of the character of the set that the text begins (or ends) with; 0 = none }
  var SizeAtEnd: TFunc<Boolean, Integer>:= function(pAtStart: Boolean): Integer
    begin
      var At: Integer:= 0;
      while At < Chars.Size do
      begin
        var Size: Integer:= 1;
        while (At + Size < Chars.Size) and Continues(Chars.Data[At + Size]) do Inc(Size);
        Spend(Size);
        if (Size <= Text.Size) and CompareMem(if pAtStart then Text.Data else Text.Data + Text.Size - Size, Chars.Data + At, Size) then Exit(Size);
        Inc(At, Size);
      end;
      Result:= 0;
    end;

  while pLeft and (Text.Size > 0) do
  begin
    var Size: Integer:= SizeAtEnd({pAtStart=}True);
    if Size = 0 then Break;
    Inc(Text.Data, Size);
    Dec(Text.Size, Size);
  end;
  while pRight and (Text.Size > 0) do
  begin
    var Size: Integer:= SizeAtEnd({pAtStart=}False);
    if Size = 0 then Break;
    Dec(Text.Size, Size);
  end;
  Give(pContext, Text.Data, Text.Size);
end;

end.