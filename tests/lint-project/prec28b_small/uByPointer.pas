unit uByPointer;

{ managed-type-raw-memory: CopyMemory takes a pointer, so a dynamic array hands over its elements (PREC28-B). }

interface

uses
  Winapi.Windows;

type
  TBlock = array of Byte;
  TNames = array of string;

procedure Fill(var ABlock: TBlock; const ASource: TBlock; ACount: Integer);
procedure FillNames(var ANames: TNames; const ASource: TNames; ACount: Integer);
procedure FillReference(var ABlock: TBlock; const ASource: TBlock);

implementation

procedure Fill(var ABlock: TBlock; const ASource: TBlock; ACount: Integer);
begin
  CopyMemory(ABlock, ASource, ACount);
end;

procedure FillNames(var ANames: TNames; const ASource: TNames; ACount: Integer);
begin
  CopyMemory(ANames, ASource, ACount * SizeOf(string)); // HIT
end;

procedure FillReference(var ABlock: TBlock; const ASource: TBlock);
begin
  Move(ASource, ABlock, SizeOf(Pointer)); // HIT
end;

end.