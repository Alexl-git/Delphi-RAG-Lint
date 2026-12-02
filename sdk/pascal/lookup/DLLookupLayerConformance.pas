unit DLLookupLayerConformance;

{ drag-lint SDK (1.63, LK-IFACE): the conformance suite for IDLLookupLayer. Any implementation -- the ORM3 one, a
  REST or DataSnap one, the in-memory fake of DLLookupLayerFake -- runs these cases through a probe that names two
  tables it serves, one table it does not, and a way to add a row on the source side. No test framework is needed:
  the suite returns one record per case and the caller prints or asserts them. }

interface

uses
  System.SysUtils,
  Data.DB,
  DLLookupLayerIntf;

type
  /// <summary>How binding a conformance case is.</summary>
  /// <remarks>clRequired = the contract of DLLookupLayerIntf as written; clRecommended = the conservative defaults
  /// of the 1.63 SDK (case-insensitive names, read-only datasets, the main-thread rule enforced, refresh of an
  /// unloaded table ignored) that the interface text does not state. A strict run counts both.</remarks>
  TDLConformanceLevel = (clRequired, clRecommended);

  /// <summary>The outcome of one conformance case.</summary>
  /// <remarks>coSkip = the probe gave no means to run the case (AddSourceRow is nil).</remarks>
  TDLConformanceOutcome = (coPass, coFail, coSkip);

  /// <summary>One conformance case and its outcome.</summary>
  TDLConformanceCase = record
    /// <summary>Stable case id, LC01 .. LC11; the wiki page lists what each one asserts.</summary>
    Id: string;
    /// <summary>One-line statement of the rule the case checks.</summary>
    Title: string;
    /// <summary>Required or recommended.</summary>
    Level: TDLConformanceLevel;
    /// <summary>Pass, fail or skip.</summary>
    Outcome: TDLConformanceOutcome;
    /// <summary>Why the case failed or was skipped; '' on a pass.</summary>
    Detail: string;
  end;

  /// <summary>What the suite needs to know about the implementation under test.</summary>
  /// <remarks>The caller owns every member. TableA and TableB must be distinct tables the layer serves, with RowsA /
  /// RowsB rows at the time the suite starts; UnknownTable must be a table the layer cannot serve.</remarks>
  TDLLookupConformanceProbe = record
    /// <summary>The implementation under test; must not be nil.</summary>
    Layer: IDLLookupLayer;
    /// <summary>A served table, spelled as the repository's DESTTABLE spells it (upper case by convention).</summary>
    TableA: string;
    /// <summary>Rows TableA holds at the start.</summary>
    RowsA: Integer;
    /// <summary>A second served table, distinct from TableA.</summary>
    TableB: string;
    /// <summary>Rows TableB holds at the start.</summary>
    RowsB: Integer;
    /// <summary>A table name the layer cannot serve.</summary>
    UnknownTable: string;
    /// <summary>Adds exactly one row to the named table on the SOURCE side (the server, the fake's source store);
    /// nil = the refresh cases LC07 and LC08 are skipped.</summary>
    AddSourceRow: TProc<string>;
  end;

/// <summary>Runs every conformance case against pProbe.Layer, in id order.</summary>
/// <param name="pProbe">The implementation under test and the facts about its data; see TDLLookupConformanceProbe.</param>
/// <returns>One record per case, LC01 .. LC11, in id order.</returns>
/// <exception cref="EArgumentException">Raised when pProbe.Layer is nil or the probe names fewer than two distinct
/// tables.</exception>
/// <remarks>Main thread only. The suite changes the source through AddSourceRow (RowsA grows by 2, RowsB by 1) and
/// calls Refresh; LC11 calls LookupTable once from a worker thread with TableA already loaded. Run it on test data,
/// never on a live server.</remarks>
function RunDLLookupLayerConformance(const pProbe: TDLLookupConformanceProbe): TArray<TDLConformanceCase>;

