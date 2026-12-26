unit uTwice;

interface

uses
  System.Classes;

procedure Twice(AList, AOther: TStringList; const AFile: string);

implementation

{ adds one more tab with each call }
procedure SetTab(AWidth: Integer);
begin
  Writeln(AWidth);
end;

function NextFile: string;
begin
  Result:= 'next';
end;

procedure Twice(AList, AOther: TStringList; const AFile: string);
begin { a remark beside a call or between two calls says that the repetition is meant: the marks stand two lines above }
  { // HIT+2 }
  AList.LoadFromFile(AFile);
  AList.LoadFromFile(AFile);
  { // HIT+2 }
  AList.Assign(AOther);
  AList.Assign(AOther);
  SetTab(1);
  SetTab(1);
  AList.BeginUpdate;
  AList.BeginUpdate;
  AList.EndUpdate;
  AList.EndUpdate;
  AList.LoadFromFile(AFile);
  AList.LoadFromFile(NextFile);
  AList.Add('');
  AList.Add(''); { a second empty line }
  AList.SaveToFile(AFile);
  AList.SaveToFile(AFile + '.bak');
  AList.Delete(0);
  AList.Delete(0); { the next item }
  AList.Clear;
  AList.Add('x');
  AList.Clear;
  AOther.Sort;
  { stable since the second pass }
  AOther.Sort;
end;

end.
