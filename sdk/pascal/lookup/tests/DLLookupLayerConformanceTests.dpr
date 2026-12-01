program DLLookupLayerConformanceTests;

{ drag-lint SDK (1.63, LK-IFACE): self-test of the lookup layer SDK. Checks the registration functions of
  DLLookupLayerIntf, runs the conformance suite against TDLLookupLayerFake (every case must pass, strict), and runs
  it against deliberately broken layers: each one must make its named case FAIL (the positive controls that prove
  the suite can fail). Exit code = number of failed checks. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Comp.DataSet,
  DLLookupLayerIntf in '..\DLLookupLayerIntf.pas',
  DLLookupLayerFake in '..\DLLookupLayerFake.pas',
  DLLookupLayerConformance in '..\DLLookupLayerConformance.pas';

const
  TABLE_A = 'CUSTOMER';
  TABLE_B = 'COUNTRY';
  TABLE_UNKNOWN = 'NO_SUCH_TABLE';
  ROWS_A = 3;
  ROWS_B = 2;
  CASE_COUNT = 11; // LC01 .. LC11

type
  /// <summary>The wrong exception class the bdWrongException control raises instead of EDLLookupLayer.</summary>
  EWrongLookupError = class(Exception);

  TDefect = (bdClosed, bdNewInstance, bdCaseSensitive, bdSameForAll, bdNilForUnknown, bdWrongException,
    bdRefreshNoop, bdRefreshAllNoop, bdRefreshUnknownRaises, bdWritable, bdNoThreadCheck);

  // Wraps a conforming fake and breaks exactly one rule.
  TBrokenLayer = class(TInterfacedObject, IDLLookupLayer)
  private
    FInner: TDLLookupLayerFake;
    FInnerRef: IDLLookupLayer;
    FDefect: TDefect;
    FCopies: TObjectList<TFDMemTable>;
    function CopyOf(pSet: TDataSet): TDataSet;
  public
    constructor Create(pInner: TDLLookupLayerFake; pDefect: TDefect);
    destructor Destroy; override;
    function LookupTable(const pTable: string): TDataSet;
    procedure Refresh(const pTable: string = '');
  end;

var
  GFailed: Integer = 0;
  GPassed: Integer = 0;
  GNextKey: Integer = 1000;

procedure Check(pOk: Boolean; const pWhat: string);
begin
  if pOk then
  begin
    Inc(GPassed);
    Writeln('PASS ', pWhat);
  end
  else
  begin
    Inc(GFailed);
    Writeln('FAIL ', pWhat);
  end;
end;

constructor TBrokenLayer.Create(pInner: TDLLookupLayerFake; pDefect: TDefect);
begin
  inherited Create;
  FInner:= pInner;
  FInnerRef:= pInner;
  FDefect:= pDefect;
  FCopies:= TObjectList<TFDMemTable>.Create(True);
  if FDefect = bdNoThreadCheck then
    FInner.CheckThread:= False;
end;

destructor TBrokenLayer.Destroy;
begin
  FCopies.Free;
  inherited;
end;

function TBrokenLayer.CopyOf(pSet: TDataSet): TDataSet;
var
  Mem: TFDMemTable;
begin
  Mem:= TFDMemTable.Create(nil);
  FCopies.Add(Mem);
  Mem.CopyDataSet(pSet, [coStructure, coRestart, coAppend]);
  Result:= Mem;
end;

function TBrokenLayer.LookupTable(const pTable: string): TDataSet;
begin
  try
    Result:= FInner.LookupTable(if FDefect = bdSameForAll then TABLE_A else pTable);
  except
    on E: EDLLookupLayer do
    begin
      if FDefect = bdNilForUnknown then
        Exit(nil);
      if FDefect = bdWrongException then
        raise EWrongLookupError.Create(E.Message);
      raise;
    end;
  end;
  case FDefect of
    bdClosed: Result.Close;
    bdNewInstance: Result:= CopyOf(Result);
    bdCaseSensitive:
      if pTable <> UpperCase(pTable) then
        Result:= CopyOf(Result);
    bdWritable: (Result as TFDMemTable).UpdateOptions.ReadOnly:= False;
  else
    ; // the other defects do not touch the returned dataset
  end;
end;

procedure TBrokenLayer.Refresh(const pTable: string);
begin
  if FDefect = bdRefreshNoop then
    Exit;
  if (FDefect = bdRefreshAllNoop) and (pTable = '') then
    Exit;
  if (FDefect = bdRefreshUnknownRaises) and SameText(pTable, TABLE_UNKNOWN) then
    raise EDLLookupLayer.Create('Refresh: unknown table');
  FInner.Refresh(pTable);
end;

function NewFake: TDLLookupLayerFake;
var
  I: Integer;
begin
  Result:= TDLLookupLayerFake.Create;
  Result.DefineTable(TABLE_A, 'ID', 'NAME');
  Result.DefineTable(TABLE_B, 'ID', 'NAME');
  for I:= 1 to ROWS_A do
    Result.AddRow(TABLE_A, I, 'customer ' + IntToStr(I));
  for I:= 1 to ROWS_B do
    Result.AddRow(TABLE_B, I, 'country ' + IntToStr(I));
end;

function NewProbe(const pLayer: IDLLookupLayer; pFake: TDLLookupLayerFake; pWithSource: Boolean): TDLLookupConformanceProbe;
begin
  Result.Layer:= pLayer;
  Result.TableA:= TABLE_A;
  Result.RowsA:= ROWS_A;
  Result.TableB:= TABLE_B;
  Result.RowsB:= ROWS_B;
  Result.UnknownTable:= TABLE_UNKNOWN;
  Result.AddSourceRow:= nil;
  if pWithSource then
    Result.AddSourceRow:=
      procedure(pTable: string)
      begin
        Inc(GNextKey);
        pFake.AddRow(pTable, GNextKey, 'added ' + IntToStr(GNextKey));
      end;
end;

function OutcomeOf(const pCases: TArray<TDLConformanceCase>; const pId: string): TDLConformanceOutcome;
var
  C: TDLConformanceCase;
begin
  for C in pCases do
    if C.Id = pId then
      Exit(C.Outcome);
  Result:= coSkip;
end;

procedure TestRegistration;
var
  Fake: IDLLookupLayer;
  Raised: Boolean;
begin
  SetDLLookupLayer(nil);
  Raised:= False;
  try
    DLLookupLayer;
  except
    on E: EDLLookupLayer do
      Raised:= True;
  end;
  Check(Raised, 'I01 DLLookupLayer raises EDLLookupLayer when nothing is registered');

  Fake:= NewFake;
  SetDLLookupLayer(Fake);
  Check(DLLookupLayer = Fake, 'I02 DLLookupLayer returns the registered implementation');

  SetDLLookupLayer(nil);
  Raised:= False;
  try
    DLLookupLayer;
  except
    on E: EDLLookupLayer do
      Raised:= True;
  end;
  Check(Raised, 'I03 SetDLLookupLayer(nil) unregisters');
end;

procedure TestFakeConforms;
var
  Fake: TDLLookupLayerFake;
  Layer: IDLLookupLayer;
  Cases: TArray<TDLConformanceCase>;
  C: TDLConformanceCase;
begin
  Fake:= NewFake;
  Layer:= Fake;
  Cases:= RunDLLookupLayerConformance(NewProbe(Layer, Fake, True));
  for C in Cases do
    Writeln('  ', DLConformanceLine(C));
  Check(Length(Cases) = CASE_COUNT, Format('F01 the suite runs 11 cases (ran %d)', [Length(Cases)]));
  Check(DLConformanceFailures(Cases, True) = 0, Format('F02 the fake passes every case, strict (%d failed)',
    [DLConformanceFailures(Cases, True)]));
end;

procedure TestFakeSpecifics;
var
  Fake: TDLLookupLayerFake;
  Layer: IDLLookupLayer;
  Raised: Boolean;
  Before: Integer;
begin
  Fake:= NewFake;
  Layer:= Fake;
  Layer.LookupTable(TABLE_A);
  Before:= Fake.Requests;
  Layer.LookupTable(TABLE_A);
  Check((Before = 1) and (Fake.Requests = 1), Format('F03 a second LookupTable does not copy again (%d, %d)',
    [Before, Fake.Requests]));
  Layer.Refresh(TABLE_A);
  Check(Fake.Requests = 2, Format('F04 Refresh(T) copies once (%d)', [Fake.Requests]));
  Layer.Refresh(TABLE_B);
  Check(Fake.Requests = 2, Format('F05 Refresh of a table not served yet copies nothing (%d)', [Fake.Requests]));

  Raised:= False;
  try
    Fake.DefineTable(TABLE_A, 'ID', 'NAME');
  except
    on E: EDLLookupLayer do
      Raised:= True;
  end;
  Check(Raised, 'F06 DefineTable of a defined table raises EDLLookupLayer');

  Raised:= False;
  try
    Fake.AddRow(TABLE_UNKNOWN, 1, 'x');
  except
    on E: EDLLookupLayer do
      Raised:= True;
  end;
  Check(Raised, 'F07 AddRow on an undefined table raises EDLLookupLayer');

  Check((Fake.SourceTable(TABLE_A) <> nil) and (Fake.SourceTable(TABLE_A) <> Layer.LookupTable(TABLE_A)),
    'F08 SourceTable is the source store, not the served dataset');
end;

procedure TestPositiveControls;
const
  TARGET: array[TDefect] of string = ('LC01', 'LC02', 'LC03', 'LC04', 'LC05', 'LC05', 'LC07', 'LC08', 'LC09',
    'LC10', 'LC11');
  NAMES: array[TDefect] of string = ('closed dataset', 'new instance per call', 'case-sensitive names',
    'one dataset for every table', 'nil for an unknown table', 'wrong exception class', 'Refresh does nothing',
    'Refresh('''') does nothing', 'Refresh of an unknown table raises', 'writable dataset', 'no thread check');
var
  D: TDefect;
  Fake: TDLLookupLayerFake;
  Layer: IDLLookupLayer;
  Cases: TArray<TDLConformanceCase>;
begin
  for D:= Low(TDefect) to High(TDefect) do
  begin
    Fake:= NewFake;
    Layer:= TBrokenLayer.Create(Fake, D);
    Cases:= RunDLLookupLayerConformance(NewProbe(Layer, Fake, True));
    Check(OutcomeOf(Cases, TARGET[D]) = coFail, Format('P%.2d control "%s" makes %s fail', [Ord(D) + 1, NAMES[D],
      TARGET[D]]));
    Layer:= nil;
  end;

  Fake:= NewFake;
  Layer:= Fake;
  Cases:= RunDLLookupLayerConformance(NewProbe(Layer, Fake, False));
  Check((OutcomeOf(Cases, 'LC07') = coSkip) and (OutcomeOf(Cases, 'LC08') = coSkip),
    'P12 no AddSourceRow: LC07 and LC08 are skipped, not passed');
end;

begin
  try
    TestRegistration;
    TestFakeConforms;
    TestFakeSpecifics;
    TestPositiveControls;
  except
    on E: Exception do
    begin
      Inc(GFailed);
      Writeln('FAIL unexpected ', E.ClassName, ': ', E.Message);
    end;
  end;
  Writeln(Format('RESULT: %d passed, %d failed', [GPassed, GFailed]));
  ExitCode:= GFailed;
end.