/// <summary>Counts the failed cases.</summary>
/// <param name="pCases">The result of RunDLLookupLayerConformance.</param>
/// <param name="pStrict">False = count required cases only; True = count recommended cases too.</param>
/// <returns>The number of failed cases at the chosen strictness.</returns>
function DLConformanceFailures(const pCases: TArray<TDLConformanceCase>; pStrict: Boolean): Integer;

/// <summary>One line per case for a console or a log: outcome, id, level, title and detail.</summary>
/// <param name="pCase">The case to format.</param>
/// <returns>For example "FAIL LC05 required  unknown table raises EDLLookupLayer -- returned nil".</returns>
function DLConformanceLine(const pCase: TDLConformanceCase): string;

implementation

uses
  System.Classes;

const
  OUTCOME_TEXT: array[TDLConformanceOutcome] of string = ('PASS', 'FAIL', 'SKIP');
  LEVEL_TEXT: array[TDLConformanceLevel] of string = ('required   ', 'recommended');

type
  // Calls LookupTable once off the main thread and records what was raised.
  TOffThreadCall = class(TThread)
  private
    FLayer: IDLLookupLayer;
    FTable: string;
    FRaisedClass: ExceptClass;
  protected
    procedure Execute; override;
  public
    constructor Create(const pLayer: IDLLookupLayer; const pTable: string);
    property RaisedClass: ExceptClass read FRaisedClass;
  end;

constructor TOffThreadCall.Create(const pLayer: IDLLookupLayer; const pTable: string);
begin
  inherited Create(True);
  FreeOnTerminate:= False;
  FLayer:= pLayer;
  FTable:= pTable;
end;

procedure TOffThreadCall.Execute;
begin
  FRaisedClass:= nil;
  try
    FLayer.LookupTable(FTable);
  except  // dl:ok try-except-swallowed@c77e -- REVIEWED 2026-12-01 LK-IFACE: the exception class IS the result; LC11 reads it after WaitFor
    on E: Exception do
      FRaisedClass:= ExceptClass(E.ClassType);
  end;
end;

function NewCase(const pId, pTitle: string; pLevel: TDLConformanceLevel): TDLConformanceCase;
begin
  Result.Id:= pId;
  Result.Title:= pTitle;
  Result.Level:= pLevel;
  Result.Outcome:= coPass;
  Result.Detail:= '';
end;

procedure Fail(var pCase: TDLConformanceCase; const pDetail: string);
begin
  if pCase.Outcome = coPass then
  begin
    pCase.Outcome:= coFail;
    pCase.Detail:= pDetail;
  end;
end;

// Checks that pSet is an open dataset with pRows rows; records the first failure on pCase.
procedure CheckOpenRows(var pCase: TDLConformanceCase; pSet: TDataSet; pRows: Integer; const pWhat: string);
begin
  if pSet = nil then
    Fail(pCase, pWhat + ': returned nil')
  else if not pSet.Active then
    Fail(pCase, pWhat + ': the dataset is not open')
  else if pSet.RecordCount <> pRows then
    Fail(pCase, Format('%s: %d rows, expected %d', [pWhat, pSet.RecordCount, pRows]));
end;

// Calls LookupTable(pTable) and returns the class it raised, or nil and the dataset.
function TryLookup(const pLayer: IDLLookupLayer; const pTable: string; out pSet: TDataSet): ExceptClass;
begin
  Result:= nil;
  pSet:= nil;
  try
    pSet:= pLayer.LookupTable(pTable);
  except
    on E: Exception do
      Result:= ExceptClass(E.ClassType);
  end;
end;

function DescribeRaise(pClass: ExceptClass; pSet: TDataSet): string;
begin
  if pClass <> nil then
    Result:= 'raised ' + pClass.ClassName
  else if pSet = nil then
    Result:= 'returned nil'
  else
    Result:= 'returned a dataset';
end;

function RunDLLookupLayerConformance(const pProbe: TDLLookupConformanceProbe): TArray<TDLConformanceCase>;
var
  Cases: TArray<TDLConformanceCase>;
  C: TDLConformanceCase;
  SetA, SetA2, SetB, SetX: TDataSet;
  Raised: ExceptClass;
  Worker: TOffThreadCall;
  RowsA, RowsB: Integer;

  procedure Add(const pCase: TDLConformanceCase);
  begin
    Cases:= Cases + [pCase];
  end;

