unit uFbReaderB;

{ FIBINV fixture: a pipe table load spec and a generator name. }

interface

function PipeSpec: string;
function GeneratorSql: string;

implementation

function PipeSpec: string;
begin
  Result := 'TABLE=FIB$DATASETS_INFO|BLOBS=0|WHERE=';
end;

function GeneratorSql: string;
begin
  Result := 'GEN_ID(FIB$FIELD_INFO_VERSION, 1)';
end;

end.