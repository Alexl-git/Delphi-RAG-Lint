unit SqlConcatIdent;

{ 1.68 FP168-MISC-B (ORM3S-8 residue): a variable spliced where SQL expects an IDENTIFIER
  (table, column, column list, alias-qualified column) has no parameterized form, so the
  rule's advice cannot be followed there. Measured on ORM3 SERVER uPipeSessionBuilder.pas:
  11 of 11 findings were this shape, all false. Value positions must keep firing. }

interface

implementation

procedure P(ATable, ACols, ACol, V: string);
var
  S: string;
begin
  S := 'INSERT INTO ' + ATable;
  S := 'DELETE FROM ' + ATable;
  S := 'SELECT A FROM T JOIN ' + ATable;
  S := 'UPDATE MSCLIST SET ' + ACol;
  S := 'INSERT INTO DRA2 (' + ACols;
  S := 'UPDATE MSCLIST g SET g.' + ACol;
  S := 'SELECT A FROM T ORDER BY ' + ACol;
  S := 'SELECT * FROM T WHERE N = ' + V;
  S := 'UPDATE T SET A = ' + V;
  S := 'INSERT INTO T (A) VALUES (' + V;
  S := 'SELECT * FROM T WHERE N IN (' + V;
  S := 'SELECT * FROM T WHERE N LIKE ' + V;
end;

end.