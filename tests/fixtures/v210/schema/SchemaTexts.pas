unit SchemaTexts;

interface

procedure Run(const ASql: string);
procedure Texts(const ATable, AMore: string);

implementation

procedure Texts(const ATable, AMore: string);
var
  S: string;
begin
  Run('select A.ID from PART A, LOT B where A.AGE > 1'); // FIRE sql-join-without-condition
  Run('select A.ID from PART A, LOT B'); // FIRE sql-join-without-condition
  Run('select A.ID from PART A, LOT B where A.AGE > 1 ' + AMore);
  Run('select A.ID from PART A, LOT B ' + AMore + ' order by A.ID');
  Run('select A.ID from PART A, LOT B where A.AGE > 1 and (B.AGE > 2'); // the bracket is closed elsewhere
  Run('select A.ID from PART A, ' + ATable + ' B where A.AGE > 1');
  S:= 'select A.ID from PART A, LOT B';
  if AMore <> '' then S:= S + AMore;
  Run(S);
  Run('select ID from PART order by rand()'); // FIRE sql-random-order
  Run('create table NOKEY (A integer)'); // FIRE sql-table-without-primary-key
  S:= 'create table NOKEY2 (A integer)'; // FIRE sql-table-without-primary-key
  Run(S);
  Run('create table ' + ATable + ' (A integer)');
  Run('create table NOKEY3 (A integer' + AMore + ')');
  Run('create table STAMPS (A timestamp primary key)'); // FIRE sql-date-primary-key
  Run('select ID from PART where TAGS like ''%,'' || :T || '',%'''); // FIRE sql-list-in-column
  Run('execute block as ' + // a comment between the parts of a text
    'declare variable X integer; ' + // FIRE sql-unused-variable
    'begin delete from LOG; ' +
    'when any do begin end ' + // FIRE sql-hidden-exception
    'end');
  Run('select A.ID from PART A join LOT B ' + // the condition stands in the next part
    'on B.PART_ID = A.ID');
  Run('select A.ID from PART A join LOT B');
  Run('execute block as declare variable X integer; begin ' + AMore + ' end');
end;

procedure Run(const ASql: string);
begin
  Writeln(ASql);
end;

end.