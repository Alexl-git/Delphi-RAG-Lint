unit uFieldNeverRead;

{ field-written-never-read: // HIT marks the declaration lines the rule must report; every other field is a control. }

interface

uses
  System.Classes;

type
  IHolder = interface
    ['{0F1E5A3C-3B54-4A3B-9C1C-6A2B8F0D1E11}']
  end;

  TWants = function(AValue: Integer): Boolean of object;
  TDone = reference to procedure;

  MarkAttribute = class(TCustomAttribute)
  end;

  TPlain = class
  private
    FNever: Integer;                // HIT
    FTwice: string;                 // HIT
    FViaSelf: Integer;              // HIT
    FObject: TStringList;           // HIT
    FRead: Integer;
    FReadByProperty: Integer;
    FPassed: Integer;
    FFreed: TStringList;
    FCalled: TWants;
    FCallback: TDone;
    FHolder: IHolder;
    FHolders: TArray<IHolder>;
    FAny: Variant;
    FCounted: Integer;
    FInString: Integer;
    FInactive: Integer;
    FOverlaid: Integer;
    FAddress: Integer;
    FWith: Integer;
    [Mark]
    FMarked: Integer;
    FUntouched: Integer;
  protected
    FProtected: Integer;
  public
    FPublic: Integer;
    constructor Create(AValue: Integer; const AHolder: IHolder; AWants: TWants);
    destructor Destroy; override;
    function Sum: Integer;
    procedure Use;
    property ReadByProperty: Integer read FReadByProperty;
  published
    FPublished: TComponent;
  end;

  { the same name in a second class, where it IS read: the first class keeps its finding }
  THomonym = class
  private
    FNever: Integer;
  public
    procedure SetIt;
    function GetIt: Integer;
  end;

  { @FHead is handed out as a pointer to a record laid out like the fields: FTail is read through it }
  TLaidOut = class
  private
    FHead: Integer;
    FTail: Integer;
  public
    constructor Create;
    function View: PInteger;
  end;

  { a view of another object's memory: the write is read by that object's own class }
  TViewOfOther = class(TComponent)
  private
    FViewed: Integer;
  end;

procedure Hack(AComponent: TComponent);

implementation

uses
  System.SysUtils;

type
  TLocalPlain = class
  protected
    FLocalProtected: Integer;       // HIT
  public
    FLocalPublic: Integer;          // HIT
    FLocalRead: Integer;
    procedure Fill;
  end;

  TLocalRecord = record
    Layout: Integer;
    procedure Fill;
  end;

constructor TPlain.Create(AValue: Integer; const AHolder: IHolder; AWants: TWants);
begin
  inherited Create;
  FNever:= AValue;   { FNever in a comment is no read }
  FTwice:= 'a';
  Self.FViaSelf:= AValue;
  FObject:= TStringList.Create;
  FRead:= AValue;
  FReadByProperty:= AValue;
  FPassed:= AValue;
  FFreed:= TStringList.Create;
  FCalled:= AWants;
  FCallback:= nil;
  FHolder:= AHolder;
  FHolders:= [AHolder];
  FAny:= AValue;
  FCounted:= 0;
  FInString:= AValue;
  FInactive:= AValue;
  FOverlaid:= AValue;
  FAddress:= AValue;
  FWith:= AValue;
  FMarked:= AValue;
  FProtected:= AValue;
  FPublic:= AValue;
  FPublished:= nil;
end;

destructor TPlain.Destroy;
begin
  FreeAndNil(FFreed);
  FTwice:= '';
  inherited;
end;

function TPlain.Sum: Integer;
var
  Over: Integer absolute FOverlaid;
  Text: string;
begin
  Result:= FRead + Over;
  Str(FPassed, Text);
  Inc(FCounted);
  if FCalled(1) then Result:= 0;
end;

procedure TPlain.Use;
var
  P: PInteger;
begin
  P:= @FAddress;
  P^:= 1;
  Writeln('FInString');
  {$IFDEF NEVER_DEFINED_ANYWHERE}
  Writeln(FInactive);
  {$ENDIF}
  with Self do Writeln(FWith);
end;

constructor TLaidOut.Create;
begin
  inherited Create;
  FHead:= 1;
  FTail:= 2;
end;

function TLaidOut.View: PInteger;
begin
  Result:= @FHead;
end;

procedure THomonym.SetIt;
begin
  FNever:= 1;
end;

function THomonym.GetIt: Integer;
begin
  Result:= FNever;
end;

procedure Hack(AComponent: TComponent);
begin
  TViewOfOther(AComponent).FViewed:= 1;
end;

procedure TLocalPlain.Fill;
begin
  FLocalProtected:= 1;
  FLocalPublic:= 1;
  FLocalRead:= 1;
  if FLocalRead > 0 then Writeln('x');
end;

procedure TLocalRecord.Fill;
begin
  Layout:= 1;
end;

end.
