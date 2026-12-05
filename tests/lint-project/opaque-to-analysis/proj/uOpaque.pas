unit uOpaque;

{ Fixture for the opaque-to-analysis project rule. The expected verdicts are
  pinned by tests\autotest\run_opaque_to_analysis.ps1. }

interface

uses
  System.SysUtils, System.Classes;

type
  TCallback = procedure(AValue: Integer);

  TThing = class
  public
    procedure Alpha;
    procedure Beta;
  end;

  TWorker = class(TComponent)
  private
    FCb: TCallback;
    function Lookup(const AName: string): TObject;
    procedure Step1;
    procedure Step2;
    procedure Step3;
    procedure Step4;
    procedure Step5;
    procedure Step6;
    function Names: TArray<string>;
  public
    procedure HitOpaque(ACb: TCallback);
    procedure HitAtThreshold(ACb: TCallback);
    procedure QuietJustBelowShare(ACb: TCallback);
    procedure QuietLibraryOnly(AStream: TStream; AWorker: TWorker);
    procedure QuietMostlyResolved(ACb: TCallback);
    procedure QuietTooFew(ACb: TCallback);
    procedure QuietAllResolved(AThing: TThing);
    { FP-F2 (1.67) near misses: each makes 3+ calls that leave the project or that the index can place. }
    procedure QuietWithMembers(AStream: TStream);
    procedure QuietLocalTyped;
    procedure QuietQualifiedCast(AObj: TObject);
    procedure QuietStringHelper(const A: TArray<string>);
    procedure QuietLowerCase;
    procedure QuietForIn(AStream: TStream);
    procedure HitLocalInWith;
  end;

implementation

procedure TThing.Alpha;
begin
end;

procedure TThing.Beta;
begin
end;

function TWorker.Lookup(const AName: string): TObject;
begin
  Result:= nil;
end;

procedure TWorker.Step1;
begin
end;

procedure TWorker.Step2;
begin
end;

procedure TWorker.Step3;
begin
end;

procedure TWorker.Step4;
begin
end;

procedure TWorker.Step5;
begin
end;

procedure TWorker.Step6;
begin
end;

procedure TWorker.HitOpaque(ACb: TCallback);
begin
  ACb(1);
  FCb(2);
  ACb(3);
  FCb(4);
  ACb(5);
  FCb(6);
  Step1;
  Format('library calls stay out of the denominator');
end;

procedure TWorker.HitAtThreshold(ACb: TCallback);
begin
  ACb(1);
  ACb(2);
  ACb(3);
  Step1;
  Step2;
end;

procedure TWorker.QuietJustBelowShare(ACb: TCallback);
begin
  ACb(1);
  ACb(2);
  ACb(3);
  Step1;
  Step2;
  Step3;
end;

procedure TWorker.QuietLibraryOnly(AStream: TStream; AWorker: TWorker);
begin
  AStream.ReadBuf;
  AStream.WriteBuf;
  AStream.Seek;
  AStream.Flush;
  AStream.Reset;
  Loaded;
  Notify;
  Update;
  Refresh;
  AWorker.Update;
  AWorker.Refresh;
  Application.Notify;
  Application.Refresh;
  TThing(AWorker);
  TStream(AWorker);
  Format('a');
  Format('b');
  Exit;
end;

procedure TWorker.QuietMostlyResolved(ACb: TCallback);
begin
  ACb(1);
  ACb(2);
  ACb(3);
  Step1;
  Step2;
  Step3;
  Step4;
  Step5;
  Step6;
  Lookup('a');
  Lookup('b');
end;

procedure TWorker.QuietTooFew(ACb: TCallback);
begin
  ACb(1);
  ACb(2);
end;

procedure TWorker.QuietAllResolved(AThing: TThing);
begin
  AThing.Alpha;
  AThing.Beta;
  Step1;
  Step2;
end;

function TWorker.Names: TArray<string>;
begin
  Result:= nil;
end;

{ members of a library-typed `with` subject: names the project does not declare }
procedure TWorker.QuietWithMembers(AStream: TStream);
begin
  with AStream do
  begin
    Items.Clear;
    Items.Add;
    Items.Assign;
  end;
end;

{ calls on a local whose declared type is a library type (inside a with, the index leaves the receiver untyped) }
procedure TWorker.QuietLocalTyped;
var
  L: TStream;
begin
  L:= nil;
  with Self do
  begin
    L.Open;
    L.Next;
    L.Close;
  end;
end;

{ unit-qualified type casts are casts, not calls }
procedure TWorker.QuietQualifiedCast(AObj: TObject);
var
  S: TObject;
begin
  S:= Classes.TStream(AObj);
  S:= Classes.TComponent(AObj);
  S:= Classes.TStream(S);
end;

{ the intrinsic string type's helper }
procedure TWorker.QuietStringHelper(const A: TArray<string>);
var
  S: string;
begin
  S:= string.Join(',', A);
  S:= string.Join(';', A);
  S:= string.Join('|', A);
end;

{ a library routine written in another case than declared, while a library PARAM has the exact spelling }
procedure TWorker.QuietLowerCase;
begin
  format('a');
  format('b');
  format('c');
end;

{ for-in loops: the compiler's GetEnumerator / MoveNext are not call sites }
procedure TWorker.QuietForIn(AStream: TStream);
begin
  with AStream do
  begin
    for var S in Names do
    begin
    end;
    for var T in Names do
    begin
    end;
    for var U in Names do
    begin
    end;
  end;
end;

{ FP-F2 positive control: a local of a PROJECT type inside a `with` -- the index leaves the receiver untyped and the
  project type declares the members, so the calls stay opaque }
procedure TWorker.HitLocalInWith;
var
  T: TThing;
begin
  T:= nil;
  with Self do
  begin
    T.Alpha;
    T.Beta;
    T.Alpha;
  end;
end;

end.
