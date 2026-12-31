unit uMicThreadStorage;

{ Written once by drag-lint (repo gen-orm / gen-dataservice --base-units on) and kept when it exists: change it freely.
  The connection holder the generated data services work on. }

interface

uses
  FireDAC.Comp.Client;

type
  /// <summary>The database connection a data service works on, with one transaction to read and one to write.</summary>
  IThreadStorage = interface
    ['{9A2D3F64-7B58-4D1E-B0F2-C4E61A5D7B38}']
    /// <summary>The connection.</summary>
    /// <returns>Not nil; the storage or its creator owns it.</returns>
    function GetDataBase: TFDConnection;
    /// <summary>The transaction of Load.</summary>
    /// <returns>Not nil.</returns>
    function GetTransaction: TFDTransaction;
    /// <summary>The transaction of Save.</summary>
    /// <returns>Not nil.</returns>
    function GetUpdateTransaction: TFDTransaction;
    /// <summary>The connection.</summary>
    property DataBase: TFDConnection read GetDataBase;
    /// <summary>The transaction of Load.</summary>
    property Transaction: TFDTransaction read GetTransaction;
    /// <summary>The transaction of Save.</summary>
    property UpdateTransaction: TFDTransaction read GetUpdateTransaction;
  end;

  /// <summary>One connection with its two transactions: give one instance to every data service of a thread.</summary>
  /// <remarks>The connection is the caller's and must live longer. Not thread-safe: one connection and one storage per
  /// thread.</remarks>
  TMicThreadStorage = class(TInterfacedObject, IThreadStorage)
  strict private
    FDataBase: TFDConnection;
    FTransaction: TFDTransaction;
    FUpdateTransaction: TFDTransaction;
  public
    /// <summary>A storage on an existing connection.</summary>
    /// <param name="pDataBase">The connection, open or not; not owned. Its isolation is set to read committed, so that a Load
    /// sees what was saved before.</param>
    constructor Create(pDataBase: TFDConnection);
    /// <summary>Frees the transactions; the connection stays.</summary>
    destructor Destroy; override;
    /// <summary>The connection.</summary>
    /// <returns>The one Create was given.</returns>
    function GetDataBase: TFDConnection;
    /// <summary>The transaction of Load.</summary>
    /// <returns>The transaction, owned by the storage.</returns>
    function GetTransaction: TFDTransaction;
    /// <summary>The transaction of Save.</summary>
    /// <returns>The transaction, owned by the storage.</returns>
    function GetUpdateTransaction: TFDTransaction;
  end;

implementation

uses
  FireDAC.Stan.Option;

{ AutoStart is off: the data service starts and ends the transaction. One FireDAC started on its own would turn the
  Commit of a Save into the release of a savepoint }
function NewTransaction(pDataBase: TFDConnection): TFDTransaction;
begin
  Result:= TFDTransaction.Create(nil);
  Result.Connection:= pDataBase;
  Result.Options.AutoStart:= False;
end;

constructor TMicThreadStorage.Create(pDataBase: TFDConnection);
begin
  inherited Create;
  FDataBase:= pDataBase;
  { FireDAC begins a transaction of the connection when a Load is prepared: a snapshot of that moment (the Firebird default)
    would hide every row saved later }
  FDataBase.TxOptions.Isolation:= xiReadCommitted;
  FTransaction:= NewTransaction(pDataBase);
  FUpdateTransaction:= NewTransaction(pDataBase);
end;

destructor TMicThreadStorage.Destroy;
begin
  FUpdateTransaction.Free;
  FTransaction.Free;
  inherited Destroy;
end;

function TMicThreadStorage.GetDataBase: TFDConnection;
begin
  Result:= FDataBase;
end;

function TMicThreadStorage.GetTransaction: TFDTransaction;
begin
  Result:= FTransaction;
end;

function TMicThreadStorage.GetUpdateTransaction: TFDTransaction;
begin
  Result:= FUpdateTransaction;
end;

end.
