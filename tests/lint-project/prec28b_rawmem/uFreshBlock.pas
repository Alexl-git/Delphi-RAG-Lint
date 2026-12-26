unit uFreshBlock;

interface

type
  PRow = ^TRow;
  TRow = record
    Name: string;
    Size: Integer;
  end;

function NewRow: PRow;
function NewRowCleared: PRow;
procedure DropRow(pRow: PRow);
procedure ClearRow(pRow: PRow);
function DirtyRow: PRow;
function ReuseRow(pRow: PRow): PRow;

implementation

function NewRow: PRow;
begin
  GetMem(Result, SizeOf(TRow));
  FillChar(Result^, SizeOf(TRow), 0);
end;

function NewRowCleared: PRow;
var
  Row: PRow;
begin
  Row:= AllocMem(SizeOf(TRow));
  FillChar(Row^, SizeOf(TRow), #0);
  Result:= Row;
end;

procedure DropRow(pRow: PRow);
begin
  FreeMem(pRow); // HIT
end;

procedure ClearRow(pRow: PRow);
begin
  FillChar(pRow^, SizeOf(TRow), 0); // HIT
end;

function DirtyRow: PRow;
var
  Row: PRow;
begin
  GetMem(Row, SizeOf(TRow)); // HIT
  Row^.Name:= 'x';
  Result:= Row;
end;

function ReuseRow(pRow: PRow): PRow;
begin
  pRow^.Name:= 'x';
  FillChar(pRow^, SizeOf(TRow), 0); // HIT
  Result:= pRow;
end;

end.