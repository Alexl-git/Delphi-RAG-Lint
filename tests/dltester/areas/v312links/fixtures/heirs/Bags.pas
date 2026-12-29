unit Bags;

interface

uses
  Flows;

type
  TBag<T> = class
    procedure Put(const AValues: array of T); overload;
    procedure Put(const ARow: IRow<T>); overload;
    procedure Put(const ABag: TBag<T>); overload;
  end;

  TDeepBag<T> = class(TBag<T>)
  end;

procedure Fill(ABag: TBag<Integer>; ADeep: TDeepBag<Integer>; const AValues: TArray<Integer>; const ARow: IRow<Integer>);

implementation

procedure Fill(ABag: TBag<Integer>; ADeep: TDeepBag<Integer>; const AValues: TArray<Integer>; const ARow: IRow<Integer>);
begin
  ABag.Put(ADeep);
  ABag.Put(AValues);
  ABag.Put(ARow);
end;

end.