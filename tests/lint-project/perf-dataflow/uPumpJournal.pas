unit uPumpJournal;

{ DLTester area v169perfdataflow fixture: DRagLint.FieldRepo.RegenBuild.PumpTableJournaled as of 1.69,
  verbatim, with stub declarations so the unit stands alone. Only indexed, never compiled. The index
  row for the Format argument at the TABLE_DONE journal line (VStart -> Result -> Format) is the one
  whose `cond` the 1.69 solver order changed. Keep the routine body unchanged: the test pins line numbers. }

interface

uses
  System.SysUtils, System.Math;

type
  TRgRowBatch = record
    Rows: TArray<TArray<Variant>>;
  end;
  TRgBatchMark = record
    Batch: Integer;
    Rows: Integer;
    RowsTotal: Int64;
    Chain: string;
  end;
  TRgTableJournal = record
    Begun: Boolean;
    Done: Boolean;
    SourceRows: Int64;
    Last: TRgBatchMark;
  end;
  TRgLoad = record
    Table: string;
  end;
  ERgBuildError = class(Exception);
  IRegenRowSource = interface
    function ReadBatch(pMax: Integer; var pBatch: TRgRowBatch): Boolean;
    procedure CloseTable;
  end;
  IRegenRowSink = interface
    procedure WriteBatch(const pBatch: TRgRowBatch);
    function CloseTable: Int64;
  end;
  IRegenRowSourceResumable = interface(IRegenRowSource)
    function OpenTableAt(const pLoad: TRgLoad; pRows: Int64): Int64;
  end;
  IRegenRowSinkResumable = interface(IRegenRowSink)
    procedure Truncate(const pLoad: TRgLoad);
    procedure OpenTableAt(const pLoad: TRgLoad; const pMark: TRgBatchMark);
    function Chain: string;
  end;

const
  RG_J_TABLE_BEGIN = 'table-begin';
  RG_J_RESUMED = 'resumed';
  RG_J_BATCH = 'batch';
  RG_J_TABLE_DONE = 'table-done';
  J_TABLE = 'table=';
  J_RESTARTED = 'restarted';
  J_FROM_ROWS = 'from-rows=';
  J_BATCH_NO = 'batch=';
  J_ROWS = 'rows=';
  J_ROWS_TOTAL = 'rows-total=';
  J_CHAIN = 'chain=';
  J_NONE = 'none';
  J_BATCHES = 'batches=';
  J_RESUMABLE_NO = 'resumable=no';

function PumpTableJournaled(const pSource: IRegenRowSource; const pSink: IRegenRowSink; const pLoad: TRgLoad;
  pBatchRows: Integer; const pJournal: TProc<string, string>; const pResume: TRgTableJournal; out pSourceRows: Int64): Int64;

implementation

function TableBeginDetail(const pLoad: TRgLoad; pRows: Int64; const pExtra: string): string;
begin
  Result := pLoad.Table + IntToStr(pRows) + pExtra;
end;

function RestartReason(const pSink: IRegenRowSinkResumable; const pLoad: TRgLoad; const pResume: TRgTableJournal): string;
begin
  Result := '';
end;

function PumpTable(const pSource: IRegenRowSource; const pSink: IRegenRowSink; const pLoad: TRgLoad;
  pBatchRows: Integer; out pSourceRows: Int64): Int64;
begin
  pSourceRows := 0;
  Result := 0;
end;
function PumpTableJournaled(const pSource: IRegenRowSource; const pSink: IRegenRowSink; const pLoad: TRgLoad;
  pBatchRows: Integer; const pJournal: TProc<string, string>; const pResume: TRgTableJournal; out pSourceRows: Int64): Int64;
var
  VSource: IRegenRowSourceResumable;
  VSink: IRegenRowSinkResumable;
  VMark: TRgBatchMark;
  VBatch: TRgRowBatch;
  VReason: string;
  VResume: Boolean;
  VStart: Int64;
begin
  VResume := pResume.Begun and not pResume.Done;
  if not (Supports(pSource, IRegenRowSourceResumable, VSource) and Supports(pSink, IRegenRowSinkResumable, VSink)) then
  begin
    if VResume then
      raise ERgBuildError.CreateFmt('%s: the row source or sink is not resumable -- discard the target and build again',
        [pLoad.Table]);
    pJournal(RG_J_TABLE_BEGIN, TableBeginDetail(pLoad, -1, ' ' + J_RESUMABLE_NO));
    Exit(PumpTable(pSource, pSink, pLoad, pBatchRows, pSourceRows));
  end;
  VMark := Default(TRgBatchMark);
  VMark.Batch := -1;
  VReason := '';
  if VResume then
  begin
    VReason := RestartReason(VSink, pLoad, pResume);
    if VReason = '' then
      VMark := pResume.Last;
  end;
  pSourceRows := VSource.OpenTableAt(pLoad, VMark.RowsTotal);
  try
    if VResume and (pSourceRows <> pResume.SourceRows) then
      raise ERgBuildError.CreateFmt('%s: source changed since the interrupted run (%d row(s), then %d) -- discard the ' +
        'target and build again', [pLoad.Table, pSourceRows, pResume.SourceRows]);
    if VResume and (VReason <> '') then
    begin
      VSink.Truncate(pLoad);
      pJournal(RG_J_RESUMED, J_TABLE + pLoad.Table + ' ' + J_RESTARTED + ' reason=' + VReason);
    end
    else if VResume then
      pJournal(RG_J_RESUMED, Format('%s%s %s%d', [J_TABLE, pLoad.Table, J_FROM_ROWS, VMark.RowsTotal]));
    if VMark.Batch < 0 then
      pJournal(RG_J_TABLE_BEGIN, TableBeginDetail(pLoad, pSourceRows, ''));
    VSink.OpenTableAt(pLoad, VMark);
    VStart := VMark.RowsTotal;
    VBatch := Default(TRgRowBatch);
    while pSource.ReadBatch(Max(1, pBatchRows), VBatch) do
      if Length(VBatch.Rows) > 0 then
      begin
        pSink.WriteBatch(VBatch);
        Inc(VMark.Batch);
        VMark.Rows := Length(VBatch.Rows);
        Inc(VMark.RowsTotal, VMark.Rows);
        VMark.Chain := VSink.Chain;
        pJournal(RG_J_BATCH, Format('%s%s %s%d %s%d %s%d %s%s', [J_TABLE, pLoad.Table, J_BATCH_NO, VMark.Batch, J_ROWS,
          VMark.Rows, J_ROWS_TOTAL, VMark.RowsTotal, J_CHAIN, if VMark.Chain = '' then J_NONE else VMark.Chain]));
      end;
    { the sink's own count of this session, on top of what the earlier run made durable }
    Result := VStart + pSink.CloseTable;
    if Result = pSourceRows then
      pJournal(RG_J_TABLE_DONE, Format('%s%s %s%d %s%d %s%s', [J_TABLE, pLoad.Table, J_ROWS, Result, J_BATCHES,
        VMark.Batch + 1, J_CHAIN, if VMark.Chain = '' then J_NONE else VMark.Chain]));
  finally
    pSource.CloseTable;
  end;
end;

end.
