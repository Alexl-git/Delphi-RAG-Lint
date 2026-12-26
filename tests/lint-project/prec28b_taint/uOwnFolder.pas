unit uOwnFolder;

{ taint-path-traversal: a folder typed into the program is a hint, a name from the network a warning; Move and Delete of
  the unit System work on memory and text (PREC28-B). }

interface

procedure DropTyped;
procedure DropReceived;
procedure DropLocal;
procedure CutTyped;

implementation

uses
  System.SysUtils, Vcl.StdCtrls, IdIOHandler;

var
  Edit1: TEdit;
  IO: TIdIOHandler;

procedure DropTyped;
begin
  DeleteFile(Edit1.Text + '\x.tmp'); // HIT hint
end;

procedure DropReceived;
begin
  DeleteFile(IO.ReadLn + '\x.tmp'); // HIT
end;

procedure DropLocal;
begin
  DeleteFile(GetEnvironmentVariable('MY_CACHE') + '\x.tmp'); // HIT hint
end;

procedure CutTyped;
var
  Name: string;
  Copied: array[0..9] of Char;
begin
  Name := IO.ReadLn;
  System.Delete(Name, 1, 2);
  System.Move(Name[1], Copied[0], 10);
end;

end.
