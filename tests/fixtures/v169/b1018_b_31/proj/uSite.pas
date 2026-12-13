unit uSite;

interface

uses
  uTypes, LibTy;

type
  TLate = class;
  THolder = class
  public
    FLate: TLate; // T1
    FShared: TShared; // T2
    FQual: uTypes.TShared; // T3
    FAlias: TAlias; // T4
    FKinds: TKinds; // T5
    FKind: TKind; // T6
    FCount: TCount; // T7
    FObj: TObject; // T8
    FColor: TColorX; // T9
    FStyles: TFontStyles; // T10
    FStyle: TFontStyle; // T11
    FName: TFileNameX; // T12
    FCap: TCaptionX; // T13
    FLibCls: TLibCls; // T14
    FLibQual: LibTy.TLibCls; // T17
  end;
  TLate = class
  end;

procedure Use;

implementation

type
  TImplOnly = class
  end;

procedure Use;
var
  I: TImplOnly; // T15
  E: THolder; // T16
begin
  I := nil;
  E := nil;
  if I = nil then
    E.Free;
end;

end.
