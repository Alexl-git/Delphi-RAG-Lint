unit DLLookupLayerFake;

{ drag-lint SDK (1.63, LK-IFACE): an in-memory IDLLookupLayer for tests. A SOURCE store stands in for the server;
  LookupTable copies a source table into a served, read-only TFDMemTable, Refresh copies it again into the same
  instance. It passes every case of DLLookupLayerConformance, required and recommended. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Comp.Client,
  DLLookupLayerIntf;

type
  /// <summary>In-memory lookup layer: a reference implementation of IDLLookupLayer for tests and for implementers
  /// who want to see the contract in code.</summary>
  /// <remarks>Main thread only, enforced: LookupTable and Refresh raise EDLLookupLayer off the main thread unless
  /// CheckThread is False. Owns every source and served dataset; a served dataset lives until the layer is
  /// destroyed. Table names are case-insensitive (upper-cased and trimmed).</remarks>
  TDLLookupLayerFake = class(TInterfacedObject, IDLLookupLayer)
  private
    FSource: TObjectDictionary<string, TFDMemTable>;
    FServed: TObjectDictionary<string, TFDMemTable>;
    FRequests: Integer;
    FCheckThread: Boolean;
    procedure EnsureMainThread(const pWhat: string);
    procedure CopyInto(pSource, pServed: TFDMemTable);
  public
    /// <summary>Constructor: creates an empty layer; no table is served until DefineTable.</summary>
    constructor Create;
    /// <summary>Frees every source and served dataset.</summary>
    destructor Destroy; override;

    /// <summary>Defines a source table with an integer key field and a string result field.</summary>
    /// <param name="pTable">Table name; case-insensitive.</param>
    /// <param name="pKeyField">Name of the ftInteger key field.</param>
    /// <param name="pResultField">Name of the ftString (100) result field.</param>
    /// <exception cref="EDLLookupLayer">Raised when pTable is already defined.</exception>
    procedure DefineTable(const pTable, pKeyField, pResultField: string);
    /// <summary>Appends one row to a SOURCE table; a served copy sees it after Refresh.</summary>
    /// <param name="pTable">A table defined by DefineTable.</param>
    /// <param name="pKey">Value of the key field.</param>
    /// <param name="pResult">Value of the result field.</param>
    /// <exception cref="EDLLookupLayer">Raised when pTable is not defined.</exception>
    procedure AddRow(const pTable: string; pKey: Integer; const pResult: string);
    /// <summary>The source dataset of a table, for a test that needs other fields or rows than DefineTable makes.</summary>
    /// <param name="pTable">A table defined by DefineTable.</param>
    /// <returns>The open source TFDMemTable; the layer owns it.</returns>
    /// <exception cref="EDLLookupLayer">Raised when pTable is not defined.</exception>
    function SourceTable(const pTable: string): TFDMemTable;

    /// <summary>The served dataset of one lookup table, copied from the source on the first call.</summary>
    /// <param name="pTable">Table name; case-insensitive.</param>
    /// <returns>An open read-only TFDMemTable with every source row; the same instance per table.</returns>
    /// <exception cref="EDLLookupLayer">Raised when pTable is not defined, or off the main thread.</exception>
    function LookupTable(const pTable: string): TDataSet;
    /// <summary>Copies the source again into the served instance of one table, or of every served table.</summary>
    /// <param name="pTable">Table name; '' = every table served so far; a table not served yet is ignored.</param>
    /// <exception cref="EDLLookupLayer">Raised off the main thread.</exception>
    procedure Refresh(const pTable: string = '');

    /// <summary>How many times a source table was copied (first loads plus refreshes).</summary>
    property Requests: Integer read FRequests;
    /// <summary>True (default) = enforce the main-thread rule; False only for a positive control that must break
    /// conformance case LC11.</summary>
    property CheckThread: Boolean read FCheckThread write FCheckThread;
  end;

implementation

uses
  System.Classes;

const
  RESULT_FIELD_SIZE = 100;

function KeyOf(const pTable: string): string;
begin
  Result:= UpperCase(Trim(pTable));
end;

constructor TDLLookupLayerFake.Create;
begin
  inherited Create;
  FSource:= TObjectDictionary<string, TFDMemTable>.Create([doOwnsValues]);
  FServed:= TObjectDictionary<string, TFDMemTable>.Create([doOwnsValues]);
  FCheckThread:= True;
end;

destructor TDLLookupLayerFake.Destroy;
begin
  FServed.Free;
  FSource.Free;
  inherited;
end;

procedure TDLLookupLayerFake.EnsureMainThread(const pWhat: string);
begin
  if FCheckThread and (TThread.CurrentThread.ThreadID <> MainThreadID) then
    raise EDLLookupLayer.CreateFmt('DLLookupLayer: %s called off the main thread', [pWhat]);
end;

procedure TDLLookupLayerFake.DefineTable(const pTable, pKeyField, pResultField: string);
var
  Mem: TFDMemTable;
begin
  if FSource.ContainsKey(KeyOf(pTable)) then
    raise EDLLookupLayer.CreateFmt('DLLookupLayer: table %s is already defined', [pTable]);
  Mem:= TFDMemTable.Create(nil);
  try
    Mem.FieldDefs.Add(pKeyField, ftInteger);
    Mem.FieldDefs.Add(pResultField, ftString, RESULT_FIELD_SIZE);
    Mem.CreateDataSet;
  except
    Mem.Free;
    raise;
  end;
  FSource.Add(KeyOf(pTable), Mem);
end;

procedure TDLLookupLayerFake.AddRow(const pTable: string; pKey: Integer; const pResult: string);
begin
  SourceTable(pTable).AppendRecord([pKey, pResult]);
end;

function TDLLookupLayerFake.SourceTable(const pTable: string): TFDMemTable;
begin
  if not FSource.TryGetValue(KeyOf(pTable), Result) then
    raise EDLLookupLayer.CreateFmt('DLLookupLayer: no lookup table %s', [pTable]);
end;

procedure TDLLookupLayerFake.CopyInto(pSource, pServed: TFDMemTable);
begin
  pServed.DisableControls;
  try
    pServed.Close; // FireDAC refuses a Data assignment to an open dataset; the instance stays the same
    pServed.Data:= pSource.Data; // a DatS copy: allowed although the served table is read-only
    pServed.Active:= True; // dl:ok dataset-open-without-close@2d27 -- REVIEWED 2026-12-01 LK-IFACE: an in-memory table with no server cursor; it stays open for the layer's lifetime by contract and is freed with the layer
  finally
    pServed.EnableControls;
  end;
  Inc(FRequests);
end;

function TDLLookupLayerFake.LookupTable(const pTable: string): TDataSet;
var
  Served: TFDMemTable;
begin
  EnsureMainThread('LookupTable');
  if not FServed.TryGetValue(KeyOf(pTable), Served) then
  begin
    Served:= TFDMemTable.Create(nil);
    try
      Served.UpdateOptions.ReadOnly:= True; // set while closed: FireDAC refuses the change on an open dataset
      CopyInto(SourceTable(pTable), Served);
    except
      Served.Free;
      raise;
    end;
    FServed.Add(KeyOf(pTable), Served);
  end;
  Result:= Served;
end;

procedure TDLLookupLayerFake.Refresh(const pTable: string);
var
  Served: TFDMemTable;
  Pair: TPair<string, TFDMemTable>;
begin
  EnsureMainThread('Refresh');
  if Trim(pTable) <> '' then
  begin
    if FServed.TryGetValue(KeyOf(pTable), Served) then
      CopyInto(SourceTable(pTable), Served);
    Exit;
  end;
  for Pair in FServed do
    CopyInto(SourceTable(Pair.Key), Pair.Value);
end;

end.