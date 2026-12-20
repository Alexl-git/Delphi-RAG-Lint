unit uFpf3Base;

{ Fixture v167 FP-F3 (retired runner run_v167_FPF3_oracle): the declarations the other unit reaches only through the index --
  string constants, a string[1] alias, a TThread descendant, a plain base class. }

interface

uses
  System.Classes;

const
  NT_NODE = 'node';
  NT_EDGE = 'edge';
  NT_LEAF = 'leaf';
  K_ONE = 1;
  K_TWO = 2;
  K_THREE = 3;

type
  TVerdict = string[1];

  TBaseWorker = class(TThread)
  private
    FWake: TObject;
  public
    destructor Destroy; override;
  end;

  TBasePlain = class(TObject)
  end;

implementation

destructor TBaseWorker.Destroy;
begin
  inherited Destroy;
  FWake.Free;
end;

end.