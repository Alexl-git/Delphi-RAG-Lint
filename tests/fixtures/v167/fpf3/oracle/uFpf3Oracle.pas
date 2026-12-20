unit uFpf3Oracle;

{ Fixture v167 FP-F3 (retired runner run_v167_FPF3_oracle): prefer-case and inherited-order where the deciding type lives in
  ANOTHER unit, so only the index (lint-all's type oracle / ancestry store) can tell. }

interface

uses
  uFpf3Base;

type
  TRow = record
    Stage: string;
    Kind: Integer;
  end;

  TWorker = class(TBaseWorker)
  private
    FVerdict: TVerdict;
    FName: string;
    FKind: Integer;
    FIo: TObject;
  public
    destructor Destroy; override;
    procedure Run(const R: TRow);
  end;

  TPlainOwner = class(TBasePlain)
  private
    FList: TObject;
  public
    destructor Destroy; override;
  end;

implementation

destructor TWorker.Destroy;
begin
  inherited Destroy;
  FIo.Free;
end;

destructor TPlainOwner.Destroy;
begin
  inherited;  // FIRE inherited-order
  FList.Free;
end;

procedure TWorker.Run(const R: TRow);
begin
  if FName = NT_NODE then
    FKind := 1
  else if FName = NT_EDGE then
    FKind := 2
  else if FName = NT_LEAF then
    FKind := 3;
  if R.Stage = NT_NODE then
    FKind := 1
  else if R.Stage = NT_EDGE then
    FKind := 2
  else if R.Stage = NT_LEAF then
    FKind := 3;
  if FVerdict = NT_NODE then
    FKind := 1
  else if FVerdict = NT_EDGE then
    FKind := 2
  else if FVerdict = NT_LEAF then
    FKind := 3;
  if FKind = K_ONE then  // FIRE prefer-case
    FName := ''
  else if FKind = K_TWO then
    FName := 'x'
  else if FKind = K_THREE then
    FName := 'y';
  if R.Kind = K_ONE then  // FIRE prefer-case
    FName := ''
  else if R.Kind = K_TWO then
    FName := 'x'
  else if R.Kind = K_THREE then
    FName := 'y'
  else
    FName := 'z';
end;

end.