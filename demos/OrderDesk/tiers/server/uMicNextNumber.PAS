unit uMicNextNumber;

{ Written by drag-lint (repo gen-orm / gen-dataservice / update-orm) when a generated unit uses it, and kept when it exists.
  Where a new row gets its number from. Firebird keeps the sequence of an identity column under a name of its own (RDB$1), another one
  in every database, so it is looked up. }

interface

uses
  uMicThreadStorage;

/// <summary>Draws the next number of a sequence.</summary>
/// <param name="pThreadStorage">The connection. An active transaction of it is used; without one Transaction is started and committed.</param>
/// <param name="pSequence">The sequence as SQL writes it, with its quotes when it needs them.</param>
/// <returns>The number. A rollback does not take it back, so a number can stay unused.</returns>
function NextSequence(const pThreadStorage: IThreadStorage; const pSequence: string): Int64;

/// <summary>A number for an INTEGER or SMALLINT column.</summary>
/// <param name="pNumber">The number of NextSequence or NextIdentity.</param>
/// <returns>The same number.</returns>
/// <exception cref="EDatabaseError">The sequence has passed the largest Integer.</exception>
function NumberAsInteger(pNumber: Int64): Integer;

/// <summary>Draws the next number of an identity column from the sequence Firebird itself uses for it, with the step of the column.</summary>
/// <param name="pThreadStorage">As NextSequence.</param>
/// <param name="pTable">The table, spelled as in the database.</param>
/// <param name="pColumn">The identity column, spelled as in the database.</param>
/// <returns>As NextSequence.</returns>
/// <exception cref="EDatabaseError">pColumn is no identity column of pTable.</exception>
function NextIdentity(const pThreadStorage: IThreadStorage; const pTable, pColumn: string): Int64;

/// <summary>The number a client asks for with GEN=... (cmdNextID).</summary>
/// <param name="pThreadStorage">As NextSequence.</param>
/// <param name="pRequest">The text behind GEN=: a sequence, or TABLE.COLUMN of an identity column, spelled as in the database. Letters, digits,
/// _ and $ only, because a sequence becomes part of the statement.</param>
/// <returns>As NextSequence.</returns>
/// <exception cref="EDatabaseError">Another character, more than one dot, nothing before or behind it, or no identity column.</exception>
function RequestedNumber(const pThreadStorage: IThreadStorage; const pRequest: string): Int64;

/// <summary>The payload of rspOK to cmdSave. The client sends a new row with the key 0, Save draws the key, and the client needs it.</summary>
/// <param name="pKeyBefore">The key as the client sent it, read before Save.</param>
/// <param name="pKeyAfter">The key after a successful Save.</param>
/// <returns>pKeyAfter as 8 bytes, as cmdNextID answers; nil (the reply without a payload) when the client sent a key.</returns>
function NewKeyReply(pKeyBefore, pKeyAfter: Int64): TArray<Byte>;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  Data.DB,
  FireDAC.Comp.Client;

const
  SQL_SEQUENCE = 'SELECT TRIM(RDB$GENERATOR_NAME) FROM RDB$RELATION_FIELDS WHERE RDB$RELATION_NAME = :T AND RDB$FIELD_NAME = :C';
  SQL_NEXT = 'SELECT NEXT VALUE FOR %s FROM RDB$DATABASE';

type
  TNumberSource = reference to function(pQuery: TFDQuery): Int64;

function InTransaction(const pThreadStorage: IThreadStorage; const pSource: TNumberSource): Int64;
begin
  var Work: TFDTransaction:= if pThreadStorage.UpdateTransaction.Active then pThreadStorage.UpdateTransaction else pThreadStorage.Transaction;
  var Started: Boolean:= not Work.Active;
  if Started then
    Work.StartTransaction;
  try
    var Query: TFDQuery:= TFDQuery.Create(nil);
    try
      Query.Connection:= pThreadStorage.DataBase;
      Query.Transaction:= Work;
      Result:= pSource(Query);
    finally
      Query.Free;
    end;
  finally
    if Started then
      Work.Commit;
  end;
end;

function DrawNumber(pQuery: TFDQuery; const pSequence: string): Int64;
begin
  pQuery.SQL.Text:= Format(SQL_NEXT, [pSequence]);
  pQuery.Open;
  Result:= pQuery.Fields[0].AsLargeInt;
  pQuery.Close;
end;

function NextSequence(const pThreadStorage: IThreadStorage; const pSequence: string): Int64;
begin
  Result:= InTransaction(pThreadStorage, function(pQuery: TFDQuery): Int64
    begin
      Result:= DrawNumber(pQuery, pSequence);
    end);
end;

function NumberAsInteger(pNumber: Int64): Integer;
begin
  if pNumber > MaxInt then
    raise EDatabaseError.CreateFmt('The next number %d is too large for an INTEGER column', [pNumber]);
  Result:= Integer(pNumber);
end;

function NextIdentity(const pThreadStorage: IThreadStorage; const pTable, pColumn: string): Int64;
begin
  Result:= InTransaction(pThreadStorage, function(pQuery: TFDQuery): Int64
    begin
      pQuery.Open(SQL_SEQUENCE, [pTable, pColumn], [ftWideString, ftWideString]);
      var Sequence: string:= pQuery.Fields[0].AsString;
      pQuery.Close;
      if Sequence = '' then
        raise EDatabaseError.CreateFmt('%s.%s is no identity column of this database', [pTable, pColumn]);
      Result:= DrawNumber(pQuery, '"' + Sequence + '"');
    end);
end;

function RequestedNumber(const pThreadStorage: IThreadStorage; const pRequest: string): Int64;
const
  NAME = '[A-Za-z0-9_$]+';
begin
  if not TRegEx.IsMatch(pRequest, '\A' + NAME + '(\.' + NAME + ')?\z') then
    raise EDatabaseError.CreateFmt('"%s" is neither a sequence nor TABLE.COLUMN', [pRequest]);
  var Parts: TArray<string>:= pRequest.Split(['.']);
  Result:= if Length(Parts) = 1 then NextSequence(pThreadStorage, pRequest) else NextIdentity(pThreadStorage, Parts[0], Parts[1]);
end;

function NewKeyReply(pKeyBefore, pKeyAfter: Int64): TArray<Byte>;
begin
  Result:= nil;
  if pKeyBefore <> 0 then
    Exit;
  SetLength(Result, SizeOf(pKeyAfter));
  Move(pKeyAfter, Result[0], SizeOf(pKeyAfter));
end;

end.
