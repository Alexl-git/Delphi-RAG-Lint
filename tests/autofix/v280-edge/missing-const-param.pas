unit Fixture;

{ Procedures named Fix.. must be rewritten by a plain --fix, FixLib.. only with the platform library, Keep.. never. }

interface

procedure Run;

procedure KeepPublic(S: string);

implementation

uses
  System.SysUtils;

type
  TRec = record
    Name: string;
    N   : Integer;
  end;
  INoisy = interface
  end;
  TNoisy = class(TInterfacedObject, INoisy)
    destructor Destroy; override;
  end;
  TTextProc = procedure(S: string);

var
  GText: string;
  GRec : TRec;

destructor TNoisy.Destroy;
begin
  Writeln('noisy gone');
  inherited;
end;

function FixLength(S: string): Integer;
begin
  Result:= Length(S) + 1;
end;

function FixRecord(R: TRec): Boolean;
begin
  Result:= R.N > Length(R.Name);
end;

procedure Clobber;
begin
  GText:= 'clobbered ' + IntToStr(Length(GText));
  GRec.N:= 77;
end;

procedure KeepCallChangesTheCallersVariable(S: string);
begin
  Clobber;
  Writeln(S);
end;

procedure KeepStoreIsTheCallersVariable(S: string);
begin
  GText:= 'stored';
  if Length(S) = 6 then
    GText:= GText + '!';
end;

procedure KeepRecordChangedByACall(R: TRec);
begin
  Clobber;
  if R.N = 77 then
    Writeln('changed');
end;

procedure KeepVarParamIsTheSameVariable(S: string; var T: string);
begin
  T:= 'other';
  if Length(S) = 5 then
    T:= T + '!';
end;

procedure KeepUsedAsAValue(S: string);
begin
  if Length(S) > 2 then
    Exit;
end;

procedure KeepInterface(N: INoisy);
begin
  if Assigned(N) then
    Writeln('has one');
end;

procedure KeepPublic(S: string);
begin
  if Length(S) > 1 then
    Exit;
end;

procedure Run;
var
  P: TTextProc;
begin
  Writeln(FixLength('abc'));
  GRec.Name:= 'ab';
  GRec.N:= 3;
  Writeln(FixRecord(GRec));
  GText:= 'first ' + IntToStr(GRec.N);
  KeepCallChangesTheCallersVariable(GText);
  GText:= 'x' + IntToStr(GRec.N);
  KeepStoreIsTheCallersVariable(GText);
  Writeln(GText);
  GRec.N:= 3;
  KeepRecordChangedByACall(GRec);
  GText:= 'q' + IntToStr(GRec.N);
  KeepVarParamIsTheSameVariable(GText, GText);
  Writeln(GText);
  P:= KeepUsedAsAValue;
  P('a');
  KeepInterface(TNoisy.Create);
  KeepPublic('b');
end;

end.