unit LbUse;

interface

{$SCOPEDENUMS ON}

uses
  LbBase;

type
  TPhone = class
  public type
    TLabelKind = (Custom, Home);
  public
    constructor Create(const AKind: TLabelKind; const ANumber: string); overload;
    constructor Create(const ALabel: string; const ANumber: string); overload;
  end;

  TMail = class
  public type
    TLabelKind = (Custom, Work);
    TNode = class
    end;
    TLeaf = class(TNode)
    end;
  private
    FKind: TLabelKind;
    function GetKind: TLabelKind;
  public
    constructor Create(const AKind: TLabelKind; const AMail: string); overload;
    constructor Create(const ALabel: string; const AMail: string); overload;
    procedure Put(AKind: TLabelKind); overload;
    procedure Put(const AText: string); overload;
    procedure Put(AValue: Integer); overload;
    procedure Hang(ANode: TNode); overload;
    procedure Hang(ANode: TObject); overload;
    function Find(AIndex: Integer; out AText: string): Boolean; overload;
    function Find(AIndex: Integer; out ANode: TNode): Boolean; overload;
    function Same: TLabelKind;
    procedure Shapes(AOther: TMail; ASmall: Byte; ALeaf: TLeaf);
    property Kind: TLabelKind read FKind;
  end;

  TOtherMail = class
  public type
    TNode = record
      Id: Integer;
    end;
  end;

  TPicker = class
  private
    FMail: TMail;
  public
    procedure Take(AKind: TPhone.TLabelKind); overload;
    procedure Take(AKind: TMail.TLabelKind); overload;
    procedure Take(AKind: TLabelKind); overload;
    procedure Actions(AAct: TArgs.TActions); overload;
    procedure Actions(AFlag: TLbFlag); overload;
    procedure Run(APhone: TPhone.TLabelKind; AMail: TMail.TLabelKind; AUnit: TLabelKind; AArgs: TArgs);
  end;

  TDescStore = class(TStore)
  public
    procedure Fill;
  end;

function AddPhone(const AKind: TPhone.TLabelKind; const ANumber: string): TPhone;
function AddMail(const AKind: TMail.TLabelKind; const AMail: string): TMail;
function AddMailByLabel(const ALabel: string; const AMail: string): TMail;

implementation

constructor TPhone.Create(const AKind: TLabelKind; const ANumber: string);
begin
end;

constructor TPhone.Create(const ALabel: string; const ANumber: string);
begin
end;

constructor TMail.Create(const AKind: TLabelKind; const AMail: string);
begin
end;

constructor TMail.Create(const ALabel: string; const AMail: string);
begin
end;

function TMail.GetKind: TLabelKind;
begin
  Result := FKind;
end;

procedure TMail.Put(AKind: TLabelKind);
begin
end;

procedure TMail.Put(const AText: string);
begin
end;

procedure TMail.Put(AValue: Integer);
begin
end;

procedure TMail.Hang(ANode: TNode);
begin
end;

procedure TMail.Hang(ANode: TObject);
begin
end;

function TMail.Find(AIndex: Integer; out AText: string): Boolean;
begin
  Result := False;
end;

function TMail.Find(AIndex: Integer; out ANode: TNode): Boolean;
begin
  Result := False;
end;

function TMail.Same: TLabelKind;
begin
  Result := FKind;
  Put(Result);
end;

procedure TMail.Shapes(AOther: TMail; ASmall: Byte; ALeaf: TLeaf);
const
  CKind: TLabelKind = TLabelKind.Work;
var
  Local: TLabelKind;
  Node: TNode;
begin
  Local := FKind;
  Put(Local);
  Put(FKind);
  Put(Kind);
  Put(CKind);
  Put(GetKind);
  Put(AOther.Kind);
  Put(AOther.GetKind);
  Put(AOther.Same);
  Put(ASmall);
  Find(1, Node);
  Hang(Node);
  Hang(ALeaf);
end;

procedure TPicker.Take(AKind: TPhone.TLabelKind);
begin
end;

procedure TPicker.Take(AKind: TMail.TLabelKind);
begin
end;

procedure TPicker.Take(AKind: TLabelKind);
begin
end;

procedure TPicker.Actions(AAct: TArgs.TActions);
begin
end;

procedure TPicker.Actions(AFlag: TLbFlag);
begin
end;

procedure TPicker.Run(APhone: TPhone.TLabelKind; AMail: TMail.TLabelKind; AUnit: TLabelKind; AArgs: TArgs);
var
  Node: TMail.TNode;
begin
  Take(APhone);
  Take(AMail);
  Take(AUnit);
  Actions(AArgs.Actions);
  FMail.Find(1, Node);
  FMail.Put(FMail.GetKind);
  Take(FMail.Kind);
  Take(FMail.GetKind);
end;

procedure TDescStore.Fill;
var
  Item: TItem;
begin
  Keep(Item);
end;

function AddPhone(const AKind: TPhone.TLabelKind; const ANumber: string): TPhone;
begin
  Result := TPhone.Create(AKind, ANumber);
end;

function AddMail(const AKind: TMail.TLabelKind; const AMail: string): TMail;
begin
  Result := TMail.Create(AKind, AMail);
end;

function AddMailByLabel(const ALabel: string; const AMail: string): TMail;
begin
  Result := TMail.Create(ALabel, AMail);
end;

end.
