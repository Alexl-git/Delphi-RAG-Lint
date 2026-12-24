unit LbBase;

interface

{$SCOPEDENUMS ON}

type
  TLabelKind = (Unknown, Known);

  TLbFlag = (One, Two);
  TLbFlags = set of TLbFlag;

  TArgs = class
  public type
    TActions = TLbFlags;
  private
    FActions: TActions;
  public
    property Actions: TActions read FActions;
  end;

  TOtherArgs = class
  public type
    TActions = (Up, Down);
  end;

  TStore = class
  protected type
    TItem = record
      Name: string;
    end;
  protected
    procedure Keep(const AItem: TItem); overload;
    procedure Keep(const AName: string); overload;
  end;

  TOtherStore = class
  public type
    TItem = record
      Id: Integer;
    end;
  end;

implementation

procedure TStore.Keep(const AItem: TItem);
begin
end;

procedure TStore.Keep(const AName: string);
begin
end;

end.