begin
  if pProbe.Layer = nil then
    raise EArgumentException.Create('RunDLLookupLayerConformance: pProbe.Layer is nil');
  if (pProbe.TableA = '') or (pProbe.TableB = '') or SameText(pProbe.TableA, pProbe.TableB) then
    raise EArgumentException.Create('RunDLLookupLayerConformance: the probe needs two distinct tables');
  Cases:= nil;
  RowsA:= pProbe.RowsA;
  RowsB:= pProbe.RowsB;

  // LC01 request
  C:= NewCase('LC01', 'LookupTable returns an open dataset with every row of the table', clRequired);
  Raised:= TryLookup(pProbe.Layer, pProbe.TableA, SetA);
  if Raised <> nil then
    Fail(C, pProbe.TableA + ': raised ' + Raised.ClassName)
  else
    CheckOpenRows(C, SetA, RowsA, pProbe.TableA);
  Add(C);

  // LC02 same instance
  C:= NewCase('LC02', 'a second LookupTable of the same table returns the same instance', clRequired);
  Raised:= TryLookup(pProbe.Layer, pProbe.TableA, SetA2);
  if Raised <> nil then
    Fail(C, 'second call raised ' + Raised.ClassName)
  else if (SetA = nil) or (SetA2 <> SetA) then
    Fail(C, 'second call returned another instance');
  Add(C);

  // LC03 case-insensitive name
  C:= NewCase('LC03', 'the table name is case-insensitive (same instance for another spelling)', clRecommended);
  Raised:= TryLookup(pProbe.Layer, LowerCase(pProbe.TableA), SetA2);
  if Raised <> nil then
    Fail(C, LowerCase(pProbe.TableA) + ': raised ' + Raised.ClassName)
  else if (SetA = nil) or (SetA2 <> SetA) then
    Fail(C, LowerCase(pProbe.TableA) + ': another instance than ' + pProbe.TableA);
  Add(C);

  // LC04 distinct tables
  C:= NewCase('LC04', 'another table gets its own dataset with its own rows', clRequired);
  Raised:= TryLookup(pProbe.Layer, pProbe.TableB, SetB);
  if Raised <> nil then
    Fail(C, pProbe.TableB + ': raised ' + Raised.ClassName)
  else
  begin
    CheckOpenRows(C, SetB, RowsB, pProbe.TableB);
    if (SetB <> nil) and (SetB = SetA) then
      Fail(C, pProbe.TableB + ': the same instance as ' + pProbe.TableA);
  end;
  Add(C);

  // LC05 not found
  C:= NewCase('LC05', 'an unknown table raises EDLLookupLayer (no nil, no empty dataset)', clRequired);
  Raised:= TryLookup(pProbe.Layer, pProbe.UnknownTable, SetX);
  if (Raised = nil) or not Raised.InheritsFrom(EDLLookupLayer) then
    Fail(C, pProbe.UnknownTable + ': ' + DescribeRaise(Raised, SetX));
  Add(C);

  // LC06 not found is not cached
  C:= NewCase('LC06', 'an unknown table raises again on the next call (nothing cached)', clRequired);
  Raised:= TryLookup(pProbe.Layer, pProbe.UnknownTable, SetX);
  if (Raised = nil) or not Raised.InheritsFrom(EDLLookupLayer) then
    Fail(C, 'second call: ' + DescribeRaise(Raised, SetX));
  Add(C);

  // LC07 Refresh(table)
  C:= NewCase('LC07', 'Refresh(T) shows a source change in the SAME open instance', clRequired);
  if not Assigned(pProbe.AddSourceRow) then
  begin
    C.Outcome:= coSkip;
    C.Detail:= 'the probe has no AddSourceRow';
  end
  else
    try
      pProbe.AddSourceRow(pProbe.TableA);
      Inc(RowsA);
      pProbe.Layer.Refresh(pProbe.TableA);
      Raised:= TryLookup(pProbe.Layer, pProbe.TableA, SetA2);
      if Raised <> nil then
        Fail(C, 'after Refresh: raised ' + Raised.ClassName)
      else if SetA2 <> SetA then
        Fail(C, 'after Refresh: another instance')
      else
        CheckOpenRows(C, SetA, RowsA, 'after Refresh(' + pProbe.TableA + ')');
    except
      on E: Exception do
        Fail(C, 'Refresh raised ' + E.ClassName + ': ' + E.Message);
    end;
  Add(C);

  // LC08 Refresh('')
  C:= NewCase('LC08', 'Refresh('''') reloads every loaded table in place', clRequired);
  if not Assigned(pProbe.AddSourceRow) then
  begin
    C.Outcome:= coSkip;
    C.Detail:= 'the probe has no AddSourceRow';
  end
  else
    try
      pProbe.AddSourceRow(pProbe.TableA);
      pProbe.AddSourceRow(pProbe.TableB);
      Inc(RowsA);
      Inc(RowsB);
      pProbe.Layer.Refresh;
      CheckOpenRows(C, SetA, RowsA, 'after Refresh('''') ' + pProbe.TableA);
      CheckOpenRows(C, SetB, RowsB, 'after Refresh('''') ' + pProbe.TableB);
      Raised:= TryLookup(pProbe.Layer, pProbe.TableB, SetX);
      if (Raised = nil) and (SetX <> SetB) then
        Fail(C, 'after Refresh(''''): ' + pProbe.TableB + ' is another instance');
    except
      on E: Exception do
        Fail(C, 'Refresh('''') raised ' + E.ClassName + ': ' + E.Message);
    end;
  Add(C);

  // LC09 Refresh of a table never loaded
  C:= NewCase('LC09', 'Refresh of a table never requested is ignored (no raise)', clRecommended);
  try
    pProbe.Layer.Refresh(pProbe.UnknownTable);
  except
    on E: Exception do
      Fail(C, 'Refresh(' + pProbe.UnknownTable + ') raised ' + E.ClassName);
  end;
  Add(C);

  // LC10 read-only
  C:= NewCase('LC10', 'the dataset is read-only (CanModify = False, Insert raises)', clRecommended);
  if SetA = nil then
    Fail(C, 'no dataset for ' + pProbe.TableA)
  else if SetA.CanModify then
    Fail(C, pProbe.TableA + ': CanModify = True')
  else
  begin
    Raised:= nil;
    try
      SetA.Insert;
      SetA.Cancel;
    except
      on E: Exception do
        Raised:= ExceptClass(E.ClassType); // the refusal a read-only dataset must give
    end;
    if Raised = nil then
      Fail(C, pProbe.TableA + ': Insert did not raise');
  end;
  Add(C);

  // LC11 thread rule
  C:= NewCase('LC11', 'a call off the main thread raises EDLLookupLayer (main thread only)', clRecommended);
  Worker:= TOffThreadCall.Create(pProbe.Layer, pProbe.TableA);
  try
    Worker.Start;
    Worker.WaitFor;
    if (Worker.RaisedClass = nil) or not Worker.RaisedClass.InheritsFrom(EDLLookupLayer) then
      Fail(C, 'worker thread: ' + DescribeRaise(Worker.RaisedClass, SetA));
  finally
    Worker.Free;
  end;
  Add(C);

  Result:= Cases;
end;

function DLConformanceFailures(const pCases: TArray<TDLConformanceCase>; pStrict: Boolean): Integer;
var
  C: TDLConformanceCase;
begin
  Result:= 0;
  for C in pCases do
    if (C.Outcome = coFail) and (pStrict or (C.Level = clRequired)) then
      Inc(Result);
end;

function DLConformanceLine(const pCase: TDLConformanceCase): string;
begin
  Result:= OUTCOME_TEXT[pCase.Outcome] + ' ' + pCase.Id + ' ' + LEVEL_TEXT[pCase.Level] + ' ' + pCase.Title;
  if pCase.Detail <> '' then
    Result:= Result + ' -- ' + pCase.Detail;
end;

end.
