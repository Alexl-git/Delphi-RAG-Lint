unit LibCcUse;

{ Project side of run_v159_RESOLVE_purity_chain.ps1. ChainBump calls Bump on a
  receiver chain that starts on an earlier line and passes the parser's 512-char
  receiver_text cap: it is NOT a call on Self. DirectBump is the positive
  control: a real bare Bump IS a call on Self. }

interface

uses LibCcLib;

type
  TCcUse = class(TLibCcList)
  public
    procedure ChainBump(const S: string);
    procedure DirectBump;
  end;

implementation

procedure TCcUse.ChainBump(const S: string);
begin
  S
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Replace('@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@', 'abcdefghijkl')
    .Bump;
end;

procedure TCcUse.DirectBump;
begin
  Bump;
end;

end.